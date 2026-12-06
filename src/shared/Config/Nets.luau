--!strict

export type ScoopLevelInfo = {
	level: number,
	label: string,
	speedMult: number, -- divides base intervalSeconds (1.80x = 44% shorter scoop cycle!)
	bonusFish: number, -- extra Common fish scooped per haul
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
	{ level = 1, label = "Standard Mesh",   speedMult = 1.00, bonusFish = 0 },
	{ level = 2, label = "Reinforced Mesh", speedMult = 1.18, bonusFish = 0 },
	{ level = 3, label = "Wide Mouth Scoop", speedMult = 1.35, bonusFish = 1 },
	{ level = 4, label = "Deep Current Rig", speedMult = 1.55, bonusFish = 1 },
	{ level = 5, label = "Tidal Sweeper",   speedMult = 1.80, bonusFish = 2 },
}

-- 2 distinct nets (doc checklist & §5: "keep the 'nets give common fish only' rule")
-- Each net has a FIXED time cap (2h / 4h), while its Scooping Speed & Fish/Haul can be upgraded Lv.1 -> Lv.5!
local List: { NetInfo } = {
	{
		id = "SmallPierNet",
		displayName = "Small Pier Net",
		price = 700,
		intervalSeconds = 12,
		catchesPerHaul = 1,
		capHours = 2,
		scoopUpgradePrices = { [2] = 600, [3] = 1400, [4] = 3000, [5] = 6500 },
		commonOnly = true,
		color = Color3.fromRGB(236, 148, 62),
		accentColor = Color3.fromRGB(255, 224, 96),
		order = 1,
		description = "Fixed 2h cap • Scoops 1 Common fish every 12s (upgradeable Scoop Lv.1–5!).",
	},
	{
		id = "HarborTrawlNet",
		displayName = "Harbor Trawl Net",
		price = 3800,
		intervalSeconds = 10,
		catchesPerHaul = 2,
		capHours = 4,
		scoopUpgradePrices = { [2] = 1800, [3] = 4200, [4] = 9000, [5] = 18000 },
		commonOnly = true,
		color = Color3.fromRGB(48, 196, 214),
		accentColor = Color3.fromRGB(255, 212, 48),
		order = 2,
		description = "Fixed 4h cap • Hauls 2 Common fish every 10s (upgradeable Scoop Lv.1–5!).",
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
	return math.max(3.5, info.intervalSeconds / sInfo.speedMult)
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
