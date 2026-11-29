local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local MinigameService = {}

local ctxData
local activeRound = nil
local roundCounter = 0
local lastSpin = {}
local orbFolder = nil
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

local function minigameCfg()
	return ctxData.Config.Combat.Minigames
end

local function roundPayload()
	local cfg = minigameCfg()
	local orbCfg = cfg.OrbRush
	local remaining = 0
	if activeRound then
		remaining = math.max(0, activeRound.endAt - os.clock())
	end
	return {
		active = activeRound ~= nil,
		event = "OrbRush",
		roundId = activeRound and activeRound.id or 0,
		remaining = math.floor(remaining),
		duration = math.floor(finite(orbCfg.duration, 0)),
		orbCount = activeRound and activeRound.orbCount or 0,
		zoneIds = orbCfg.zoneIds,
	}
end

local function sendUpdate(player: Player)
	local payload = roundPayload()
	local spinCfg = minigameCfg().LuckySpin
	payload.spinCooldown = math.floor(finite(spinCfg.cooldown, 0))
	payload.lastSpinAt = lastSpin[player.UserId] or 0
	payload.spinReadyAt = (lastSpin[player.UserId] or 0) + finite(spinCfg.cooldown, 0)
	ctxData.Remotes.Get("TS_MinigameUpdate"):FireClient(player, payload)
end

local function broadcast()
	for _, player in Players:GetPlayers() do
		sendUpdate(player)
	end
end

local function weightedPick(options: any, weights: any): number
	if type(options) ~= "table" or #options == 0 then
		return 1
	end
	local total = 0
	for index = 1, #options do
		local weight = finite(weights and weights[index], 0)
		if weight > 0 then
			total += weight
		end
	end
	if total <= 0 then
		return finite(options[1], 1)
	end

	local roll = math.random() * total
	local running = 0
	for index = 1, #options do
		local weight = finite(weights and weights[index], 0)
		if weight > 0 then
			running += weight
			if roll <= running then
				return finite(options[index], 1)
			end
		end
	end
	return finite(options[#options], 1)
end

local function clearRoundOrbs(round)
	for orb, connection in pairs(round.orbs) do
		if connection then
			connection:Disconnect()
		end
		if orb.Parent then
			orb:Destroy()
		end
	end
	round.orbs = {}
	round.claimed = {}
end

local function handleOrbTouched(round, orb, hit)
	if round ~= activeRound or round.claimed[orb] then
		return
	end
	local character = hit.Parent
	local player = character and Players:GetPlayerFromCharacter(character) or nil
	if not player and character and character.Parent then
		player = Players:GetPlayerFromCharacter(character.Parent)
	end
	if not player then
		return
	end

	local cfg = minigameCfg()
	local zoneService = ctxData.Services.ZoneService
	local zone = zoneService and type(zoneService.GetPlayerZone) == "function"
		and safeCall(zoneService.GetPlayerZone, player) or nil
	local inConfiguredZone = false
	for _, zoneId in ipairs(cfg.OrbRush.zoneIds or {}) do
		if zone and zone.id == zoneId then
			inConfiguredZone = true
			break
		end
	end
	if not inConfiguredZone then
		return
	end

	local profileService = ctxData.Services.ProfileService
	local profile = profileService.GetProfile(player)
	if not profile then
		return
	end

	local rewardMultiplier = 1
	local economy = ctxData.Services.EconomyService
	if economy and type(economy.GetRewardMultiplier) == "function" then
		rewardMultiplier = finite(safeCall(economy.GetRewardMultiplier), 1)
	end
	local friendBoost = 0
	local friendBoostService = ctxData.Services.FriendBoostService
	if friendBoostService and type(friendBoostService.GetBoost) == "function" then
		friendBoost = finite(safeCall(friendBoostService.GetBoost, player), 0)
	end
	local groupBonus = 0
	local social = ctxData.Services.SocialVerificationService
	if social and type(social.GetGroupOrbBonus) == "function" then
		groupBonus = finite(safeCall(social.GetGroupOrbBonus, player), 0)
	end

	local multiplier = math.clamp(rewardMultiplier * (1 + friendBoost) * (1 + groupBonus), 0, 10)
	local amount = math.floor(math.max(0, finite(cfg.OrbRush.rewardPerOrb, 0)) * multiplier + 0.5)
	if amount <= 0 then
		return
	end

	-- One orb pays once, even if several characters touch it in the same frame.
	round.claimed[orb] = true

	local granted = ctxData.Services.TimeService.AwardTime(player, amount)
	if economy and type(economy.RecordMint) == "function" then
		safeCall(economy.RecordMint, granted, "orb_rush")
	end

	if type(profile.stats) ~= "table" then
		profile.stats = {}
	end
	profile.stats.minigames = (profile.stats.minigames or 0) + 1
	profile.minigameWins = (profile.minigameWins or 0) + 1
	trackAnalytics(player, "minigame", "orbRush", granted)
	profileService.SetDirty(player)

	sendUpdate(player)
	ctxData.Remotes.Get("TS_Feedback"):FireClient(player, {
		text = ("+%ds ORB RUSH"):format(granted),
		kind = "steal",
	})

	if orb.Parent then
		orb:Destroy()
	end
	local connection = round.orbs[orb]
	if connection then
		connection:Disconnect()
	end
	round.orbs[orb] = nil
end

local function spawnOrb(round: table, index: number, zone: table, zoneIds: table): BasePart?
	local cfg = minigameCfg().OrbRush
	local slotsPerZone = math.max(1, math.ceil(finite(cfg.orbsPerRound, 1) / #zoneIds))
	local slot = math.floor((index - 1) / #zoneIds) + 1
	local angle = ((slot / (slotsPerZone + 1)) * math.pi * 2) + ((index % 5) * 0.17)
	local radius = math.min(zone.halfExtents.X, zone.halfExtents.Z) * 0.42
	local position = zone.center + Vector3.new(
		math.cos(angle) * radius,
		6 + (slot % 3) * 2,
		math.sin(angle) * radius
	)

	local orb = Instance.new("Part")
	orb.Name = ("TS_Orb_%d_%d"):format(round.id, index)
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(4, 4, 4)
	orb.Position = position
	orb.Anchored = true
	orb.CanCollide = true
	orb.Material = Enum.Material.Neon
	orb.Color = Color3.fromRGB(120, 240, 255)
	orb.Transparency = 0.15
	orb:SetAttribute("TSMinigameOrb", true)
	orb:SetAttribute("TSMinigameRound", round.id)
	orb.Parent = orbFolder

	round.orbs[orb] = orb.Touched:Connect(function(hit)
		handleOrbTouched(round, orb, hit)
	end)

	task.delay(math.max(1, finite(cfg.orbLifetime, 25)), function()
		if round ~= activeRound then
			return
		end
		round.claimed[orb] = true
		if orb.Parent then
			orb:Destroy()
		end
		local connection = round.orbs[orb]
		if connection then
			connection:Disconnect()
		end
		round.orbs[orb] = nil
	end)

	return orb
end

local function startOrbRound(): boolean
	if activeRound then
		return false
	end
	local cfg = minigameCfg().OrbRush
	if cfg.enabled == false then
		return false
	end

	roundCounter += 1
	local now = os.clock()
	local round = {
		id = roundCounter,
		startAt = now,
		endAt = now + finite(cfg.duration, 0),
		orbs = {},
		claimed = {},
		orbCount = 0,
	}
	activeRound = round

	local zoneIds = cfg.zoneIds
	if type(zoneIds) == "table" and #zoneIds > 0 then
		for index = 1, math.floor(math.max(0, finite(cfg.orbsPerRound, 0))) do
			local zoneId = zoneIds[((index - 1) % #zoneIds) + 1]
			local zone = ctxData.Config.Zones.ForId(zoneId)
			if zone then
				if spawnOrb(round, index, zone, zoneIds) then
					round.orbCount += 1
				end
			end
		end
	end

	broadcast()
	task.delay(math.max(1, finite(cfg.duration, 35)), function()
		if round ~= activeRound then
			return
		end
		activeRound = nil
		clearRoundOrbs(round)
		broadcast()
	end)
	return true
end

local function luckySpin(player: Player, payload: any)
	if not ctxData.Validation.IsType(payload, "table") then
		return { ok = false, reason = "invalid" }
	end
	local action = ctxData.Validation.NormalizeString(payload.action, 32, "")
	if action ~= "luckySpin" then
		return { ok = false, reason = "invalid_action" }
	end

	local limiter = ctxData.Services.RateLimiter
	if not limiter.Allow(player, "minigame") then
		limiter.Suspect(player, "minigame")
		return { ok = false, reason = "rate_limited" }
	end

	local cfg = minigameCfg().LuckySpin
	if cfg.enabled == false then
		return { ok = false, reason = "disabled" }
	end
	local now = os.clock()
	if now - (lastSpin[player.UserId] or 0) < finite(cfg.cooldown, 0) then
		return { ok = false, reason = "cooldown" }
	end

	local profile = ctxData.Services.ProfileService.GetProfile(player)
	if not profile then
		return { ok = false, reason = "no_profile" }
	end
	local cost = math.floor(math.max(0, finite(cfg.cost, 0)))
	if (tonumber(profile.bankedTime) or 0) < cost then
		return { ok = false, reason = "insufficient" }
	end

	profile.bankedTime -= cost
	lastSpin[player.UserId] = now

	local economy = ctxData.Services.EconomyService
	if economy and type(economy.RecordSink) == "function" then
		safeCall(economy.RecordSink, cost, "lucky_spin")
	end

	-- Multiplier is always rolled on the server; payload.multiplier is ignored.
	local multiplier = weightedPick(cfg.options, cfg.weights)
	local reward = math.floor(cost * multiplier + 0.5)
	ctxData.Services.TimeService.AwardTime(player, reward)
	ctxData.Services.ProfileService.SetDirty(player)
	ctxData.Services.BankService.SendUpdate(player)
	trackAnalytics(player, "minigame", "luckySpin", reward)
	sendUpdate(player)
	ctxData.Remotes.Get("TS_Feedback"):FireClient(player, {
		text = ("LUCKY SPIN x%s"):format(tostring(multiplier)),
		kind = "steal",
	})

	return { ok = true, multiplier = multiplier, reward = reward, cost = cost }
end

function MinigameService.Start(ctx)
	ctxData = ctx
	if started then
		return true
	end
	started = true

	orbFolder = Workspace:FindFirstChild("TS_OrbRush")
	if not orbFolder then
		orbFolder = Instance.new("Folder")
		orbFolder.Name = "TS_OrbRush"
		orbFolder.Parent = Workspace
	end

	ctxData.Remotes.Get("TS_MinigameRequest").OnServerInvoke = function(player, payload)
		-- pcall(f, arg1, arg2): the handler takes the player and the payload.
		local ok, result = pcall(luckySpin, player, payload)
		if ok and type(result) == "table" then
			return result
		end
		warn(("%s MinigameService: spin error: %s"):format(
			ctxData.Config.Game.LogPrefix,
			tostring(result)
		))
		return { ok = false, reason = "server_error" }
	end

	Players.PlayerRemoving:Connect(function(player)
		lastSpin[player.UserId] = nil
	end)

	task.spawn(function()
		while true do
			local interval = math.max(1, finite(minigameCfg().OrbRush.interval, 45))
			task.wait(interval)
			startOrbRound()
		end
	end)

	broadcast()
	return true
end

-- ProfileService.SyncAll fan-out; also safe to call directly.
function MinigameService.SendUpdate(player: Player)
	sendUpdate(player)
end

function MinigameService.Sync(player: Player)
	sendUpdate(player)
end

function MinigameService.StartOrbRound()
	return startOrbRound()
end

return MinigameService
