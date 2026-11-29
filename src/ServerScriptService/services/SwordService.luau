local Players = game:GetService("Players")

local SwordService = {}

local ctxData

local RATE_ACTION = "sword"

local attackReadyAt = {}
local zoneReadyAt = {}
local zoneStreak = {}
local toolState = {}

local function combat()
	return ctxData.Config.Combat
end

local function getProfile(player: Player)
	return ctxData.Services.ProfileService.GetProfile(player)
end

local function characterRoot(player: Player)
	local character = player.Character
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart")
end

local function humanoidOf(player: Player)
	local character = player.Character
	if not character then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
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

local function isProcessingDeath(player: Player)
	if ctxData.state.processingDeath[player.UserId] then
		return true
	end
	local deathService = ctxData.Services.TimeDeathService
	return type(deathService) == "table"
		and type(deathService.IsProcessing) == "function"
		and deathService.IsProcessing(player) == true
end

local function swordDef(id: any)
	if not ctxData.Validation.IsString(id, 64) then
		return nil
	end
	return combat().Swords[id]
end

local function getEquippedId(player: Player)
	local profile = getProfile(player)
	if not profile then
		return combat().DefaultSword
	end
	local id = profile.equippedSword
	if not swordDef(id) or not profile.swords or not profile.swords[id] then
		return combat().DefaultSword
	end
	return id
end

local function getSwordDef(player: Player)
	local id = getEquippedId(player)
	return swordDef(id), id
end

local function getStats(player: Player)
	local def, id = getSwordDef(player)
	local attack = combat().Attack
	local stats = {}
	for key, value in pairs(attack) do
		stats[key] = value
	end
	if def then
		for key, value in pairs(def) do
			stats[key] = value
		end
	end

	stats.id = id
	stats.range = stats.range or attack.MaxRange
	stats.cooldown = stats.cooldown or attack.Cooldown
	stats.damage = stats.damage or 0
	stats.timeSteal = stats.timeSteal or 0
	stats.bankStealFraction = stats.bankStealFraction or 0
	stats.passiveGain = stats.passiveGain or 0
	stats.stealMultiplier = stats.stealMultiplier or 1
	stats.xpMultiplier = stats.xpMultiplier or 1
	return stats
end

local function hasSword(player: Player, id: any)
	if not swordDef(id) then
		return false
	end
	local profile = getProfile(player)
	return profile ~= nil and type(profile.swords) == "table" and profile.swords[id] == true
end

local function findNearestTarget(player: Player, origin: Vector3, range: number)
	local bestPlayer = nil
	local bestHumanoid = nil
	local bestRoot = nil
	local bestDistance = math.huge

	for _, other in Players:GetPlayers() do
		if other ~= player and not isProcessingDeath(other) then
			-- Protected players and hub occupants are never valid victims.
			if not ctxData.Services.TimeService.IsProtected(other) then
				local zone = ctxData.Services.ZoneService.GetPlayerZone(other)
				if zone and not zone.isHub then
					local otherHumanoid = humanoidOf(other)
					local otherRoot = characterRoot(other)
					if otherHumanoid and otherHumanoid.Health > 0 and otherRoot then
						local distance = (origin - otherRoot.Position).Magnitude
						if distance <= range and distance < bestDistance then
							bestPlayer = other
							bestHumanoid = otherHumanoid
							bestRoot = otherRoot
							bestDistance = distance
						end
					end
				end
			end
		end
	end

	return bestPlayer, bestHumanoid, bestRoot
end

local function sendCombatResult(player: Player, payload)
	ctxData.Remotes.Get("TS_CombatResult"):FireClient(player, payload)
end

local function refuseAttack(player: Player, reason: string)
	sendCombatResult(player, { ok = false, reason = reason })
	return false, reason
end

local function performAttack(player: Player)
	if not ctxData.Services.RateLimiter.Allow(player, RATE_ACTION) then
		ctxData.Services.RateLimiter.Suspect(player, RATE_ACTION)
		return refuseAttack(player, "rate")
	end

	if isProcessingDeath(player) then
		return refuseAttack(player, "busy")
	end

	local attackerHumanoid = humanoidOf(player)
	local attackerRoot = characterRoot(player)
	if not attackerHumanoid or attackerHumanoid.Health <= 0 or not attackerRoot then
		return refuseAttack(player, "dead")
	end

	local zone = ctxData.Services.ZoneService.GetPlayerZone(player)
	if not zone or zone.isHub then
		return refuseAttack(player, "hub")
	end

	local profile = getProfile(player)
	if not profile then
		return refuseAttack(player, "no_profile")
	end

	local attack = combat().Attack
	if ctxData.Services.TimeService.GetTime(player) < attack.MinimumActiveToAttack then
		return refuseAttack(player, "low_time")
	end

	local stats = getStats(player)
	local now = os.clock()
	if now < (attackReadyAt[player.UserId] or 0) then
		return refuseAttack(player, "cooldown")
	end
	attackReadyAt[player.UserId] = now + stats.cooldown

	local victim, victimHumanoid, victimRoot = findNearestTarget(player, attackerRoot.Position, stats.range)
	if not victim or not victimHumanoid or not victimRoot then
		sendCombatResult(player, { ok = true, hit = false, reason = "no_target", cooldown = stats.cooldown })
		return true, "no_target"
	end

	local victimProfile = getProfile(victim)
	local victimActive = ctxData.Services.TimeService.GetTime(victim)
	local requestedTime = math.floor(stats.timeSteal * stats.stealMultiplier)
	local stolenTime = math.min(requestedTime, math.max(0, math.floor(victimActive)))
	if stolenTime > 0 then
		ctxData.Services.TimeService.SetTime(victim, victimActive - stolenTime)
	end
	local awardedTime = ctxData.Services.TimeService.AwardTime(player, stolenTime)

	local banked = 0
	local death = combat().Death
	if victimProfile and type(profile.bankedTime) == "number" then
		local cap = ctxData.ProfileSchema.BankCap(profile)
		local available = math.floor((victimProfile.bankedTime or 0) * stats.bankStealFraction)
		banked = math.max(0, math.floor(math.min(available, death.KillerMaxBankReward, cap - profile.bankedTime)))
		if banked > 0 then
			victimProfile.bankedTime -= banked
			profile.bankedTime += banked
			ctxData.Services.ProfileService.SetDirty(victim)
		end
	end

	-- Damage, knockback-free hit resolution, and all position reads are server-side.
	victimHumanoid:TakeDamage(stats.damage)

	local playerStats = ensureStats(profile)
	playerStats.kills = (playerStats.kills or 0) + 1
	trackQuest(player, "kills", 1)
	profile.killStreak = (profile.killStreak or 0) + 1
	profile.bestKillStreak = math.max(profile.bestKillStreak or 0, profile.killStreak)
	profile.xp = (profile.xp or 0) + math.floor(ctxData.Config.Balance.XpPerKill * stats.xpMultiplier)
	profile.totalTimeStolen = (profile.totalTimeStolen or 0) + awardedTime
	profile.lastCombatAt = os.time()
	ctxData.Services.ProfileService.SetDirty(player)

	if banked > 0 and ctxData.Services.BankService and ctxData.Services.BankService.SendUpdate then
		ctxData.Services.BankService.SendUpdate(player)
		ctxData.Services.BankService.SendUpdate(victim)
	end

	local leaderboard = ctxData.Services.LeaderboardService
	if type(leaderboard) == "table" and type(leaderboard.Submit) == "function" then
		pcall(leaderboard.Submit, "totalTimeStolen", player, profile.totalTimeStolen)
	end

	local tutorial = ctxData.Services.TutorialService
	if type(tutorial) == "table" and type(tutorial.Notify) == "function" then
		tutorial.Notify(player, "sword_hit")
	end

	local killed = victimHumanoid.Health <= 0 or ctxData.Services.TimeService.GetTime(victim) <= 0
	if killed then
		local deathService = ctxData.Services.TimeDeathService
		local handler = type(deathService) == "table" and deathService.HandleCombatDeath or nil
		if type(handler) == "function" then
			-- pcall(f, arg1, arg2): HandleCombatDeath(victim, killer).
			pcall(handler, victim, player)
		end

		local def = getSwordDef(player)
		ctxData.Remotes.Get("TS_KillEffect"):FireAllClients({
			killer = player.Name,
			victim = victim.Name,
			sword = stats.id,
			color = def and def.color or combat().Swords[combat().DefaultSword].color,
			position = victimRoot.Position,
		})
	end

	sendCombatResult(player, {
		ok = true,
		hit = true,
		target = victim.Name,
		damage = stats.damage,
		stolen = awardedTime,
		banked = banked,
		killed = killed,
		cooldown = stats.cooldown,
	})

	return true, killed and "kill" or "hit"
end

local function clearTool(userId: number)
	local state = toolState[userId]
	if not state then
		return
	end
	if state.connection then
		state.connection:Disconnect()
	end
	if state.tool then
		state.tool:Destroy()
	end
	toolState[userId] = nil
end

local function removeOldTools(player: Player, id: string)
	local function scan(container)
		if not container then
			return
		end
		for _, child in pairs(container:GetChildren()) do
			if child:IsA("Tool") then
				local markedId = child:GetAttribute("SwordId")
				if markedId ~= nil or swordDef(child.Name) then
					child:Destroy()
				end
			end
		end
	end

	scan(player:FindFirstChild("Backpack"))
	scan(player.Character)
end

local function rebuildTool(player: Player, id: string)
	local def = swordDef(id)
	if not def then
		return false
	end

	local userId = player.UserId
	clearTool(userId)

	local backpack = player:FindFirstChild("Backpack")
	if not backpack then
		task.spawn(function()
			local found = player:WaitForChild("Backpack", 5)
			if found and player.Parent and toolState[userId] == nil then
				rebuildTool(player, id)
			end
		end)
		return false
	end

	removeOldTools(player, id)

	local tool = Instance.new("Tool")
	tool.Name = id
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool:SetAttribute("SwordId", id)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1, 5, 1)
	handle.Color = def.color
	handle.CanCollide = false
	handle.Parent = tool

	local connection = tool.Activated:Connect(function()
		performAttack(player)
	end)
	tool.Parent = backpack
	toolState[userId] = { tool = tool, connection = connection }
	return true
end

local function grantSword(player: Player, id: any)
	local def = swordDef(id)
	if not def then
		return false, "invalid_sword"
	end
	local profile = getProfile(player)
	if not profile then
		return false, "no_profile"
	end
	if type(profile.swords) ~= "table" then
		profile.swords = {}
	end
	profile.swords[id] = true
	ctxData.Services.ProfileService.SetDirty(player)
	if profile.equippedSword == id then
		rebuildTool(player, id)
	end
	ctxData.Services.ProfileService.Sync(player)
	return true
end

local function equipSword(player: Player, id: any)
	if not hasSword(player, id) then
		return false, "not_owned"
	end
	local profile = getProfile(player)
	if not profile then
		return false, "no_profile"
	end
	profile.equippedSword = id
	ctxData.Services.ProfileService.SetDirty(player)
	rebuildTool(player, id)
	ctxData.Services.ProfileService.Sync(player)
	return true
end

local function handleAction(player: Player, payload: any)
	if not ctxData.Validation.IsType(payload, "table") then
		return { ok = false, reason = "invalid" }
	end
	if not ctxData.Services.RateLimiter.Allow(player, RATE_ACTION) then
		ctxData.Services.RateLimiter.Suspect(player, RATE_ACTION)
		return { ok = false, reason = "rate" }
	end

	local action = payload.action
	if not ctxData.Validation.IsString(action, 24) then
		ctxData.Services.RateLimiter.Suspect(player, RATE_ACTION)
		return { ok = false, reason = "invalid_action" }
	end

	if action == "equip" then
		local id = payload.id
		if not ctxData.Validation.IsString(id, 64) then
			ctxData.Services.RateLimiter.Suspect(player, RATE_ACTION)
			return { ok = false, reason = "invalid_id" }
		end
		local ok, reason = equipSword(player, id)
		if ok then
			return { ok = true, action = "equip", id = id }
		end
		return { ok = false, action = "equip", reason = reason }
	end

	if action == "inventory" then
		local profile = getProfile(player)
		if not profile then
			return { ok = false, action = "inventory", reason = "no_profile" }
		end
		local owned = {}
		if type(profile.swords) == "table" then
			for id, flag in pairs(profile.swords) do
				if flag == true and swordDef(id) then
					table.insert(owned, id)
				end
			end
		end
		table.sort(owned)
		local equipped = getEquippedId(player)
		return {
			ok = true,
			action = "inventory",
			swords = owned,
			equipped = equipped,
			equippedSword = equipped,
		}
	end

	ctxData.Services.RateLimiter.Suspect(player, RATE_ACTION)
	return { ok = false, reason = "invalid_action" }
end

function SwordService.Start(ctx)
	ctxData = ctx

	local limits = ctxData.Config.Economy.RemoteLimits and ctxData.Config.Economy.RemoteLimits[RATE_ACTION]
	if type(limits) == "table" and type(ctxData.Services.RateLimiter.SetLimits) == "function" then
		ctxData.Services.RateLimiter.SetLimits(RATE_ACTION, limits.window, limits.max)
	end

	ctxData.Remotes.Get("TS_SwordAttack").OnServerEvent:Connect(function(player)
		performAttack(player)
	end)

	ctxData.Remotes.Get("TS_SwordAction").OnServerInvoke = function(player, payload)
		-- pcall(f, arg1, arg2): the handler takes the player and the payload.
		local ok, response = pcall(handleAction, player, payload)
		if ok then
			return response
		end
		warn(ctxData.Config.Game.LogPrefix .. " SwordService action error: " .. tostring(response))
		return { ok = false, reason = "error" }
	end

	Players.PlayerRemoving:Connect(function(player)
		clearTool(player.UserId)
		attackReadyAt[player.UserId] = nil
		zoneReadyAt[player.UserId] = nil
		zoneStreak[player.UserId] = nil
	end)

	return true
end

function SwordService.OnProfileReady(player: Player)
	local profile = getProfile(player)
	if not profile then
		return
	end
	local id = getEquippedId(player)
	if type(profile.swords) ~= "table" then
		profile.swords = {}
	end
	if not profile.swords[id] then
		profile.swords[id] = true
		ctxData.Services.ProfileService.SetDirty(player)
	end
	rebuildTool(player, id)
end

function SwordService.Sync(player: Player)
	if not toolState[player.UserId] then
		rebuildTool(player, getEquippedId(player))
	end
end

function SwordService.GetEquippedId(player: Player)
	return getEquippedId(player)
end

function SwordService.GetSwordDef(player: Player)
	return getSwordDef(player)
end

function SwordService.GetStats(player: Player)
	return getStats(player)
end

function SwordService.HasSword(player: Player, id: string)
	return hasSword(player, id)
end

function SwordService.GrantSword(player: Player, id: string)
	return grantSword(player, id)
end

function SwordService.EquipSword(player: Player, id: string)
	return equipSword(player, id)
end

function SwordService.ApplyZoneEntry(player: Player, zone: any)
	if type(zone) == "string" and type(ctxData.Config.Zones.ForId) == "function" then
		zone = ctxData.Config.Zones.ForId(zone)
	end
	if type(zone) ~= "table" or zone.isHub then
		return 0
	end
	if isProcessingDeath(player) then
		return 0
	end

	local humanoid = humanoidOf(player)
	if not humanoid or humanoid.Health <= 0 or not getProfile(player) then
		return 0
	end

	local passive = ctxData.Config.Economy.PassiveGain
	local now = os.clock()
	if now - (zoneReadyAt[player.UserId] or 0) < passive.CooldownSeconds then
		return 0
	end
	zoneReadyAt[player.UserId] = now

	local stats = getStats(player)
	local streak = zoneStreak[player.UserId] or 0
	local awarded = math.floor(math.min(stats.passiveGain, passive.MaxPerEntry) * (passive.Diminishing ^ streak))
	zoneStreak[player.UserId] = streak + 1

	if awarded > 0 then
		ctxData.Services.TimeService.AwardTime(player, awarded)
		ctxData.Remotes.Get("TS_ZoneBonus"):FireClient(player, {
			zone = zone.id,
			amount = awarded,
			sword = stats.id,
		})
	end
	return awarded
end

return SwordService
