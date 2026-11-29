-- SERVER ONLY. Admin checks, reports and ban storage never exist on the client.
-- The client can only request status, submit a report, or ask a staff member to act.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local GroupService = game:GetService("GroupService")

local ModerationService = {}

local config = require(script.Parent.Parent.config.ModerationConfig)
local ctxData

local reports = {}
local reportCounts = {}
local lastReportAt = {}
local warns = {}
local bans = {}
local locks = {}
local roleIndexCache = {}
local nextReportId = 1
local store
local groupInfo
local lastAdminStatusPush = 0

local function warnf(message: string, ...)
	local prefix = ctxData and ctxData.Config and ctxData.Config.Game and ctxData.Config.Game.LogPrefix or "[TimeSanctuary]"
	warn(("%s ModerationService: " .. message):format(prefix, ...))
end

local function trim(value: string): string
	return (string.gsub(value, "^%s*(.-)%s*$", "%1"))
end

local function validateReason(value: any): (string?, string?)
	if not ctxData.Validation.IsString(value, config.MaxReasonLength) then
		return nil, "invalid_reason"
	end
	local reason = trim(value)
	if #reason < config.MinReasonLength then
		return nil, "invalid_reason"
	end
	return reason, nil
end

local function getStore()
	if not config.Enabled or type(config.BanDataStoreName) ~= "string" or config.BanDataStoreName == "" then
		return nil
	end
	if store then
		return store
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(config.BanDataStoreName)
	end)
	if ok then
		store = result
	else
		warnf("DataStore unavailable: %s", tostring(result))
	end
	return store
end

local function loadBan(userId: number)
	if bans[userId] then
		return bans[userId]
	end
	local current = getStore()
	if not current then
		return nil
	end
	local ok, record = pcall(function()
		return current:GetAsync("ban_" .. tostring(userId))
	end)
	if ok and type(record) == "table" then
		bans[userId] = record
		return record
	end
	return nil
end

local function saveBan(userId: number, record: table): boolean
	bans[userId] = record
	local current = getStore()
	if not current then
		return false
	end
	local ok, err = pcall(function()
		current:SetAsync("ban_" .. tostring(userId), record)
	end)
	if not ok then
		warnf("ban save failed for %d: %s", userId, tostring(err))
	end
	return ok
end

local function clearBan(userId: number)
	bans[userId] = nil
	local current = getStore()
	if current then
		pcall(function()
			current:RemoveAsync("ban_" .. tostring(userId))
		end)
	end
end

local function isBanned(userId: number): boolean
	local record = bans[userId] or loadBan(userId)
	if not record then
		return false
	end
	local expiresAt = tonumber(record.expiresAt) or 0
	if expiresAt > 0 and expiresAt <= os.time() then
		clearBan(userId)
		return false
	end
	return true
end

local function roleIndex(roleName: string): number?
	if roleIndexCache[roleName] then
		return roleIndexCache[roleName]
	end
	if not groupInfo then
		local ok, info = pcall(function()
			return GroupService:GetGroupInfoAsync(config.GroupId)
		end)
		if ok then
			groupInfo = info
		end
	end
	if groupInfo and type(groupInfo.GetRoleIndexAsync) == "function" then
		local ok, index = pcall(function()
			return groupInfo:GetRoleIndexAsync(roleName)
		end)
		if ok and type(index) == "number" then
			roleIndexCache[roleName] = index
			return index
		end
	end
	return nil
end

function ModerationService.IsAdmin(player: Player?): boolean
	if not config.Enabled or not player then
		return false
	end
	local userId = player.UserId
	if type(userId) ~= "number" then
		return false
	end
	for _, id in ipairs(config.AdminUserIds or {}) do
		if tonumber(id) == userId then
			return true
		end
	end

	local groupId = tonumber(config.GroupId) or 0
	if groupId <= 0 then
		return false
	end
	local ok, inGroup = pcall(function()
		return player:IsInGroup(groupId)
	end)
	if not ok or not inGroup then
		return false
	end
	local okRole, roleName = pcall(function()
		return player:GetRoleInGroup(groupId)
	end)
	if not okRole or type(roleName) ~= "string" then
		return false
	end
	local index = roleIndex(roleName)
	return index ~= nil and index >= (tonumber(config.AdminMinRole) or 0)
end

local function isAdminUserId(userId: number): boolean
	for _, id in ipairs(config.AdminUserIds or {}) do
		if tonumber(id) == userId then
			return true
		end
	end
	local target = Players:GetPlayerByUserId(userId)
	return target ~= nil and ModerationService.IsAdmin(target)
end

local function push(player: Player, payload: table)
	if not ctxData or not player then
		return
	end
	pcall(function()
		ctxData.Remotes.Get("TS_ModerationUpdate"):FireClient(player, payload)
	end)
end

local function broadcastAdmins(payload: table)
	if not ctxData then
		return
	end
	for _, player in Players:GetPlayers() do
		if ModerationService.IsAdmin(player) then
			push(player, payload)
		end
	end
end

local function statusFor(player: Player): table
	local admin = ModerationService.IsAdmin(player)
	local status = {
		ok = true,
		action = "status",
		admin = admin,
		reports = {},
		warnings = {},
		bans = {},
		canReport = true,
		cooldownSeconds = config.ReportCooldownSeconds,
	}
	if not admin then
		return status
	end

	local startIndex = math.max(1, #reports - config.MaxRecentReports + 1)
	for index = #reports, startIndex, -1 do
		table.insert(status.reports, reports[index])
	end
	for userId, count in pairs(warns) do
		table.insert(status.warnings, { userId = userId, count = count })
	end
	for userId, record in pairs(bans) do
		if isBanned(userId) then
			table.insert(status.bans, {
				userId = userId,
				reason = record.reason,
				expiresAt = tonumber(record.expiresAt) or 0,
			})
		end
	end
	return status
end

local function sendStatus(player: Player)
	push(player, statusFor(player))
end

local function track(player: Player, action: string, value: number?)
	local analytics = ctxData.Services.AnalyticsService
	if analytics and type(analytics.Track) == "function" then
		pcall(analytics.Track, player, "moderation", action, value)
	end
end

local function reportPlayer(player: Player, payload: table)
	if not ctxData.Validation.IsFiniteNumber(payload.targetUserId, 1, 1000000000000) then
		return { ok = false, reason = "invalid_target" }
	end
	local targetUserId = math.floor(payload.targetUserId)
	if targetUserId == player.UserId then
		return { ok = false, reason = "self" }
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then
		return { ok = false, reason = "target_not_found" }
	end
	local reason, reasonError = validateReason(payload.reason)
	if not reason then
		return { ok = false, reason = reasonError }
	end

	local now = os.time()
	if now - (lastReportAt[player.UserId] or 0) < config.ReportCooldownSeconds then
		return { ok = false, reason = "cooldown" }
	end
	if (reportCounts[player.UserId] or 0) >= config.MaxReports then
		return { ok = false, reason = "report_limit" }
	end

	lastReportAt[player.UserId] = now
	reportCounts[player.UserId] = (reportCounts[player.UserId] or 0) + 1
	local entry = {
		id = nextReportId,
		reporterUserId = player.UserId,
		reporterName = player.Name,
		targetUserId = targetUserId,
		targetName = target.Name,
		reason = reason,
		at = now,
	}
	nextReportId += 1
	table.insert(reports, entry)
	if #reports > config.MaxRecentReports then
		table.remove(reports, 1)
	end

	broadcastAdmins({ action = "report", report = entry })
	push(player, { action = "report_received", id = entry.id })
	track(player, "report", 1)
	return { ok = true, id = entry.id }
end

local function kickAfterDelay(target: Player, reason: string)
	task.delay(0.2, function()
		if target.Parent then
			pcall(function()
				target:Kick(reason)
			end)
		end
	end)
end

local function performAdminAction(player: Player, action: string, payload: table)
	if not ctxData.Validation.IsFiniteNumber(payload.targetUserId, 1, 1000000000000) then
		return { ok = false, reason = "invalid_target" }
	end
	local targetUserId = math.floor(payload.targetUserId)
	if targetUserId == player.UserId or isAdminUserId(targetUserId) then
		return { ok = false, reason = "protected_target" }
	end
	local reason, reasonError = validateReason(payload.reason)
	if not reason then
		return { ok = false, reason = reasonError }
	end
	local target = Players:GetPlayerByUserId(targetUserId)

	if action == "unban" then
		if not (bans[targetUserId] or loadBan(targetUserId)) then
			return { ok = false, reason = "not_banned" }
		end
		clearBan(targetUserId)
		broadcastAdmins({ action = "action", moderationAction = "unban", targetUserId = targetUserId, by = player.Name })
		track(player, "unban", 1)
		return { ok = true }
	end

	if action == "warn" then
		if not target then
			return { ok = false, reason = "target_not_found" }
		end
		warns[targetUserId] = (warns[targetUserId] or 0) + 1
		push(target, { action = "warn", reason = reason, by = player.Name })
		broadcastAdmins({ action = "action", moderationAction = "warn", targetUserId = targetUserId, reason = reason, by = player.Name })
		track(player, "warn", 1)
		return { ok = true }
	end

	if action == "kick" then
		if not target then
			return { ok = false, reason = "target_not_found" }
		end
		broadcastAdmins({ action = "action", moderationAction = "kick", targetUserId = targetUserId, reason = reason, by = player.Name })
		kickAfterDelay(target, "Kicked: " .. reason)
		track(player, "kick", 1)
		return { ok = true }
	end

	if action == "ban" then
		local expiresAt = 0
		local hours = payload.hours
		if hours ~= nil then
			if not ctxData.Validation.IsFiniteNumber(hours, config.MinBanHours, config.MaxBanHours) then
				return { ok = false, reason = "invalid_hours" }
			end
			expiresAt = os.time() + math.floor(hours * 3600)
		end
		local record = {
			reason = reason,
			expiresAt = expiresAt,
			by = player.UserId,
			at = os.time(),
		}
		saveBan(targetUserId, record)
		if target then
			kickAfterDelay(target, "Banned: " .. reason)
		end
		broadcastAdmins({ action = "action", moderationAction = "ban", targetUserId = targetUserId, reason = reason, expiresAt = expiresAt, by = player.Name })
		track(player, "ban", 1)
		return { ok = true, expiresAt = expiresAt }
	end

	return { ok = false, reason = "invalid_action" }
end

local function handleAction(player: Player, payload: any)
	local limiter = ctxData.Services.RateLimiter
	if not limiter.Allow(player, "moderation") then
		limiter.Suspect(player, "moderation")
		return { ok = false, reason = "rate" }
	end
	if not config.Enabled then
		return { ok = false, reason = "disabled" }
	end
	if type(payload) ~= "table" or not ctxData.Validation.IsString(payload.action, 32) then
		limiter.Suspect(player, "moderation")
		return { ok = false, reason = "invalid" }
	end

	local action = payload.action
	if action == "status" then
		return statusFor(player)
	end

	local lockKey
	if action == "report" then
		lockKey = "report:" .. tostring(player.UserId)
	else
		if not ModerationService.IsAdmin(player) then
			limiter.Suspect(player, "moderation")
			return { ok = false, reason = "denied" }
		end
		lockKey = action .. ":" .. tostring(math.floor(tonumber(payload.targetUserId) or 0))
	end
	if locks[lockKey] then
		return { ok = false, reason = "busy" }
	end
	locks[lockKey] = true

	local ok, result
	if action == "report" then
		ok, result = pcall(reportPlayer, player, payload)
	elseif action == "warn" or action == "kick" or action == "ban" or action == "unban" then
		ok, result = pcall(performAdminAction, player, action, payload)
	else
		limiter.Suspect(player, "moderation")
		ok, result = false, { ok = false, reason = "invalid_action" }
	end
	locks[lockKey] = nil

	if not ok then
		warnf("action error: %s", tostring(result))
		return { ok = false, reason = "server_error" }
	end
	return result
end

function ModerationService.Start(ctx)
	ctxData = ctx

	local function onPlayer(player: Player)
		if isBanned(player.UserId) then
			kickAfterDelay(player, "You are banned from Steal A Time.")
			return
		end
		task.delay(0.5, function()
			if player.Parent then
				sendStatus(player)
			end
		end)
	end

	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayer)

	Players.PlayerRemoving:Connect(function(player)
		reportCounts[player.UserId] = nil
		lastReportAt[player.UserId] = nil
		for key in pairs(locks) do
			if string.find(key, ":" .. tostring(player.UserId), 1, true) then
				locks[key] = nil
			end
		end
	end)

	ctxData.Remotes.Get("TS_ModerationAction").OnServerInvoke = function(player, payload)
		local ok, result = pcall(handleAction, player, payload)
		if ok then
			return result
		end
		warnf("request error: %s", tostring(result))
		return { ok = false, reason = "server_error" }
	end

	task.spawn(function()
		while true do
			task.wait(math.max(5, config.BroadcastCooldownSeconds))
			if os.time() - lastAdminStatusPush >= config.BroadcastCooldownSeconds then
				lastAdminStatusPush = os.time()
				for _, player in Players:GetPlayers() do
					if ModerationService.IsAdmin(player) then
						push(player, { action = "status", status = statusFor(player) })
					end
				end
			end
		end
	end)

	return true
end

function ModerationService.Sync(player: Player)
	sendStatus(player)
end

function ModerationService.OnProfileReady(player: Player)
	sendStatus(player)
end

return ModerationService
