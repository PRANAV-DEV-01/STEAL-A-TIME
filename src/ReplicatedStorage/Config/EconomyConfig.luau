local BalanceConfig = require(script.Parent.BalanceConfig)

-- Economy tuning that is not part of the core balance table.
-- Anything that changes player power/earnings belongs in BalanceConfig.
local EconomyConfig = {
	Bank = {
		MinAmount = 1,
		MaxAmountPerRequest = 500,
		ActionCooldown = 0.2,
		-- Very low real-bank-style interest: 0.25% per hour, capped per claim.
		InterestPerHour = 0.0025,
		InterestMinSeconds = 300,
		InterestMaxPerClaim = 40,
	},

	Shop = {
		-- Purchases are paid from banked time only.
		Currency = "bankedTime",
		UpgradeCostScaling = 1.0, -- cost * (level + 1) * scaling
		BankCapCosts = BalanceConfig.BankCapCosts,
	},

	Offline = {
		MinHours = 0.25,
	},

	-- Server-side inflation telemetry. Samples are as compressed as possible
	-- so the graph UI never stores or trusts client-provided values.
	Inflation = {
		SampleIntervalSeconds = 300,
		MaxSamples = 48,
		TargetMoneySupply = 40000,
		HighSupplyThreshold = 1.35,
		LowSupplyThreshold = 0.70,
		HighSupplyRewardMultiplier = 0.85,
		LowSupplyRewardMultiplier = 1.10,
		MinRewardMultiplier = 0.80,
		MaxRewardMultiplier = 1.10,
		SinkFractionOnPurchase = 0.05,
		GraphWidth = 420,
		GraphHeight = 120,
	},

	-- Entry bonus from swords is capped and cooldown-gated to prevent
	-- pad-hopping inflation while still allowing +100/+1000 flex weapons.
	PassiveGain = {
		MaxPerEntry = 1000,
		CooldownSeconds = 20,
		Diminishing = 0.75,
	},

	Session = {
		LongSessionMinutes = { 10, 30, 60 },
		LongSessionRewards = { 25, 75, 200 },
	},

	Prestige = {
		ResetUpgrades = true,
		ResetBanked = true,
		ResetActive = true,
		KeepPets = true,
		KeepTitles = true,
		KeepBankCap = false,
	},

	Daily = {
		-- Cycle length follows #BalanceConfig.DailyRewards.
		AnnounceHourUTC = 0,
	},

	Leaderboards = {
		TopCount = 10,
		RefreshSeconds = 60,
		StoreName = "StealATime_LEADERBOARD_V1",
	},

	Tutorial = {
		CompletionReward = 20,
		PollSeconds = 2,
	},

	RemoteLimits = {
		steal = { window = 60, max = 6 },
		teleport = { window = 60, max = 6 },
		purchase = { window = 60, max = 12 },
		claim = { window = 60, max = 3 },
		bank = { window = 60, max = 12 },
		trade = { window = 60, max = 20 },
		sword = { window = 60, max = 20 },
		crate = { window = 60, max = 8 },
		monetization = { window = 60, max = 8 },
		social = { window = 60, max = 6 },
		minigame = { window = 60, max = 12 },
		parkour = { window = 60, max = 10 },
		quickReturn = { window = 60, max = 3 },
		economy = { window = 60, max = 10 },
		battlePass = { window = 60, max = 8 },
		cosmetics = { window = 60, max = 10 },
		moderation = { window = 60, max = 12 },
		analytics = { window = 60, max = 6 },
	},

	Character = {
		Dash = {
			SpeedMultiplier = 1.5,
			Duration = 2,
			Cooldown = 8,
		},
		Stealth = {
			Duration = 3,
			Cooldown = 30,
			Transparency = 0.75,
		},
		AutoSteal = {
			Interval = 5,
			Range = 18,
		},
	},
}

return EconomyConfig