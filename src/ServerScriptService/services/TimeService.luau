local Players = game:GetService("Players")

local TimeService = {}

local ctxData
local active = {}
local protectedUntil = {}
local lastSyncAt = {}
local lastZoneId = {}
local started = false

local function fn(serviceName, methodName)
	local service = ctxData.Services[serviceName]
	if service and type(service[methodName]) == "function" then
		return service[methodName]
	end
	return nil
end

local function call(serviceName, methodName, ...)
	local method = fn(serviceName, methodName)
	if not method then
		return nil
	end
	local ok, result = pcall(method, ...)
	if not ok then
		warn(("[%s] %s.%s failed: %s"):format(
			ctxData.Config.Game.LogPrefix,
			serviceName,
			methodName,
			tostring(result)
		))
		return nil
	end
	return result
end

local function broadcast(player: Player)
	local userId = player.UserId
	local time = math.floor(active[userId] or 0)
	local zoneId = "hub"
	local zone = ctxData.Services.ZoneService.GetPlayerZone(player)
	if zone then
		zoneId = zone.id
	end
	ctxData.Remotes.Get("TS_SyncTime"):FireClient(player, {
		time = time,
		zone = zoneId,
		timeMultiplier = zone and zone.timeMultiplier or 1,
		xpMultiplier = zone and zone.xpMultiplier or 1,
	})
end

local function rewardMultiplier(player: Player): number
	local multiplier = call("EconomyService", "GetRewardMultiplier") or 1
	local friendBoost = call("FriendBoostService", "GetBoost", player) or 0
	local monetization = fn("MonetizationService", "GetTimeMultiplier")
	if monetization then
		local ok, value = pcall(monetization, player)
		if ok and type(value) == "number" then
			multiplier *= value
		end
	end
	local groupBonus = call("SocialVerificationService", "GetGroupTimeBonus", player) or 0
	return multiplier * (1 + friendBoost + groupBonus)
end

function TimeService.AwardXp(player: Player, amount: number, skipBattlePass: boolean?)
	if type(amount) ~= "number" or amount <= 0 then
		return
	end
	local profile = ctxData.Services.ProfileService.GetProfile(player)
	if not profile then
		return
	end
	profile.xp = (profile.xp or 0) + amount
	local base = ctxData.Config.Balance.XpPerLevelBase
	local level = profile.level or 1
	while profile.xp >= base * level and level < 500 do
		profile.xp -= base * level
		level += 1
	end
	profile.level = level
	ctxData.Services.ProfileService.SetDirty(player)

	-- Battle-pass progress mirrors normal XP at a configured share.
	if not skipBattlePass then
		local battlePassConfig = ctxData.Config.BattlePass
		local share = battlePassConfig and battlePassConfig.XpShare or 0
		local passXp = math.floor(amount * share)
		if passXp > 0 then
			call("BattlePassService", "TrackXp", player, passXp)
		end
	end
end

local function handleZoneEntry(player: Player, zone, userId: number)
	if not zone or zone.isHub then
		return
	end
	if ctxData.state.processingDeath[userId] or TimeService.IsProtected(player) then
		return
	end
	call("SwordService", "ApplyZoneEntry", player, zone)
end

local function decayLoop()
	local lastClock = os.clock()
	while started do
		task.wait(ctxData.Config.Game.DecayTick)
		local now = os.clock()
		local dt = math.min(now - lastClock, 5)
		lastClock = now

		local deadNow = {}
		for _, player in Players:GetPlayers() do
			local userId = player.UserId
			local value = active[userId]
			if value ~= nil then
				local zone = ctxData.Services.ZoneService.GetPlayerZone(player)
				local zoneId = zone and zone.id or "none"

				if zoneId ~= lastZoneId[userId] then
					lastZoneId[userId] = zoneId
					handleZoneEntry(player, zone, userId)
				end

				local processing = ctxData.state.processingDeath[userId] or false
				local protected = (protectedUntil[userId] or 0) > now

				if zone and not zone.isHub and not processing and not protected then
					local decay = (zone.decayPerSecond or 0) * dt
					local gain = 0
					if (zone.gainPerSecond or 0) > 0 then
						gain = (zone.gainPerSecond or 0)
							* (zone.timeMultiplier or 1)
							* rewardMultiplier(player)
							* dt
					end
					local net = gain - decay
					if net ~= 0 then
						local previous = value
						value = math.clamp(value + net, 0, ctxData.Config.Game.MaxActiveTime)
						active[userId] = value

						local profile = ctxData.Services.ProfileService.GetProfile(player)
						if profile then
							profile.activeTime = value
							profile.totalTimeLived = (profile.totalTimeLived or 0)
								+ dt * (zone.xpMultiplier or 1)
						end
						TimeService.AwardXp(player, dt
							* ctxData.Config.Balance.XpPerSecondOutside
							* (zone.xpMultiplier or 1))

						if gain > 0 then
							call("EconomyService", "RecordMint", gain, "passive")
						elseif previous > value then
							call("EconomyService", "RecordSink", previous - value, "decay")
						end
						call("DailyService", "TrackQuest", player, "seconds", dt)
						ctxData.Services.ProfileService.SetDirty(player)
					end

					if value <= 0 then
						table.insert(deadNow, player)
					end
				end

				if now - (lastSyncAt[userId] or 0) >= ctxData.Config.Game.BroadcastThrottle then
					lastSyncAt[userId] = now
					broadcast(player)
				end
			end
		end

		for _, player in deadNow do
			task.spawn(function()
				local method = fn("TimeDeathService", "HandleTimeUp")
				if method then
					pcall(method, player)
				end
			end)
		end
	end
end

local function beginPlayer(player: Player)
	task.spawn(function()
		while not ctxData.Services.ProfileService.GetProfile(player) do
			task.wait(0.1)
			if not player.Parent then
				return
			end
		end
		local profile = ctxData.Services.ProfileService.GetProfile(player)
		active[player.UserId] = math.max(0, profile.activeTime)
		lastSyncAt[player.UserId] = 0
		lastZoneId[player.UserId] = nil
		task.wait(0.5)
		broadcast(player)
	end)
end

function TimeService.Start(ctx)
	ctxData = ctx

	Players.PlayerAdded:Connect(beginPlayer)

	-- Studio Play can start with the LocalPlayer already present.
	for _, player in Players:GetPlayers() do
		beginPlayer(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		active[player.UserId] = nil
		protectedUntil[player.UserId] = nil
		lastSyncAt[player.UserId] = nil
		lastZoneId[player.UserId] = nil
	end)

	if not started then
		started = true
		task.spawn(decayLoop)
	end

	return true
end

function TimeService.GetTime(player: Player)
	return active[player.UserId] or 0
end

function TimeService.SetTime(player: Player, value: number)
	value = math.clamp(value, 0, ctxData.Config.Game.MaxActiveTime)
	active[player.UserId] = value
	local profile = ctxData.Services.ProfileService.GetProfile(player)
	if profile then
		profile.activeTime = value
		ctxData.Services.ProfileService.SetDirty(player)
	end
	broadcast(player)
end

function TimeService.AwardTime(player: Player, amount: number, recordMint: boolean?)
	if type(amount) ~= "number" or amount <= 0 then
		return 0
	end
	local current = active[player.UserId] or 0
	local awarded = math.min(amount, ctxData.Config.Game.MaxActiveTime - current)
	if awarded <= 0 then
		return 0
	end
	active[player.UserId] = current + awarded
	local profile = ctxData.Services.ProfileService.GetProfile(player)
	if profile then
		profile.activeTime = active[player.UserId]
		ctxData.Services.ProfileService.SetDirty(player)
	end
	if recordMint ~= false then
		call("EconomyService", "RecordMint", awarded, "award")
	end
	broadcast(player)
	return awarded
end

function TimeService.Protect(player: Player, seconds: number)
	protectedUntil[player.UserId] = os.clock() + seconds
end

function TimeService.IsProtected(player: Player)
	return (protectedUntil[player.UserId] or 0) > os.clock()
end

return TimeService
