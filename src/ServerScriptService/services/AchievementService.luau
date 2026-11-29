-- Server-authoritative badge awards. Conditions are derived only from stored
-- profiles; badge IDs of 0 are never awarded.
local Players = game:GetService("Players")

local AchievementService = {}

local ctxData
local badgeService

local function num(value: any): number
	local n = tonumber(value)
	if not n or n ~= n or n == math.huge or n == -math.huge then
		return 0
	end
	return n
end

local function statsOf(profile)
	return type(profile.stats) == "table" and profile.stats or {}
end

local BADGE_CHECKS = {
	{ key = "FirstBlood", condition = function(profile)
		return num(statsOf(profile).kills) >= 1
	end },
	{ key = "Time1000", condition = function(profile)
		return num(profile.bankedTime) >= 1000
	end },
	{ key = "CrateCollector", condition = function(profile)
		return num(statsOf(profile).crates) >= 10
	end },
	{ key = "ParkourAce", condition = function(profile)
		return num(statsOf(profile).parkour) >= 1
	end },
	{ key = "Streak7", condition = function(profile)
		return num(profile.dailyStreak) >= 7
	end },
	{ key = "GroupMember", condition = function(profile)
		return type(profile.badges) == "table" and profile.badges.GroupMember == true
	end },
}

function AchievementService.Check(player: Player?)
	if not player or not badgeService then
		return {}
	end
	local profileService = ctxData.Services.ProfileService
	local profile = profileService and profileService.GetProfile and profileService.GetProfile(player)
	if not profile then
		return {}
	end
	if type(profile.badges) ~= "table" then
		profile.badges = {}
	end

	local awarded = {}
	local config = ctxData.Config.Monetization.Badges or {}
	for _, check in ipairs(BADGE_CHECKS) do
		if not profile.badges[check.key] and check.condition(profile) then
			local def = config[check.key]
			local badgeId = tonumber(def and def.id) or 0
			if badgeId > 0 and badgeId == math.floor(badgeId) then
				local ok, result = pcall(function()
					return badgeService:AwardBadge(player.UserId, badgeId)
				end)
				if ok then
					profile.badges[check.key] = true
					if type(profileService.SetDirty) == "function" then
						pcall(profileService.SetDirty, player)
					end
					pcall(function()
						ctxData.Remotes.Get("TS_Achievement"):FireClient(player, {
							key = check.key,
							name = def and def.name or check.key,
							description = def and def.description or "",
							awarded = result == true,
						})
					end)
					table.insert(awarded, check.key)
				else
					warn(("%s AchievementService: AwardBadge(%s) failed: %s"):format(
						ctxData.Config.Game.LogPrefix, check.key, tostring(result)
					))
				end
			end
		end
	end
	return awarded
end

function AchievementService.Start(ctx)
	ctxData = ctx

	local ok, service = pcall(function()
		return game:GetService("BadgeService")
	end)
	badgeService = ok and service or nil
	if not badgeService then
		warn(("%s AchievementService: BadgeService unavailable"):format(ctxData.Config.Game.LogPrefix))
	end

	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local checked, err = pcall(AchievementService.Check, player)
				if not checked then
					warn(("%s AchievementService: check failed: %s"):format(
						ctxData.Config.Game.LogPrefix, tostring(err)
					))
				end
			end
			task.wait(10)
		end
	end)

	return true
end

return AchievementService
