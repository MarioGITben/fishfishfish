--!strict

-- Declarative catalog for equippable Inventory Items (Items tab + Hotbar Slots 2..5).

export type ItemInfo = {
	id: string,
	order: number,
	displayName: string,
	shortName: string,
	category: string,
	rarity: string,
	itemKind: ("Equippable" | "Bait" | "Consumable")?,
	stackable: boolean?,
	cardMeta: string?,
	footerTip: string?,
	description: string,
	unlockHint: string,
	accentColor: Color3,
	lightRange: number?,
	mazeLightRange: number?,
	lightBrightness: number?,
}

local HOTBAR_PREFIX = "item:"

local List: { ItemInfo } = {
	{
		id = "MessinaTorch",
		order = 1,
		displayName = "Messina Torch",
		shortName = "Torch",
		category = "EXPLORATION LIGHT",
		rarity = "Epic",
		itemKind = "Equippable",
		stackable = false,
		cardMeta = "Light • 28–38 st",
		footerTip = "Always-lit torch (28 st • 38 st in Mazes)",
		description = "A brass-bound Sicilian harbor torch gifted by the Messina Trading Co. Always burns bright to light up Night Tide piers and the dark corridors of the Stromboli & Monte Peloro mazes.",
		unlockHint = "Complete Messina Trading Co. Contract 6 (Messina Company Partner)",
		accentColor = Color3.fromRGB(255, 168, 62),
		lightRange = 28,
		mazeLightRange = 38,
		lightBrightness = 1.65,
	},
}

local ById: { [string]: ItemInfo } = {}
for _, item in ipairs(List) do
	ById[item.id] = item
end

local function toHotbarToken(itemId: string): string
	return HOTBAR_PREFIX .. itemId
end

local function parseHotbarToken(token: any): string?
	if type(token) ~= "string" then
		return nil
	end
	if string.sub(token, 1, #HOTBAR_PREFIX) ~= HOTBAR_PREFIX then
		return nil
	end
	local itemId = string.sub(token, #HOTBAR_PREFIX + 1)
	if itemId == "" or ById[itemId] == nil then
		return nil
	end
	return itemId
end

return {
	List = List,
	ById = ById,
	HOTBAR_PREFIX = HOTBAR_PREFIX,
	toHotbarToken = toHotbarToken,
	parseHotbarToken = parseHotbarToken,
}
