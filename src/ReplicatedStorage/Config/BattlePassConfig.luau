-- Season pass tuning. All progression and rewards are server-authoritative.
-- Premium rewards stay locked until a real product ID is configured.
local BattlePassConfig = {
	Enabled = true,
	SeasonId = "S1",
	SeasonName = "Chrono Rising",
	SeasonDescription = "Steal, survive and bank your way through 12 tiers.",
	MaxLevel = 12,
	XpPerLevel = 400,
	PremiumProductKey = "BattlePassPremium",

	-- Battle-pass XP is separate from normal level XP. TimeService.AwardXp feeds it.
	XpShare = 0.6,

	Rewards = {
		[1] = { free = { banked = 40, xp = 60 }, premium = { cosmetic = "ChronoHalo" } },
		[2] = { free = { active = 60 }, premium = { banked = 120 } },
		[3] = { free = { xp = 120 }, premium = { cosmetic = "GoldCrown" } },
		[4] = { free = { banked = 90 }, premium = { active = 180 } },
		[5] = { free = { cosmetic = "SandTrail" }, premium = { xp = 260 } },
		[6] = { free = { title = "Clockwork Rookie" }, premium = { banked = 220 } },
		[7] = { free = { banked = 140 }, premium = { cosmetic = "AuroraTrail" } },
		[8] = { free = { active = 150 }, premium = { title = "Chrono Elite" } },
		[9] = { free = { xp = 320 }, premium = { banked = 320 } },
		[10] = { free = { cosmetic = "VoidAura" }, premium = { sword = "RiftReaver" } },
		[11] = { free = { banked = 260 }, premium = { cosmetic = "SolarCrown" } },
		[12] = { free = { title = "Master of Hours" }, premium = { title = "Season One Legend" } },
	},
}

return BattlePassConfig
