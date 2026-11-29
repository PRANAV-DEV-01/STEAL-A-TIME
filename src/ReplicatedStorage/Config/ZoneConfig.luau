local Hub = {
	id = "hub",
	name = "TIME SANCTUARY",
	center = Vector3.new(0, 0, 0),
	halfExtents = Vector3.new(250, 150, 250),
	dangerLevel = 0,
	decayPerSecond = 0,
	gainPerSecond = 0,
	timeMultiplier = 1,
	xpMultiplier = 1,
	isHub = true,
	baseReward = 0,
	stealCooldown = 0,
	maxStealDistance = 0,
	minActiveToSteal = 0,
	recommended = "None",
	padSpawn = Vector3.new(0, 4, 150),
}

local NpcVillage = {
	id = "npc_village",
	name = "NPC Village",
	center = Vector3.new(-800, 0, -800),
	halfExtents = Vector3.new(200, 120, 200),
	dangerLevel = 1,
	decayPerSecond = 0.05,
	gainPerSecond = 0.35,
	timeMultiplier = 1,
	xpMultiplier = 1,
	isHub = false,
	baseReward = 8,
	stealCooldown = 12,
	maxStealDistance = 22,
	minActiveToSteal = 10,
	recommended = "Starting zone",
	padSpawn = Vector3.new(-800, 4, -800),
}

local PlayerCity = {
	id = "player_city",
	name = "Player City",
	center = Vector3.new(900, 0, -900),
	halfExtents = Vector3.new(300, 150, 300),
	dangerLevel = 2,
	decayPerSecond = 0.15,
	gainPerSecond = 0.55,
	timeMultiplier = 1.15,
	xpMultiplier = 1.10,
	isHub = false,
	baseReward = 12,
	stealCooldown = 20,
	maxStealDistance = 30,
	minActiveToSteal = 10,
	recommended = "Speed I + Power I",
	padSpawn = Vector3.new(900, 4, -900),
}

local TimeVaults = {
	id = "time_vaults",
	name = "Time Vaults",
	center = Vector3.new(-950, 0, 1050),
	halfExtents = Vector3.new(150, 120, 150),
	dangerLevel = 3,
	decayPerSecond = 0.10,
	gainPerSecond = 0.75,
	timeMultiplier = 1.25,
	xpMultiplier = 1.15,
	isHub = false,
	baseReward = 25,
	stealCooldown = 30,
	maxStealDistance = 26,
	minActiveToSteal = 15,
	recommended = "Power III + Stealth I",
	padSpawn = Vector3.new(-950, 4, 1050),
}

local SecretAreas = {
	id = "secret",
	name = "Secret Areas",
	center = Vector3.new(300, 250, 400),
	halfExtents = Vector3.new(150, 150, 150),
	dangerLevel = 2,
	decayPerSecond = 0.15,
	gainPerSecond = 0.90,
	timeMultiplier = 1.35,
	xpMultiplier = 1.20,
	isHub = false,
	baseReward = 30,
	stealCooldown = 45,
	maxStealDistance = 24,
	minActiveToSteal = 5,
	recommended = "Discovery required",
	padSpawn = Vector3.new(300, 254, 400),
}

local Training = {
	id = "training",
	name = "Training Grounds",
	center = Vector3.new(0, 0, -380),
	halfExtents = Vector3.new(70, 80, 70),
	dangerLevel = 0,
	decayPerSecond = 0,
	gainPerSecond = 0,
	timeMultiplier = 1,
	xpMultiplier = 1,
	isHub = false,
	baseReward = 3,
	stealCooldown = 3,
	maxStealDistance = 20,
	minActiveToSteal = 0,
	recommended = "Practice here — no decay",
	padSpawn = Vector3.new(0, 4, -380),
}

local ClockworkGardens = {
	id = "clockwork_gardens",
	name = "Clockwork Gardens",
	center = Vector3.new(1350, 0, 200),
	halfExtents = Vector3.new(180, 120, 180),
	dangerLevel = 1,
	decayPerSecond = 0.08,
	gainPerSecond = 1.10,
	timeMultiplier = 1.25,
	xpMultiplier = 1.10,
	isHub = false,
	baseReward = 16,
	stealCooldown = 15,
	maxStealDistance = 24,
	minActiveToSteal = 10,
	recommended = "+25% time, +10% XP",
	padSpawn = Vector3.new(1350, 4, 200),
}

local MoonlitDocks = {
	id = "moonlit_docks",
	name = "Moonlit Docks",
	center = Vector3.new(1450, 0, -900),
	halfExtents = Vector3.new(180, 120, 180),
	dangerLevel = 2,
	decayPerSecond = 0.14,
	gainPerSecond = 1.35,
	timeMultiplier = 1.35,
	xpMultiplier = 1.15,
	isHub = false,
	baseReward = 24,
	stealCooldown = 22,
	maxStealDistance = 26,
	minActiveToSteal = 15,
	recommended = "+35% time, +15% XP",
	padSpawn = Vector3.new(1450, 4, -900),
}

local RiftBazaar = {
	id = "rift_bazaar",
	name = "Rift Bazaar",
	center = Vector3.new(-1350, 0, -900),
	halfExtents = Vector3.new(180, 120, 180),
	dangerLevel = 3,
	decayPerSecond = 0.20,
	gainPerSecond = 1.50,
	timeMultiplier = 1.50,
	xpMultiplier = 1.25,
	isHub = false,
	baseReward = 34,
	stealCooldown = 30,
	maxStealDistance = 26,
	minActiveToSteal = 20,
	recommended = "+50% time, +25% XP",
	padSpawn = Vector3.new(-1350, 4, -900),
}

local ObsidianFoundry = {
	id = "obsidian_foundry",
	name = "Obsidian Foundry",
	center = Vector3.new(-1350, 0, 900),
	halfExtents = Vector3.new(180, 120, 180),
	dangerLevel = 4,
	decayPerSecond = 0.28,
	gainPerSecond = 1.65,
	timeMultiplier = 1.60,
	xpMultiplier = 1.30,
	isHub = false,
	baseReward = 45,
	stealCooldown = 38,
	maxStealDistance = 24,
	minActiveToSteal = 25,
	recommended = "+60% time, +30% XP",
	padSpawn = Vector3.new(-1350, 4, 900),
}

local ChronoSummit = {
	id = "chrono_summit",
	name = "Chrono Summit",
	center = Vector3.new(0, 0, 1450),
	halfExtents = Vector3.new(180, 150, 180),
	dangerLevel = 5,
	decayPerSecond = 0.38,
	gainPerSecond = 1.85,
	timeMultiplier = 1.75,
	xpMultiplier = 1.40,
	isHub = false,
	baseReward = 60,
	stealCooldown = 45,
	maxStealDistance = 22,
	minActiveToSteal = 30,
	recommended = "+75% time, +40% XP",
	padSpawn = Vector3.new(0, 4, 1450),
}

local SkyParkour = {
	id = "sky_parkour",
	name = "Sky Parkour",
	center = Vector3.new(700, 220, 750),
	halfExtents = Vector3.new(180, 160, 180),
	dangerLevel = 2,
	decayPerSecond = 0.12,
	gainPerSecond = 1.25,
	timeMultiplier = 1.25,
	xpMultiplier = 1.20,
	isHub = false,
	baseReward = 12,
	stealCooldown = 18,
	maxStealDistance = 20,
	minActiveToSteal = 5,
	recommended = "Reach the summit for a sword",
	padSpawn = Vector3.new(700, 224, 750),
	parkour = true,
}

local ZoneConfig = {
	Zones = {
		Hub = Hub,
		NpcVillage = NpcVillage,
		PlayerCity = PlayerCity,
		TimeVaults = TimeVaults,
		SecretAreas = SecretAreas,
		Training = Training,
		ClockworkGardens = ClockworkGardens,
		MoonlitDocks = MoonlitDocks,
		RiftBazaar = RiftBazaar,
		ObsidianFoundry = ObsidianFoundry,
		ChronoSummit = ChronoSummit,
		SkyParkour = SkyParkour,
	},

	Pads = {
		{ zone = "npc_village", label = "NPC Village", position = Vector3.new(0, 1, 240), color = Color3.fromRGB(64, 200, 255) },
		{ zone = "player_city", label = "Player City", position = Vector3.new(35, 1, 245), color = Color3.fromRGB(255, 120, 60) },
		{ zone = "time_vaults", label = "Time Vaults", position = Vector3.new(-35, 1, 245), color = Color3.fromRGB(220, 90, 255) },
		{ zone = "secret", label = "Secret Areas", position = Vector3.new(70, 1, 250), color = Color3.fromRGB(130, 255, 120) },
		{ zone = "training", label = "Training", position = Vector3.new(-70, 1, 245), color = Color3.fromRGB(255, 210, 90) },
		{ zone = "clockwork_gardens", label = "Clockwork Gardens +25%", position = Vector3.new(105, 1, 235), color = Color3.fromRGB(90, 255, 190) },
		{ zone = "moonlit_docks", label = "Moonlit Docks +35%", position = Vector3.new(140, 1, 230), color = Color3.fromRGB(100, 170, 255) },
		{ zone = "rift_bazaar", label = "Rift Bazaar +50%", position = Vector3.new(175, 1, 220), color = Color3.fromRGB(220, 120, 255) },
		{ zone = "obsidian_foundry", label = "Obsidian Foundry +60%", position = Vector3.new(-105, 1, 235), color = Color3.fromRGB(255, 100, 90) },
		{ zone = "chrono_summit", label = "Chrono Summit +75%", position = Vector3.new(-140, 1, 230), color = Color3.fromRGB(255, 220, 120) },
		{ zone = "sky_parkour", label = "Sky Parkour", position = Vector3.new(-175, 1, 220), color = Color3.fromRGB(120, 220, 255) },
	},

	-- Hub facilities. `action` is handled by the client PadInteraction module.
	Interactables = {
		{ action = "bank", label = "TIME BANK", position = Vector3.new(-100, 1, 40), color = Color3.fromRGB(80, 220, 160) },
		{ action = "shop", label = "UPGRADE SHOP", position = Vector3.new(100, 1, 40), color = Color3.fromRGB(255, 200, 80) },
		{ action = "daily", label = "DAILY REWARD", position = Vector3.new(-100, 1, -40), color = Color3.fromRGB(255, 120, 200) },
		{ action = "leaderboard", label = "LEADERBOARD", position = Vector3.new(100, 1, -40), color = Color3.fromRGB(120, 200, 255) },
		{ action = "prestige", label = "PRESTIGE", position = Vector3.new(-160, 1, 0), color = Color3.fromRGB(255, 90, 90) },
		{ action = "gang", label = "GANGS", position = Vector3.new(160, 1, 0), color = Color3.fromRGB(180, 120, 255) },
		{ action = "trade", label = "TRADE", position = Vector3.new(0, 1, 100), color = Color3.fromRGB(130, 255, 120) },
		{ action = "event", label = "EVENTS", position = Vector3.new(0, 1, 60), color = Color3.fromRGB(255, 160, 60) },
		{ action = "swords", label = "SWORDS & CRATES", position = Vector3.new(-60, 1, 100), color = Color3.fromRGB(255, 180, 90) },
		{ action = "robux", label = "ROBUX SHOP", position = Vector3.new(60, 1, 100), color = Color3.fromRGB(120, 255, 220) },
		{ action = "economy", label = "ECONOMY GRAPH", position = Vector3.new(0, 1, -60), color = Color3.fromRGB(160, 255, 140) },
		{ action = "achievements", label = "ACHIEVEMENTS", position = Vector3.new(-60, 1, -100), color = Color3.fromRGB(255, 230, 140) },
		{ action = "tutorial", label = "TUTORIAL", position = Vector3.new(0, 1, -120), color = Color3.fromRGB(160, 220, 255) },
		{ action = "settings", label = "SETTINGS", position = Vector3.new(0, 1, -160), color = Color3.fromRGB(200, 200, 200) },
		{ action = "battlepass", label = "CHRONO PASS", position = Vector3.new(-60, 1, 140), color = Color3.fromRGB(245, 158, 11) },
		{ action = "cosmetics", label = "COSMETICS", position = Vector3.new(60, 1, 140), color = Color3.fromRGB(220, 120, 255) },
		{ action = "moderation", label = "MODERATION", position = Vector3.new(-60, 1, -140), color = Color3.fromRGB(255, 100, 100) },
		{ action = "analytics", label = "LIVE OPS", position = Vector3.new(60, 1, -140), color = Color3.fromRGB(100, 220, 255) },
	},

	HubSpawnPoints = {
		Vector3.new(0, 4, 0),
		Vector3.new(25, 4, 10),
		Vector3.new(-25, 4, 10),
		Vector3.new(12, 4, -25),
		Vector3.new(-12, 4, -25),
		Vector3.new(30, 4, -10),
		Vector3.new(-30, 4, -10),
		Vector3.new(0, 4, 30),
		Vector3.new(40, 4, 20),
		Vector3.new(-40, 4, 20),
	},

	NpcPillars = {
		{ id = "NPC_TimeKeeper01", zone = "npc_village", position = Vector3.new(-780, 12, -770), pool = 40, respawnTime = 30 },
		{ id = "NPC_TimeKeeper02", zone = "npc_village", position = Vector3.new(-820, 12, -770), pool = 40, respawnTime = 30 },
		{ id = "NPC_TimeKeeper03", zone = "npc_village", position = Vector3.new(-780, 12, -830), pool = 40, respawnTime = 30 },
		{ id = "NPC_TimeKeeper04", zone = "npc_village", position = Vector3.new(-820, 12, -830), pool = 40, respawnTime = 30 },

		{ id = "NPC_CitySiphon01", zone = "player_city", position = Vector3.new(860, 12, -860), pool = 55, respawnTime = 40 },
		{ id = "NPC_CitySiphon02", zone = "player_city", position = Vector3.new(940, 12, -860), pool = 55, respawnTime = 40 },
		{ id = "NPC_CitySiphon03", zone = "player_city", position = Vector3.new(860, 12, -940), pool = 55, respawnTime = 40 },
		{ id = "NPC_CitySiphon04", zone = "player_city", position = Vector3.new(940, 12, -940), pool = 55, respawnTime = 40 },

		{ id = "NPC_VaultGuard01", zone = "time_vaults", position = Vector3.new(-920, 12, 1020), pool = 80, respawnTime = 60 },
		{ id = "NPC_VaultGuard02", zone = "time_vaults", position = Vector3.new(-980, 12, 1020), pool = 80, respawnTime = 60 },
		{ id = "NPC_VaultGuard03", zone = "time_vaults", position = Vector3.new(-920, 12, 1080), pool = 80, respawnTime = 60 },
		{ id = "NPC_VaultGuard04", zone = "time_vaults", position = Vector3.new(-980, 12, 1080), pool = 80, respawnTime = 60 },

		{ id = "NPC_LostHour01", zone = "secret", position = Vector3.new(270, 262, 370), pool = 120, respawnTime = 90 },
		{ id = "NPC_LostHour02", zone = "secret", position = Vector3.new(330, 262, 370), pool = 120, respawnTime = 90 },
		{ id = "NPC_LostHour03", zone = "secret", position = Vector3.new(300, 262, 430), pool = 120, respawnTime = 90 },

		{ id = "NPC_TrainingDummy01", zone = "training", position = Vector3.new(-18, 12, -380), pool = 999, respawnTime = 5 },
		{ id = "NPC_TrainingDummy02", zone = "training", position = Vector3.new(18, 12, -380), pool = 999, respawnTime = 5 },

		{ id = "NPC_GardenKeeper01", zone = "clockwork_gardens", position = Vector3.new(1300, 12, 160), pool = 70, respawnTime = 45 },
		{ id = "NPC_GardenKeeper02", zone = "clockwork_gardens", position = Vector3.new(1400, 12, 240), pool = 70, respawnTime = 45 },
		{ id = "NPC_DockCollector01", zone = "moonlit_docks", position = Vector3.new(1400, 12, -840), pool = 95, respawnTime = 55 },
		{ id = "NPC_DockCollector02", zone = "moonlit_docks", position = Vector3.new(1500, 12, -960), pool = 95, respawnTime = 55 },
		{ id = "NPC_BazaarBroker01", zone = "rift_bazaar", position = Vector3.new(-1300, 12, -840), pool = 120, respawnTime = 70 },
		{ id = "NPC_BazaarBroker02", zone = "rift_bazaar", position = Vector3.new(-1400, 12, -960), pool = 120, respawnTime = 70 },
		{ id = "NPC_FoundryWarden01", zone = "obsidian_foundry", position = Vector3.new(-1300, 12, 840), pool = 150, respawnTime = 85 },
		{ id = "NPC_FoundryWarden02", zone = "obsidian_foundry", position = Vector3.new(-1400, 12, 960), pool = 150, respawnTime = 85 },
		{ id = "NPC_SummitOracle01", zone = "chrono_summit", position = Vector3.new(-80, 12, 1400), pool = 180, respawnTime = 100 },
		{ id = "NPC_SummitOracle02", zone = "chrono_summit", position = Vector3.new(80, 12, 1500), pool = 180, respawnTime = 100 },
		{ id = "NPC_SkyCourier01", zone = "sky_parkour", position = Vector3.new(660, 232, 700), pool = 60, respawnTime = 60 },
		{ id = "NPC_SkyCourier02", zone = "sky_parkour", position = Vector3.new(740, 232, 800), pool = 60, respawnTime = 60 },
	},
}

function ZoneConfig.ForId(zoneId: string)
	for _, zone in ZoneConfig.Zones do
		if zone.id == zoneId then
			return zone
		end
	end
	return nil
end

function ZoneConfig.GetZoneAtPosition(position: Vector3)
	for _, zone in ZoneConfig.Zones do
		local rel = position - zone.center
		local abs = Vector3.new(math.abs(rel.X), math.abs(rel.Y), math.abs(rel.Z))
		if abs.X <= zone.halfExtents.X and abs.Y <= zone.halfExtents.Y and abs.Z <= zone.halfExtents.Z then
			return zone
		end
	end
	return nil
end

function ZoneConfig.IsHubPosition(position: Vector3)
	local zone = ZoneConfig.GetZoneAtPosition(position)
	return zone ~= nil and zone.isHub
end

return ZoneConfig
