--!strict

-- Shared configuration & validation for the per-plot Player-to-Player Trade Stall
-- (located right near each plot's Fish Aquarium, separate from the NPC Market Stall).

export type TaglineDef = {
	id: string,
	label: string,
	signText: string,
}

export type DealTag = {
	label: string,
	color: Color3,
	ratio: number,
}

local Taglines: { TaglineDef } = {
	{ id = "Default", label = "None", signText = "" },
	{ id = "RareInside", label = "🔥 Rare Fish Inside!", signText = "🔥 Rare Fish Inside!" },
	{ id = "CheapDeals", label = "💸 Fair Harbor Deals!", signText = "💸 Fair Harbor Deals!" },
	{ id = "Mutated", label = "✨ Mutated Showcase!", signText = "✨ Mutated Showcase!" },
	{ id = "Potions", label = "🧪 Luck Potions Here!", signText = "🧪 Luck Potions Here!" },
	{ id = "Collector", label = "👑 Trophy Catches!", signText = "👑 Trophy Catches!" },
}

local TaglinesById: { [string]: TaglineDef } = {}
for _, def in ipairs(Taglines) do
	TaglinesById[def.id] = def
end

local DefaultPotionPrices: { [string]: number } = {
	LuckPotion = 500,
	MegaLuckPotion = 1500,
}

local MIN_PRICE = 1
local MAX_PRICE = 10_000_000

local TradeConfig = {
	MaxListings = 6,
	MinPrice = MIN_PRICE,
	MaxPrice = MAX_PRICE,
	TaxRate = 0, -- 0% trade tax: seller receives 100% of custom price instantly
	-- Positioned cleanly in front of the plot's Fish Aquarium facing the Harbor Boulevard!
	StallOffsetFromCounter = CFrame.new(34.5, -1.65, 8.2),
	InteractionRange = 24, -- server proximity validation radius (studs)
	ClientPromptDistance = 12,
	AutoCloseDistance = 32,
	SuggestedFishMultiplier = 2.0,
	DefaultPotionPrices = DefaultPotionPrices,
	Taglines = Taglines,
	TaglinesById = TaglinesById,
}

-- Pure price validator: accepts finite integers in [MinPrice, MaxPrice]
function TradeConfig.validatePrice(raw: any): (boolean, number, string?)
	local n = tonumber(raw)
	if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
		return false, 0, "Enter a valid Coin price!"
	end
	local whole = math.floor(n)
	if whole < MIN_PRICE then
		return false, 0, string.format("Minimum price is $%d!", MIN_PRICE)
	end
	if whole > MAX_PRICE then
		return false, 0, "Maximum price is $10,000,000!"
	end
	return true, whole, nil
end

-- Computes a fair/bargain/premium deal indicator comparing asking price to NPC/base reference value
function TradeConfig.getDealTag(price: number, referenceValue: number): DealTag
	local ref = math.max(1, tonumber(referenceValue) or 1)
	local ask = math.max(1, tonumber(price) or 1)
	local ratio = ask / ref

	if ratio < 0.95 then
		return {
			label = "BARGAIN!",
			color = Color3.fromRGB(52, 214, 114),
			ratio = ratio,
		}
	elseif ratio <= 2.5 then
		return {
			label = "FAIR",
			color = Color3.fromRGB(64, 186, 248),
			ratio = ratio,
		}
	else
		local multStr = if ratio >= 10 then string.format("%d× NPC", math.floor(ratio + 0.5)) else string.format("%.1f× NPC", ratio)
		return {
			label = multStr,
			color = if ratio >= 10 then Color3.fromRGB(246, 132, 58) else Color3.fromRGB(246, 198, 56),
			ratio = ratio,
		}
	end
end

function TradeConfig.getSuggestedFishPrice(baseValue: number?): number
	local v = math.max(1, math.floor(tonumber(baseValue) or 10))
	return math.clamp(math.floor(v * TradeConfig.SuggestedFishMultiplier + 0.5), MIN_PRICE, MAX_PRICE)
end

function TradeConfig.getSuggestedPotionPrice(potionId: string): number
	return DefaultPotionPrices[potionId] or 500
end

function TradeConfig.resolveTaglineText(taglineId: any): string
	if type(taglineId) == "string" and TaglinesById[taglineId] then
		return TaglinesById[taglineId].signText
	end
	return ""
end

return TradeConfig
