-- Server-authoritative social verification. Group membership is checked by the
-- server; website likes/follows have no trusted server-side API and are never
-- accepted from the client.
local SocialVerificationService = {}

local ctxData
local TITLE_MAX_LENGTH = 64

local function groupId(): number
	local config = ctxData.Config.Monetization
	local id = tonumber(config.GroupId) or 0
	if id <= 0 or id ~= math.floor(id) then
		return 0
	end
	return id
end

local function getProfile(player: Player?)
	local profileService = ctxData.Services.ProfileService
	return profileService and profileService.GetProfile and profileService.GetProfile(player) or nil
end

local function rewardValue(raw: any): number
	return ctxData.Validation.NormalizeFiniteNumber(raw, 0, 10, 0)
end

local function isInGroup(player: Player?): boolean
	local id = groupId()
	if id <= 0 or not player then
		return false
	end
	local ok, result = pcall(function()
		return player:IsInGroup(id)
	end)
	return ok and result == true
end

function SocialVerificationService.IsGroupMember(player: Player?): boolean
	if not player then
		return false
	end
	local profile = getProfile(player)
	if profile and type(profile.badges) == "table" and profile.badges.GroupMember == true then
		return true
	end
	return isInGroup(player)
end

function SocialVerificationService.GetGroupTimeBonus(player: Player?): number
	if not SocialVerificationService.IsGroupMember(player) then
		return 0
	end
	local social = ctxData.Config.Monetization.SocialVerification or {}
	return rewardValue(social.GroupTimeBonus)
end

function SocialVerificationService.GetGroupOrbBonus(player: Player?): number
	if not SocialVerificationService.IsGroupMember(player) then
		return 0
	end
	local social = ctxData.Config.Monetization.SocialVerification or {}
	return rewardValue(social.GroupOrbBonus)
end

function SocialVerificationService.GetStatus(player: Player?)
	local id = groupId()
	local social = ctxData.Config.Monetization.SocialVerification or {}
	local profile = getProfile(player)
	local verified = profile ~= nil and type(profile.badges) == "table" and profile.badges.GroupMember == true
	return {
		groupIdConfigured = id > 0,
		groupMember = SocialVerificationService.IsGroupMember(player),
		verified = verified,
		title = verified and social.VerifiedTitle or nil,
		timeBonus = SocialVerificationService.GetGroupTimeBonus(player),
		orbBonus = SocialVerificationService.GetGroupOrbBonus(player),
		likesServerVerifiable = false,
		followsServerVerifiable = false,
	}
end

local function grantGroupSword(player: Player)
	local social = ctxData.Config.Monetization.SocialVerification or {}
	local swordId = social.GroupSword
	local swordService = ctxData.Services.SwordService
	if type(swordId) ~= "string" or swordId == "" then
		return
	end
	if not swordService or type(swordService.GrantSword) ~= "function" then
		return
	end
	local swords = ctxData.Config.Combat and ctxData.Config.Combat.Swords
	if swords and not swords[swordId] then
		return
	end
	local ok, err = pcall(swordService.GrantSword, player, swordId)
	if not ok then
		warn(("%s SocialVerificationService: GrantSword failed: %s"):format(
			ctxData.Config.Game.LogPrefix, tostring(err)
		))
	end
end

local function addVerifiedTitle(profile, title: string?)
	if type(title) ~= "string" or title == "" then
		return nil
	end
	title = string.sub(title, 1, TITLE_MAX_LENGTH)
	if type(profile.titles) ~= "table" then
		profile.titles = {}
	end
	for _, existing in ipairs(profile.titles) do
		if existing == title then
			return title
		end
	end
	local maxTitles = ctxData.ProfileSchema.MaxTitles or 64
	if #profile.titles < maxTitles then
		table.insert(profile.titles, title)
	end
	return title
end

local function verifyGroup(player: Player)
	local id = groupId()
	if id <= 0 then
		return { ok = false, reason = "group_not_configured" }
	end
	local ok, inGroup = pcall(function()
		return player:IsInGroup(id)
	end)
	if not ok then
		return { ok = false, reason = "group_check_failed" }
	end
	if not inGroup then
		return { ok = false, reason = "not_in_group" }
	end

	local profile = getProfile(player)
	if not profile then
		return { ok = false, reason = "no_profile" }
	end

	local social = ctxData.Config.Monetization.SocialVerification or {}
	grantGroupSword(player)
	local title = addVerifiedTitle(profile, social.VerifiedTitle)
	if type(profile.badges) ~= "table" then
		profile.badges = {}
	end
	profile.badges.GroupMember = true

	local profileService = ctxData.Services.ProfileService
	if type(profileService.SetDirty) == "function" then
		pcall(profileService.SetDirty, player)
	end
	if type(profileService.Sync) == "function" then
		pcall(profileService.Sync, player)
	end

	pcall(function()
		ctxData.Remotes.Get("TS_SocialQuestUpdate"):FireClient(player, {
			action = "verifyGroup",
			verified = true,
			groupMember = true,
			title = title,
		})
	end)
	pcall(function()
		ctxData.Remotes.Get("TS_Feedback"):FireClient(player, {
			text = title and ("Verified: " .. title) or "Group verified",
			kind = "steal",
		})
	end)

	return { ok = true, title = title }
end

local function verifySocial(_player: Player)
	local social = ctxData.Config.Monetization.SocialVerification or {}
	-- Roblox game servers cannot reliably verify website likes or follows; there
	-- is no trusted server API for them. Client booleans are never proof, even
	-- if the config flags are ever enabled, so this action always refuses.
	if social.AllowClientClaimedLikes ~= true or social.AllowClientClaimedFollows ~= true then
		return { ok = false, reason = "not_server_verifiable" }
	end
	return { ok = false, reason = "not_server_verifiable" }
end

local function handleVerify(player: Player, payload: any)
	local limiter = ctxData.Services.RateLimiter
	if not limiter.Allow(player, "social") then
		limiter.Suspect(player, "social")
		return { ok = false, reason = "rate" }
	end
	if type(payload) ~= "table" or not ctxData.Validation.IsString(payload.action, 32) then
		limiter.Suspect(player, "social")
		return { ok = false, reason = "invalid" }
	end

	local action = payload.action
	if action == "verifyGroup" then
		return verifyGroup(player)
	end
	if action == "verifySocial" then
		return verifySocial(player)
	end
	if action == "status" then
		local status = SocialVerificationService.GetStatus(player)
		status.ok = true
		return status
	end

	limiter.Suspect(player, "social")
	return { ok = false, reason = "invalid" }
end

function SocialVerificationService.Start(ctx)
	ctxData = ctx

	local remote = ctxData.Remotes.Get("TS_SocialVerify")
	remote.OnServerInvoke = function(player, payload)
		local ok, result = pcall(handleVerify, player, payload)
		if ok then
			return result
		end
		warn(("%s SocialVerificationService: verify error: %s"):format(
			ctxData.Config.Game.LogPrefix, tostring(result)
		))
		return { ok = false, reason = "server_error" }
	end

	return true
end

return SocialVerificationService
