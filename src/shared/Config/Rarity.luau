--!strict

export type RarityInfo = {
	id: string,
	displayName: string,
	weight: number,
	tierIndex: number,
	color: Color3,
	strokeColor: Color3,
	rainbow: boolean?,
	hasGlow: boolean,
	announceServer: boolean,
	xpReward: number,
}

local Order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

local Tiers: { [string]: RarityInfo } = {
	Common = {
		id = "Common",
		displayName = "Common",
		weight = 640,
		tierIndex = 0,
		color = Color3.fromRGB(222, 228, 236),
		strokeColor = Color3.fromRGB(108, 118, 134),
		hasGlow = false,
		announceServer = false,
		xpReward = 10,
	},
	Uncommon = {
		id = "Uncommon",
		displayName = "Uncommon",
		weight = 255,
		tierIndex = 1,
		color = Color3.fromRGB(82, 212, 98),
		strokeColor = Color3.fromRGB(26, 108, 42),
		hasGlow = false,
		announceServer = false,
		xpReward = 20,
	},
	Rare = {
		id = "Rare",
		displayName = "Rare",
		weight = 75,
		tierIndex = 2,
		color = Color3.fromRGB(58, 152, 255),
		strokeColor = Color3.fromRGB(20, 72, 156),
		hasGlow = true,
		announceServer = false,
		xpReward = 40,
	},
	Epic = {
		id = "Epic",
		displayName = "Epic",
		weight = 20,
		tierIndex = 3,
		color = Color3.fromRGB(178, 86, 255),
		strokeColor = Color3.fromRGB(88, 28, 148),
		hasGlow = true,
		announceServer = false,
		xpReward = 80,
	},
	Legendary = {
		id = "Legendary",
		displayName = "Legendary",
		weight = 13,
		tierIndex = 4,
		color = Color3.fromRGB(255, 178, 36),
		strokeColor = Color3.fromRGB(148, 76, 8),
		hasGlow = true,
		announceServer = true,
		xpReward = 180,
	},
	Mythic = {
		id = "Mythic",
		displayName = "Mythic",
		weight = 3,
		tierIndex = 5,
		color = Color3.fromRGB(255, 96, 206),
		strokeColor = Color3.fromRGB(132, 20, 96),
		rainbow = true,
		hasGlow = true,
		announceServer = true,
		xpReward = 400,
	},
}

return {
	Order = Order,
	Tiers = Tiers,
	LuckSlope = 0.30, -- Shared by RollService & CatchRates (lowered from 0.45 so Rare/Epic stay rarer at high luck)
	RareOrBetter = {
		Rare = true,
		Epic = true,
		Legendary = true,
		Mythic = true,
	},
}
