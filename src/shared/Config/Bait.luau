--!strict

-- Consumable Bait packs sold at physical Island Bait & Elixir Stalls (Capo Peloro Messina Town & Trading Island).
-- 1 unit is consumed per valid non-filtered bite while equipped (never wasted on canceled casts or Catch Filter skips!).
-- Supports per-island stock whitelists (`stores`) so future islands can add exclusive regional baits in 1 line.

export type BaitInfo = {
	id: string,
	displayName: string,
	shortName: string,
	packPrice: number,
	pearlCost: number,
	packQuantity: number,
	requiredLevel: number,
	luckBonus: number,
	biteSpeedMult: number, -- multiplier applied to bite delay (lower = faster!)
	mutationMultiplier: number,
	pearlChanceBonus: number,
	holdChanceBonus: number,
	giantChanceMult: number,
	color: Color3,
	accentColor: Color3,
	icon3D: string,
	order: number,
	stores: { string },
	exclusiveLabel: string?,
	restockHint: string,
	description: string,
}

export type BaitStoreSpec = {
	id: string,
	displayName: string,
	shortLabel: string,
	signTitle: string,
	signSubtitle: string,
	theme: "Messina" | "Trading",
	parentPath: { string },
	position: Vector3,
	yawDeg: number,
	interactionRange: number,
	npcId: string,
	npcName: string,
	npcTitle: string,
	shirtColor: Color3,
	pantsColor: Color3,
}

local Stores: { BaitStoreSpec } = {
	{
		id = "TradingBaitShop",
		displayName = "Trading Island Bait & Elixirs",
		shortLabel = "Trading Island",
		signTitle = "BAZAAR BAIT & ELIXIRS",
		signSubtitle = "BAIT PACKS • LUCK POTIONS",
		theme = "Trading",
		parentPath = { "Islands", "Trading Island" },
		position = Vector3.new(1864.0, 4.13, 2649.0),
		yawDeg = 180, -- Faces North (-Z) straight down Limestone walk toward Customs Pier!
		interactionRange = 24,
		npcId = "BaitMerchantZara",
		npcName = "Merchant Zara",
		npcTitle = "Bazaar Bait & Elixir Keeper",
		shirtColor = Color3.fromRGB(224, 152, 46),
		pantsColor = Color3.fromRGB(32, 74, 92),
	},
	{
		id = "MessinaBaitShop",
		displayName = "Messina Town Bait & Elixirs",
		shortLabel = "Messina Town",
		signTitle = "MESSINA BAIT & ELIXIRS",
		signSubtitle = "STRAIT BAIT • ELIXIRS",
		theme = "Messina",
		parentPath = { "MessinaStraitsZone", "CapoPeloro" },
		position = Vector3.new(3786.0, 6.20, -4058.0),
		yawDeg = 0, -- Faces South (+Z) toward Lungomare waterfront & MessinaTownDock!
		interactionRange = 24,
		npcId = "ApothecaryGiovanni",
		npcName = "Apothecary Giovanni",
		npcTitle = "Messina Bait & Elixir Master",
		shirtColor = Color3.fromRGB(168, 66, 52),
		pantsColor = Color3.fromRGB(46, 54, 72),
	},
}

local StoreById: { [string]: BaitStoreSpec } = {}
for _, s in ipairs(Stores) do
	StoreById[s.id] = s
end

local List: { BaitInfo } = {
	{
		id = "PierWorms",
		displayName = "Pier Worms",
		shortName = "Pier Worms",
		packPrice = 450,
		pearlCost = 0,
		packQuantity = 15,
		requiredLevel = 1,
		luckBonus = 0.30,
		biteSpeedMult = 0.92,
		mutationMultiplier = 1.15,
		pearlChanceBonus = 0,
		holdChanceBonus = 0,
		giantChanceMult = 1.0,
		color = Color3.fromRGB(238, 128, 108),
		accentColor = Color3.fromRGB(255, 178, 152),
		icon3D = "BaitLureIcon",
		order = 1,
		stores = { "TradingBaitShop", "MessinaBaitShop" },
		exclusiveLabel = nil,
		restockHint = "Trading Island or Messina Town",
		description = "Lively harbor bait for everyday casting. Boosts Luck +0.30, +8% faster bites & 1.15× Mutation odds.",
	},
	{
		id = "GlowingShrimp",
		displayName = "Glowing Shrimp",
		shortName = "Glow Shrimp",
		packPrice = 1800,
		pearlCost = 0,
		packQuantity = 15,
		requiredLevel = 10,
		luckBonus = 0.65,
		biteSpeedMult = 0.86,
		mutationMultiplier = 1.35,
		pearlChanceBonus = 0.03,
		holdChanceBonus = 0,
		giantChanceMult = 1.0,
		color = Color3.fromRGB(72, 232, 214),
		accentColor = Color3.fromRGB(142, 252, 240),
		icon3D = "BaitLureIcon",
		order = 2,
		stores = { "TradingBaitShop", "MessinaBaitShop" },
		exclusiveLabel = nil,
		restockHint = "Trading Island or Messina Town",
		description = "Bioluminescent reef shrimp prized by sailors. Boosts Luck +0.65, +14% faster bites, 1.35× Mutations & +3% Pearl drops.",
	},
	{
		id = "SpicedSquid",
		displayName = "Spiced Bazaar Squid",
		shortName = "Spiced Squid",
		packPrice = 5400,
		pearlCost = 0,
		packQuantity = 15,
		requiredLevel = 16,
		luckBonus = 1.15,
		biteSpeedMult = 0.82,
		mutationMultiplier = 1.60,
		pearlChanceBonus = 0.04,
		holdChanceBonus = 0.06,
		giantChanceMult = 1.10,
		color = Color3.fromRGB(246, 154, 48),
		accentColor = Color3.fromRGB(255, 214, 112),
		icon3D = "BaitLureIcon",
		order = 3,
		stores = { "TradingBaitShop" },
		exclusiveLabel = "TRADING ISLAND EXCLUSIVE",
		restockHint = "Trading Island Bazaar",
		description = "Saffron-cured squid exclusive to Trading Island! Grants +1.15 Luck, +18% faster bites, 1.6× Mutations & +6% Line Hold.",
	},
	{
		id = "GoldenLure",
		displayName = "Gilded Messina Lure",
		shortName = "Gilded Lure",
		packPrice = 12000,
		pearlCost = 1,
		packQuantity = 10,
		requiredLevel = 24,
		luckBonus = 1.85,
		biteSpeedMult = 0.78,
		mutationMultiplier = 1.95,
		pearlChanceBonus = 0.08,
		holdChanceBonus = 0.10,
		giantChanceMult = 1.20,
		color = Color3.fromRGB(255, 204, 48),
		accentColor = Color3.fromRGB(255, 242, 168),
		icon3D = "BaitLureIcon",
		order = 4,
		stores = { "MessinaBaitShop" },
		exclusiveLabel = "MESSINA EXCLUSIVE",
		restockHint = "Messina Town (Capo Peloro)",
		description = "Sicilian gilded spoon lure forged in Capo Peloro. Grants +1.85 Luck, +22% faster bites, 1.95× Mutations, +8% Pearls & +10% Hold!",
	},
	{
		id = "LeviathanChum",
		displayName = "Charybdis Leviathan Bait",
		shortName = "Leviathan Bait",
		packPrice = 35000,
		pearlCost = 3,
		packQuantity = 10,
		requiredLevel = 32,
		luckBonus = 2.80,
		biteSpeedMult = 0.74,
		mutationMultiplier = 2.35,
		pearlChanceBonus = 0.12,
		holdChanceBonus = 0.14,
		giantChanceMult = 1.40,
		color = Color3.fromRGB(168, 86, 255),
		accentColor = Color3.fromRGB(96, 236, 255),
		icon3D = "BaitLureIcon",
		order = 5,
		stores = { "MessinaBaitShop" },
		exclusiveLabel = "MESSINA EXCLUSIVE",
		restockHint = "Messina Town (Capo Peloro)",
		description = "Mythic deep-strait apex bait exclusive to Messina Town! +2.80 Luck, +26% faster bites, 2.35× Mutations, +14% Hold & 1.4× Giant odds!",
	},
}

local ById: { [string]: BaitInfo } = {}
for _, b in ipairs(List) do
	ById[b.id] = b
end

local function isSoldAtStore(bait: BaitInfo?, storeId: string?): boolean
	if not bait or type(storeId) ~= "string" then
		return false
	end
	for _, sId in ipairs(bait.stores) do
		if sId == storeId then
			return true
		end
	end
	return false
end

local function getListForStore(storeId: string): { BaitInfo }
	local out: { BaitInfo } = {}
	for _, b in ipairs(List) do
		if isSoldAtStore(b, storeId) then
			table.insert(out, b)
		end
	end
	return out
end

return {
	List = List,
	ById = ById,
	Stores = Stores,
	StoreById = StoreById,
	MaxStack = 999,
	MaxMutationMultiplier = 4.5,
	isSoldAtStore = isSoldAtStore,
	getListForStore = getListForStore,
}
