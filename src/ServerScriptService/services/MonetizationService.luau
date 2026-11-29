-- Server-authoritative monetization. Client remotes may only request prompts or
-- read a catalog; all grants happen in ProcessReceipt on the server.
local Players = game:GetService("Players")

local MonetizationService = {}

local ctxData
local marketplace
local productsById = {}
local gamePassesById = {}

-- In-memory only: a server restart clears these tables. Production should
-- persist processed PurchaseIds (and owned passes) before granting rewards.
local processedReceipts = {}
local ownedGamepasses = {}

local STREAK_MAX = 365 -- ProfileSchema dailyStreak upper bound.
local ROBUX_SPENT_MAX = 1000000000 -- ProfileSchema robuxSpent upper bound.
local MAX_PERK_VALUE = 10 -- Sanity ceiling for configured multiplier values.
local MAX_CRATES_PER_RECEIPT = 20 -- Guard against a misconfigured crate count.

local function warnf(message: string, ...)
	local prefix = ctxData and ctxData.Config and ctxData.Config.Game and ctxData.Config.Game.LogPrefix or "[TimeSanctuary]"
	warn(("%s MonetizationService: " .. message):format(prefix, ...))
end

local function configuredId(value: any): number
	local id = tonumber(value) or 0
	if id <= 0 or id ~= math.floor(id) then
		return 0
	end
	return id
end

local function buildLookups()
	local config = ctxData.Config.Monetization
	productsById = {}
	gamePassesById = {}

	for key, def in pairs(config.Products or {}) do
		if type(def) == "table" then
			local id = configuredId(def.id)
			if id > 0 then
				productsById[id] = { key = key, def = def }
			end
		end
	end
	for key, def in pairs(config.GamePasses or {}) do
		if type(def) == "table" then
			local id = configuredId(def.id)
			if id > 0 then
				gamePassesById[id] = { key = key, def = def }
			end
		end
	end
end

local function hasConfiguredIds(): boolean
	return next(productsById) ~= nil or next(gamePassesById) ~= nil
end

local function isOwned(player: Player?, key: string): boolean
	if not player or type(key) ~= "string" then
		return false
	end
	local config = ctxData.Config.Monetization
	if type(config.GamePasses[key]) ~= "table" then
		return false
	end

	local owned = type(player.UserId) == "number" and ownedGamepasses[player.UserId] or nil
	if type(owned) == "table" and owned[key] then
		return true
	end

	local profileService = ctxData.Services.ProfileService
	local profile = profileService and profileService.GetProfile and profileService.GetProfile(player)
	if profile and type(profile.badges) == "table" then
		return profile.badges["Pass_" .. key] == true
	end
	return false
end

local function grantSword(player: Player, swordId: any): boolean
	if type(swordId) ~= "string" or swordId == "" then
		return false
	end
	local swordService = ctxData.Services.SwordService
	if not swordService or type(swordService.GrantSword) ~= "function" then
		return false
	end
	local swords = ctxData.Config.Combat and ctxData.Config.Combat.Swords
	if swords and not swords[swordId] then
		return false
	end
	local ok, err = pcall(swordService.GrantSword, player, swordId)
	if not ok then
		warnf("GrantSword(%s) failed: %s", swordId, tostring(err))
	end
	return ok
end

local function finishGrant(player: Player)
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

local function grantBattlePassPremium(player: Player)
	local battlePass = ctxData.Services.BattlePassService
	if battlePass and type(battlePass.GrantPremium) == "function" then
		local ok, err = pcall(battlePass.GrantPremium, player, "purchase")
		if not ok then
			warnf("GrantPremium failed: %s", tostring(err))
		end
	end
end

local function applyProduct(player: Player, profile, entry)
	local def = entry.def
	local cap = ctxData.ProfileSchema.BankCap(profile)
	local room = math.max(0, cap - (tonumber(profile.bankedTime) or 0))
	local banked = ctxData.Validation.NormalizeFiniteNumber(def.bankedTime, 0, room, 0)
	profile.bankedTime = (tonumber(profile.bankedTime) or 0) + math.floor(banked)

	local crateService = ctxData.Services.CrateService
	local roll = crateService and crateService.Roll
	local crateCount = math.floor(ctxData.Validation.NormalizeFiniteNumber(
		def.crates, 0, MAX_CRATES_PER_RECEIPT, 0
	))
	if crateCount > 0 and type(def.crateId) == "string" and type(roll) == "function" then
		for _ = 1, crateCount do
			pcall(roll, player, def.crateId)
		end
	end

	local streakBonus = math.floor(ctxData.Validation.NormalizeFiniteNumber(
		def.streakBonus, 0, STREAK_MAX, 0
	))
	if streakBonus > 0 then
		profile.dailyStreak = math.min(STREAK_MAX, (tonumber(profile.dailyStreak) or 0) + streakBonus)
	end

	-- No priceRobux field exists in MonetizationConfig today, so this adds 0.
	-- Prices must come from config, never from the client or a guessed value.
	local price = ctxData.Validation.NormalizeFiniteNumber(def.priceRobux, 0, ROBUX_SPENT_MAX, 0)
	profile.robuxSpent = math.min(ROBUX_SPENT_MAX, (tonumber(profile.robuxSpent) or 0) + price)

	if def.grant == "battlePassPremium" then
		grantBattlePassPremium(player)
	end
end

local function applyGamePass(player: Player, profile, entry)
	local key = entry.key
	local def = entry.def
	local userId = player.UserId
	if type(userId) == "number" then
		if type(ownedGamepasses[userId]) ~= "table" then
			ownedGamepasses[userId] = {}
		end
		ownedGamepasses[userId][key] = true
	end
	if type(profile.badges) ~= "table" then
		profile.badges = {}
	end
	-- ProfileSchema has no gamepasses field; badges is a capped flag table.
	profile.badges["Pass_" .. key] = true

	if def.perk == "sword" or def.perk == "groupSword" then
		local swordId = def.swordId
		if def.perk == "groupSword" and type(swordId) ~= "string" then
			local social = ctxData.Config.Monetization.SocialVerification
			swordId = social and social.GroupSword
		end
		grantSword(player, swordId)
	end
end

local function processReceiptInner(receipt: any)
	if type(receipt) ~= "table" then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local purchaseId = tostring(receipt.PurchaseId or "")
	if purchaseId == "" then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	if processedReceipts[purchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	processedReceipts[purchaseId] = true

	local player = Players:GetPlayerByUserId(tonumber(receipt.PlayerId) or -1)
	local profileService = ctxData.Services.ProfileService
	local profile = player and profileService and profileService.GetProfile and profileService.GetProfile(player)
	if not player or not profile then
		-- Offline/unloaded players cannot be granted; a persistent receipt queue
		-- is needed before this can be deferred safely.
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local productEntry = productsById[configuredId(receipt.ProductId)]
	local passEntry = gamePassesById[configuredId(receipt.GamePassId)]
	if productEntry then
		applyProduct(player, profile, productEntry)
	elseif passEntry then
		applyGamePass(player, profile, passEntry)
	else
		-- Unknown ID: never grant an unconfigured item.
		warnf("unknown receipt id ProductId=%s GamePassId=%s", tostring(receipt.ProductId), tostring(receipt.GamePassId))
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	finishGrant(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function processReceipt(receipt: any)
	local ok, result = pcall(processReceiptInner, receipt)
	if not ok then
		warnf("ProcessReceipt error: %s", tostring(result))
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return result
end

local function catalogItemView(def, owned: boolean?)
	return {
		name = ctxData.Validation.NormalizeString(def.name, 64, ""),
		description = ctxData.Validation.NormalizeString(def.description, 160, ""),
		configured = configuredId(def.id) > 0,
		owned = owned == true,
	}
end

local function buildCatalog(player: Player)
	local out = { gamepasses = {}, products = {} }
	local config = ctxData.Config.Monetization
	if not config.Enabled then
		return { ok = true, catalog = out, gamepasses = out.gamepasses, products = out.products }
	end

	for key, def in pairs(config.GamePasses or {}) do
		if type(def) == "table" and type(def.name) == "string" then
			out.gamepasses[key] = catalogItemView(def, isOwned(player, key))
		end
	end
	for key, def in pairs(config.Products or {}) do
		if type(def) == "table" and type(def.name) == "string" then
			out.products[key] = catalogItemView(def, false)
		end
	end
	return { ok = true, catalog = out, gamepasses = out.gamepasses, products = out.products }
end

local function handleAction(player: Player, payload: any)
	local limiter = ctxData.Services.RateLimiter
	if not limiter.Allow(player, "monetization") then
		limiter.Suspect(player, "monetization")
		return { ok = false, reason = "rate" }
	end
	if type(payload) ~= "table" or not ctxData.Validation.IsString(payload.action, 32) then
		limiter.Suspect(player, "monetization")
		return { ok = false, reason = "invalid" }
	end

	local action = payload.action
	if action == "catalog" then
		return buildCatalog(player)
	end

	if not ctxData.Config.Monetization.Enabled then
		return { ok = false, reason = "disabled" }
	end
	if not marketplace then
		return { ok = false, reason = "unavailable" }
	end
	if not ctxData.Validation.IsString(payload.key, 48) then
		limiter.Suspect(player, "monetization")
		return { ok = false, reason = "invalid" }
	end

	local key = payload.key
	local config = ctxData.Config.Monetization
	if action == "promptGamePass" then
		local def = config.GamePasses[key]
		local id = type(def) == "table" and configuredId(def.id) or 0
		if id <= 0 then
			return { ok = false, reason = "not_configured" }
		end
		local ok, err = pcall(function()
			marketplace:PromptGamePassPurchase(player, id)
		end)
		if not ok then
			warnf("PromptGamePassPurchase(%s) failed: %s", key, tostring(err))
			return { ok = false, reason = "prompt_failed" }
		end
		return { ok = true }
	elseif action == "promptProduct" then
		local def = config.Products[key]
		local id = type(def) == "table" and configuredId(def.id) or 0
		if id <= 0 then
			return { ok = false, reason = "not_configured" }
		end
		local ok, err = pcall(function()
			marketplace:PromptProductPurchase(player, id)
		end)
		if not ok then
			warnf("PromptProductPurchase(%s) failed: %s", key, tostring(err))
			return { ok = false, reason = "prompt_failed" }
		end
		return { ok = true }
	end

	limiter.Suspect(player, "monetization")
	return { ok = false, reason = "invalid" }
end

function MonetizationService.Start(ctx)
	ctxData = ctx

	local ok, service = pcall(function()
		return game:GetService("MarketplaceService")
	end)
	marketplace = ok and service or nil
	if not marketplace then
		warnf("MarketplaceService unavailable")
	end

	buildLookups()
	if ctxData.Config.Monetization.Enabled and marketplace and hasConfiguredIds() then
		-- ID 0 means unpublished/unconfigured: leave ProcessReceipt untouched.
		local installed, err = pcall(function()
			marketplace.ProcessReceipt = processReceipt
		end)
		if not installed then
			warnf("could not install ProcessReceipt: %s", tostring(err))
		end
	end

	local remote = ctxData.Remotes.Get("TS_MonetizationAction")
	remote.OnServerInvoke = function(player, payload)
		local handled, result = pcall(handleAction, player, payload)
		if handled then
			return result
		end
		warnf("action error: %s", tostring(result))
		return { ok = false, reason = "server_error" }
	end

	return true
end

local function ownedPerkValue(player: Player, perk: string): number
	for key, def in pairs(ctxData.Config.Monetization.GamePasses or {}) do
		if type(def) == "table" and def.perk == perk and isOwned(player, key) then
			return ctxData.Validation.NormalizeFiniteNumber(def.value, 0, MAX_PERK_VALUE, 0)
		end
	end
	return 0
end

function MonetizationService.HasGamePass(player: Player?, key: string): boolean
	return isOwned(player, key)
end

function MonetizationService.IsVIP(player: Player?): boolean
	if not player then
		return false
	end
	if isOwned(player, "VIPTime") then
		return true
	end
	for key in pairs(ctxData.Config.Monetization.GamePasses or {}) do
		if string.sub(key, 1, 3) == "VIP" and isOwned(player, key) then
			return true
		end
	end
	return false
end

function MonetizationService.GetTimeMultiplier(player: Player?): number
	if not player then
		return 1
	end
	return 1 + ownedPerkValue(player, "timeGain")
end

function MonetizationService.GetHealthMultiplier(player: Player?): number
	if not player then
		return 1
	end
	return math.max(1, ownedPerkValue(player, "health"))
end

function MonetizationService.GetBoombox(player: Player?): boolean
	if not player then
		return false
	end
	for key, def in pairs(ctxData.Config.Monetization.GamePasses or {}) do
		if type(def) == "table" and def.perk == "boombox" and isOwned(player, key) then
			return true
		end
	end
	return false
end

function MonetizationService.GetSnapshot(player: Player?)
	local owned = {}
	if player then
		for key in pairs(ctxData.Config.Monetization.GamePasses or {}) do
			if isOwned(player, key) then
				owned[key] = true
			end
		end
	end
	return {
		vip = MonetizationService.IsVIP(player),
		gamepasses = owned,
		timeMultiplier = MonetizationService.GetTimeMultiplier(player),
		healthMultiplier = MonetizationService.GetHealthMultiplier(player),
		boombox = MonetizationService.GetBoombox(player),
	}
end

return MonetizationService
