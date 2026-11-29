local CrateService = {}

local ctxData

local RATE_ACTION = "crate"

-- Rarity order is not a balance value in Config; it is only used to resolve
-- pity guarantees. Weights, costs, pity thresholds, and rewards stay in config.
local RARITY_ORDER = {
	Common = 1,
	Rare = 2,
	Epic = 3,
	Legendary = 4,
	Mythic = 5,
	Divine = 6,
	Event = 7,
}

local function combat()
	return ctxData.Config.Combat
end

local function getProfile(player: Player)
	return ctxData.Services.ProfileService.GetProfile(player)
end

local function failure(reason: string)
	return { ok = false, reason = reason }
end

local function rarityRank(rarity: any)
	return type(rarity) == "string" and RARITY_ORDER[rarity] or 0
end

local function ensureStats(profile)
	if type(profile.stats) ~= "table" then
		profile.stats = {}
	end
	return profile.stats
end

local function trackQuest(player: Player, questType: string, amount: number)
	local service = ctxData.Services.DailyService
	if service and type(service.TrackQuest) == "function" then
		pcall(service.TrackQuest, player, questType, amount)
	end
end

local function candidatesFor(crateDef, minimumRank: number?)
	local candidates = {}
	for id, weight in pairs(crateDef.weights) do
		if ctxData.Validation.IsString(id, 64)
			and ctxData.Validation.IsFiniteNumber(weight, 0, nil)
			and weight > 0 then
			local swordDef = combat().Swords[id]
			if swordDef and (not minimumRank or rarityRank(swordDef.rarity) >= minimumRank) then
				table.insert(candidates, { id = id, weight = weight })
			end
		end
	end
	return candidates
end

local function weightedPick(rng, candidates)
	local total = 0
	for _, candidate in ipairs(candidates) do
		total += candidate.weight
	end
	if total <= 0 then
		return nil
	end

	local ticket = rng:NextInteger(1, math.floor(total))
	for _, candidate in ipairs(candidates) do
		ticket -= candidate.weight
		if ticket <= 0 then
			return candidate.id
		end
	end
	return candidates[#candidates].id
end

local function grantThroughSwordService(player: Player, id: string)
	local service = ctxData.Services.SwordService
	if type(service) == "table" and type(service.GrantSword) == "function" then
		return service.GrantSword(player, id)
	end
	return false, "sword_service_missing"
end

local function roll(player: Player, crateId: any, free: boolean)
	if not ctxData.Validation.IsString(crateId, 64) then
		return failure("invalid_crate")
	end

	local crateDef = combat().Crates[crateId]
	if type(crateDef) ~= "table" or type(crateDef.weights) ~= "table" then
		return failure("invalid_crate")
	end

	local profile = getProfile(player)
	if not profile then
		return failure("no_profile")
	end
	if type(profile.cratePity) ~= "table" then
		profile.cratePity = {}
	end

	local cost = free and 0 or math.floor(crateDef.cost or 0)
	if cost < 0 or (profile.bankedTime or 0) < cost then
		return failure("insufficient_bank")
	end

	local pity = math.floor(profile.cratePity[crateId] or 0) + 1
	profile.cratePity[crateId] = pity

	local minimumRank = nil
	if pity >= crateDef.pity then
		minimumRank = rarityRank(crateDef.pityRarity)
	end

	-- Server RNG only; the client never supplies a reward or a roll result.
	local rng = Random.new(os.time() + tick() + player.UserId)
	local candidates = candidatesFor(crateDef, minimumRank)
	local id = weightedPick(rng, candidates)
	local swordDef = id and combat().Swords[id] or nil
	if not id or not swordDef then
		profile.cratePity[crateId] = pity - 1
		return failure("bad_catalog")
	end

	local duplicate = type(profile.swords) == "table" and profile.swords[id] == true
	local granted, grantReason = grantThroughSwordService(player, id)
	if not granted then
		profile.cratePity[crateId] = pity - 1
		return failure(grantReason or "grant_failed")
	end

	profile.bankedTime = (profile.bankedTime or 0) - cost
	if pity >= crateDef.pity or rarityRank(swordDef.rarity) >= rarityRank(crateDef.pityRarity) then
		profile.cratePity[crateId] = 0
	end

	local stats = ensureStats(profile)
	stats.crates = (stats.crates or 0) + 1
	trackQuest(player, "crates", 1)
	-- No crate-specific XP constant exists, so reuse the configured PvP XP
	-- amount and scale it by the sword's own xpMultiplier.
	profile.xp = (profile.xp or 0) + math.floor(ctxData.Config.Balance.XpPerStealPvP * (swordDef.xpMultiplier or 1))
	ctxData.Services.ProfileService.SetDirty(player)

	local economy = ctxData.Services.EconomyService
	if type(economy) == "table" and type(economy.RecordSink) == "function" then
		-- pcall(f, arg1, arg2): RecordSink(amount, "crate").
		pcall(economy.RecordSink, cost, "crate")
	end

	local bankService = ctxData.Services.BankService
	if type(bankService) == "table" and type(bankService.SendUpdate) == "function" then
		bankService.SendUpdate(player)
	end

	ctxData.Remotes.Get("TS_Feedback"):FireClient(player, {
		text = ("%s: %s [%s]%s"):format(
			crateDef.name,
			swordDef.name,
			swordDef.rarity,
			duplicate and " (duplicate)" or ""
		),
		kind = "crate",
	})

	return {
		ok = true,
		sword = id,
		rarity = swordDef.rarity,
		duplicate = duplicate,
		cost = cost,
	}
end

local function handleRequest(player: Player, payload: any)
	if not ctxData.Validation.IsType(payload, "table") then
		ctxData.Services.RateLimiter.Suspect(player, RATE_ACTION)
		return failure("invalid")
	end
	if not ctxData.Services.RateLimiter.Allow(player, RATE_ACTION) then
		ctxData.Services.RateLimiter.Suspect(player, RATE_ACTION)
		return failure("rate")
	end

	local crateId = payload.crateId
	if not ctxData.Validation.IsString(crateId, 64) then
		ctxData.Services.RateLimiter.Suspect(player, RATE_ACTION)
		return failure("invalid_crate")
	end

	return roll(player, crateId, false)
end

function CrateService.Start(ctx)
	ctxData = ctx

	local limits = ctxData.Config.Economy.RemoteLimits and ctxData.Config.Economy.RemoteLimits[RATE_ACTION]
	if type(limits) == "table" and type(ctxData.Services.RateLimiter.SetLimits) == "function" then
		ctxData.Services.RateLimiter.SetLimits(RATE_ACTION, limits.window, limits.max)
	end

	ctxData.Remotes.Get("TS_CrateRequest").OnServerInvoke = function(player, payload)
		-- pcall(f, arg1, arg2): the handler takes the player and the payload.
		local ok, response = pcall(handleRequest, player, payload)
		if ok then
			return response
		end
		warn(ctxData.Config.Game.LogPrefix .. " CrateService request error: " .. tostring(response))
		return failure("error")
	end

	return true
end

-- Server-only entry point used by MonetizationService. Purchased crate packs
-- are already paid for, so calls from other server services are free by
-- default. Pass `true` or `{ charge = true }` to charge banked time; this flag
-- is never read from a client payload.
function CrateService.Roll(player: Player, crateId: string, options: any)
	local charge = options == true
	if type(options) == "table" then
		charge = options.charge == true
	end
	local ok, response = pcall(roll, player, crateId, not charge)
	if ok then
		return response
	end
	warn(ctxData.Config.Game.LogPrefix .. " CrateService roll error: " .. tostring(response))
	return failure("error")
end

return CrateService
