--!strict

-- 7-Day Daily Rewards Calendar (Cash scaling up to $2,500 + Claimable Luck Potions)
-- & Storable/Drinkable Luck Potion definitions.

export type PotionDef = {
	id: string,
	displayName: string,
	shortLabel: string,
	luckBonus: number,
	durationSeconds: number,
	color: Color3,
	icon: string,
	icon3D: string,
	description: string,
}

export type DailyRewardDef = {
	day: number,
	title: string,
	subtitle: string,
	icon: string,
	icon3D: string,
	cash: number,
	potionId: string?,
	potionCount: number,
	accentColor: Color3,
}

local Potions: { PotionDef } = {
	{
		id = "LuckPotion",
		displayName = "Luck Potion",
		shortLabel = "+35% Luck",
		luckBonus = 0.35,
		durationSeconds = 300, -- 5 minutes
		color = Color3.fromRGB(62, 224, 134),
		icon = "🧪",
		icon3D = "LuckPotionFlask",
		description = "Boosts fishing Luck by +0.35 (+35%) for 5 minutes!",
	},
	{
		id = "MegaLuckPotion",
		displayName = "Mega Luck Potion",
		shortLabel = "+65% Luck",
		luckBonus = 0.65,
		durationSeconds = 480, -- 8 minutes
		color = Color3.fromRGB(255, 198, 48),
		icon = "✨",
		icon3D = "MegaLuckFlask",
		description = "Supercharges fishing Luck by +0.65 (+65%) for 8 minutes!",
	},
}

local PotionById: { [string]: PotionDef } = {}
for _, p in ipairs(Potions) do
	PotionById[p.id] = p
end

local Days: { DailyRewardDef } = {
	{
		day = 1,
		title = "$250 Cash",
		subtitle = "Starter harbor stipend!",
		icon = "💵",
		icon3D = "CashStack",
		cash = 250,
		potionId = nil,
		potionCount = 0,
		accentColor = Color3.fromRGB(58, 204, 108),
	},
	{
		day = 2,
		title = "1× Luck Potion",
		subtitle = "+35% Luck for 5 min",
		icon = "🧪",
		icon3D = "LuckPotionFlask",
		cash = 0,
		potionId = "LuckPotion",
		potionCount = 1,
		accentColor = Color3.fromRGB(54, 192, 232),
	},
	{
		day = 3,
		title = "$600 Cash",
		subtitle = "Harbor supply bonus!",
		icon = "💵",
		icon3D = "CashStack",
		cash = 600,
		potionId = nil,
		potionCount = 0,
		accentColor = Color3.fromRGB(58, 204, 108),
	},
	{
		day = 4,
		title = "2× Luck Potions",
		subtitle = "Two +35% Luck flasks!",
		icon = "🧪",
		icon3D = "DualLuckPotions",
		cash = 0,
		potionId = "LuckPotion",
		potionCount = 2,
		accentColor = Color3.fromRGB(142, 106, 255),
	},
	{
		day = 5,
		title = "$1,200 Cash",
		subtitle = "Captain's trade payout!",
		icon = "💰",
		icon3D = "MoneyBag",
		cash = 1200,
		potionId = nil,
		potionCount = 0,
		accentColor = Color3.fromRGB(246, 178, 44),
	},
	{
		day = 6,
		title = "1× Mega Luck Potion",
		subtitle = "+65% Luck for 8 min!",
		icon = "✨",
		icon3D = "MegaLuckFlask",
		cash = 0,
		potionId = "MegaLuckPotion",
		potionCount = 1,
		accentColor = Color3.fromRGB(224, 88, 232),
	},
	{
		day = 7,
		title = "$2,500 + 2× Mega Luck!",
		subtitle = "Grand 7-Day Harbor Jackpot!",
		icon = "👑",
		icon3D = "JackpotChestCrown",
		cash = 2500,
		potionId = "MegaLuckPotion",
		potionCount = 2,
		accentColor = Color3.fromRGB(255, 204, 42),
	},
}

local function shouldAutoPopup(
	questStep: number,
	canClaim: boolean,
	alreadyPopped: boolean,
	completedStepIndex: number?
): boolean
	if alreadyPopped or not canClaim then
		return false
	end
	local requiredStep = completedStepIndex or 6
	return questStep >= requiredStep
end

return {
	Potions = Potions,
	PotionById = PotionById,
	Days = Days,
	ClaimCooldownSeconds = 86400, -- 24 hours between daily claims
	StreakGraceSeconds = 172800, -- 48 hours before streak resets to Day 1
	MaxPotionLuckCap = 1000.0, -- High ceiling so Luck Potions + future high-tier Rods/Boats stack cleanly
	shouldAutoPopup = shouldAutoPopup,
}
