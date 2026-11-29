local Players = game:GetService("Players")

local CombatLogService = {}

local ctxData
local appliedThisSession = {}
local started = false

local function cfg()
	if not ctxData then
		return nil
	end
	return ctxData.Config.Combat.CombatLog
end

local function processingDeath(player: Player): boolean
	if ctxData.State and ctxData.State.processingDeath[player.UserId] then
		return true
	end
	local death = ctxData.Services.TimeDeathService
	if death and type(death.IsProcessing) == "function" then
		local ok, result = pcall(death.IsProcessing, player)
		return ok and result == true
	end
	return false
end

local function outsideHub(player: Player): boolean
	local zones = ctxData.Services.ZoneService
	if not zones then
		return true
	end
	local ok, zone = pcall(zones.GetPlayerZone, player)
	if ok and zone and zone.isHub then
		return false
	end
	-- A character can be gone before the disconnect handler resolves a zone.
	-- Fall back to ZoneService's cached id rather than punishing a hub exit.
	if not zone and type(zones.GetCachedZoneId) == "function" then
		local cachedOk, cached = pcall(zones.GetCachedZoneId, player)
		if cachedOk and cached == "hub" then
			return false
		end
	end
	return true
end

local function notice(player: Player, payload)
	pcall(function()
		ctxData.Remotes.Get("TS_CombatLogNotice"):FireClient(player, payload)
	end)
end

local function onLeaving(player: Player)
	if not ctxData then
		return
	end
	local rules = cfg()
	if not rules or rules.Enabled ~= true then
		return
	end

	local profile = ctxData.Services.ProfileService.GetProfile(player)
	if not profile then
		return
	end
	if processingDeath(player) then
		return
	end
	if ctxData.Services.TimeService.IsProtected(player) then
		return
	end
	if not outsideHub(player) then
		return
	end

	local active = ctxData.Services.TimeService.GetTime(player)
	if not ctxData.Validation.IsFiniteNumber(active, 0, ctxData.Config.Game.MaxActiveTime)
		or active < rules.MinActiveTime then
		return
	end

	-- Grace means combat keeps a player liable for a short window. Leaving long
	-- after the last combat is safe; lastCombatAt == 0 has no grace gate.
	local lastCombatAt = profile.lastCombatAt or 0
	if ctxData.Validation.IsFiniteNumber(lastCombatAt, 0, math.huge) and lastCombatAt > 0
		and (os.time() - lastCombatAt) > rules.GraceSeconds then
		return
	end

	local debt = math.floor(active * rules.PenaltyFraction)
	debt = math.clamp(debt, 0, ctxData.Config.Game.MaxActiveTime)
	if debt <= 0 then
		return
	end

	profile.combatLogDebt = math.max(profile.combatLogDebt or 0, debt)
	profile.lastCombatAt = os.time()
	ctxData.Services.ProfileService.SetDirty(player)
	pcall(ctxData.Services.ProfileService.SavePlayer, player)
	notice(player, { status = "logged", debt = profile.combatLogDebt, pending = debt })
end

function CombatLogService.ApplyPendingPenalty(player: Player): number
	if not ctxData or appliedThisSession[player.UserId] then
		return 0
	end
	local profile = ctxData.Services.ProfileService.GetProfile(player)
	if not profile then
		return 0
	end

	local debt = profile.combatLogDebt or 0
	if not ctxData.Validation.IsFiniteNumber(debt, 0, ctxData.Config.Game.MaxActiveTime) or debt <= 0 then
		return 0
	end

	appliedThisSession[player.UserId] = true
	local current = ctxData.Services.TimeService.GetTime(player)
	if not ctxData.Validation.IsFiniteNumber(current, 0, ctxData.Config.Game.MaxActiveTime) then
		current = ctxData.Validation.NormalizeFiniteNumber(
			profile.activeTime,
			0,
			ctxData.Config.Game.MaxActiveTime,
			0
		)
	end
	local lost = math.min(debt, current)
	pcall(ctxData.Services.TimeService.SetTime, player, current - lost)

	profile.combatLogDebt = 0
	ctxData.Services.ProfileService.SetDirty(player)

	notice(player, {
		status = "applied",
		debt = debt,
		lost = math.floor(lost),
		activeTime = math.floor(current - lost),
	})
	pcall(function()
		ctxData.Remotes.Get("TS_Feedback"):FireClient(player, {
			text = ("Combat log penalty: -%ds"):format(math.floor(lost)),
			kind = "error",
		})
	end)
	return lost
end

function CombatLogService.OnProfileReady(player: Player)
	pcall(CombatLogService.ApplyPendingPenalty, player)
end

-- Connected at require time, before ProfileService.Start's PlayerRemoving
-- handler removes the profile, so the debt is written while data is available.
Players.PlayerRemoving:Connect(function(player)
	pcall(onLeaving, player)
	appliedThisSession[player.UserId] = nil
end)

function CombatLogService.Start(ctx)
	ctxData = ctx
	if started then
		return true
	end
	started = true

	-- Covers players already present when the server bootstraps.
	for _, player in Players:GetPlayers() do
		if ctxData.Services.ProfileService.GetProfile(player) then
			pcall(CombatLogService.ApplyPendingPenalty, player)
		end
	end
	return true
end

return CombatLogService
