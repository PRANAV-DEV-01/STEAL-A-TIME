local Players = game:GetService("Players")

local TimeDeathService = {}

local ctxData
local comebackUntil = {}
local ragdollJoints = {}

local function trackAnalytics(player: Player, category: string, action: string, value: number?)
	local analytics = ctxData.Services.AnalyticsService
	if analytics and type(analytics.Track) == "function" then
		pcall(analytics.Track, player, category, action, value)
	end
end

function TimeDeathService.Start(ctx)
	ctxData = ctx
	return true
end

function TimeDeathService.IsProcessing(player: Player)
	return ctxData.state.processingDeath[player.UserId] or false
end

local function ragdoll(character: Model?, userId: number)
	if not character or ragdollJoints[userId] then
		return
	end
	local joints = {}
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("Motor6D") and descendant.Enabled then
			descendant.Enabled = false
			table.insert(joints, descendant)
		end
	end
	if #joints == 0 then
		return
	end
	ragdollJoints[userId] = joints
	task.delay(ctxData.Config.Combat.Death.RagdollSeconds, function()
		for _, joint in joints do
			if joint.Parent then
				joint.Enabled = true
			end
		end
		ragdollJoints[userId] = nil
	end)
end

local function finishRespawn(player: Player, restored: number, secondChanceUsed: boolean, combat: boolean?)
	-- PlaceAtHub already updates the cached zone and tutorial.
	ctxData.Services.ZoneService.PlaceAtHub(player)
	ctxData.Services.TimeService.SetTime(player, restored)
	ctxData.Services.TimeService.Protect(player,
		combat and ctxData.Config.Combat.Death.RespawnProtection
			or ctxData.Config.Game.RespawnProtectionDuration)

	if ctxData.Services.BankService then
		ctxData.Services.BankService.SendUpdate(player)
	end
	if ctxData.Services.ProfileService then
		ctxData.Services.ProfileService.Sync(player)
	end

	ctxData.Remotes.Get("TS_RespawnNotice"):FireClient(player, {
		restored = restored,
		keptUpgrades = true,
		secondChance = secondChanceUsed,
		combat = combat == true,
	})

	if combat then
		ctxData.Remotes.Get("TS_Feedback"):FireClient(player, {
			text = "You lost all unbanked time",
			kind = "danger",
		})
	elseif secondChanceUsed then
		ctxData.Remotes.Get("TS_Feedback"):FireClient(player, {
			text = "Second Chance used — no bank penalty",
			kind = "announcement",
		})
	end
end

function TimeDeathService.HandleTimeUp(player: Player)
	local userId = player.UserId
	if ctxData.state.processingDeath[userId] then
		return
	end
	ctxData.state.processingDeath[userId] = true

	local ok, err = pcall(function()
		local now = os.clock()
		local profile = ctxData.Services.ProfileService.GetProfile(player)
		local secondChanceUsed = false

		if profile then
			if (profile.upgrades.Second_Chance or 0) > 0 then
				profile.upgrades.Second_Chance = 0
				secondChanceUsed = true
			else
				local insured = (profile.upgrades.Time_Insurance or 0) > 0
				local setbackFraction = insured
					and ctxData.Config.Balance.InsuranceSetbackFraction
					or ctxData.Config.Balance.DeathBankSetbackFraction

				if (comebackUntil[userId] or 0) <= now then
					local lost = profile.bankedTime * setbackFraction
					profile.bankedTime = math.max(0, profile.bankedTime - lost)
				end
			end

			profile.stats.deaths = (profile.stats.deaths or 0) + 1
			profile.killStreak = 0
			ctxData.Services.ProfileService.SetDirty(player)
		end

		local bonus = ctxData.Config.Game.ComebackBonus
		if (comebackUntil[userId] or 0) > now then
			bonus = bonus + ctxData.Config.Balance.ComebackFlatBonus
		end
		local restored = ctxData.Config.Balance.StartingTime + bonus

		finishRespawn(player, restored, secondChanceUsed, false)
		comebackUntil[userId] = now + ctxData.Config.Game.ComebackWindow
	end)

	if not ok then
		warn(ctxData.Config.Game.LogPrefix .. " TimeDeathService error: " .. tostring(err))
	end

	ctxData.state.processingDeath[userId] = false
	ctxData.Remotes.Get("TS_TimeUp"):FireClient(player)
end

local function configRagdollDelay()
	return ctxData.Config.Combat.Death.RagdollSeconds + 0.2
end

-- Sword kills: the victim loses every unbanked second. The killer receives a
-- capped fraction; all numbers come from CombatConfig, never from the client.
function TimeDeathService.HandleCombatDeath(victim: Player, killer: Player?)
	local userId = victim.UserId
	if ctxData.state.processingDeath[userId] then
		return false
	end
	ctxData.state.processingDeath[userId] = true

	local ok, err = pcall(function()
		local profile = ctxData.Services.ProfileService.GetProfile(victim)
		local lostTime = ctxData.Services.TimeService.GetTime(victim)
		local config = ctxData.Config.Combat.Death

		if profile then
			local insured = (profile.upgrades.Time_Insurance or 0) > 0
			local fraction = insured and config.InsuredBankSetbackFraction or config.BankSetbackFraction
			profile.bankedTime = math.max(0, profile.bankedTime - profile.bankedTime * fraction)
			profile.stats.deaths = (profile.stats.deaths or 0) + 1
			profile.killStreak = 0
			profile.lastCombatAt = os.time()
			ctxData.Services.ProfileService.SetDirty(victim)
		end

		ctxData.Services.TimeService.SetTime(victim, 0)
		ragdoll(victim.Character, userId)

		if killer and killer.Parent then
			local killerProfile = ctxData.Services.ProfileService.GetProfile(killer)
			if killerProfile then
				local activeReward = math.min(
					lostTime * config.KillerActiveRewardFraction,
					config.KillerMaxActiveReward
				)
				local bankReward = math.min(
					profile and profile.bankedTime * config.KillerBankRewardFraction or 0,
					config.KillerMaxBankReward
				)
				local cap = ctxData.ProfileSchema.BankCap(killerProfile)
				bankReward = math.min(bankReward, math.max(0, cap - killerProfile.bankedTime))
				bankReward = math.floor(bankReward)

				killerProfile.stats.kills = (killerProfile.stats.kills or 0) + 1
				killerProfile.killStreak = (killerProfile.killStreak or 0) + 1
				killerProfile.bestKillStreak = math.max(
					killerProfile.bestKillStreak or 0,
					killerProfile.killStreak
				)
				killerProfile.lastCombatAt = os.time()
				killerProfile.bankedTime += bankReward
				ctxData.Services.ProfileService.SetDirty(killer)
				ctxData.Services.TimeService.AwardTime(killer, math.floor(activeReward))
				ctxData.Services.TimeService.AwardXp(killer, ctxData.Config.Balance.XpPerKill)
				trackAnalytics(killer, "combat", "kill", math.floor(activeReward))
				ctxData.Services.BankService.SendUpdate(killer)
				ctxData.Services.ProfileService.Sync(killer)

				ctxData.Remotes.Get("TS_CombatResult"):FireClient(killer, {
					ok = true,
					kill = true,
					activeReward = math.floor(activeReward),
					bankReward = bankReward,
					victim = victim.Name,
				})
			end
		end

		ctxData.Remotes.Get("TS_KillEffect"):FireAllClients({
			killer = killer and killer.Name or "Unknown",
			victim = victim.Name,
			position = victim.Character
				and victim.Character:FindFirstChild("HumanoidRootPart")
				and victim.Character.HumanoidRootPart.Position
				or Vector3.zero,
			color = ctxData.Config.Combat.KillEffects.Color,
		})
		ctxData.Remotes.Get("TS_TimeUp"):FireClient(victim)
		trackAnalytics(victim, "combat", "death", lostTime)
	end)

	if not ok then
		warn(ctxData.Config.Game.LogPrefix .. " combat death error: " .. tostring(err))
	end

	task.delay(configRagdollDelay(), function()
		finishRespawn(victim, ctxData.Config.Balance.StartingTime, false, true)
		ctxData.state.processingDeath[userId] = false
	end)

	return true
end

function TimeDeathService.IsProtectedByComeback(player: Player)
	local userId = player.UserId
	return (comebackUntil[userId] or 0) > os.clock()
end

Players.PlayerRemoving:Connect(function(player)
	comebackUntil[player.UserId] = nil
	ragdollJoints[player.UserId] = nil
end)

return TimeDeathService
