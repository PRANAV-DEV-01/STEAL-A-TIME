local TeleportService = {}

local ctxData
local channels = {}
local channelToken = {}

local function padReach(): number
	return ctxData.Config.Game.PadReach or 20
end

local function nearPad(player: Player, zone): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	for _, pad in ctxData.Config.Zones.Pads do
		if pad.zone == zone.id and (pad.position - root.Position).Magnitude <= padReach() then
			return true
		end
	end
	return false
end

local function nearReturnPad(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	for _, zone in ctxData.Config.Zones.Zones do
		if not zone.isHub and (zone.padSpawn - root.Position).Magnitude <= padReach() then
			return true
		end
	end
	return false
end

local function placeOnPad(player: Player, zone)
	if not ctxData.services.RateLimiter.Allow(player, "teleport") then
		return false, "rate"
	end

	if ctxData.state.processingDeath[player.UserId] or ctxData.services.TimeDeathService.IsProcessing(player) then
		return false, "busy"
	end

	if not player.Character then
		return false, "no_character"
	end

	local ok = ctxData.services.ZoneService.PlaceAt(player, zone.padSpawn)
	if not ok then
		return false, "no_position"
	end

	ctxData.services.ZoneService.SetPlayerZone(player, zone.id)

	ctxData.Remotes.Get("TS_Announcement"):FireClient(player, {
		text = ("Warped to %s (danger %d)"):format(zone.name, zone.dangerLevel),
	})
	return true
end

local function quickReturnState(player: Player, active: boolean, remaining: number?, reason: string?)
	ctxData.Remotes.Get("TS_QuickReturnState"):FireClient(player, {
		active = active,
		remaining = remaining or 0,
		reason = reason,
	})
end

local function finishQuickReturn(player: Player)
	local config = ctxData.Config.Game
	local profile = ctxData.Services.ProfileService.GetProfile(player)
	if profile then
		local active = ctxData.Services.TimeService.GetTime(player)
		local cap = ctxData.ProfileSchema.BankCap(profile)
		local amount = math.floor(math.min(
			active * config.QuickReturnBankFraction,
			math.max(0, cap - profile.bankedTime),
			config.QuickReturnMaxBanked
		))
		if amount > 0 then
			profile.bankedTime += amount
			ctxData.Services.TimeService.SetTime(player, active - amount)
			ctxData.Services.ProfileService.SetDirty(player)
			ctxData.Services.BankService.SendUpdate(player)
		end
	end

	ctxData.Services.ZoneService.PlaceAtHub(player)
	ctxData.Services.TimeService.Protect(player, config.RespawnProtectionDuration)
	quickReturnState(player, false, 0, "complete")
	ctxData.Remotes.Get("TS_Feedback"):FireClient(player, {
		text = "Quick return complete — time banked",
		kind = "announcement",
	})
end

local function startQuickReturn(player: Player)
	if not ctxData.services.RateLimiter.Allow(player, "quickReturn") then
		ctxData.services.RateLimiter.Suspect(player, "quickReturn")
		quickReturnState(player, false, 0, "rate")
		return
	end
	if channels[player.UserId] then
		return
	end
	if ctxData.state.processingDeath[player.UserId] or ctxData.services.TimeDeathService.IsProcessing(player) then
		return
	end

	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local zone = ctxData.Config.Zones.GetZoneAtPosition(root.Position)
	if not zone or zone.isHub then
		ctxData.Remotes.Get("TS_Announcement"):FireClient(player, {
			text = "Quick return only works outside the sanctuary",
		})
		return
	end

	local token = (channelToken[player.UserId] or 0) + 1
	channelToken[player.UserId] = token
	channels[player.UserId] = {
		token = token,
		startedAt = os.clock(),
		position = root.Position,
	}

	task.spawn(function()
		local cfg = ctxData.Config.Game
		while player.Parent do
			local channel = channels[player.UserId]
			if not channel or channel.token ~= token then
				return
			end

			local currentRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not currentRoot then
				channels[player.UserId] = nil
				quickReturnState(player, false, 0, "cancelled")
				return
			end

			if ctxData.state.processingDeath[player.UserId]
				or ctxData.services.TimeDeathService.IsProcessing(player)
				or (currentRoot.Position - channel.position).Magnitude > cfg.QuickReturnMaxDrift then
				channels[player.UserId] = nil
				quickReturnState(player, false, 0, "cancelled")
				return
			end

			local remaining = cfg.QuickReturnChannelSeconds - (os.clock() - channel.startedAt)
			if remaining <= 0 then
				channels[player.UserId] = nil
				finishQuickReturn(player)
				return
			end

			quickReturnState(player, true, remaining)
			task.wait(0.25)
		end
	end)
end

function TeleportService.Start(ctx)
	ctxData = ctx

	ctxData.Remotes.Get("TS_TeleportRequest").OnServerEvent:Connect(function(player, zoneId)
		if type(zoneId) ~= "string" then
			ctxData.services.RateLimiter.Suspect(player, "teleport")
			return
		end

		local zone = ctxData.Config.Zones.ForId(zoneId)
		if not zone then
			ctxData.services.RateLimiter.Suspect(player, "teleport")
			return
		end

		if zone.isHub then
			local pivot = player.Character and player.Character:GetPivot()
			local current = pivot and ctxData.Config.Zones.GetZoneAtPosition(pivot.Position)
			local alreadyHome = current and current.isHub
			if not alreadyHome and not nearReturnPad(player) then
				ctxData.services.RateLimiter.Suspect(player, "teleport")
				ctxData.Remotes.Get("TS_Announcement"):FireClient(player, { text = "Move onto the return pad first" })
				return
			end
			ctxData.services.ZoneService.PlaceAtHub(player)
			return
		end

		if not nearPad(player, zone) then
			ctxData.services.RateLimiter.Suspect(player, "teleport")
			ctxData.Remotes.Get("TS_Announcement"):FireClient(player, { text = "Move onto the travel pad first" })
			return
		end

		local ok, reason = placeOnPad(player, zone)
		if not ok then
			ctxData.Remotes.Get("TS_Announcement"):FireClient(player, {
				text = "Teleport failed (" .. tostring(reason) .. ")",
			})
		end
	end)

	ctxData.Remotes.Get("TS_QuickReturn").OnServerEvent:Connect(function(player)
		startQuickReturn(player)
	end)

	return true
end

function TeleportService.TeleportTo(player: Player, zoneId: string)
	local zone = ctxData.Config.Zones.ForId(zoneId)
	if not zone then
		return false
	end
	return placeOnPad(player, zone)
end

return TeleportService
