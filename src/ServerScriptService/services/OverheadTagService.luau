local Players = game:GetService("Players")

local OverheadTagService = {}

local ctxData
local tags = {}
local started = false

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

local function cleanup(player: Player)
	local entry = tags[player.UserId]
	if not entry then
		return
	end
	if entry.gui then
		entry.gui:Destroy()
	end
	tags[player.UserId] = nil
end

local function snapshot(player: Player)
	local profileService = ctxData.Services.ProfileService
	local profile = profileService and profileService.GetProfile and profileService.GetProfile(player) or nil
	local stats = profile and type(profile.stats) == "table" and profile.stats or {}
	local overhead = ctxData.Config.Combat.Overhead

	local timeService = ctxData.Services.TimeService
	local currentTime = timeService and timeService.GetTime and timeService.GetTime(player) or 0

	local swordService = ctxData.Services.SwordService
	local swordId = safeCall(swordService and swordService.GetEquippedId, player)
	if type(swordId) ~= "string" or swordId == "" then
		swordId = profile and profile.equippedSword or ctxData.Config.Combat.DefaultSword
	end
	local swordDef = ctxData.Config.Combat.Swords[swordId]
	local swordName = swordDef and swordDef.name or swordId

	local isVip = false
	local monetization = ctxData.Services.MonetizationService
	if monetization and type(monetization.IsVIP) == "function" then
		isVip = safeCall(monetization.IsVIP, player) == true
	end

	local gangId = type(profile and profile.gangId) == "string" and profile.gangId or nil
	if gangId == "" then
		gangId = nil
	end

	local state = {
		player = player.Name,
		time = math.floor(tonumber(currentTime) or 0),
		kills = math.floor(tonumber(stats.kills) or 0),
		gangId = gangId,
		vip = isVip,
		sword = swordName,
		streak = math.floor(tonumber(profile and profile.killStreak) or 0),
	}

	local lines = { player.DisplayName }
	if overhead.ShowTime ~= false then
		table.insert(lines, ("TIME %ds"):format(state.time))
	end
	if overhead.ShowKills ~= false then
		table.insert(lines, ("KILLS %d"):format(state.kills))
	end
	if overhead.ShowGang ~= false and gangId then
		table.insert(lines, "GANG " .. string.sub(gangId, 1, 6))
	end
	if overhead.ShowVIP ~= false and isVip then
		table.insert(lines, "VIP")
	end
	table.insert(lines, "SWORD " .. tostring(swordName))
	table.insert(lines, ("STREAK %d"):format(state.streak))
	state.text = table.concat(lines, "\n")
	return state
end

local function update(player: Player)
	local entry = tags[player.UserId]
	if not entry or not entry.gui or not entry.gui.Parent then
		return
	end
	local state = snapshot(player)
	if entry.label and entry.label.Text ~= state.text then
		entry.label.Text = state.text
	end
	local remote = ctxData.Remotes.Get("TS_OverheadUpdate")
	remote:FireClient(player, state)
end

local function createTag(player: Player, root: BasePart)
	if not root or not player.Parent then
		return
	end
	local existing = tags[player.UserId]
	if existing and existing.root == root then
		update(player)
		return
	end
	cleanup(player)

	local overhead = ctxData.Config.Combat.Overhead
	local gui = Instance.new("BillboardGui")
	gui.Name = "TS_Overhead"
	gui.Size = UDim2.new(10, 0, 2.2, 0)
	gui.StudsOffset = overhead.StudsOffset or Vector3.new(0, 3.2, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 150
	gui.Adornee = root
	gui.Parent = root

	local label = Instance.new("TextLabel")
	label.Name = "Info"
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0.4
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = ""
	label.Parent = gui

	tags[player.UserId] = { gui = gui, label = label, root = root }
	update(player)
end

local function attach(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		createTag(player, root)
		return
	end
	task.spawn(function()
		local found = character:WaitForChild("HumanoidRootPart", 5)
		if found and found:IsA("BasePart") and player.Parent then
			createTag(player, found)
		end
	end)
end

function OverheadTagService.Start(ctx)
	ctxData = ctx
	if started then
		return true
	end
	started = true

	local function bindPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			task.spawn(attach, player)
		end)
		player.CharacterRemoving:Connect(function()
			cleanup(player)
		end)
		task.spawn(attach, player)
	end

	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player)
		cleanup(player)
	end)

	-- Studio Play can start with players already present.
	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end

	task.spawn(function()
		while true do
			local interval = tonumber(ctxData.Config.Combat.Overhead.UpdateInterval) or 0.5
			task.wait(math.max(0.1, interval))
			for _, player in Players:GetPlayers() do
				if tags[player.UserId] then
					update(player)
				end
			end
		end
	end)

	return true
end

-- ProfileService.SyncAll fan-out; also safe to call directly.
function OverheadTagService.Sync(player: Player)
	if not ctxData then
		return
	end
	attach(player)
	update(player)
end

return OverheadTagService
