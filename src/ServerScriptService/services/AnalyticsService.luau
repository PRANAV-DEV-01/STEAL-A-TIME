-- SERVER ONLY aggregate telemetry. The client never supplies metric values.
-- Data is in-memory and is only shown to server-side authorised staff.
local Players = game:GetService("Players")

local AnalyticsService = {}

local config = require(script.Parent.Parent.config.AnalyticsConfig)
local ctxData

local buckets = {}
local sessionStart = {}
local lastAdminPush = 0

local function bucketStart(now: number): number
	return math.floor(now / config.BucketSeconds) * config.BucketSeconds
end

local function pruneBuckets(now: number)
	local cutoff = now - (config.MaxBuckets * config.BucketSeconds)
	for start in pairs(buckets) do
		if start < cutoff then
			buckets[start] = nil
		end
	end
end

local function getBucket(now: number)
	local start = bucketStart(now)
	pruneBuckets(now)
	local bucket = buckets[start]
	if not bucket then
		bucket = { events = {}, sums = {}, players = {}, sessions = 0 }
		buckets[start] = bucket
	end
	return bucket
end

local function eventKey(category: string, action: string): string
	local key = ("%s.%s"):format(
		string.sub(category, 1, 32),
		string.sub(action, 1, 32)
	)
	if #key > config.MaxEventKeyLength then
		key = string.sub(key, 1, config.MaxEventKeyLength)
	end
	return key
end

function AnalyticsService.Track(player: Player?, category: string, action: string, value: number?)
	if not config.Enabled or type(category) ~= "string" or type(action) ~= "string" then
		return
	end
	local bucket = getBucket(os.time())
	local key = eventKey(category, action)
	bucket.events[key] = (bucket.events[key] or 0) + 1
	bucket.sums[key] = (bucket.sums[key] or 0) + (tonumber(value) or 0)
	if player and type(player.UserId) == "number" then
		bucket.players[player.UserId] = true
	end
end

function AnalyticsService.Snapshot()
	local totals = {}
	local uniquePlayers = {}
	local seenPlayers = {}
	local list = {}

	for start, bucket in pairs(buckets) do
		local events = {}
		for key, count in pairs(bucket.events) do
			events[key] = { count = count, sum = bucket.sums[key] or 0 }
			totals[key] = (totals[key] or 0) + count
		end
		local playerCount = 0
		for userId in pairs(bucket.players) do
			seenPlayers[userId] = true
			playerCount += 1
		end
		table.insert(list, {
			start = start,
			sessions = bucket.sessions,
			players = playerCount,
			events = events,
		})
	end

	for userId in pairs(seenPlayers) do
		table.insert(uniquePlayers, userId)
	end
	table.sort(list, function(a, b)
		return a.start > b.start
	end)

	return {
		generatedAt = os.time(),
		buckets = list,
		totals = totals,
		uniquePlayers = uniquePlayers,
		online = #Players:GetPlayers(),
	}
end

AnalyticsService.GetSnapshot = AnalyticsService.Snapshot

function AnalyticsService.OnProfileReady(player: Player)
	local userId = player.UserId
	if type(userId) ~= "number" or sessionStart[userId] then
		return
	end
	sessionStart[userId] = os.time()
	getBucket(os.time()).sessions += 1
	AnalyticsService.Track(player, "session", "start", 1)
end

local function isAdmin(player: Player?): boolean
	local moderation = ctxData and ctxData.Services and ctxData.Services.ModerationService
	if moderation and type(moderation.IsAdmin) == "function" then
		local ok, result = pcall(moderation.IsAdmin, player)
		return ok and result == true
	end
	return false
end

local function pushAdmins()
	if not ctxData or not config.Enabled then
		return
	end
	if os.time() - lastAdminPush < config.DashboardRefreshSeconds then
		return
	end
	lastAdminPush = os.time()
	local snapshot = AnalyticsService.Snapshot()
	for _, player in Players:GetPlayers() do
		if isAdmin(player) then
			pcall(function()
				ctxData.Remotes.Get("TS_AnalyticsUpdate"):FireClient(player, snapshot)
			end)
		end
	end
end

local function handleRequest(player: Player)
	local limiter = ctxData.Services.RateLimiter
	if not limiter.Allow(player, "analytics") then
		limiter.Suspect(player, "analytics")
		return { ok = false, reason = "rate" }
	end
	if not isAdmin(player) then
		return { ok = false, reason = "denied" }
	end
	return { ok = true, snapshot = AnalyticsService.Snapshot() }
end

function AnalyticsService.Start(ctx)
	ctxData = ctx
	local bucket = getBucket(os.time())
	bucket.events["boot.server"] = (bucket.events["boot.server"] or 0) + 1

	Players.PlayerRemoving:Connect(function(player)
		local userId = player.UserId
		local started = sessionStart[userId]
		if started then
			AnalyticsService.Track(player, "session", "end", os.time() - started)
			sessionStart[userId] = nil
		end
	end)

	for _, player in Players:GetPlayers() do
		AnalyticsService.OnProfileReady(player)
	end

	ctxData.Remotes.Get("TS_AnalyticsRequest").OnServerInvoke = function(player)
		local ok, result = pcall(handleRequest, player)
		if ok then
			return result
		end
		warn(("%s AnalyticsService: request error: %s"):format(
			ctxData.Config.Game.LogPrefix, tostring(result)
		))
		return { ok = false, reason = "server_error" }
	end

	task.spawn(function()
		while true do
			task.wait(math.max(5, config.DashboardRefreshSeconds))
			pushAdmins()
		end
	end)

	return true
end

return AnalyticsService
