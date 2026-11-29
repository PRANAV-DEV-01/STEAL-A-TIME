local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local ParkourService = {}

local ctxData
local attempts = {}
local checkpoints = {}
local finishPart = nil
local connections = {}
local started = false

local function trackAnalytics(player: Player, category: string, action: string, value: number?)
	local analytics = ctxData.Services.AnalyticsService
	if analytics and type(analytics.Track) == "function" then
		pcall(analytics.Track, player, category, action, value)
	end
end

-- pcall(f, arg1, arg2): never pcall(obj.Method, obj, ...) here.
local function safeCall(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, result = pcall(fn, ...)
	if ok then
		return result
	end
	return nil
end

local function finite(value: any, fallback: number): number
	local number = tonumber(value)
	if not number or number ~= number or number == math.huge or number == -math.huge then
		return fallback
	end
	return number
end

local function parkourCfg()
	return ctxData.Config.Combat.Parkour
end

local function sendUpdate(player: Player)
	local cfg = parkourCfg()
	local state = attempts[player.UserId]
	if state and not state.locked and os.clock() - state.startedAt > finite(cfg.AttemptTimeout, 180) then
		attempts[player.UserId] = nil
		state = nil
	end
	local payload
	if not state then
		payload = {
			checkpoint = 0,
			current = 0,
			falls = 0,
			claimed = false,
			active = false,
			maxCheckpoints = math.floor(finite(cfg.CheckpointCount, 0)),
		}
	else
		payload = {
			checkpoint = state.current,
			current = state.current,
			falls = state.falls,
			claimed = state.locked == true,
			active = state.locked ~= true,
			maxCheckpoints = math.floor(finite(cfg.CheckpointCount, 0)),
			elapsed = math.max(0, math.floor(os.clock() - state.startedAt)),
		}
	end
	ctxData.Remotes.Get("TS_ParkourUpdate"):FireClient(player, payload)
	return payload
end

local function feedback(player: Player, text: string, kind: string)
	ctxData.Remotes.Get("TS_Feedback"):FireClient(player, { text = text, kind = kind })
end

local function resetAttempt(player: Player, reason: string?)
	attempts[player.UserId] = nil
	sendUpdate(player)
	if reason then
		feedback(player, reason, "warn")
	end
end

local function newAttempt(player: Player)
	local state = {
		current = 0,
		startedAt = os.clock(),
		falls = 0,
		locked = false,
		fallArmed = true,
		player = player,
	}
	attempts[player.UserId] = state
	sendUpdate(player)
	return state
end

local function inParkourZone(player: Player): boolean
	local zoneService = ctxData.Services.ZoneService
	if not zoneService or type(zoneService.GetPlayerZone) ~= "function" then
		return false
	end
	local zone = safeCall(zoneService.GetPlayerZone, player)
	return zone ~= nil and zone.id == parkourCfg().ZoneId
end

local function onCheckpoint(player: Player, checkpoint: number)
	if not inParkourZone(player) then
		return
	end
	local cfg = parkourCfg()
	local count = math.floor(finite(cfg.CheckpointCount, 0))
	if checkpoint < 1 or checkpoint > count then
		return
	end

	local state = attempts[player.UserId]
	if state and not state.locked and os.clock() - state.startedAt > finite(cfg.AttemptTimeout, 180) then
		resetAttempt(player, nil)
		state = nil
	end
	if not state or state.locked then
		-- Touching the first pad also begins an attempt; later pads need a start.
		if checkpoint ~= 1 then
			return
		end
		state = newAttempt(player)
	end

	if checkpoint == state.current + 1 then
		state.current = checkpoint
		sendUpdate(player)
		if checkpoint < count then
			feedback(player, ("CHECKPOINT %d/%d"):format(checkpoint, count), "announcement")
		end
	end
end

local function onFinish(player: Player)
	if not inParkourZone(player) then
		return
	end
	local cfg = parkourCfg()
	local state = attempts[player.UserId]
	if not state or state.locked then
		return
	end
	if state.current ~= math.floor(finite(cfg.CheckpointCount, 0)) then
		return
	end

	local profileService = ctxData.Services.ProfileService
	local profile = profileService.GetProfile(player)
	if not profile then
		return
	end

	-- Lock before granting so a second touch in the same frame pays nothing.
	state.locked = true

	local swordService = ctxData.Services.SwordService
	if swordService and type(swordService.GrantSword) == "function" then
		safeCall(swordService.GrantSword, player, cfg.RewardSword)
	end

	profile.xp = (tonumber(profile.xp) or 0) + math.floor(finite(cfg.RewardXP, 0))
	local cap = ctxData.ProfileSchema.BankCap(profile)
	local room = math.max(0, cap - (tonumber(profile.bankedTime) or 0))
	local banked = math.min(math.floor(finite(cfg.RewardBankedTime, 0)), math.floor(room))
	profile.bankedTime = (tonumber(profile.bankedTime) or 0) + banked

	if type(profile.stats) ~= "table" then
		profile.stats = {}
	end
	profile.stats.parkour = (profile.stats.parkour or 0) + 1
	trackAnalytics(player, "parkour", "complete", banked)
	profile.parkourBest = math.max(tonumber(profile.parkourBest) or 0, finite(cfg.CheckpointCount, 0))
	if type(profile.badges) ~= "table" then
		profile.badges = {}
	end
	profile.badges.ParkourAce = true
	profileService.SetDirty(player)
	ctxData.Services.BankService.SendUpdate(player)

	sendUpdate(player)
	feedback(player, ("PARKOUR COMPLETE! +%ds"):format(banked), "steal")
	ctxData.Remotes.Get("TS_Achievement"):FireClient(player, {
		id = "ParkourAce",
		name = "Sky Runner",
		badge = true,
	})
end

local function handleTouched(player: Player, checkpoint: number?, isFinish: boolean)
	if not player then
		return
	end
	if isFinish then
		onFinish(player)
	else
		onCheckpoint(player, checkpoint or 0)
	end
end

local function connectTouch(part: BasePart, checkpoint: number?, isFinish: boolean)
	local connection
	if isFinish then
		connection = part.Touched:Connect(function(hit)
			local character = hit.Parent
			local player = character and Players:GetPlayerFromCharacter(character) or nil
			if not player and character and character.Parent then
				player = Players:GetPlayerFromCharacter(character.Parent)
			end
			handleTouched(player, nil, true)
		end)
	else
		local checkpointIndex = checkpoint or 0
		connection = part.Touched:Connect(function(hit)
			local character = hit.Parent
			local player = character and Players:GetPlayerFromCharacter(character) or nil
			if not player and character and character.Parent then
				player = Players:GetPlayerFromCharacter(character.Parent)
			end
			handleTouched(player, checkpointIndex, false)
		end)
	end
	table.insert(connections, connection)
end

local function collectParts(folder: Instance, count: number)
	local found = {}
	local finish = nil
	for _, object in folder:GetDescendants() do
		if object:IsA("BasePart") then
			local value = object:GetAttribute("TSParkourCheckpoint")
			if type(value) == "number" and value >= 1 and value <= count and value == math.floor(value) then
				found[math.floor(value)] = object
			end
			if object:GetAttribute("TSParkourFinish") == true then
				finish = object
			end
		end
	end
	return found, finish
end

local function waitForParts()
	local cfg = parkourCfg()
	local count = math.floor(finite(cfg.CheckpointCount, 0))
	local deadline = os.clock() + 10
	local worldName = ctxData.Config.Game.WorldFolderName
	local folder = nil

	while os.clock() < deadline and not folder do
		local world = Workspace:FindFirstChild(worldName)
		if world then
			folder = world:FindFirstChild("Parkour")
		end
		if not folder then
			task.wait(0.2)
		end
	end
	if not folder then
		warn(("%s ParkourService: Workspace.%s/Parkour not found"):format(
			ctxData.Config.Game.LogPrefix,
			tostring(worldName)
		))
		return {}, nil
	end

	local foundCount = 0
	while os.clock() < deadline do
		checkpoints, finishPart = collectParts(folder, count)
		foundCount = 0
		for _ in pairs(checkpoints) do
			foundCount += 1
		end
		if foundCount >= count and finishPart then
			break
		end
		task.wait(0.2)
	end
	if foundCount < count or not finishPart then
		warn(("%s ParkourService: found %d/%d checkpoints; finish=%s"):format(
			ctxData.Config.Game.LogPrefix,
			foundCount,
			count,
			tostring(finishPart ~= nil)
		))
	end
	return checkpoints, finishPart
end

local function monitorLoop()
	while true do
		task.wait(1)
		local cfg = parkourCfg()
		local maxFalls = math.floor(finite(cfg.MaxFallsPerAttempt, 5))
		local fallY = finite(cfg.FallY, 0)

		for userId, state in pairs(attempts) do
			local player = state.player
			if not player or not player.Parent then
				attempts[userId] = nil
				continue
			end

			if not state.locked and os.clock() - state.startedAt > finite(cfg.AttemptTimeout, 180) then
				resetAttempt(player, "Parkour attempt expired")
				continue
			end

			if not state.locked then
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					if root.Position.Y < fallY then
						if state.fallArmed then
							state.fallArmed = false
							state.falls += 1
							if state.falls > maxFalls then
								resetAttempt(player, "Too many falls — parkour reset")
							else
								sendUpdate(player)
								feedback(player, ("FALL %d/%d"):format(state.falls, maxFalls), "warn")
							end
						end
					else
						state.fallArmed = true
					end
				end
			end
		end
	end
end

local function handleRequest(player: Player, payload: any)
	if not ctxData.Validation.IsType(payload, "table") then
		return { ok = false, reason = "invalid" }
	end
	local limiter = ctxData.Services.RateLimiter
	if not limiter.Allow(player, "parkour") then
		limiter.Suspect(player, "parkour")
		return { ok = false, reason = "rate_limited" }
	end

	local action = ctxData.Validation.NormalizeString(payload.action, 32, "")
	if action == "status" then
		local result = sendUpdate(player)
		result.ok = true
		return result
	end
	if action == "start" then
		if not inParkourZone(player) then
			return { ok = false, reason = "wrong_zone" }
		end
		local cfg = parkourCfg()
		local state = attempts[player.UserId]
		if state and not state.locked and os.clock() - state.startedAt <= finite(cfg.AttemptTimeout, 180) then
			local result = sendUpdate(player)
			result.ok = true
			return result
		end
		newAttempt(player)
		feedback(player, "PARKOUR STARTED", "announcement")
		local result = sendUpdate(player)
		result.ok = true
		return result
	end
	return { ok = false, reason = "invalid_action" }
end

function ParkourService.Start(ctx)
	ctxData = ctx
	if started then
		return true
	end
	started = true

	waitForParts()
	for checkpoint, part in pairs(checkpoints) do
		connectTouch(part, checkpoint, false)
	end
	if finishPart then
		connectTouch(finishPart, nil, true)
	end

	local function bindPlayer(player: Player)
		player.CharacterRemoving:Connect(function()
			attempts[player.UserId] = nil
			sendUpdate(player)
		end)
	end

	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player)
		attempts[player.UserId] = nil
	end)
	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end

	ctxData.Remotes.Get("TS_ParkourRequest").OnServerInvoke = function(player, payload)
		-- pcall(f, arg1, arg2): the handler takes the player and the payload.
		local ok, result = pcall(handleRequest, player, payload)
		if ok and type(result) == "table" then
			return result
		end
		warn(("%s ParkourService: request error: %s"):format(
			ctxData.Config.Game.LogPrefix,
			tostring(result)
		))
		return { ok = false, reason = "server_error" }
	end

	for _, player in Players:GetPlayers() do
		sendUpdate(player)
	end
	task.spawn(monitorLoop)
	return true
end

-- ProfileService.SyncAll fan-out; also safe to call directly.
function ParkourService.SendUpdate(player: Player)
	sendUpdate(player)
end

function ParkourService.Sync(player: Player)
	sendUpdate(player)
end

return ParkourService
