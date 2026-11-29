-- Cosmetic entitlement, purchase, equip and server-side visual replication.
-- Cosmetics never affect combat, movement or time gain.
local Players = game:GetService("Players")

local CosmeticsService = {}

local ctxData
local config
local bound = {}

local function warnf(message: string, ...)
	local prefix = ctxData and ctxData.Config and ctxData.Config.Game and ctxData.Config.Game.LogPrefix or "[TimeSanctuary]"
	warn(("%s CosmeticsService: " .. message):format(prefix, ...))
end

local function getProfile(player: Player?)
	if not ctxData or not player then
		return nil
	end
	local profileService = ctxData.Services.ProfileService
	if not profileService or type(profileService.GetProfile) ~= "function" then
		return nil
	end
	local ok, profile = pcall(profileService.GetProfile, player)
	return ok and profile or nil
end

local function owns(profile, id: string): boolean
	if type(profile) ~= "table" or type(profile.cosmetics) ~= "table" then
		return false
	end
	for _, ownedId in ipairs(profile.cosmetics) do
		if ownedId == id then
			return true
		end
	end
	return false
end

local function itemDef(id: any)
	if type(id) ~= "string" or not config.Items[id] then
		return nil
	end
	return config.Items[id]
end

local function catalogView(player: Player)
	local profile = getProfile(player)
	local out = {}
	for id, def in pairs(config.Items) do
		out[id] = {
			name = ctxData.Validation.NormalizeString(def.name, 64, id),
			description = ctxData.Validation.NormalizeString(def.description, 160, ""),
			category = def.category,
			rarity = def.rarity,
			cost = math.floor(ctxData.Validation.NormalizeFiniteNumber(def.cost, 0, 100000, 0)),
			color = def.color,
			owned = owns(profile, id),
			equipped = type(profile) == "table" and type(profile.equipped) == "table"
				and profile.equipped[def.category] == id or false,
		}
	end
	return out
end

local function saveAndSync(player: Player)
	local profileService = ctxData.Services.ProfileService
	if profileService then
		if type(profileService.SetDirty) == "function" then
			pcall(profileService.SetDirty, player)
		end
		if type(profileService.Sync) == "function" then
			pcall(profileService.Sync, player)
		end
	end
	local bankService = ctxData.Services.BankService
	if bankService and type(bankService.SendUpdate) == "function" then
		pcall(bankService.SendUpdate, player)
	end
end

local function track(player: Player, action: string, value: number?)
	local analytics = ctxData.Services.AnalyticsService
	if analytics and type(analytics.Track) == "function" then
		pcall(analytics.Track, player, "cosmetic", action, value)
	end
end

local function removeVisuals(character: Model)
	for _, child in character:GetChildren() do
		if string.sub(child.Name, 1, 12) == "TS_Cosmetic_" then
			child:Destroy()
		end
	end
end

local function attachPart(anchor: BasePart?, name: string, color: Color3, size: Vector3, offset: Vector3, transparency: number)
	if not anchor then
		return
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Size = size
	part.Color = color
	part.Transparency = transparency
	part.CanCollide = false
	part.Anchored = false
	part.Massless = true
	part.CFrame = anchor.CFrame * CFrame.new(offset)
	part.Parent = anchor.Parent

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part
	weld.Part1 = anchor
	weld.Parent = part
end

local function applyVisuals(player: Player, character: Model?)
	if not character then
		return
	end
	removeVisuals(character)
	local profile = getProfile(player)
	if type(profile) ~= "table" or type(profile.equipped) ~= "table" then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local head = character:FindFirstChild("Head")
	for category, id in pairs(profile.equipped) do
		local def = itemDef(id)
		if def and def.category == category then
			if category == "hat" then
				attachPart(head, "TS_Cosmetic_Hat", def.color, Vector3.new(2.2, 0.35, 2.2), Vector3.new(0, 1.4, 0), 0.2)
			elseif category == "aura" then
				attachPart(root, "TS_Cosmetic_Aura", def.color, Vector3.new(4.5, 0.35, 4.5), Vector3.new(0, -2.5, 0), 0.82)
			elseif category == "trail" then
				attachPart(root, "TS_Cosmetic_Trail", def.color, Vector3.new(1.6, 0.2, 1.6), Vector3.new(0, -2.2, 1.4), 0.65)
			end
		end
	end
end

local function bindPlayer(player: Player)
	local userId = player.UserId
	if bound[userId] then
		return
	end
	bound[userId] = true
	player.CharacterAdded:Connect(function(character)
		task.spawn(function()
			task.wait(0.2)
			pcall(applyVisuals, player, character)
		end)
	end)
	task.spawn(function()
		pcall(applyVisuals, player, player.Character)
	end)
end

function CosmeticsService.Sync(player: Player)
	if not ctxData then
		return
	end
	pcall(function()
		ctxData.Remotes.Get("TS_CosmeticsUpdate"):FireClient(player, {
			action = "sync",
			catalog = catalogView(player),
		})
	end)
end

function CosmeticsService.Grant(player: Player, id: string): boolean
	local profile = getProfile(player)
	local def = itemDef(id)
	if not profile or not def then
		return false
	end
	if owns(profile, id) then
		return true
	end
	if type(profile.cosmetics) ~= "table" then
		profile.cosmetics = {}
	end
	if #profile.cosmetics >= config.MaxOwned then
		return false
	end
	table.insert(profile.cosmetics, id)
	if type(profile.equipped) ~= "table" then
		profile.equipped = {}
	end
	profile.equipped[def.category] = id
	saveAndSync(player)
	CosmeticsService.Sync(player)
	pcall(applyVisuals, player, player.Character)
	track(player, "grant", 1)
	return true
end

local function handleAction(player: Player, payload: any)
	local limiter = ctxData.Services.RateLimiter
	if not limiter.Allow(player, "cosmetics") then
		limiter.Suspect(player, "cosmetics")
		return { ok = false, reason = "rate" }
	end
	if type(payload) ~= "table" or not ctxData.Validation.IsString(payload.action, 32) then
		limiter.Suspect(player, "cosmetics")
		return { ok = false, reason = "invalid" }
	end
	if not config.Enabled then
		return { ok = false, reason = "disabled" }
	end

	local action = payload.action
	if action == "catalog" then
		return { ok = true, catalog = catalogView(player) }
	end

	local profile = getProfile(player)
	if not profile then
		return { ok = false, reason = "no_profile" }
	end
	if type(profile.cosmetics) ~= "table" then
		profile.cosmetics = {}
	end
	if type(profile.equipped) ~= "table" then
		profile.equipped = {}
	end

	if action == "purchase" then
		if not ctxData.Validation.IsString(payload.id, 48) then
			limiter.Suspect(player, "cosmetics")
			return { ok = false, reason = "invalid" }
		end
		local def = itemDef(payload.id)
		if not def then
			return { ok = false, reason = "unknown_item" }
		end
		if owns(profile, payload.id) then
			return { ok = false, reason = "owned" }
		end
		if #profile.cosmetics >= config.MaxOwned then
			return { ok = false, reason = "full" }
		end
		local cost = math.floor(ctxData.Validation.NormalizeFiniteNumber(def.cost, 0, 100000, 0))
		if (tonumber(profile.bankedTime) or 0) < cost then
			return { ok = false, reason = "insufficient" }
		end
		profile.bankedTime -= cost
		table.insert(profile.cosmetics, payload.id)
		profile.equipped[def.category] = payload.id
		profile.stats = type(profile.stats) == "table" and profile.stats or {}
		profile.stats.purchases = (tonumber(profile.stats.purchases) or 0) + 1
		saveAndSync(player)
		CosmeticsService.Sync(player)
		pcall(applyVisuals, player, player.Character)
		track(player, "purchase", cost)
		return { ok = true, id = payload.id, cost = cost }
	elseif action == "equip" or action == "unequip" then
		if not ctxData.Validation.IsString(payload.id, 48) then
			limiter.Suspect(player, "cosmetics")
			return { ok = false, reason = "invalid" }
		end
		local def = itemDef(payload.id)
		if not def then
			return { ok = false, reason = "unknown_item" }
		end
		if action == "equip" and not owns(profile, payload.id) then
			return { ok = false, reason = "locked" }
		end
		if action == "equip" then
			profile.equipped[def.category] = payload.id
		elseif profile.equipped[def.category] == payload.id then
			profile.equipped[def.category] = nil
		end
		saveAndSync(player)
		CosmeticsService.Sync(player)
		pcall(applyVisuals, player, player.Character)
		track(player, action, 1)
		return { ok = true, id = payload.id, action = action }
	end

	limiter.Suspect(player, "cosmetics")
	return { ok = false, reason = "invalid" }
end

function CosmeticsService.Start(ctx)
	ctxData = ctx
	config = ctxData.Config.Cosmetics

	local function onPlayer(player: Player)
		bindPlayer(player)
		CosmeticsService.Sync(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player)
		bound[player.UserId] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end

	ctxData.Remotes.Get("TS_CosmeticsAction").OnServerInvoke = function(player, payload)
		local ok, result = pcall(handleAction, player, payload)
		if ok then
			return result
		end
		warnf("action error: %s", tostring(result))
		return { ok = false, reason = "server_error" }
	end

	return true
end

function CosmeticsService.OnProfileReady(player: Player)
	bindPlayer(player)
	CosmeticsService.Sync(player)
end

return CosmeticsService
