--!strict

-- Auto-Discovering Admin Catalog for ALL Buyables & ALL 3D Models:
-- Reads directly from canonical Shared Configs & auto-discovering Model Builders so
-- any newly added Fish, Shark, Rod, Boat, Stall, Item, Bait, Potion, Prop, or HUD Icon
-- appears automatically in the Admin Panel with zero duplicate registries!

local Shared = script.Parent.Parent
local Config = Shared:WaitForChild("Config")
local Util = script.Parent

local FishConfig = require(Config.Fish)
local RodsConfig = require(Config.Rods)
local BoatsConfig = require(Config.Boats)
local BagsConfig = require(Config.Bags)
local NetsConfig = require(Config.Nets)
local ItemsConfig = require(Config.Items)
local BaitConfig = require(Config.Bait)
local DailyRewardsConfig = require(Config.DailyRewards)
local HarborConfig = require(Config.Harbor)
local TitlesConfig = require(Config.Titles)
local BadgesConfig = require(Config.Badges)
local RarityConfig = require(Config.Rarity)
local MutationsConfig = require(Config.Mutations)
local MonetizationConfig = require(Config.Monetization)

local BrickFishBuilder = require(Util.BrickFishBuilder)
local SharkModelBuilder = require(Util.SharkModelBuilder)
local RodModelBuilder = require(Util.RodModelBuilder)
local BoatBuilder = require(Util.BoatBuilder)
local MarketStallBuilder = require(Util.MarketStallBuilder)
local ItemModelBuilder = require(Util.ItemModelBuilder)
local HudIconBuilder = require(Util.HudIconBuilder)
local HarborPropBuilder = require(Util.HarborPropBuilder)
local ShopPreviewBuilder = require(Util.ShopPreviewBuilder)

local PropModels = Util:WaitForChild("PropModels")
local MazeProps = require(PropModels:WaitForChild("MazeProps"))
local BaitPotionStallModel = require(PropModels:WaitForChild("BaitPotionStall"))
local StorageChestModel = require(PropModels:WaitForChild("StorageChest"))
local HarborBucketModel = require(PropModels:WaitForChild("HarborBucket"))
local AquariumTankModel = require(PropModels:WaitForChild("AquariumTank"))
local BagPackModel = require(PropModels:WaitForChild("BagPack"))
local AutoRodRigModel = require(PropModels:WaitForChild("AutoRodRig"))
local TrawlNetPropModel = require(PropModels:WaitForChild("TrawlNetProp"))
local VipCrownModel = require(PropModels:WaitForChild("VipCrown"))
local OfflineHourglassModel = require(PropModels:WaitForChild("OfflineHourglass"))
local TitleCrestModel = require(PropModels:WaitForChild("TitleCrest"))
local StationDioramaModel = require(PropModels:WaitForChild("StationDiorama"))
local QuestDioramaModel = require(PropModels:WaitForChild("QuestDiorama"))
local ChampionsPodiumModel = require(PropModels:WaitForChild("ChampionsPodium"))

export type ModelCategory = "Fish" | "Sharks" | "Rods" | "Boats" | "Stalls" | "Items" | "Props" | "HudIcons"

export type ModelEntry = {
	category: ModelCategory,
	id: string,
	displayName: string,
	subtitle: string,
	accentColor: Color3,
	searchText: string,
	extra: { [string]: any }?,
}

export type BuyableSubTab = "Rods" | "Boats" | "Bags" | "Nets" | "Items" | "Bait" | "Potions" | "Passes" | "Titles"

export type BuyableEntry = {
	subTab: BuyableSubTab,
	id: string,
	displayName: string,
	subtitle: string,
	description: string,
	accentColor: Color3,
	previewSpec: ShopPreviewBuilder.PreviewSpec,
	pedestalStyle: "Stone" | "Water",
	searchText: string,
	meta: { [string]: any }?,
}

export type BuildModelOptions = {
	mutationId: string?,
	rodLevel: number?,
	scale: number?,
	forPreview: boolean?,
}

local AdminCatalog = {}

AdminCatalog.ModelCategories = { "Fish", "Sharks", "Rods", "Boats", "Stalls", "Items", "Props", "HudIcons" } :: { ModelCategory }
AdminCatalog.BuyableSubTabs = { "Rods", "Boats", "Bags", "Nets", "Items", "Bait", "Potions", "Passes", "Titles" } :: { BuyableSubTab }

export type PropDef = {
	id: string,
	displayName: string,
	subtitle: string,
	accentColor: Color3,
	build: (originCF: CFrame, forPreview: boolean) -> Model,
}

local function wrapModelIfNeeded(inst: Instance, name: string): Model
	if inst:IsA("Model") then
		return inst
	end
	local m = Instance.new("Model")
	m.Name = name
	inst.Parent = m
	if inst:IsA("BasePart") then
		m.PrimaryPart = inst
	end
	return m
end

local PROP_DEFS: { PropDef } = {}
local PROP_BY_ID: { [string]: PropDef } = {}

local function registerProp(def: PropDef)
	table.insert(PROP_DEFS, def)
	PROP_BY_ID[def.id] = def
end

-- Storage Chests (Lv.0 Pad -> Lv.4 Abyssal Relic Vault)
for lvl = 0, 4 do
	local tier = HarborConfig.StorageChest and HarborConfig.StorageChest.levels and HarborConfig.StorageChest.levels[lvl + 1]
	local label = if lvl == 0 then "Storage Chest Pad (Lv.0)" elseif tier then ("Chest Lv." .. tostring(lvl) .. " • " .. tier.label) else ("Storage Chest Lv." .. tostring(lvl))
	registerProp({
		id = "StorageChest_Lv" .. tostring(lvl),
		displayName = label,
		subtitle = "Harbor Plot Vault Prop",
		accentColor = Color3.fromRGB(238, 186, 68),
		build = function(originCF: CFrame, forPreview: boolean): Model
			if forPreview then
				return StorageChestModel.buildPreview(lvl)
			end
			local res = StorageChestModel.build(originCF, lvl)
			return res.model
		end,
	})
end

-- Harbor Buckets (Lv.1 -> Lv.3)
for lvl = 1, 3 do
	registerProp({
		id = "HarborBucket_Lv" .. tostring(lvl),
		displayName = "Harbor Bucket Lv." .. tostring(lvl),
		subtitle = "Plot Catch Bucket Prop",
		accentColor = Color3.fromRGB(88, 198, 246),
		build = function(originCF: CFrame, forPreview: boolean): Model
			if forPreview then
				return HarborBucketModel.buildPreview(lvl)
			end
			local res = HarborBucketModel.build(originCF, lvl)
			return res.model
		end,
	})
end

-- Fish Aquariums (Lv.1 -> Lv.4)
for lvl = 1, 4 do
	registerProp({
		id = "AquariumTank_Lv" .. tostring(lvl),
		displayName = "Aquarium Tank Lv." .. tostring(lvl),
		subtitle = "Walkable Plot Aquarium Display",
		accentColor = Color3.fromRGB(72, 224, 246),
		build = function(originCF: CFrame, forPreview: boolean): Model
			if forPreview then
				return AquariumTankModel.buildPreview(lvl)
			end
			local res = AquariumTankModel.build(originCF, lvl)
			return res.model
		end,
	})
end

-- Bag Packs (all 5)
for _, bag in ipairs(BagsConfig.List) do
	registerProp({
		id = "BagPack_" .. bag.id,
		displayName = "Bag: " .. bag.displayName,
		subtitle = string.format("Cap %d • Inventory Pack", bag.capacity),
		accentColor = Color3.fromRGB(214, 154, 86),
		build = function(_originCF: CFrame, _forPreview: boolean): Model
			return BagPackModel.buildPreview(bag.id)
		end,
	})
end

-- Core Plot & Harbor Props
registerProp({
	id = "HarborTrawlNet",
	displayName = "Harbor Trawl Net",
	subtitle = "Unified Pier Passive Net",
	accentColor = Color3.fromRGB(112, 212, 168),
	build = function(_originCF: CFrame, _forPreview: boolean): Model
		return TrawlNetPropModel.build("HarborTrawlNet")
	end,
})

registerProp({
	id = "AutoRodRig",
	displayName = "Spring Auto-Rod Rig",
	subtitle = "Planted Shoreline Auto-Fisher",
	accentColor = Color3.fromRGB(255, 196, 68),
	build = function(_originCF: CFrame, _forPreview: boolean): Model
		return AutoRodRigModel.build()
	end,
})

registerProp({
	id = "GhostCourierBoat",
	displayName = "Ghost Courier Skiff",
	subtitle = "Offshore Spectral Storage Courier Boat",
	accentColor = Color3.fromRGB(96, 244, 232),
	build = function(originCF: CFrame, _forPreview: boolean): Model
		local built = HarborPropBuilder.buildGhostCourierBoat(originCF)
		if typeof(built) == "Instance" and built:IsA("Model") then
			return built
		elseif type(built) == "table" and typeof((built :: any).model) == "Instance" then
			return (built :: any).model :: Model
		end
		return wrapModelIfNeeded(Instance.new("Part"), "GhostCourierBoat")
	end,
})

registerProp({
	id = "VipCrown",
	displayName = "VIP Buyer Crown",
	subtitle = "High-Roller VIP Emblem",
	accentColor = Color3.fromRGB(255, 214, 58),
	build = function(_originCF: CFrame, _forPreview: boolean): Model
		return VipCrownModel.build()
	end,
})

registerProp({
	id = "OfflineHourglass",
	displayName = "Offline Earnings Hourglass",
	subtitle = "Harbor Shop Offline Cap Prop",
	accentColor = Color3.fromRGB(246, 194, 72),
	build = function(_originCF: CFrame, _forPreview: boolean): Model
		return OfflineHourglassModel.build()
	end,
})

-- Bait & Elixir Stalls (Trading Island & Messina)
for _, store in ipairs(BaitConfig.Stores) do
	registerProp({
		id = "BaitStall_" .. store.id,
		displayName = store.displayName,
		subtitle = "Physical Island Bait & Elixir Stall",
		accentColor = if store.theme == "Messina" then Color3.fromRGB(224, 96, 72) else Color3.fromRGB(242, 184, 58),
		build = function(originCF: CFrame, _forPreview: boolean): Model
			local res = BaitPotionStallModel.build({
				id = store.id,
				signTitle = store.signTitle,
				signSubtitle = store.signSubtitle,
				theme = store.theme,
				originCF = originCF,
			})
			return res.model
		end,
	})
end

-- Title Crests (all 6)
for _, titleDef in ipairs(TitlesConfig.List) do
	registerProp({
		id = "TitleCrest_" .. titleDef.id,
		displayName = "Crest: " .. titleDef.displayName,
		subtitle = "3D Prestige Title Crest",
		accentColor = titleDef.color,
		build = function(_originCF: CFrame, _forPreview: boolean): Model
			return TitleCrestModel.buildPreview(titleDef.id)
		end,
	})
end

-- Station, Quest & Leaderboard Dioramas
for _, stId in ipairs({ "MyPlot", "HarborPlaza" }) do
	registerProp({
		id = "StationDiorama_" .. stId,
		displayName = "Diorama: " .. stId,
		subtitle = "3D Travel Station Diorama",
		accentColor = Color3.fromRGB(82, 198, 255),
		build = function(_originCF: CFrame, _forPreview: boolean): Model
			local m = StationDioramaModel.build(stId)
			return m
		end,
	})
end

for _, qId in ipairs({ "MessinaCompany", "CoralBayChapter", "DailyPier", "BountyHabitat" }) do
	registerProp({
		id = "QuestDiorama_" .. qId,
		displayName = "Quest Diorama: " .. qId,
		subtitle = "3D Missions & Quests Plinth",
		accentColor = Color3.fromRGB(246, 188, 68),
		build = function(_originCF: CFrame, _forPreview: boolean): Model
			local m = QuestDioramaModel.build(qId)
			return m
		end,
	})
end

registerProp({
	id = "ChampionsPodium",
	displayName = "Champions Podium",
	subtitle = "Leaderboard Victory Stage",
	accentColor = Color3.fromRGB(255, 212, 62),
	build = function(_originCF: CFrame, _forPreview: boolean): Model
		local m = ChampionsPodiumModel.build("TotalEarned")
		return m
	end,
})

-- Labyrinth / Maze Props
registerProp({
	id = "Maze_VolcanoConduitCore",
	displayName = "Volcano Conduit Core",
	subtitle = "Stromboli Maze Centerpiece",
	accentColor = Color3.fromRGB(255, 112, 42),
	build = function(originCF: CFrame, _forPreview: boolean): Model
		return MazeProps.buildVolcanoConduitCore(originCF)
	end,
})

registerProp({
	id = "Maze_SkullGhost",
	displayName = "Maze Skull Ghost",
	subtitle = "Worthiness Gate Spectral Guardian",
	accentColor = Color3.fromRGB(168, 244, 255),
	build = function(_originCF: CFrame, _forPreview: boolean): Model
		return MazeProps.buildSkullGhostModel()
	end,
})

registerProp({
	id = "Maze_VolcanoVaultChest",
	displayName = "Volcano Obsidian Vault Chest",
	subtitle = "Stromboli Maze Vault Reward Chest",
	accentColor = Color3.fromRGB(255, 134, 48),
	build = function(originCF: CFrame, _forPreview: boolean): Model
		return MazeProps.buildMazeVaultChest(originCF, "Volcano")
	end,
})

registerProp({
	id = "Maze_MountainVaultChest",
	displayName = "Mountain Relic Vault Chest",
	subtitle = "Capo Peloro Maze Vault Reward Chest",
	accentColor = Color3.fromRGB(72, 224, 255),
	build = function(originCF: CFrame, _forPreview: boolean): Model
		return MazeProps.buildMazeVaultChest(originCF, "Mountain")
	end,
})

registerProp({
	id = "Maze_ReturnWaystone",
	displayName = "Ancient Return Waystone",
	subtitle = "Labyrinth Teleport Obelisk",
	accentColor = Color3.fromRGB(98, 224, 255),
	build = function(originCF: CFrame, _forPreview: boolean): Model
		return MazeProps.buildMazeReturnWaystone(originCF, "Mountain")
	end,
})

registerProp({
	id = "Maze_SeaCrystalLantern",
	displayName = "Sea-Crystal Maze Lantern",
	subtitle = "Mountain Labyrinth Trail Lamp",
	accentColor = Color3.fromRGB(82, 238, 255),
	build = function(originCF: CFrame, _forPreview: boolean): Model
		return MazeProps.buildSeaCrystalLantern(originCF, true)
	end,
})

registerProp({
	id = "Maze_RollingBoulder",
	displayName = "Limestone Rolling Boulder",
	subtitle = "Mountain Labyrinth Trap",
	accentColor = Color3.fromRGB(196, 188, 174),
	build = function(originCF: CFrame, _forPreview: boolean): Model
		return MazeProps.buildRollingBoulder(originCF, 7.5)
	end,
})

-- =============================================================================
-- PUBLIC LISTERS
-- =============================================================================

function AdminCatalog.getModels(category: ModelCategory?): { ModelEntry }
	local out: { ModelEntry } = {}

	local function want(cat: ModelCategory): boolean
		return category == nil or category == cat
	end

	if want("Fish") then
		for _, f in ipairs(FishConfig.List) do
			local rInfo = RarityConfig.Tiers[f.rarity]
			local col = if rInfo then rInfo.color else Color3.fromRGB(96, 208, 255)
			table.insert(out, {
				category = "Fish",
				id = f.id,
				displayName = f.displayName,
				subtitle = string.format("%s • %s • $%d", f.rarity, f.zone, f.baseValue),
				accentColor = col,
				searchText = string.lower(f.id .. " " .. f.displayName .. " " .. f.rarity .. " " .. f.zone .. " fish"),
				extra = { rarity = f.rarity, zone = f.zone, baseValue = f.baseValue },
			})
		end
	end

	if want("Sharks") then
		for _, spId in ipairs(SharkModelBuilder.listSpecies()) do
			local meta = SharkModelBuilder.getMetadata(spId)
			table.insert(out, {
				category = "Sharks",
				id = spId,
				displayName = meta.displayName,
				subtitle = "Ocean Predator Shark",
				accentColor = meta.wakeColorB,
				searchText = string.lower(spId .. " " .. meta.displayName .. " shark predator"),
			})
		end
	end

	if want("Rods") then
		for _, rod in ipairs(RodsConfig.List) do
			local col = rod.color or Color3.fromRGB(246, 198, 68)
			local tag = if (rod :: any).mazeRewardOnly
				then "Secret Maze Mythic Rod"
				elseif (rod :: any).beggarShopOnly then "Trading Island Secret Rod"
				elseif (rod :: any).indexRewardOnly then "Index Exclusive Rod"
				else string.format("Luck %.2f • $%d", rod.luck, rod.price)
			table.insert(out, {
				category = "Rods",
				id = rod.id,
				displayName = rod.displayName,
				subtitle = tag,
				accentColor = col,
				searchText = string.lower(rod.id .. " " .. rod.displayName .. " rod"),
			})
		end
	end

	if want("Boats") then
		for _, boat in ipairs(BoatsConfig.List) do
			table.insert(out, {
				category = "Boats",
				id = boat.id,
				displayName = boat.displayName,
				subtitle = string.format("Speed %d • %d Seats • +%d Bag", boat.speed, boat.seats or 1, boat.coolerBonus or 0),
				accentColor = boat.color or Color3.fromRGB(82, 196, 255),
				searchText = string.lower(boat.id .. " " .. boat.displayName .. " boat ship"),
			})
		end
	end

	if want("Stalls") then
		local maxLvl = MarketStallBuilder.MaxLevel or 10
		local levels = HarborConfig.Customers and HarborConfig.Customers.levels or {}
		for lvl = 1, maxLvl do
			local spec = levels[lvl]
			local name = if spec and spec.stallName then spec.stallName else ("Market Stall Lv." .. tostring(lvl))
			local cap = if spec then (spec.stockCapacity or 0) else 0
			table.insert(out, {
				category = "Stalls",
				id = tostring(lvl),
				displayName = string.format("Lv.%d • %s", lvl, name),
				subtitle = string.format("Stock Cap %d • Walkable Plot Stall", cap),
				accentColor = if lvl >= 9 then Color3.fromRGB(96, 238, 255) elseif lvl >= 6 then Color3.fromRGB(246, 198, 68) else Color3.fromRGB(224, 146, 78),
				searchText = string.lower("stall lv" .. tostring(lvl) .. " level " .. tostring(lvl) .. " " .. name),
				extra = { level = lvl },
			})
		end
	end

	if want("Items") then
		for _, item in ipairs(ItemsConfig.List) do
			table.insert(out, {
				category = "Items",
				id = item.id,
				displayName = item.displayName,
				subtitle = item.category,
				accentColor = item.accentColor,
				searchText = string.lower(item.id .. " " .. item.displayName .. " " .. item.category .. " item"),
			})
		end
	end

	if want("Props") then
		for _, prop in ipairs(PROP_DEFS) do
			table.insert(out, {
				category = "Props",
				id = prop.id,
				displayName = prop.displayName,
				subtitle = prop.subtitle,
				accentColor = prop.accentColor,
				searchText = string.lower(prop.id .. " " .. prop.displayName .. " " .. prop.subtitle .. " prop"),
			})
		end
	end

	if want("HudIcons") then
		for _, iconId in ipairs(HudIconBuilder.getAllIds()) do
			table.insert(out, {
				category = "HudIcons",
				id = iconId,
				displayName = iconId,
				subtitle = "3D MagicaVoxel HUD Icon",
				accentColor = Color3.fromRGB(238, 194, 82),
				searchText = string.lower(iconId .. " icon hud 3d"),
			})
		end
	end

	return out
end

function AdminCatalog.getBuyables(subTab: BuyableSubTab?): { BuyableEntry }
	local out: { BuyableEntry } = {}
	local function want(tab: BuyableSubTab): boolean
		return subTab == nil or subTab == tab
	end

	if want("Rods") then
		for _, rod in ipairs(RodsConfig.List) do
			local tag = if (rod :: any).mazeRewardOnly
				then "Secret Maze Vault Exclusive"
				elseif (rod :: any).beggarShopOnly then "Trading Island Hermit Exclusive"
				elseif (rod :: any).indexRewardOnly then "Index Milestone Exclusive"
				else string.format("$%d • Luck %.2f", rod.price, rod.luck)
			table.insert(out, {
				subTab = "Rods",
				id = rod.id,
				displayName = rod.displayName,
				subtitle = tag,
				description = rod.description or "Fishing rod",
				accentColor = rod.color or Color3.fromRGB(246, 198, 68),
				previewSpec = { kind = "Rod", id = rod.id, level = 5 },
				pedestalStyle = "Stone",
				searchText = string.lower(rod.id .. " " .. rod.displayName .. " rod"),
				meta = { order = rod.order, luck = rod.luck, price = rod.price },
			})
		end
	end

	if want("Boats") then
		for _, boat in ipairs(BoatsConfig.List) do
			table.insert(out, {
				subTab = "Boats",
				id = boat.id,
				displayName = boat.displayName,
				subtitle = string.format("Speed %d • %d Seats • +%d Cooler", boat.speed, boat.seats or 1, boat.coolerBonus or 0),
				description = boat.description or "Harbor vessel",
				accentColor = boat.color or Color3.fromRGB(82, 196, 255),
				previewSpec = { kind = "Boat", id = boat.id },
				pedestalStyle = "Water",
				searchText = string.lower(boat.id .. " " .. boat.displayName .. " boat"),
				meta = { speed = boat.speed, price = boat.price, pearlCost = boat.pearlCost or 0 },
			})
		end
	end

	if want("Bags") then
		for _, bag in ipairs(BagsConfig.List) do
			table.insert(out, {
				subTab = "Bags",
				id = bag.id,
				displayName = bag.displayName,
				subtitle = string.format("Capacity %d • $%d", bag.capacity, bag.price),
				description = bag.description or "Inventory fish bag",
				accentColor = Color3.fromRGB(218, 162, 86),
				previewSpec = { kind = "Bag", id = bag.id },
				pedestalStyle = "Stone",
				searchText = string.lower(bag.id .. " " .. bag.displayName .. " bag"),
				meta = { capacity = bag.capacity, price = bag.price },
			})
		end
	end

	if want("Nets") then
		for _, net in ipairs(NetsConfig.List) do
			table.insert(out, {
				subTab = "Nets",
				id = net.id,
				displayName = net.displayName,
				subtitle = string.format("Scoop Lv.1-5 • Fixed %dh Cap • $%d", net.capHours or 4, net.price),
				description = net.description or "Passive pier trawl net",
				accentColor = Color3.fromRGB(96, 224, 174),
				previewSpec = { kind = "Net", id = net.id },
				pedestalStyle = "Water",
				searchText = string.lower(net.id .. " " .. net.displayName .. " net trawl"),
				meta = { isNet = true },
			})
		end
		for _, hrs in ipairs({ 2, 3, 4 }) do
			table.insert(out, {
				subTab = "Nets",
				id = "OfflineCap_" .. tostring(hrs),
				displayName = string.format("Offline Earnings Cap: %dh", hrs),
				subtitle = "Harbor Shop Offline Cap Tier",
				description = string.format("Sets offline auto-rod & net earnings cap to %d hours.", hrs),
				accentColor = Color3.fromRGB(246, 198, 72),
				previewSpec = { kind = "OfflineCap", id = tostring(hrs) },
				pedestalStyle = "Stone",
				searchText = string.lower("offline cap " .. tostring(hrs) .. "h hours"),
				meta = { isOfflineCap = true, hours = hrs },
			})
		end
	end

	if want("Items") then
		for _, item in ipairs(ItemsConfig.List) do
			table.insert(out, {
				subTab = "Items",
				id = item.id,
				displayName = item.displayName,
				subtitle = item.category .. " • " .. item.rarity,
				description = item.description,
				accentColor = item.accentColor,
				previewSpec = { kind = "Item", id = item.id },
				pedestalStyle = "Stone",
				searchText = string.lower(item.id .. " " .. item.displayName .. " " .. item.category),
			})
		end
	end

	if want("Bait") then
		for _, bait in ipairs(BaitConfig.List) do
			table.insert(out, {
				subTab = "Bait",
				id = bait.id,
				displayName = bait.displayName,
				subtitle = string.format("+%.2f Luck • %.2fx Mut • %s", bait.luckBonus, bait.mutationMultiplier, bait.exclusiveLabel or "All Bait Shops"),
				description = bait.description,
				accentColor = bait.color,
				previewSpec = { kind = "Bait", id = bait.id },
				pedestalStyle = "Stone",
				searchText = string.lower(bait.id .. " " .. bait.displayName .. " bait lure"),
			})
		end
	end

	if want("Potions") then
		for _, pot in ipairs(DailyRewardsConfig.Potions) do
			table.insert(out, {
				subTab = "Potions",
				id = pot.id,
				displayName = pot.displayName,
				subtitle = string.format("%s • %dm • %s", pot.shortLabel, math.floor(pot.durationSeconds / 60), pot.exclusiveLabel or "All Shops"),
				description = pot.description,
				accentColor = pot.color,
				previewSpec = { kind = "Potion", id = pot.id },
				pedestalStyle = "Stone",
				searchText = string.lower(pot.id .. " " .. pot.displayName .. " potion elixir luck"),
			})
		end
	end

	if want("Passes") then
		table.insert(out, {
			subTab = "Passes",
			id = "ExtraCounterSlot",
			displayName = "Extra Counter Slot Pass",
			subtitle = "Session Game Pass • +1 Market Counter Slot",
			description = "Toggles the Extra Counter Slot pass for this session on the target player.",
			accentColor = Color3.fromRGB(255, 212, 62),
			previewSpec = { kind = "VIP", id = "ExtraCounterSlot" },
			pedestalStyle = "Stone",
			searchText = "extra counter slot pass market",
			meta = { passKind = "Toggle", passKey = "ExtraCounterSlot" },
		})
		table.insert(out, {
			subTab = "Passes",
			id = "DoubleCashPass",
			displayName = "Permanent 2x Cash Pass",
			subtitle = string.format("Session Game Pass (%d R$) • 2x Fish Sales", MonetizationConfig.DoubleCashRobuxDisplay),
			description = "Toggles the Permanent 2x Cash pass for this session on the target player.",
			accentColor = Color3.fromRGB(72, 232, 134),
			previewSpec = { kind = "DoubleCash", id = "DoubleCashPermanent" },
			pedestalStyle = "Stone",
			searchText = "double cash 2x pass money",
			meta = { passKind = "Toggle", passKey = "DoubleCash" },
		})
		table.insert(out, {
			subTab = "Passes",
			id = "DoubleXpPass",
			displayName = "Permanent 2x EXP Pass",
			subtitle = string.format("Session Game Pass (%d R$) • 2x XP", MonetizationConfig.DoubleXpRobuxDisplay),
			description = "Toggles the Permanent 2x EXP pass for this session on the target player.",
			accentColor = Color3.fromRGB(178, 96, 255),
			previewSpec = { kind = "DoubleXp", id = "DoubleXpPermanent" },
			pedestalStyle = "Stone",
			searchText = "double xp exp 2x pass level",
			meta = { passKind = "Toggle", passKey = "DoubleXp" },
		})
		table.insert(out, {
			subTab = "Passes",
			id = "AutoCollect12h",
			displayName = "Auto-Idle Boost (+12h)",
			subtitle = "Quartermaster Timed Boost (Auto-Collect + Auto-Stock)",
			description = "Grants up to 12 hours of active in-game Auto-Idle immediately (bypasses daily cap).",
			accentColor = Color3.fromRGB(82, 224, 255),
			previewSpec = { kind = "AutoCollect", id = "AutoCollect12h" },
			pedestalStyle = "Stone",
			searchText = "auto collect idle 12h boost",
			meta = { passKind = "Boost", boostKey = "AutoCollect", hours = 12 },
		})
		table.insert(out, {
			subTab = "Passes",
			id = "DoubleCash1h",
			displayName = "Timed 2x Cash (+1h)",
			subtitle = "Quartermaster Timed Boost",
			description = "Grants 1 hour of timed 2x Cash boost immediately (bypasses daily cap).",
			accentColor = Color3.fromRGB(82, 236, 138),
			previewSpec = { kind = "DoubleCash", id = "DoubleCash1h" },
			pedestalStyle = "Stone",
			searchText = "timed double cash 1h boost",
			meta = { passKind = "Boost", boostKey = "DoubleCash", hours = 1 },
		})
		table.insert(out, {
			subTab = "Passes",
			id = "CallVipBuyer",
			displayName = "Summon VIP Buyer Now",
			subtitle = "Instant Guaranteed VIP (+25% tip, ignores cooldown)",
			description = "Immediately summons a guaranteed VIP customer to the target player's Market Stall (requires >=1 stocked fish).",
			accentColor = Color3.fromRGB(255, 204, 52),
			previewSpec = { kind = "VIP", id = "CallVip" },
			pedestalStyle = "Stone",
			searchText = "vip buyer summon customer",
			meta = { passKind = "Vip" },
		})
		table.insert(out, {
			subTab = "Passes",
			id = "ResetDailyBoostCaps",
			displayName = "Reset Daily Boost Caps",
			subtitle = "Clears Quartermaster 1/day lockouts",
			description = "Clears dailyBoostPurchaseDays so Quartermaster daily Cash+Pearl boosts can be re-tested.",
			accentColor = Color3.fromRGB(242, 168, 72),
			previewSpec = { kind = "OfflineCap", id = "Reset" },
			pedestalStyle = "Stone",
			searchText = "reset daily boost caps quartermaster",
			meta = { passKind = "ResetCaps" },
		})
	end

	if want("Titles") then
		for _, titleDef in ipairs(TitlesConfig.List) do
			table.insert(out, {
				subTab = "Titles",
				id = titleDef.id,
				displayName = titleDef.displayName,
				subtitle = "Prestige Overhead Title + 3D VFX",
				description = titleDef.requirementText,
				accentColor = titleDef.color,
				previewSpec = { kind = "Title", id = titleDef.id },
				pedestalStyle = "Stone",
				searchText = string.lower(titleDef.id .. " " .. titleDef.displayName .. " title"),
			})
		end
	end

	return out
end

-- =============================================================================
-- UNIFIED 3D MODEL BUILDER (Used by Client 360° Preview & Server World Spawner)
-- =============================================================================

function AdminCatalog.buildModel(category: ModelCategory, id: string, opts: BuildModelOptions?): (Model?, Vector3, number, string?)
	local options = opts or {}
	local forPreview = options.forPreview == true
	local scale = math.clamp(tonumber(options.scale) or 1.0, 0.25, 4.0)
	local originCF = CFrame.new(0, 0, 0)

	if category == "Fish" then
		local fishDef = FishConfig.ById[id]
		if not fishDef then
			return nil, Vector3.new(1, 0, 0), 1.2, "Unknown fish: " .. tostring(id)
		end
		local mutId: string? = if type(options.mutationId) == "string" and MutationsConfig.ById[options.mutationId]
			then options.mutationId
			else nil
		local m = BrickFishBuilder.build(id, scale, mutId)
		return m, Vector3.new(0.72, 0.26, -0.64).Unit, 1.18, nil

	elseif category == "Sharks" then
		local m = SharkModelBuilder.build(id, scale)
		return m, Vector3.new(0.74, 0.30, -0.60).Unit, 1.22, nil

	elseif category == "Rods" then
		if not RodsConfig.ById[id] then
			return nil, Vector3.new(1, 0, 0), 1.2, "Unknown rod: " .. tostring(id)
		end
		local lvl = math.clamp(math.floor(tonumber(options.rodLevel) or 5), 1, 5)
		local m = RodModelBuilder.buildShowcaseModel(id, lvl, true)
		if forPreview then
			m:PivotTo(m:GetPivot() * CFrame.Angles(math.rad(-32), 0, 0))
		end
		return m, Vector3.new(0.84, 0.26, -0.48).Unit, 0.98, nil

	elseif category == "Boats" then
		if not BoatsConfig.ById[id] then
			return nil, Vector3.new(1, 0, 0), 1.2, "Unknown boat: " .. tostring(id)
		end
		if forPreview then
			local m, dir, dist = ShopPreviewBuilder.build({ kind = "Boat", id = id })
			return m, dir, dist, nil
		end
		local m = BoatBuilder.build(id, originCF)
		return m, Vector3.new(0.76, 0.46, -0.62).Unit, 1.24, nil

	elseif category == "Stalls" then
		local maxLvl = MarketStallBuilder.MaxLevel or 10
		local lvl = math.clamp(math.floor(tonumber(id) or 1), 1, maxLvl)
		if forPreview then
			local m, dir, dist = ShopPreviewBuilder.build({ kind = "Stall", id = tostring(lvl) })
			return m, dir, dist, nil
		end
		local m = MarketStallBuilder.build(lvl, originCF)
		return m, Vector3.new(0.56, 0.38, -0.74).Unit, 1.28, nil

	elseif category == "Items" then
		if not ItemsConfig.ById[id] then
			return nil, Vector3.new(1, 0, 0), 1.2, "Unknown item: " .. tostring(id)
		end
		local m = ItemModelBuilder.buildShowcaseModel(id)
		return m, Vector3.new(0.68, 0.28, -0.68).Unit, 1.12, nil

	elseif category == "Props" then
		local prop = PROP_BY_ID[id]
		if not prop then
			return nil, Vector3.new(1, 0, 0), 1.2, "Unknown prop: " .. tostring(id)
		end
		local m = prop.build(originCF, forPreview)
		return m, Vector3.new(0.60, 0.38, -0.72).Unit, 1.22, nil

	elseif category == "HudIcons" then
		local m, dir, zoom = HudIconBuilder.build(id)
		return m, dir, zoom, nil
	end

	return nil, Vector3.new(0.6, 0.35, -0.7).Unit, 1.2, "Unsupported model category: " .. tostring(category)
end

function AdminCatalog.getPropIds(): { string }
	local ids: { string } = {}
	for _, p in ipairs(PROP_DEFS) do
		table.insert(ids, p.id)
	end
	return ids
end

function AdminCatalog.getBadges(): { { id: string, displayName: string } }
	local out: { { id: string, displayName: string } } = {}
	for _, info in ipairs(BadgesConfig.List) do
		table.insert(out, { id = info.id, displayName = info.title })
	end
	return out
end

return AdminCatalog
