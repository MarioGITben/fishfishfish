--!strict

export type ScoopLevelInfo = {
	level: number,
	label: string,
	speedMult: number, -- divides base intervalSeconds (2.12x = >52% shorter scoop cycle!)
	bonusFish: number, -- extra fish scooped per haul
	uncommonChance: number, -- Lv.3+ nets scoop Uncommon fish too!
	rareChance: number, -- Lv.5 MAX nets can even scoop Rare fish!
}

export type NetInfo = {
	id: string,
	displayName: string,
	price: number,
	intervalSeconds: number,
	catchesPerHaul: number,
	capHours: number, -- fixed maximum active/offline time limit per net tier!
	scoopUpgradePrices: { [number]: number }, -- keyed by target scoop level (2..5)
	commonOnly: boolean,
	color: Color3,
	accentColor: Color3,
	order: number,
	description: string,
}

local MaxScoopLevel = 5

local ScoopLevels: { ScoopLevelInfo } = {
	{ level = 1, label = "Lv.1", speedMult = 1.00, bonusFish = 0, uncommonChance = 0.00, rareChance = 0.00 },
	{ level = 2, label = "Lv.2", speedMult = 1.24, bonusFish = 1, uncommonChance = 0.00, rareChance = 0.00 },
	{ level = 3, label = "Lv.3", speedMult = 1.50, bonusFish = 1, uncommonChance = 0.15, rareChance = 0.00 },
	{ level = 4, label = "Lv.4", speedMult = 1.80, bonusFish = 2, uncommonChance = 0.25, rareChance = 0.00 },
	{ level = 5, label = "Lv.5", speedMult = 2.12, bonusFish = 3, uncommonChance = 0.35, rareChance = 0.08 },
}

-- Single unified shoreline Pier Net (fixed 4h cap, fast scooping Lv.1–5, Uncommon+ catches at Lv.3–5!)
local List: { NetInfo } = {
	{
		id = "HarborTrawlNet",
		displayName = "Harbor Trawl Net",
		price = 950,
		intervalSeconds = 8.5,
		catchesPerHaul = 1,
		capHours = 4,
		scoopUpgradePrices = { [2] = 750, [3] = 2000, [4] = 4800, [5] = 10500 },
		commonOnly = true,
		color = Color3.fromRGB(48, 196, 214),
		accentColor = Color3.fromRGB(255, 212, 48),
		order = 1,
		description = "Fixed 4h cap • Scoops fish every 8.5s into your Bucket (Lv.3–5 catch Uncommon & Rare too!).",
	},
}

local ById: { [string]: NetInfo } = {}
for _, net in ipairs(List) do
	ById[net.id] = net
end

local function clampScoopLevel(level: number?): number
	return math.clamp(math.floor(tonumber(level) or 1), 1, MaxScoopLevel)
end

local function getScoopInfo(level: number?): ScoopLevelInfo
	return ScoopLevels[clampScoopLevel(level)] or ScoopLevels[1]
end

local function getEffectiveInterval(netId: string, level: number?): number
	local info = ById[netId]
	if not info then
		return 12
	end
	local sInfo = getScoopInfo(level)
	return math.max(2.8, math.floor((info.intervalSeconds / sInfo.speedMult) * 10 + 0.5) / 10)
end

local function getEffectiveCatchesPerHaul(netId: string, level: number?): number
	local info = ById[netId]
	if not info then
		return 1
	end
	local sInfo = getScoopInfo(level)
	return info.catchesPerHaul + sInfo.bonusFish
end

local function getNextScoopPrice(netId: string, currentLevel: number?): number?
	local info = ById[netId]
	if not info then
		return nil
	end
	local cur = clampScoopLevel(currentLevel)
	if cur >= MaxScoopLevel then
		return nil
	end
	return info.scoopUpgradePrices[cur + 1]
end

local OfflineCapUpgrades = {
	{ hours = 2, price = 0, label = "2 Hours (Base)" },
	{ hours = 3, price = 900, label = "3 Hours Cap" },
	{ hours = 4, price = 3000, label = "4 Hours Max Cap" },
}

return {
	List = List,
	ById = ById,
	MaxScoopLevel = MaxScoopLevel,
	ScoopLevels = ScoopLevels,
	clampScoopLevel = clampScoopLevel,
	getScoopInfo = getScoopInfo,
	getEffectiveInterval = getEffectiveInterval,
	getEffectiveCatchesPerHaul = getEffectiveCatchesPerHaul,
	getNextScoopPrice = getNextScoopPrice,
	OfflineCapUpgrades = OfflineCapUpgrades,
}
