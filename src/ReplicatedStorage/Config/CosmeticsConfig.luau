-- Cosmetic-only catalog. Prices are paid from banked time on the server.
-- Cosmetics give no combat, speed or time bonuses.
local CosmeticsConfig = {
	Enabled = true,
	Currency = "bankedTime",
	MaxOwned = 64,

	Categories = {
		hat = "HAT",
		aura = "AURA",
		trail = "TRAIL",
	},

	Items = {
		ChronoHalo = {
			name = "Chrono Halo",
			category = "hat",
			rarity = "Common",
			cost = 150,
			color = Color3.fromRGB(6, 182, 212),
			description = "A cyan clock ring above the head.",
		},
		GoldCrown = {
			name = "Gold Crown",
			category = "hat",
			rarity = "Rare",
			cost = 320,
			color = Color3.fromRGB(245, 158, 11),
			description = "A golden crown for banked-time royalty.",
		},
		SandTrail = {
			name = "Sand Trail",
			category = "trail",
			rarity = "Common",
			cost = 180,
			color = Color3.fromRGB(230, 190, 110),
			description = "Warm hourglass dust follows movement.",
		},
		AuroraTrail = {
			name = "Aurora Trail",
			category = "trail",
			rarity = "Epic",
			cost = 650,
			color = Color3.fromRGB(80, 255, 190),
			description = "A green-blue shimmer around the feet.",
		},
		VoidAura = {
			name = "Void Aura",
			category = "aura",
			rarity = "Epic",
			cost = 750,
			color = Color3.fromRGB(139, 92, 246),
			description = "A violet halo for heist veterans.",
		},
		SolarCrown = {
			name = "Solar Crown",
			category = "hat",
			rarity = "Legendary",
			cost = 900,
			color = Color3.fromRGB(255, 120, 60),
			description = "A bright crown earned by long sessions.",
		},
		EmberAura = {
			name = "Ember Aura",
			category = "aura",
			rarity = "Rare",
			cost = 520,
			color = Color3.fromRGB(255, 90, 70),
			description = "A red combat glow.",
		},
		FrostTrail = {
			name = "Frost Trail",
			category = "trail",
			rarity = "Rare",
			cost = 480,
			color = Color3.fromRGB(150, 220, 255),
			description = "Icy motes trail behind the thief.",
		},
	},
}

return CosmeticsConfig
