-- Every Robux item ID is intentionally 0 until the experience is published.
-- MonetizationService refuses to prompt/grant when an ID is 0, so Studio never
-- produces false purchase receipts.
local MonetizationConfig = {
	Enabled = true,
	GroupId = 0, -- Replace with the creator group ID before publishing.
	CreatorUserId = 0, -- OOOMOHHH's Roblox UserId.
	PrivateServerProductId = 0,

	GamePasses = {
		VIPTime = {
			id = 0,
			name = "VIP Time x2",
			perk = "timeGain",
			value = 0.5,
			description = "+50% time gained outside the sanctuary.",
		},
		DoubleHealth = {
			id = 0,
			name = "Double Health",
			perk = "health",
			value = 2,
			description = "Twice the survival chance in danger zones.",
		},
		Boombox = {
			id = 0,
			name = "Boombox",
			perk = "boombox",
			value = 1,
			description = "Play music in the sanctuary.",
		},
		VIPSword = {
			id = 0,
			name = "VIP Sword",
			perk = "sword",
			swordId = "RiftReaver",
			description = "Instantly unlock the Rift Reaver sword.",
		},
		GroupPerk = {
			id = 0,
			name = "Group Champion",
			perk = "groupSword",
			swordId = "BanditSaber",
			description = "Free sword for verified group members.",
		},
	},

	Products = {
		TimePackSmall = {
			id = 0,
			name = "100s Time Pack",
			bankedTime = 100,
		},
		TimePackMedium = {
			id = 0,
			name = "500s Time Pack",
			bankedTime = 500,
		},
		TimePackLarge = {
			id = 0,
			name = "1500s Time Pack",
			bankedTime = 1500,
		},
		RiftCasePack = {
			id = 0,
			name = "Rift Case x2",
			crates = 2,
			crateId = "RiftCase",
		},
		DailyStreakBoost = {
			id = 0,
			name = "Streak Restore",
			streakBonus = 1,
		},
		BattlePassPremium = {
			id = 0,
			name = "Chrono Pass Premium",
			description = "Unlocks the premium battle-pass reward track.",
			priceRobux = 0,
			grant = "battlePassPremium",
		},
	},

	-- Conversion is display-only until real product IDs are configured.
	Exchange = {
		RobuxPer100Banked = 25,
		MinBanked = 100,
		MaxBankedPerDay = 5000,
	},

	-- Roblox game servers cannot verify Roblox website likes or follows with a
	-- trusted API. These stay disabled until a verified backend exists.
	SocialVerification = {
		AllowClientClaimedLikes = false,
		AllowClientClaimedFollows = false,
		GroupSword = "BanditSaber",
		GroupTimeBonus = 0.10,
		GroupOrbBonus = 0.20,
		VerifiedTitle = "Group Champion",
	},

	Badges = {
		FirstBlood = { id = 0, name = "First Blood", description = "Win your first sword duel." },
		Time1000 = { id = 0, name = "Second Keeper", description = "Bank 1,000 seconds of time." },
		CrateCollector = { id = 0, name = "Case Opener", description = "Open 10 crates." },
		ParkourAce = { id = 0, name = "Sky Runner", description = "Complete the sky parkour course." },
		Streak7 = { id = 0, name = "Seven Days", description = "Reach a 7-day login streak." },
		GroupMember = { id = 0, name = "Sanctuary Member", description = "Join the creator group." },
	},
}

return MonetizationConfig
