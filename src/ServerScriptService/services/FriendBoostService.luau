local Players = game:GetService("Players")

local FriendBoostService = {}

local ctxData
local counts = {}
local announced = {}
local refreshing = {}
local started = false

-- Safety bound for paging friends; the game only cares about a handful.
-- This is not a balance value.
local MAX_FRIEND_PAGES = 16

local function maxTrackedFriends(): number
	if not ctxData then
		return 0
	end
	return math.max(1, math.floor(ctxData.Config.Combat.FriendBoost.MaxFriends or 0))
end

-- GetFriendsAsync is a Roblox API, not a client-provided list. Every call is
-- wrapped because the API can be unavailable or throw in some environments.
local function fetchOnlineFriendCount(player: Player): number
	if not ctxData or type(player.GetFriendsAsync) ~= "function" then
		return 0
	end

	local ok, pages = pcall(function()
		return player:GetFriendsAsync()
	end)
	if not ok or not pages then
		return 0
	end

	local limit = maxTrackedFriends()
	local count = 0
	for _ = 1, MAX_FRIEND_PAGES do
		local pageOk, page = pcall(function()
			return pages:GetCurrentPage()
		end)
		if not pageOk or type(page) ~= "table" then
			break
		end

		for _, friend in ipairs(page) do
			if type(friend) == "table" and type(friend.UserId) == "number"
				and Players:GetPlayerByUserId(friend.UserId) then
				count += 1
				if count >= limit then
					return count
				end
			end
		end

		if pages.IsFinished then
			break
		end
		local advanced = pcall(function()
			pages:AdvanceToNextPageAsync()
		end)
		if not advanced then
			break
		end
	end
	return count
end

local function boostForCount(count: number): number
	if not ctxData then
		return 0
	end
	local cfg = ctxData.Config.Combat.FriendBoost
	local cap = math.min(cfg.MaxBonus, cfg.MaxFriends * cfg.PercentPerFriend)
	return math.max(0, math.min(count * cfg.PercentPerFriend, cap))
end

local function announce(player: Player, count: number, boost: number)
	local previous = announced[player.UserId]
	if previous and previous.friendCount == count and previous.boost == boost then
		return
	end
	announced[player.UserId] = { friendCount = count, boost = boost }
	pcall(function()
		ctxData.Remotes.Get("TS_SocialQuestUpdate"):FireClient(player, {
			action = "friendBoost",
			friendCount = count,
			boost = boost,
		})
	end)
end

local function refreshPlayer(player: Player)
	local userId = player.UserId
	if not ctxData or refreshing[userId] then
		return
	end
	refreshing[userId] = true

	local ok, count = pcall(fetchOnlineFriendCount, player)
	refreshing[userId] = nil
	if not ok or not player.Parent then
		return
	end

	count = math.min(math.max(0, math.floor(count)), maxTrackedFriends())
	counts[userId] = count
	announce(player, count, boostForCount(count))
end

local function refreshAll()
	for _, player in Players:GetPlayers() do
		pcall(refreshPlayer, player)
	end
end

function FriendBoostService.GetFriendCount(player: Player): number
	if not player then
		return 0
	end
	return counts[player.UserId] or 0
end

function FriendBoostService.GetBoost(player: Player): number
	return boostForCount(FriendBoostService.GetFriendCount(player))
end

function FriendBoostService.Start(ctx)
	ctxData = ctx
	if started then
		return true
	end
	started = true

	Players.PlayerAdded:Connect(function(player)
		task.spawn(refreshPlayer, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		counts[player.UserId] = nil
		announced[player.UserId] = nil
		refreshing[player.UserId] = nil
	end)

	for _, player in Players:GetPlayers() do
		task.spawn(refreshPlayer, player)
	end

	task.spawn(function()
		while true do
			task.wait(math.max(1, ctxData.Config.Combat.FriendBoost.RefreshSeconds))
			pcall(refreshAll)
		end
	end)

	return true
end

return FriendBoostService
