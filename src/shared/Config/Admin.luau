--!strict

-- Shared Read-Only Admin Panel Registries (Teleports, Speed Presets, Cooldowns):
-- NOTE: Admin authorization & AllowedUserIds live STRICTLY server-side in
-- `src/server/Config/AdminAccess.luau` so clients can never inspect admin UserIds!

local IslandRegistry = require(script.Parent.IslandRegistry)

export type AdminTeleportEntry = {
	id: string,
	displayName: string,
	group: "Harbor" | "Islands" | "Messina" | "Mazes" | "NPCs",
	subtitle: string,
	position: Vector3,
	lookAt: Vector3?,
	zoneHint: ("Harbor" | "CoralBay" | "MythicZone" | "MessinaStraits" | "ElNido" | "TradingIsland" | "IslaDeMuerta")?,
}

local AdminConfig = {}

-- Operational guardrails
AdminConfig.ActionCooldownSec = 0.12
AdminConfig.SpeedPresets = { 16, 36, 64, 110 }

-- =============================================================================
-- UNIVERSAL ADMIN TELEPORT REGISTRY (Ignores level, boat & discovery locks!)
-- =============================================================================
local Teleports: { AdminTeleportEntry } = {
	-- Harbor
	{
		id = "MyPlot",
		displayName = "My Harbor Plot",
		group = "Harbor",
		subtitle = "Own PlotSpawn (Market Stall, Chest, Aquarium)",
		position = Vector3.new(-52, 8, -20), -- Dynamically resolved to player's PlotSpawn on server
		zoneHint = "Harbor",
	},
	{
		id = "HarborPlaza",
		displayName = "Harbor Plaza & Shop",
		group = "Harbor",
		subtitle = "Central courtyard, Harbor Shop & Leaderboards",
		position = Vector3.new(28, 7.2, 0),
		lookAt = Vector3.new(50, 7.2, 0),
		zoneHint = "Harbor",
	},
	{
		id = "ShallowDock",
		displayName = "Shallow Dock Pier",
		group = "Harbor",
		subtitle = "East fishing pier & Captain Maris",
		position = Vector3.new(95, 7.5, -6),
		lookAt = Vector3.new(130, 7.5, -6),
		zoneHint = "Harbor",
	},
	{
		id = "WestSpawnPlaza",
		displayName = "West Spawn Plaza",
		group = "Harbor",
		subtitle = "West Harbor spawn & Old Explorer Remo",
		position = Vector3.new(-408, 7.5, 9),
		lookAt = Vector3.new(-414, 7.5, 9),
		zoneHint = "Harbor",
	},

	-- Core Islands
	{
		id = "CoralBay",
		displayName = "Coral Bay Island",
		group = "Islands",
		subtitle = "Lagoon, Quick-Sell Stall & Treasure Cove",
		position = Vector3.new(-150, 8.5, 616),
		lookAt = Vector3.new(-150, 8.5, 650),
		zoneHint = "CoralBay",
	},
	{
		id = "MythicZone",
		displayName = "Poseidon's Sanctuary (Mythic Zone)",
		group = "Islands",
		subtitle = "Lv.25 Mythic fishing sanctuary",
		position = Vector3.new(190, 9.0, 760),
		lookAt = Vector3.new(190, 9.0, 790),
		zoneHint = "MythicZone",
	},

	-- Messina Straits
	{
		id = "CapoPeloroDock",
		displayName = "Capo Peloro Pier (Messina Town)",
		group = "Messina",
		subtitle = "Messina waterfront, Shipwright & Borgo Alto",
		position = Vector3.new(3745, 9.5, -3945),
		lookAt = Vector3.new(3745, 9.5, -3895),
		zoneHint = "MessinaStraits",
	},
	{
		id = "MessinaBaitShop",
		displayName = "Messina Bait & Elixirs",
		group = "Messina",
		subtitle = "Apothecary Giovanni (Golden Lure & Abyssal Elixir)",
		position = Vector3.new(3786, 9.2, -4046),
		lookAt = Vector3.new(3786, 9.2, -4058),
		zoneHint = "MessinaStraits",
	},
	{
		id = "DirectorLorenzo",
		displayName = "Messina Trading Co. HQ",
		group = "Messina",
		subtitle = "Director Lorenzo & +10% Export Desk",
		position = Vector3.new(3825, 13.5, -4368),
		lookAt = Vector3.new(3825, 13.5, -4378),
		zoneHint = "MessinaStraits",
	},
	{
		id = "AeolianPier",
		displayName = "Aeolian Treasure Island",
		group = "Messina",
		subtitle = "Volcanic cove, Explorer Sofia & Relic Chests",
		position = Vector3.new(4485, 9.5, -5350),
		lookAt = Vector3.new(4530, 9.5, -5350),
		zoneHint = "MessinaStraits",
	},
	{
		id = "CalabriaPier",
		displayName = "Calabria Cliffs Pier",
		group = "Messina",
		subtitle = "Eastern Strait cliffs & Castello approach",
		position = Vector3.new(4305, 9.5, -3100),
		lookAt = Vector3.new(4340, 9.5, -3100),
		zoneHint = "MessinaStraits",
	},
	{
		id = "CastelloRuffo",
		displayName = "Castello Ruffo Courtyard",
		group = "Messina",
		subtitle = "Multi-floor fortress & Great Keep",
		position = Vector3.new(4975, 12.0, -3180),
		lookAt = Vector3.new(5010, 12.0, -3180),
		zoneHint = "MessinaStraits",
	},
	{
		id = "MontePeloroSummit",
		displayName = "Monte Peloro Summit (363m)",
		group = "Messina",
		subtitle = "Summit Crown Belvedere & Compass Spyglass",
		position = Vector3.new(3132, 368.5, -4550),
		zoneHint = "MessinaStraits",
	},

	-- Mazes
	{
		id = "StromboliMazeEntry",
		displayName = "Stromboli Volcano Maze Entry",
		group = "Mazes",
		subtitle = "15x15 Aeolian Obsidian Basalt Labyrinth portal",
		position = Vector3.new(5640, 11.5, -5018),
		zoneHint = "MessinaStraits",
	},
	{
		id = "SicilyMazeEntry",
		displayName = "Monte Peloro Mountain Maze Entry",
		group = "Mazes",
		subtitle = "11x11 Sicilian Vaulted Labyrinth (PoseidonRod Vault)",
		position = Vector3.new(3120, 9.5, -4384),
		zoneHint = "MessinaStraits",
	},
}

-- Auto-append modular far islands from IslandRegistry (El Nido, Trading Island, Isla de Muerta, + future islands!)
local seenTpIds: { [string]: boolean } = {}
for _, tp in ipairs(Teleports) do
	seenTpIds[tp.id] = true
end

for _, island in ipairs(IslandRegistry.List) do
	local tpId = "Island_" .. island.id
	if not seenTpIds[tpId] then
		seenTpIds[tpId] = true
		local pos = island.spawnPosition
		local sub = if island.locked and island.locked.enabled
			then "Sealed future island (Admin bypass)"
			else (island.theme .. " • Modular Island Zone")
		table.insert(Teleports, {
			id = tpId,
			displayName = island.displayName,
			group = "Islands",
			subtitle = sub,
			position = Vector3.new(pos.X, math.max(8, pos.Y + 3), pos.Z),
			zoneHint = island.id :: any,
		})
	end
end

-- Add Trading Island Bait Shop & Hidden Beggar shortcuts specifically
if not seenTpIds["TradingBaitShop"] then
	seenTpIds["TradingBaitShop"] = true
	table.insert(Teleports, {
		id = "TradingBaitShop",
		displayName = "Trading Island Bait & Elixirs",
		group = "Islands",
		subtitle = "Merchant Zara (Spiced Bazaar Squid & Elixirs)",
		position = Vector3.new(1864, 7.5, 2639),
		lookAt = Vector3.new(1864, 7.5, 2649),
		zoneHint = "TradingIsland",
	})
end
if not seenTpIds["TradingBeggar"] then
	seenTpIds["TradingBeggar"] = true
	table.insert(Teleports, {
		id = "TradingBeggar",
		displayName = "Trading Island Hidden Hermit (Old Tideo)",
		group = "Islands",
		subtitle = "Behind Custom House • Pearl-Gated AquaRod Secret Shop",
		position = Vector3.new(1804.5, 6.5, 2666.0),
		lookAt = Vector3.new(1798.5, 4.8, 2668.0),
		zoneHint = "TradingIsland",
	})
end

local TeleportsById: { [string]: AdminTeleportEntry } = {}
for _, tp in ipairs(Teleports) do
	TeleportsById[tp.id] = tp
end

AdminConfig.Teleports = Teleports
AdminConfig.TeleportsById = TeleportsById

return AdminConfig
