-- Server-authoritative season pass. The client can only request a tier claim;
-- all level, reward and premium checks happen here.
local Players = game:GetService("Players")

local BattlePassService = {}

local ctxData
local config
local claims = {}
local lastPush = {}

local function warnf(message: string, ...)
	local prefix = ctxData and ctxData.Config and ctxData.Config.Game and ctxData.Config.Game.LogPrefix or "[TimeSanctuary]"
	warn(("%s BattlePassService: " .. message):format(prefix, ...))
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

local function ensureSeason(profile)
	if profile.battlePassSeason == config.SeasonId then
		return
	end
	profile.battlePassSeason = config.SeasonId
	profile.battlePassXp = 0
	profile.battlePassLevel = 1
	profile.battlePassClaimed = {}
	profile.battlePassPremium = false
end

local function recomputeLevel(profile)
	local xp = tonumber(profile.battlePassXp) or 0
	local level = math.clamp(math.floor(tonumber(profile.battlePassLevel) or 1), 1, config.MaxLevel)
	while xp >= config.XpPerLevel and level < config.MaxLevel do
		xp -= config.XpPerLevel
		level += 1
	end
	profile.battlePassXp = math.max(0, math.floor(xp))
	profile.battlePassLevel = level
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
end

local function trackEvent(player: Player, action: string, value: number?)
	local analytics = ctxData.Services.AnalyticsService
	if analytics and type(analytics.Track) == "function" then
		pcall(analytics.Track, player, "battlePass", action, value)
	end
end

local function viewFor(player: Player)
	local profile = getProfile(player)
	if not profile then
		return nil
	end
	local level = math.clamp(math.floor(tonumber(profile.battlePassLevel) or 1), 1, config.MaxLevel)
	local premium = profile.battlePassPremium == true
	if profile.battlePassSeason ~= config.SeasonId then
		level = 1
		premium = false
	end
	local claimed = type(profile.battlePassClaimed) == "table" and profile.battlePassClaimed or {}
	local tiers = {}
	for tier = 1, config.MaxLevel do
		local def = config.Rewards[tier] or {}
		tiers[tier] = {
			tier = tier,
			free = def.free or {},
			premium = def.premium or {},
			claimedFree = claimed[tier .. "_free"] == 1,
			claimedPremium = claimed[tier .. "_premium"] == 1,
			unlocked = tier <= level,
		}
	end
	return {
		ok = true,
		season = config.SeasonId,
		name = config.SeasonName,
		description = config.SeasonDescription,
		level = level,
		xp = math.floor(tonumber(profile.battlePassXp) or 0),
		xpPerLevel = config.XpPerLevel,
		maxLevel = config.MaxLevel,
		premium = premium,
		tiers = tiers,
	}
end

function BattlePassService.Sync(player: Player, force: boolean?)
	local view = viewFor(player)
	if not view then
		return
	end
	local userId = player.UserId
	if not force and os.clock() - (lastPush[userId] or 0) < 2 then
		return
	end
	lastPush[userId] = os.clock()
	pcall(function()
		ctxData.Remotes.Get("TS_BattlePassUpdate"):FireClient(player, view)
	end)
end

function BattlePassService.TrackXp(player: Player, amount: number)
	if not config.Enabled or type(amount) ~= "number" or amount <= 0 then
		return
	end
	local profile = getProfile(player)
	if not profile then
		return
	end
	ensureSeason(profile)
	profile.battlePassXp = (tonumber(profile.battlePassXp) or 0) + math.floor(amount)
	recomputeLevel(profile)
	saveAndSync(player)
	BattlePassService.Sync(player, false)
end

function BattlePassService.GrantPremium(player: Player, source: string?)
	local profile = getProfile(player)
	if not profile then
		return false
	end
	ensureSeason(profile)
	profile.battlePassPremium = true
	saveAndSync(player)
	BattlePassService.Sync(player, true)
	trackEvent(player, "premium", 1)
	return true
end

local function addTitle(profile, title: string?)
	if type(title) ~= "string" or title == "" then
		return
	end
	if type(profile.titles) ~= "table" then
		profile.titles = {}
	end
	if #profile.titles >= 64 then
		return
	end
	for _, existing in ipairs(profile.titles) do
		if existing == title then
			return
		end
	end
	table.insert(profile.titles, title)
end

local function grantReward(player: Player, profile, reward)
	if type(reward) ~= "table" then
		return
	end
	local bankCap = ctxData.ProfileSchema.BankCap(profile)
	local bankRoom = math.max(0, bankCap - (tonumber(profile.bankedTime) or 0))
	local banked = math.floor(ctxData.Validation.NormalizeFiniteNumber(reward.banked, 0, bankRoom, 0))
	profile.bankedTime = (tonumber(profile.bankedTime) or 0) + banked

	local activeRoom = math.max(0, ctxData.Config.Game.MaxActiveTime - (tonumber(profile.activeTime) or 0))
	local active = math.floor(ctxData.Validation.NormalizeFiniteNumber(reward.active, 0, activeRoom, 0))
	profile.activeTime = (tonumber(profile.activeTime) or 0) + active

	local xp = math.floor(ctxData.Validation.NormalizeFiniteNumber(reward.xp, 0, 100000, 0))
	if xp > 0 then
		pcall(ctxData.Services.TimeService.AwardXp, player, xp, true)
	end
	addTitle(profile, reward.title)

	if type(reward.cosmetic) == "string" then
		local cosmetics = ctxData.Services.CosmeticsService
		if cosmetics and type(cosmetics.Grant) == "function" then
			pcall(cosmetics.Grant, player, reward.cosmetic)
		end
	end
	if type(reward.sword) == "string" then
		local swords = ctxData.Services.SwordService
		if swords and type(swords.GrantSword) == "function" then
			pcall(swords.GrantSword, player, reward.sword)
		end
	end
end

local function handleAction(player: Player, payload: any)
	local limiter = ctxData.Services.RateLimiter
	if not limiter.Allow(player, "battlePass") then
		limiter.Suspect(player, "battlePass")
		return { ok = false, reason = "rate" }
	end
	if type(payload) ~= "table" or not ctxData.Validation.IsString(payload.action, 32) then
		limiter.Suspect(player, "battlePass")
		return { ok = false, reason = "invalid" }
	end
	if not config.Enabled then
		return { ok = false, reason = "disabled" }
	end

	local profile = getProfile(player)
	if not profile then
		return { ok = false, reason = "no_profile" }
	end
	ensureSeason(profile)

	local action = payload.action
	if action == "status" then
		return viewFor(player) or { ok = false, reason = "no_profile" }
	end
	if action ~= "claim" then
		limiter.Suspect(player, "battlePass")
		return { ok = false, reason = "invalid" }
	end

	local tier = math.floor(tonumber(payload.tier) or 0)
	if tier < 1 or tier > config.MaxLevel then
		limiter.Suspect(player, "battlePass")
		return { ok = false, reason = "invalid_tier" }
	end
	local userId = player.UserId
	if claims[userId] then
		return { ok = false, reason = "busy" }
	end
	claims[userId] = true

	local tierDef = config.Rewards[tier]
	if not tierDef then
		claims[userId] = nil
		return { ok = false, reason = "invalid_tier" }
	end
	if type(profile.battlePassClaimed) ~= "table" then
		profile.battlePassClaimed = {}
	end
	if tier > (tonumber(profile.battlePassLevel) or 1) then
		claims[userId] = nil
		return { ok = false, reason = "locked" }
	end

	local trackName = payload.track == "premium" and "premium" or "free"
	local key = tier .. "_" .. trackName
	if profile.battlePassClaimed[key] == 1 then
		claims[userId] = nil
		return { ok = false, reason = "claimed" }
	end
	if trackName == "premium" and profile.battlePassPremium ~= true then
		claims[userId] = nil
		return { ok = false, reason = "premium_locked" }
	end

	grantReward(player, profile, tierDef[trackName])
	profile.battlePassClaimed[key] = 1
	saveAndSync(player)
	BattlePassService.Sync(player, true)
	trackEvent(player, "claim", tier)
	claims[userId] = nil
	return { ok = true, tier = tier, track = trackName }
end

function BattlePassService.Start(ctx)
	ctxData = ctx
	config = ctxData.Config.BattlePass

	ctxData.Remotes.Get("TS_BattlePassAction").OnServerInvoke = function(player, payload)
		local ok, result = pcall(handleAction, player, payload)
		if ok then
			return result
		end
		warnf("action error: %s", tostring(result))
		return { ok = false, reason = "server_error" }
	end

	Players.PlayerRemoving:Connect(function(player)
		claims[player.UserId] = nil
		lastPush[player.UserId] = nil
	end)

	for _, player in Players:GetPlayers() do
		BattlePassService.OnProfileReady(player)
	end

	return true
end

function BattlePassService.OnProfileReady(player: Player)
	BattlePassService.Sync(player, true)
end

return BattlePassService
