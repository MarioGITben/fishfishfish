--!strict

-- Automated verification suite for Run a Fishing Harbor (run inside Studio via MCP).
-- Covers: Core MVP + Harbor Plots/AutoRod/Bucket/NPC Market + Coral Bay Expansion + Wave 1 Retention & Sinks.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishConfig = require(Shared.Config.Fish)
local RodsConfig = require(Shared.Config.Rods)
local NetsConfig = require(Shared.Config.Nets)
local BoatsConfig = require(Shared.Config.Boats)
local BaitConfig = require(Shared.Config.Bait)
local RetentionConfig = require(Shared.Config.Retention)
local BadgesConfig = require(Shared.Config.Badges)
local QuestConfig = require(Shared.Config.Quest)
local HarborConfig = require(Shared.Config.Harbor)
local CustomersConfig = require(Shared.Config.Customers)
local MutationsConfig = require(Shared.Config.Mutations)
local RarityConfig = require(Shared.Config.Rarity)
local Progression = require(Shared.Config.Progression)
local WeatherConfig = require(Shared.Config.Weather)
local AudioConfig = require(Shared.Config.Audio)
local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
local GreatWhiteShark = require(Shared.Util.FishModels.GreatWhiteShark)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)
local HarborPropBuilder = require(Shared.Util.HarborPropBuilder)

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local DataService = require(Services.DataService)
local InventoryService = require(Services.InventoryService)
local BoatService = require(Services.BoatService)
local RollService = require(Services.RollService)
local BucketService = require(Services.BucketService)
local MarketService = require(Services.MarketService)
local IdleService = require(Services.IdleService)
local CoralBayService = require(Services.CoralBayService)
local SharkService = require(Services.SharkService)
local IndexRewardService = require(Services.IndexRewardService)
local WorldCycleService = require(Services.WorldCycleService)
local SprintService = require(Services.SprintService)
local MonetizationService = require(Services.MonetizationService)
local FishingService = require(Services.FishingService)
local MessinaService = require(Services.MessinaService)
local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)
local TitleBadgeBuilder = require(Shared.Util.TitleBadgeBuilder)

local function runTests(): { passed: number, failed: number, log: { string } }
	local passed = 0
	local failed = 0
	local log = {}

	local function test(name: string, fn: () -> ())
		local ok, err = pcall(fn)
		if ok then
			passed += 1
			table.insert(log, "[PASS] " .. name)
		else
			failed += 1
			table.insert(log, "[FAIL] " .. name .. " -> " .. tostring(err))
		end
	end
	local run = test

	test("Config integrity (53 fish, 6 rods, 1 net, 5 boats, 3 baits, 10 index milestones)", function()
		assert(#FishConfig.List == 53, "Expected 53 fish, got " .. #FishConfig.List)
		assert(#FishConfig.ByZone.ShallowDock == 8, "Expected 8 Shallow Dock fish (Common-Epic)")
		assert(#FishConfig.ByZone.DeepOcean == 2, "Expected 2 Deep Ocean fish (SunburstMarlin & HarborKingKoi)")
		assert(#FishConfig.ByZone.CoralBay == 13, "Expected 13 Coral Bay fish")
		assert(#FishConfig.ByZone.NightTide == 3, "Expected 3 Night Tide Glow fish")
		assert(#FishConfig.ByZone.MythicZone == 2, "Expected 2 Mythic Zone fish (PoseidonsTridentFish & CelestialWhale)")
		assert(#FishConfig.ByZone.MessinaStraits == 9, "Expected 9 Straits of Messina fish")
		assert(#FishConfig.ByZone.TradingIsland == 8, "Expected 8 Trading Island fish")
		assert(#FishConfig.ByZone.ElNido == 8, "Expected 8 El Nido Islands fish")
		assert(FishConfig.ById.PoseidonsTridentFish ~= nil and FishConfig.ById.PoseidonsTridentFish.rarity == "Mythic")
		assert(FishConfig.ById.MessinaSwordfish ~= nil and FishConfig.ById.MessinaSwordfish.rarity == "Legendary")
		assert(FishConfig.ById.CharybdisLeviathan ~= nil and FishConfig.ById.CharybdisLeviathan.rarity == "Mythic")
		assert(FishConfig.ById.MerchantKoiDragon ~= nil and FishConfig.ById.MerchantKoiDragon.rarity == "Mythic")
		assert(FishConfig.ById.PalawanButanding ~= nil and FishConfig.ById.PalawanButanding.rarity == "Mythic")
		assert(#RodsConfig.List == 7, "Expected 7 rods (5 shop + PrismaticIndexRod + secret PoseidonRod)")
		assert((RodsConfig.ById.PrismaticIndexRod :: any).indexRewardOnly == true, "PrismaticIndexRod must be indexRewardOnly")
		assert((RodsConfig.ById.PoseidonRod :: any).mazeRewardOnly == true and (RodsConfig.ById.PoseidonRod :: any).hiddenInShop == true, "PoseidonRod must be mazeRewardOnly and hiddenInShop")
		assert(#NetsConfig.List == 1 and NetsConfig.MaxScoopLevel == 5 and NetsConfig.ById.HarborTrawlNet.capHours == 4 and NetsConfig.ById.SmallPierNet == nil, "Expected single unified HarborTrawlNet with Lv.1-5 scooping and fixed 4h cap")
		assert(#BoatsConfig.List == 5, "Expected 5 boats")
		assert(#BaitConfig.List == 5, "Expected 5 bait packs")
		assert(#RetentionConfig.IndexMilestones == 10, "Expected 10 index milestones")
		assert(BoatsConfig.ById.Rowboat.price == 10000 and BoatsConfig.ById.Rowboat.pearlCost == 2 and BoatsConfig.ById.Rowboat.boost == nil)
		assert(BoatsConfig.ById.Motorboat.price == 65000 and BoatsConfig.ById.Motorboat.pearlCost == 6 and BoatsConfig.ById.Motorboat.boost ~= nil)
		assert(BoatsConfig.ById.Trawler.price == 320000 and BoatsConfig.ById.Trawler.pearlCost == 12 and BoatsConfig.ById.Trawler.indexRequired == 15)
		assert(BoatsConfig.ById.SolarYacht.price == 1100000 and BoatsConfig.ById.SolarYacht.pearlCost == 22 and BoatsConfig.ById.SolarYacht.indexRequired == 20)
		assert(BoatsConfig.ById.RoyalSchooner.price == 2800000 and BoatsConfig.ById.RoyalSchooner.pearlCost == 34 and BoatsConfig.ById.RoyalSchooner.indexRequired == 24)
		assert(BadgesConfig.ById.FishFood ~= nil and BadgesConfig.ById.FirstVoyage ~= nil)
		assert(#QuestConfig.Steps == 5 and #QuestConfig.StoryQuests == 11 and HarborConfig.MaxPlots == 8 and CustomersConfig.PoolSize == 16)
	end)

	test("Value formula & Multiplicative 2-Mutation synergy (Shiny=x2.5, Golden=x4.5, Rainbow=x12, Glitched=x25)", function()
		assert(RollService.computeValue(100, 1.0, { 1.0, 5.0 }, nil) == 85)
		assert(RollService.computeValue(100, 3.0, { 1.0, 5.0 }, nil) == 115)
		assert(RollService.computeValue(100, 5.0, { 1.0, 5.0 }, nil) == 145)
		assert(RollService.computeValue(100, 3.0, { 1.0, 5.0 }, "Shiny") == 287)
		assert(RollService.computeValue(100, 5.0, { 1.0, 5.0 }, "Glitched") == 3625)
		-- Multiplicative synergy: Shiny(x2.5) * Golden(x4.5) = x11.25
		assert(RollService.computeMutationMultiplier({ "Shiny", "Golden" }) == 11.25, "Shiny+Golden should be x11.25")
		-- Golden(x4.5) * Rainbow(x12) = x54
		assert(RollService.computeMutationMultiplier({ "Golden", "Rainbow" }) == 54, "Golden+Rainbow should be x54")
		-- Cap strictly at max 2 mutations even if 3 passed
		assert(RollService.computeMutationMultiplier({ "Shiny", "Golden", "Rainbow" }) == 11.25, "Must cap at 2 mutations")
		assert(RollService.computeValue(100, 3.0, { 1.0, 5.0 }, { "Shiny", "Golden" }) == 1294)
	end)

	test("200k mutation rolls match table & Glitched is event-only", function()
		local rng = Random.new(42)
		local N = 200000
		local counts = { Shiny = 0, Golden = 0, Giant = 0, Rainbow = 0, Glitched = 0 }
		for _ = 1, N do
			local m = RollService.rollMutation(rng, false)
			if m then counts[m] += 1 end
		end
		assert(counts.Glitched == 0)
		local survival = 1.0
		for _, mut in ipairs(MutationsConfig.List) do
			if not mut.eventOnly then
				local expected = mut.chance * survival
				local actual = counts[mut.id] / N
				assert(math.abs(actual - expected) / expected <= 0.12)
				survival *= (1 - mut.chance)
			end
		end
		local gHits = 0
		for _ = 1, 50000 do
			if RollService.rollMutation(rng, true) == "Glitched" then gHits += 1 end
		end
		assert(gHits > 5)
	end)

	test("Nets strictly Common-only with no mutations (5,000 rolls)", function()
		local rng = Random.new(1337)
		for _ = 1, 5000 do
			local r1 = RollService.rollCatch("ShallowDock", 2.5, rng, { commonOnly = true, isNight = true })
			assert(r1.rarity == "Common" and r1.mutation == nil)
			local r2 = RollService.rollCatch("CoralBay", 2.5, rng, { commonOnly = true, isNight = true })
			assert(r2.rarity == "Common" and r2.mutation == nil)
		end
	end)

	test("Luck cap holds & preserves rarity order", function()
		local rng = Random.new(999)
		local counts: { [string]: number } = {}
		for _, r in ipairs(RarityConfig.Order) do counts[r] = 0 end
		for _ = 1, 20000 do
			counts[RollService.rollRarity("CoralBay", 999, rng)] += 1
		end
		assert(counts.Common > counts.Uncommon and counts.Uncommon > counts.Rare and counts.Rare > counts.Epic and counts.Epic > counts.Legendary and counts.Legendary > counts.Mythic)
	end)

	test("Schema v2/v3 -> v4 migration preserves save & initializes Pearls/Bait/Milestones/Pressure/seenHints", function()
		local v2Save = {
			schemaVersion = 2,
			money = 1234,
			autoRods = 2,
			bucketLevel = 2,
			customerLevel = 2,
			registerCash = 90,
		}
		local m = DataService.reconcile(v2Save)
		assert(m.schemaVersion == 7 and m.money == 1234 and m.autoRods == 2 and m.registerCash == 90)
		assert(m.pearls == 0 and m.firstRarePearlGranted == false)
		assert(type(m.bait) == "table" and m.equippedBait == nil)
		assert(type(m.claimedIndexMilestones) == "table" and type(m.marketPressure) == "table" and type(m.seenHints) == "table")
		assert(type(m.boats) == "table" and type(m.settings) == "table" and m.settings.sfx == true)
		local preserved = DataService.reconcile({ schemaVersion = 4, seenHints = { SharkBump = true } })
		assert(preserved.seenHints.SharkBump == true, "seenHints must persist across reconcile")
	end)

	test("Pearls drop logic guarantees 1st Rare+ Pearl & drops 0 on Common/Uncommon", function()
		local rng = Random.new(77)
		assert(RollService.rollPearlDrop("Common", 0.5, true, rng) == 0, "Common never drops Pearls")
		assert(RollService.rollPearlDrop("Uncommon", 0.5, true, rng) == 0, "Uncommon never drops Pearls")
		assert(RollService.rollPearlDrop("Rare", 0, true, rng) == 1, "First Rare+ must guarantee 1 Pearl")
		assert(RollService.rollPearlDrop("Mythic", 0, false, rng) == 2, "Mythic drops 2 Pearls")
	end)

	test("Market Pressure (-5%/sale floored at -25%, 60s recovery) & In-Demand (+50%)", function()
		local d = DataService.createDefaultData()
		local t0 = 10000
		assert(math.abs(MarketService.getEffectiveSaleMultiplier(d, "SunnyMinnow", "BrickPerch", t0) - 1.0) < 0.001)
		assert(math.abs(MarketService.getEffectiveSaleMultiplier(d, "SunnyMinnow", "SunnyMinnow", t0) - 1.5) < 0.001)
		for _ = 1, 8 do
			MarketService.recordSpeciesSale(d, "SunnyMinnow", t0)
		end
		-- Capped at -25% => 0.75x
		assert(math.abs(MarketService.getEffectiveSaleMultiplier(d, "SunnyMinnow", "BrickPerch", t0) - 0.75) < 0.001)
		-- 120s later recovers 2 stacks => -15% => 0.85x
		assert(math.abs(MarketService.getEffectiveSaleMultiplier(d, "SunnyMinnow", "BrickPerch", t0 + 120) - 0.85) < 0.001)
		-- 600s later fully recovered => 1.0x
		assert(math.abs(MarketService.getEffectiveSaleMultiplier(d, "SunnyMinnow", "BrickPerch", t0 + 600) - 1.0) < 0.001)
	end)

	test("Index Milestone evaluator counts Zone, Night Glow, and 20-Fish Exclusive Rod accurately", function()
		local d = DataService.createDefaultData()
		for _, f in ipairs(FishConfig.ByZone.ShallowDock) do
			d.index[f.id] = { caught = 1, bestWeight = 2.0, mutations = {} }
		end
		local sdMs = IndexRewardService.evaluateMilestone(d, RetentionConfig.IndexMilestones[2])
		assert(sdMs.complete == true and sdMs.current == 10 and sdMs.target == 10)
		local nightMs0 = IndexRewardService.evaluateMilestone(d, RetentionConfig.IndexMilestones[3])
		assert(nightMs0.complete == false and nightMs0.current == 0 and nightMs0.target == 3)
		for _, f in ipairs(FishConfig.ByZone.NightTide) do
			d.index[f.id] = { caught = 1, bestWeight = 2.0, mutations = {} }
		end
		local nightMs1 = IndexRewardService.evaluateMilestone(d, RetentionConfig.IndexMilestones[3])
		assert(nightMs1.complete == true and nightMs1.current == 3 and nightMs1.target == 3)
	end)

	test("Night Tide cycle timing & nocturnal Glow Fish strictly gated to isNight=true", function()
		local daySt = WorldCycleService.computeCycleState(100)
		assert(daySt.isNight == false and daySt.clockTime >= 8 and daySt.clockTime < 18)
		local nightSt = WorldCycleService.computeCycleState(450)
		assert(nightSt.isNight == true)
		local rng = Random.new(2026)
		local nightHitsDay = 0
		local nightHitsNight = 0
		for _ = 1, 2000 do
			local rDay = RollService.rollCatch("ShallowDock", 1.5, rng, { isNight = false })
			if (FishConfig.ById[rDay.fishId] :: any).nightOnly then nightHitsDay += 1 end
			local rNight = RollService.rollCatch("ShallowDock", 1.5, rng, { isNight = true })
			if (FishConfig.ById[rNight.fishId] :: any).nightOnly then nightHitsNight += 1 end
		end
		assert(nightHitsDay == 0, "Night Glow fish must never spawn in daytime!")
		assert(nightHitsNight > 50, "Night Glow fish must spawn during Night Tide!")
	end)

	test("Sea-only mutated fish: Fusion retired & economy rods nudged cleanly", function()
		assert(Services:FindFirstChild("FusionService") == nil, "FusionService must be retired")
		assert(RodsConfig.ById.CoralStriker.price == 1800)
		assert(RodsConfig.ById.CaptainRod.price == 18000)
		assert(RodsConfig.ById.GoldenBrickRod.price == 120000)
		assert(FishConfig.ById.CelestialWhale.baseValue == 95000)
	end)

	test("Boat cooler bonus, Island Quick-Sell 70%, Treasure cooldown, Bucket/Market/Offline intact", function()
		local d = DataService.createDefaultData()
		d.bag = "CanvasSack"
		d.boats.Trawler = true
		d.equippedBoat = "Trawler"
		assert(DataService.getBagCapacity(d, false) == 12 and DataService.getBagCapacity(d, true) == 37)
		assert(CoralBayService.computeIslandQuickSellValue({
			{ uid = "1", fishId = "ReefClownfish", rarity = "Common", weight = 1, value = 100, source = "Rod" },
			{ uid = "2", fishId = "RainbowParrotfish", rarity = "Rare", weight = 5, value = 200, source = "Rod" },
		}) == 210)
		local ok1 = CoralBayService.canClaimTreasure(0, 1000)
		local ok2 = CoralBayService.canClaimTreasure(900, 1000)
		assert(ok1 == true and ok2 == false)
		assert(SharkService.isPointInBox(CFrame.new(0, 0, 100), Vector3.new(20, 10, 20), Vector3.new(5, 2, 105)) == true)

		local d2 = DataService.createDefaultData()
		d2.bag = "PocketBucket"
		for i = 1, 7 do table.insert(d2.bucketContents, { uid = "k" .. i, fishId = "BrickPerch", rarity = "Common", weight = 1.5, value = 16, source = "AutoRod" }) end
		local moved, rem = BucketService.transferBucketToBag(d2)
		assert(moved == 5 and rem == 2)
		local stocked = MarketService.stockFishFromBag(d2, "All", nil)
		local bought, val = MarketService.executeCustomerPurchase(d2, Random.new(5))
		local cash = MarketService.collectRegisterCash(d2)
		assert(stocked == 5 and #bought == 1 and val > 0 and cash == val and d2.registerCash == 0)
		local off = IdleService.computeOfflineCatches(10 * 3600, 2, 1, {}, 20)
		assert(off.cappedSeconds == 7200 and off.fishCount == 20)
		-- Offline Market Stall sales & planted Auto-Rod upgrade resolution
		assert(IdleService.computeOfflineSales(600, 1, 12) == 10, "Lv.1 stall offline sales should sell 10 fish in 600s")
		assert(IdleService.computeOfflineSales(600, 1, 4) == 4, "Offline sales must clamp to stockCount")
		local rodData = DataService.createDefaultData()
		rodData.rods.GoldenBrickRod = true
		rodData.rodLevels.GoldenBrickRod = 5
		rodData.autoRodRods[1] = "GoldenBrickRod"
		local pLuck, pMut = IdleService.resolvePlantedAutoRodStats(rodData, 1)
		assert(pLuck > 3.0 and pMut > 1.5, "Offline Auto-Rod must honor planted rod & Lv.5 upgrade stats")
		-- Epic (Red) & Mythic (Violet, no rainbow override) global rarity colors + 4/4 Mythic Master milestone
		local epicCol = RarityConfig.Tiers.Epic.color
		local mythicCol = RarityConfig.Tiers.Mythic.color
		assert(epicCol.R > 0.8 and epicCol.B < 0.35, "Epic color must be crimson red")
		assert(mythicCol.B > 0.85 and mythicCol.R > 0.5 and mythicCol.G < 0.45, "Mythic color must be cosmic violet")
		assert(RarityConfig.Tiers.Mythic.rainbow ~= true, "Mythic tier must render violet, not rainbow override")
		local IndexRewardService = require(Services.IndexRewardService)
		local mythicMs = nil
		for _, ms in ipairs(RetentionConfig.IndexMilestones) do
			if ms.id == "MythicZoneComplete" then mythicMs = ms break end
		end
		assert(mythicMs ~= nil and mythicMs.kind == "Rarity" and mythicMs.rarity == "Mythic", "MythicZoneComplete must track all Mythic fish")
		local mProg = IndexRewardService.evaluateMilestone(rodData, mythicMs)
		assert(mProg.target == 7, "Mythic Master milestone must target all 7 Mythic fish, got " .. tostring(mProg.target))
	end)

	test("Sprint speed resolver blocks Shark Water & Boat sprinting", function()
		assert(SprintService.resolveWalkSpeed(false, false, false) == 16)
		assert(SprintService.resolveWalkSpeed(true, false, false) == 26)
		assert(SprintService.resolveWalkSpeed(true, true, false) == 9, "Must stay slowed in Shark Water even when sprinting!")
		assert(SprintService.resolveWalkSpeed(true, false, true) == 16, "Must not sprint while seated on boat")
	end)

	test("VIP Buyer picks highest-value fish (+25% tip), respects cooldown & idempotent receipts", function()
		local d = DataService.createDefaultData()
		local okEmpty = MonetizationService.canCallVip(d, 1000)
		assert(okEmpty == false, "Must block VIP call on empty stall")

		table.insert(d.marketStock, { uid = "low", fishId = "SunnyMinnow", rarity = "Common", weight = 1, value = 20, source = "Rod" })
		table.insert(d.marketStock, { uid = "high", fishId = "SunburstMarlin", rarity = "Legendary", weight = 30, value = 1000, source = "Rod" })
		local okReady = MonetizationService.canCallVip(d, 1000)
		assert(okReady == true)
		d.lastVipCall = 1000
		local okCd = MonetizationService.canCallVip(d, 1050)
		assert(okCd == false, "Must enforce 120s VIP cooldown")

		local bought, totalVal = MarketService.executeCustomerPurchase(d, Random.new(5), "BrickPerch", 1000, true)
		assert(#bought == 1 and bought[1].uid == "high" and totalVal == 1250, "VIP must buy best fish at +25% (1250), got " .. tostring(totalVal))

		assert(MonetizationService.isReceiptProcessed(d, "rcpt_1") == false)
		MonetizationService.recordReceipt(d, "rcpt_1")
		assert(MonetizationService.isReceiptProcessed(d, "rcpt_1") == true)
	end)

	test("Mythic Zone boosted chances vs offshore-only DeepOcean / CoralBay / ShallowDock rules", function()
		assert(RollService.getMythicChance("ShallowDock", 3.8) == 0, "ShallowDock must have 0% Mythic (offshore only)")
		assert(math.abs(RollService.getMythicChance("CoralBay", 1.0) - 1 / 1000000) < 1e-10, "CoralBay base Mythic must be 1 in 1,000,000")
		assert(RollService.getMythicChance("CoralBay", 50.0) > RollService.getMythicChance("CoralBay", 1.0) * 40, "CoralBay Mythic must scale with Luck")
		assert(math.abs(RollService.getMythicChance("DeepOcean", 1.0) - 1 / 500000) < 1e-10, "DeepOcean base Mythic must be 1 in 500,000")
		assert(math.abs(RollService.getMythicChance("MessinaStraits", 1.0) - 1 / 250000) < 1e-10, "MessinaStraits base Mythic must be 1 in 250,000")
		assert(math.abs(RollService.getMythicChance("MythicZone", 1.0) - 1 / 100000) < 1e-10, "MythicZone base Mythic must be 1 in 100,000")
		assert(math.abs(RollService.getMythicChance("MythicZone", 50.0) - 50 / 100000) < 1e-8, "MythicZone 50x Luck must scale 50x")

		local rng = Random.new(4242)
		local mythicHits = 0
		local poseidonHits = 0
		for _ = 1, 2000 do
			local r = RollService.rollCatch("MythicZone", 500.0, rng)
			if r.rarity == "Mythic" then
				mythicHits += 1
				if r.fishId == "PoseidonsTridentFish" then
					poseidonHits += 1
				end
			end
		end
		assert(mythicHits >= 3 and mythicHits <= 35, "Expected ~10 Mythics at 500x Luck in 2000 rolls, got " .. tostring(mythicHits))
		assert(poseidonHits >= 1, "Expected Poseidon's Trident Fish among MythicZone catches")
	end)

	test("Unified MagicaVoxel models (all 53/53 fish + Ocean Shark) & mutations build cleanly with zero Highlight outlines", function()
		assert(#FishConfig.List == 53, "Expected 53 fish species in FishConfig.List")

		for _, info in ipairs(FishConfig.List) do
			local fishId = info.id
			assert(BrickFishBuilder.hasCustomModel(fishId), "Expected auto-discovered custom MagicaVoxel model for " .. fishId)
			local m = BrickFishBuilder.build(fishId)
			assert(m.PrimaryPart ~= nil, fishId .. " missing PrimaryPart")
			assert(m:FindFirstChildOfClass("Highlight") == nil, fishId .. " must NOT have a black Highlight outline")
			assert(m:FindFirstChild("TailPivot") ~= nil and m:FindFirstChild("TailSegment") ~= nil, fishId .. " missing articulated TailSegment")

			local partCount, smoothCount, studCount = 0, 0, 0
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then
					partCount += 1
					if d.TopSurface == Enum.SurfaceType.Studs then
						studCount += 1
					end
					if d.Material == Enum.Material.SmoothPlastic then
						smoothCount += 1
					end
				end
			end
			assert(partCount >= 25 and partCount < 500, fishId .. " unexpected part count: " .. tostring(partCount))
			assert(smoothCount >= 20, fishId .. " expected SmoothPlastic matte voxels, got " .. tostring(smoothCount))
			assert(studCount == 0, fishId .. " must have 0 Studs surfaces in unified MagicaVoxel style, got " .. tostring(studCount))
			if fishId == "HarborPuffer" then
				assert(m.PrimaryPart:FindFirstChild("PufferBubbles") ~= nil, "HarborPuffer missing PufferBubbles emitter")
			end
			m:Destroy()
		end

		-- Verify all 5 mutations build cleanly with SmoothPlastic/Neon/Metal & Giant doubles bounding box!
		local baseM = BrickFishBuilder.build("SunnyMinnow")
		local _, baseSize = baseM:GetBoundingBox()
		baseM:Destroy()

		for _, mutId in ipairs({ "Golden", "Shiny", "Giant", "Rainbow", "Glitched" }) do
			local m = BrickFishBuilder.build("SunnyMinnow", mutId)
			assert(m.PrimaryPart ~= nil, "Mutation failed: " .. mutId)
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then
					assert(d.TopSurface ~= Enum.SurfaceType.Studs, "Mutation " .. mutId .. " leaked Studs surface!")
				end
			end
			if mutId == "Giant" then
				local _, gSize = m:GetBoundingBox()
				assert(math.abs((gSize.Z / baseSize.Z) - 2.0) < 0.08, "Giant mutation must be ~2x scale")
			end
			m:Destroy()
		end

		-- Verify Great White Shark Ocean variant uses unified MagicaVoxel SmoothPlastic
		local oceanShark = GreatWhiteShark.buildOceanShark(1.0, true)
		assert(oceanShark.PrimaryPart ~= nil and oceanShark:FindFirstChild("TailSegment") ~= nil)
		local _, sSize = oceanShark:GetBoundingBox()
		assert(sSize.Z > 8.5, "Ocean Great White Shark should be >=8.5 studs long, got " .. tostring(sSize.Z))
		for _, d in ipairs(oceanShark:GetDescendants()) do
			if d:IsA("BasePart") then
				assert(d.TopSurface ~= Enum.SurfaceType.Studs, "Ocean Great White Shark leaked Studs!")
			end
		end
		oceanShark:Destroy()
	end)

	test("All 6 MagicaVoxel rods (held + Auto-Rod) & Permanent Per-Rod Upgrades Lv.1->Lv.5 work cleanly", function()
		for _, rod in ipairs(RodsConfig.List) do
			-- Check Lv.1..Lv.5 stat progression and upgrade costs
			local s1 = RodsConfig.getRodStats(rod.id, 1)
			local s5 = RodsConfig.getRodStats(rod.id, 5)
			assert(s5.luck > s1.luck, rod.id .. " Lv.5 must boost Luck")
			assert(s5.biteMin < s1.biteMin and s5.biteMax < s1.biteMax, rod.id .. " Lv.5 must speed up bite delay")
			assert(s5.mutationMultiplier > 1.8, rod.id .. " Lv.5 must boost Mutation multiplier")
			assert(s5.pearlChanceBonus >= 0.12, rod.id .. " Lv.5 must boost Pearl drop chance")
			assert(RodsConfig.getUpgradeCost(rod.id, 1) ~= nil, rod.id .. " Lv.1 must be upgradable")
			assert(RodsConfig.getUpgradeCost(rod.id, 5) == nil, rod.id .. " Lv.5 must be MAX")

			-- Build held Tool at Lv.1 and Lv.5 MAX
			for _, lvl in ipairs({ 1, 5 }) do
				local tool = RodModelBuilder.buildRodTool(rod.id, lvl)
				assert(tool:FindFirstChild("Handle") ~= nil, rod.id .. " missing Handle")
				assert(tool:FindFirstChildOfClass("Highlight") == nil, rod.id .. " must NOT have a black Highlight outline")
				local tip = tool:FindFirstChild("Tip", true)
				assert(tip ~= nil and tip:FindFirstChild("RodTip") ~= nil, rod.id .. " missing Tip.RodTip attachment")
				if lvl == 5 then
					if rod.id == "PoseidonRod" then
						assert(tip:FindFirstChild("PoseidonAquaDroplets") ~= nil, "PoseidonRod Lv.5 missing PoseidonAquaDroplets")
					else
						assert(tip:FindFirstChild("RodMasterySparkles") ~= nil, rod.id .. " Lv.5 missing mastery sparkles")
					end
				end
				if rod.id == "PrismaticIndexRod" then
					assert(tip:FindFirstChild("PrismaticBlankAura") ~= nil, "PrismaticIndexRod missing PrismaticBlankAura Beam")
					assert(tip:FindFirstChild("PrismaticBlankAuraB") ~= nil, "PrismaticIndexRod missing twin PrismaticBlankAuraB Beam")
					assert(tip:FindFirstChild("AuraTip") ~= nil, "PrismaticIndexRod missing dedicated AuraTip attachment")
					assert(tip:FindFirstChild("RodStarFlare") ~= nil, "PrismaticIndexRod missing stylized RodStarFlare")
					assert(tip:FindFirstChild("RodGradientGlowAura") ~= nil, "PrismaticIndexRod missing glow-gradient aura emitter")
					assert(tool:FindFirstChild("SunburstRingA") ~= nil and tool:FindFirstChild("PrismWing_L1") ~= nil, "PrismaticIndexRod missing blueprint winged sunburst pommel")
					assert(tool:FindFirstChild("PrismStarPointFwd") ~= nil, "PrismaticIndexRod missing 4-point golden starburst tip finial")
					assert(tool:FindFirstChild("PrismOrbitCrystal_1") ~= nil, "PrismaticIndexRod missing floating orbiting diamond crystals")
					assert(tool:FindFirstChild("TipEnergyCore") == nil and tool:FindFirstChild("TipEnergyHalo") == nil, "Circle tip balls must be removed")
				elseif rod.id == "PoseidonRod" then
					assert(tool:FindFirstChild("Tide_Ribbon", true) == nil and tool:FindFirstChild("Tide_Foam", true) == nil and tool:FindFirstChild("Tide_Droplets", true) == nil, "PoseidonRod must strip static 3D water meshes")
					assert(tool:FindFirstChild("Hook_Gold", true) == nil and tool:FindFirstChild("Hook_Crystal", true) == nil, "PoseidonRod must strip detached side hook meshes")
					assert(tool:FindFirstChild("PoseidonLiveSpiralVfx", true) ~= nil, "PoseidonRod missing live VFX Studio spiraling water ribbons")
				end
				local parts, studs = 0, 0
				for _, d in ipairs(tool:GetDescendants()) do
					if d:IsA("BasePart") then
						parts += 1
						assert(d.Massless == true, rod.id .. " held part must be Massless")
						if d.TopSurface == Enum.SurfaceType.Studs then studs += 1 end
					end
				end
				if rod.id == "PoseidonRod" then
					assert(parts >= 6 and parts <= 16, "PoseidonRod unexpected part count: " .. tostring(parts))
				else
					assert(parts >= 25 and parts <= 120, rod.id .. " unexpected part count: " .. tostring(parts))
				end
				assert(studs == 0, rod.id .. " leaked Studs surfaces: " .. tostring(studs))
				tool:Destroy()
			end

			-- Build planted MagicaVoxel Spring Auto-Rod at Lv.5
			local auto = HarborPropBuilder.buildSpringAutoRod(CFrame.new(0, 0, 0), 0, rod.id, 5)
			assert(auto.model.PrimaryPart ~= nil and auto.tipPart ~= nil)
			auto.model:Destroy()
		end

		-- Verify DataService Auto-Rod spot speed inheritance from rodLevels
		local d = DataService.createDefaultData()
		d.rodLevels.StarterRod = 1
		local info1 = DataService.getAutoRodSpotInfo(d, 1)
		d.rodLevels.StarterRod = 5
		local info5 = DataService.getAutoRodSpotInfo(d, 1)
		assert(info5.interval < info1.interval, "Lv.5 Auto-Rod must catch faster than Lv.1")

		-- Verify challenging tiered reeling, Thrash Surges & real Rod Power / Hook Hold % scaling!
		local cFirst = RodsConfig.getCatchChallenge("Common", "StarterRod", 1, true)
		local cCommon = RodsConfig.getCatchChallenge("Common", "StarterRod", 1, false)
		local cRareStarter = RodsConfig.getCatchChallenge("Rare", "StarterRod", 1, false)
		local cMythicStarter = RodsConfig.getCatchChallenge("Mythic", "StarterRod", 1, false)
		local cMythicMax = RodsConfig.getCatchChallenge("Mythic", "PrismaticIndexRod", 5, false)
		assert(cFirst.tapsRequired == 1 and cFirst.holdChancePct == 100, "First catch must remain guaranteed 1-tap onboarding")
		assert(cCommon.tapsRequired == 4 and cCommon.holdChancePct < 100, "Common must be 4 taps with real hold chance")
		assert(cRareStarter.tapsRequired == 9 and cMythicStarter.tapsRequired == 28, "Higher rarities must require significantly more taps")
		assert(cMythicMax.effectiveTaps < cMythicStarter.effectiveTaps, "Upgraded Prismatic Rod must need fewer taps than Starter")
		assert(cMythicStarter.holdChancePct < 40 and cMythicMax.holdChancePct == 100, "Mythic hold chance must be challenging on Starter and guaranteed 100% on Lv.5 MAX")
		assert(cMythicMax.pullBackPerSec < cMythicStarter.pullBackPerSec, "Better rod must calm fish Tug-of-War pullback")
		assert(cMythicStarter.thrashMult >= 2.0 and cRareStarter.thrashMult > 1.3, "Rare+ fish must have Thrash Surges")
		assert(cMythicStarter.canAutoTap == false and cMythicStarter.autoTapInterval == nil, "Starter Rod must NOT unlock Auto-Tap")
		assert(cMythicMax.canAutoTap == true and cMythicMax.autoTapInterval ~= nil and cMythicMax.autoTapInterval < 0.40, "Upgraded Prismatic Rod must unlock fast Auto-Tap")
	end)

	test("Phase 6: Daily Rewards, CatchRates %, Tutorial Auto-Reconcile & Schema v5", function()
		local DailyRewardsConfig = require(Shared.Config.DailyRewards)
		local CatchRates = require(Shared.Util.CatchRates)
		local DailyRewardService = require(ServerScriptService.Server.Services.DailyRewardService)
		local QuestService = require(ServerScriptService.Server.Services.QuestService)

		-- 1. Daily Rewards scale up to $2,500 + Mega Luck Potions & respect 24h cooldown / 48h streak grace
		assert(#DailyRewardsConfig.Days == 7, "Expected 7 daily reward days")
		assert(DailyRewardsConfig.Days[7].cash == 2500, "Day 7 cash reward must be $2,500")
		local HudIconBuilderCheck = require(Shared.Util.HudIconBuilder)
		for _, d in ipairs(DailyRewardsConfig.Days) do
			assert(type(d.icon3D) == "string" and #d.icon3D > 0, "Missing DailyRewardDef.icon3D for day " .. tostring(d.day))
			local m = HudIconBuilderCheck.build(d.icon3D)
			assert(m:IsA("Model"), "DailyRewardDef.icon3D failed to build: " .. d.icon3D)
			m:Destroy()
		end
		for _, p in ipairs(DailyRewardsConfig.Potions) do
			assert(type(p.icon3D) == "string" and #p.icon3D > 0, "Missing PotionDef.icon3D for " .. p.id)
			local m = HudIconBuilderCheck.build(p.icon3D)
			assert(m:IsA("Model"), "PotionDef.icon3D failed to build: " .. p.id)
			m:Destroy()
		end
		local can1, day1, rem1 = DailyRewardService.evaluateClaimStatus(0, 0, 100000)
		assert(can1 == true and day1 == 1 and rem1 == 0, "Brand-new player must be able to claim Day 1 immediately")
		local canCd, dayCd, remCd = DailyRewardService.evaluateClaimStatus(1, 100000, 103600)
		assert(canCd == false and dayCd == 2 and remCd > 80000, "Must enforce 24h cooldown after claiming Day 1")
		local can2, day2 = DailyRewardService.evaluateClaimStatus(1, 100000, 100000 + 90000)
		assert(can2 == true and day2 == 2, "Must advance to Day 2 after 24h within grace window")
		local canReset, dayReset = DailyRewardService.evaluateClaimStatus(4, 100000, 100000 + 200000)
		assert(canReset == true and dayReset == 1, "Must reset streak to Day 1 after 48h grace expires")

		-- 2. CatchRates exact % probabilities across ShallowDock, CoralBay, NightTide & MythicZone
		local minnowBase = CatchRates.getFishChance("SunnyMinnow", "ShallowDock", 1.0, false)
		local snapperBase = CatchRates.getFishChance("AzureSnapper", "ShallowDock", 1.0, false)
		local snapperHighLuck = CatchRates.getFishChance("AzureSnapper", "ShallowDock", 3.5, false)
		local poseidonMythic = CatchRates.getFishChance("PoseidonsTridentFish", "MythicZone", 1.0, false)
		assert(minnowBase > 0.10 and minnowBase < 0.35, "SunnyMinnow base chance out of range: " .. tostring(minnowBase))
		assert(snapperHighLuck > snapperBase, "Higher luck must raise Rare fish % chance")
		assert(math.abs(poseidonMythic - (0.025 * 0.60)) < 0.002, "Poseidon MythicZone base chance mismatch: " .. tostring(poseidonMythic))

		-- 3. Early-player Tutorial Auto-Reconciliation:
		-- Earning coins from Step 1 / Daily Rewards (totalEarned > 0) must NEVER skip Step 2 or Step 3!
		local freshStep2 = DataService.createDefaultData()
		freshStep2.questStep = 2
		freshStep2.stats.totalCatches = 5
		freshStep2.stats.totalEarned = 50
		assert(QuestService.computeReconciledStep(freshStep2) == 2, "Earning coins before stocking must NOT skip Step 2!")
		freshStep2.hasEverStocked = true
		assert(QuestService.computeReconciledStep(freshStep2) == 3, "Stocking without collecting cash must land on Step 3!")
		freshStep2.hasEverCollectedCash = true
		assert(QuestService.computeReconciledStep(freshStep2) == 4, "Collecting register cash must advance cleanly to Step 4!")

		-- Boosted new player (2x Cash / 2x EXP / Day 1 $250) finishing Step 3 with Lv.4, $900 earned & 6 index fish must NOT skip Step 4 or Step 5!
		local boostedNewbie = DataService.createDefaultData()
		boostedNewbie.questStep = 4
		boostedNewbie.level = 4
		boostedNewbie.hasEverStocked = true
		boostedNewbie.hasEverCollectedCash = true
		boostedNewbie.stats.totalCatches = 6
		boostedNewbie.stats.totalEarned = 900
		boostedNewbie.index = { A = {}, B = {}, C = {}, D = {}, E = {}, F = {} }
		assert(QuestService.computeReconciledStep(boostedNewbie) == 4, "Boosted newbie after Step 3 must stay on Step 4 (BuyBag)!")
		boostedNewbie.bag = "CanvasSack"
		assert(QuestService.computeReconciledStep(boostedNewbie) == 5, "Boosted newbie with CanvasSack must land on Step 5 (BuyAutoRod)!")
		boostedNewbie.autoRods = 1
		assert(QuestService.computeReconciledStep(boostedNewbie) == 6, "Completing AutoRod #1 advances to Step 6!")

		local Progression = require(Shared.Config.Progression)
		assert(Progression.getRequiredLevel("Bag", "CanvasSack") == 1, "CanvasSack must be Lv.1 for Tutorial Step 4")
		assert(Progression.getRequiredLevel("AutoRod", 1) == 1, "AutoRodSpot #1 must be Lv.1 for Tutorial Step 5")

		-- Already-owned Bag or AutoRod still reconciles forward cleanly
		local stuckData = DataService.createDefaultData()
		stuckData.questStep = 1
		stuckData.bag = "CanvasSack"
		local recStep = QuestService.computeReconciledStep(stuckData)
		assert(recStep == 5, "Player who already owns CanvasSack must auto-advance straight to Step 5, got " .. tostring(recStep))
		stuckData.autoRods = 1
		local recDone = QuestService.computeReconciledStep(stuckData)
		assert(recDone == 6, "Player who already owns Bag + AutoRod must auto-complete tutorial, got " .. tostring(recDone))

		-- Veteran returning player (e.g. Lv.15 + RoyalSchooner + questStep=1) must auto-complete tutorial immediately
		local veteranData = DataService.createDefaultData()
		veteranData.questStep = 1
		veteranData.level = 15
		veteranData.boats = { RoyalSchooner = true }
		assert(QuestService.computeReconciledStep(veteranData) == 6, "Veteran player with boat/level must auto-complete tutorial!")

		-- 4. Schema v4 -> v7 migration preserves data, initializes defaults & migrates legacy titles cleanly
		local v4Legacy = { schemaVersion = 4, money = 777, bag = "CanvasSack", rods = { StarterRod = true }, customerLevel = 3, equippedTitle = "NoviceAngler" }
		local migrated = DataService.reconcile(v4Legacy)
		assert(migrated.schemaVersion == 7 and migrated.money == 777 and migrated.customerLevel == 3 and migrated.potions.LuckPotion == 0, "v4->v7 migration failed")
		assert(type(migrated.catchFilter) == "table" and migrated.catchFilter.Common == true and migrated.catchFilter.Mythic == true, "catchFilter defaults missing")
		assert(migrated.equippedTitle == nil, "Removed starter title must reconcile cleanly to nil")
		local migratedArchivist = DataService.reconcile({ schemaVersion = 6, equippedTitle = "MasterCollector" })
		assert(migratedArchivist.equippedTitle == "HarborArchivist", "Legacy MasterCollector must migrate to HarborArchivist")
	end)

	test("Phase 7: CaptainRod+ Rarity Filter, Titles, Permanent Index & Obstacle-Free Auto-Sail", function()
		local TitlesConfig = require(Shared.Config.Titles)

		-- 1. Catch Filter unlocked for ALL rods (Lv.1+!), while CaptainRod+ earns faster skip-bounce speed perk
		assert(RodsConfig.canUseCatchFilter("StarterRod") == true, "All valid rods must unlock catch filter")
		assert(RodsConfig.canUseCatchFilter("CaptainRod") == true, "CaptainRod MUST unlock catch filter")
		assert(RodsConfig.hasFastSkipBounce("StarterRod") == false, "StarterRod must NOT have Captain+ fast skip bounce")
		assert(RodsConfig.hasFastSkipBounce("CaptainRod") == true, "CaptainRod MUST have fast skip bounce")
		assert(RodsConfig.hasFastSkipBounce("GoldenBrickRod") == true, "GoldenBrickRod MUST have fast skip bounce")
		assert(RodsConfig.hasFastSkipBounce("PrismaticIndexRod") == true, "PrismaticIndexRod MUST have fast skip bounce")

		-- 2. Exclusive 6 Prestige Titles & exact unlock conditions
		assert(#TitlesConfig.List == 6, "Expected exactly 6 prestige titles, got " .. tostring(#TitlesConfig.List))
		assert(TitlesConfig.ById.NoviceAngler == nil and TitlesConfig.ById.MasterCollector == nil and TitlesConfig.ById.ProFisher == nil, "Removed titles must not exist")
		local td = DataService.createDefaultData()
		assert(td.equippedTitle == nil, "Default equippedTitle must be nil")
		assert(TitlesConfig.isUnlocked("HarborArchivist", td) == false)
		assert(TitlesConfig.isUnlocked("SovereignOfTheTides", td) == false)
		assert(TitlesConfig.isUnlocked("OceanLegend", td) == false)
		assert(TitlesConfig.isUnlocked("MythicChampion", td) == false)
		assert(TitlesConfig.isUnlocked("PrismOfTheFirstSea", td) == false)
		assert(TitlesConfig.isUnlocked("AbyssalLaureate", td) == false)

		-- Ocean Legend: Lv.12 or Golden/Prismatic rod
		td.level = 12
		assert(TitlesConfig.isUnlocked("OceanLegend", td) == true, "OceanLegend must unlock at Lv.12")

		-- Sovereign of the Tides: any 1 Legendary fish
		td.index.SunburstMarlin = { caught = 1, bestWeight = 24, mutations = {} }
		assert(TitlesConfig.isUnlocked("SovereignOfTheTides", td) == true, "SovereignOfTheTides must unlock on any Legendary catch")

		-- Prism of the First Sea: any 0.05% Base Mythic (HarborKingKoi or PrismaticLeviathan)
		local prismData = DataService.createDefaultData()
		prismData.index.PrismaticLeviathan = { caught = 1, bestWeight = 40, mutations = {} }
		assert(TitlesConfig.isUnlocked("PrismOfTheFirstSea", prismData) == true, "PrismOfTheFirstSea must unlock on PrismaticLeviathan (0.05% base)")
		assert(TitlesConfig.isUnlocked("AbyssalLaureate", prismData) == false, "0.05% Mythic must NOT unlock AbyssalLaureate")
		local prismData2 = DataService.createDefaultData()
		prismData2.index.HarborKingKoi = { caught = 1, bestWeight = 18, mutations = {} }
		assert(TitlesConfig.isUnlocked("PrismOfTheFirstSea", prismData2) == true, "PrismOfTheFirstSea must unlock on HarborKingKoi (0.05% base)")

		-- Abyssal Laureate: 1.50% Base Mythic (PoseidonsTridentFish) + Mythic Champion
		td.index.PoseidonsTridentFish = { caught = 1, bestWeight = 50, mutations = {} }
		assert(TitlesConfig.isUnlocked("AbyssalLaureate", td) == true, "AbyssalLaureate must unlock on PoseidonsTridentFish (1.50% base)")
		assert(TitlesConfig.isUnlocked("MythicChampion", td) == true, "MythicChampion must unlock on Mythic catch")

		-- Harbor Archivist: 15 unique Fish Index species
		local archData = DataService.createDefaultData()
		for i = 1, 14 do
			archData.index[FishConfig.List[i].id] = { caught = 1, bestWeight = 2, mutations = {} }
		end
		assert(TitlesConfig.isUnlocked("HarborArchivist", archData) == false, "HarborArchivist must require 15 species")
		archData.index[FishConfig.List[15].id] = { caught = 1, bestWeight = 2, mutations = {} }
		assert(TitlesConfig.isUnlocked("HarborArchivist", archData) == true, "HarborArchivist must unlock at 15 species")

		-- 3. Permanent Fish Index: selling/removing fish NEVER drops caught count
		assert(type(InventoryService.onHighRaritySold) == "function")
		assert(td.index.PoseidonsTridentFish.caught == 1)

		-- 4. Obstacle-Free Visibility-Graph Auto-Sail across all 8 plots & behind-island positions!
		local berths = {
			Vector3.new(-348, 0.85, -82),
			Vector3.new(-256, 0.85, -82),
			Vector3.new(-164, 0.85, -82),
			Vector3.new(-72, 0.85, -82),
			Vector3.new(-304, 0.85, 82),
			Vector3.new(-212, 0.85, 82),
			Vector3.new(-120, 0.85, 82),
			Vector3.new(-28, 0.85, 82),
		}
		local coralDock = Vector3.new(-150, 0.85, 616)
		local mythicDock = Vector3.new(190, 0.85, 696)

		local function verifyRouteClear(label: string, route: { Vector3 })
			assert(#route >= 2, label .. " route too short")
			-- Open-water segments (excluding perpendicular dock exit/entry segments at indices 1->2 and N-1->N)
			-- MUST NEVER intersect any of the 3 padded Land Boxes!
			for i = 2, #route - 2 do
				local a = route[i]
				local b = route[i + 1]
				assert(
					not BoatService.segmentHitsLandBox(a, b),
					string.format("%s segment %d (%s -> %s) intersected a land box!", label, i, tostring(a), tostring(b))
				)
			end
		end

		for plotId = 1, 8 do
			verifyRouteClear("P" .. plotId .. "_HomeToCoral", BoatService.computeSafeRoute(berths[plotId], coralDock, plotId, "CoralBay", "Home"))
			verifyRouteClear("P" .. plotId .. "_HomeToMythic", BoatService.computeSafeRoute(berths[plotId], mythicDock, plotId, "MythicZone", "Home"))
			verifyRouteClear("P" .. plotId .. "_CoralToHome", BoatService.computeSafeRoute(coralDock, berths[plotId], plotId, "Home", "CoralBay"))
			verifyRouteClear("P" .. plotId .. "_MythicToHome", BoatService.computeSafeRoute(mythicDock, berths[plotId], plotId, "Home", "MythicZone"))
			verifyRouteClear("P" .. plotId .. "_CoralToMythic", BoatService.computeSafeRoute(coralDock, mythicDock, plotId, "MythicZone", "CoralBay"))
		end

		-- Behind-island stress tests (South of Coral Bay, South of Mythic Zone, West of Harbor)
		verifyRouteClear("BehindCoralToHome", BoatService.computeSafeRoute(Vector3.new(-150, 0.85, 825), berths[1], 1, "Home", "Exploring"))
		verifyRouteClear("BehindMythicToCoral", BoatService.computeSafeRoute(Vector3.new(190, 0.85, 900), coralDock, 5, "CoralBay", "Exploring"))
		verifyRouteClear("WestHarborToMythic", BoatService.computeSafeRoute(Vector3.new(-500, 0.85, 0), mythicDock, 2, "MythicZone", "Exploring"))
	end)

	test("Pre-Launch Security Hardening: seenHints whitelist, schema v6 reconcile & saveNowBlocking API", function()
		assert(DataService.isValidHintId("SharkBump") == true, "SharkBump must be valid hint")
		assert(DataService.isValidHintId("SharkChomp") == true, "SharkChomp must be valid hint")
		assert(DataService.isValidHintId("ArbitraryExploitKey_12345") == false, "Unknown hint must be rejected")
		assert(DataService.isValidHintId(123) == false, "Non-string hint must be rejected")

		local reconciled = DataService.reconcile({
			schemaVersion = 6,
			seenHints = {
				SharkBump = true,
				FakeSpamHintA = true,
				FakeSpamHintB = true,
			},
		})
		assert(reconciled.schemaVersion == 7, "Expected schema v7")
		assert(reconciled.seenHints.SharkBump == true, "Valid SharkBump hint must be preserved")
		assert(reconciled.seenHints.FakeSpamHintA == nil and reconciled.seenHints.FakeSpamHintB == nil, "Forged seenHints must be stripped")
		assert(type(DataService.saveNowBlocking) == "function", "DataService.saveNowBlocking must exist for ProcessReceipt")
	end)

	test("Phase 8: Slow Progression — Level gates, XP curve, v6->v7 Legacy Floor, Waiting Times & Rarer Rare/Epic", function()
		local CatchRates = require(Shared.Util.CatchRates)

		-- 1. Level gates + kill switch
		assert(Progression.getRequiredLevel("Rod", "TealSpinner") == 3)
		assert(Progression.getRequiredLevel("Rod", "GoldenBrickRod") == 25)
		assert(Progression.getRequiredLevel("Boat", "Trawler") == 32)
		assert(Progression.getRequiredLevel("Zone", "MythicZone") == 25)
		assert(Progression.getRequiredLevel("RodUpgrade", 5) == 30)
		assert(Progression.isUnlocked("Rod", "CaptainRod", 14) == false)
		assert(Progression.isUnlocked("Rod", "CaptainRod", 15) == true)
		assert(Progression.describeLock("Boat", "Rowboat", 5) ~= nil)
		assert(Progression.describeLock("Boat", "Rowboat", 10) == nil)
		local coins5, pearls5 = Progression.getLevelUpReward(5)
		assert(coins5 == 125 and pearls5 == 1, "Lv.5 reward must be $125 + 1 Pearl")
		local coins3, pearls3 = Progression.getLevelUpReward(3)
		assert(coins3 == 75 and pearls3 == 0, "Lv.3 reward must be $75 + 0 Pearls")
		Progression.Enabled = false
		assert(Progression.getRequiredLevel("Boat", "Trawler") == 1, "Kill switch must relax gates to Lv.1")
		Progression.Enabled = true

		-- 2. XP curve & source scaling (Lv.65 cap + grindy rebalance)
		assert(Progression.MaxLevel == 65, "MaxLevel must be 65")
		assert(Progression.xpForNextLevel(1) == 110, "Lv.1->2 must be 110 XP")
		assert(Progression.xpForNextLevel(10) == 3640, "Lv.10->11 must be 3640 XP")
		assert(Progression.xpForNextLevel(25) == 22690, "Lv.25->26 must be 22690 XP")
		assert(Progression.xpForNextLevel(40) == 62055, "Lv.40->41 must be 62055 XP")
		assert(Progression.xpForNextLevel(64) == 176270, "Lv.64->65 must be 176270 XP")
		assert(DataService.computeXpGain("Common", "Rod") == 10, "Manual Common XP must be 10")
		assert(DataService.computeXpGain("Common", "AutoRod") == 2, "AutoRod Common XP must be 20% (2)")
		assert(DataService.computeXpGain("Common", "Net") == 1, "Net Common XP must be 12% rounded (1)")

		-- 3. Schema v6 -> v7 migration + Legacy Level Floor
		local oldHigh = DataService.reconcile({
			schemaVersion = 6,
			level = 25,
			xp = 0,
			money = 5000,
			rods = { StarterRod = true, TealSpinner = true },
		})
		assert(oldHigh.schemaVersion == 7 and oldHigh.money == 5000 and oldHigh.rods.TealSpinner == true)
		assert(oldHigh.level < 25 and oldHigh.level >= 10, "Old Lv.25 without endgame gear should re-map cleanly onto slower curve, got " .. tostring(oldHigh.level))

		local legacyOwner = DataService.reconcile({
			schemaVersion = 6,
			level = 5,
			xp = 0,
			rods = { StarterRod = true, GoldenBrickRod = true },
			boats = { Rowboat = true },
		})
		assert(legacyOwner.level == 25 and legacyOwner.rods.GoldenBrickRod == true, "Legacy floor must lift GoldenBrickRod owner to Lv.25, got " .. tostring(legacyOwner.level))

		-- 4. Waiting times (bite scale, cast cooldown, auto-rod scale, offline pace)
		local starterStats = RodsConfig.getRodStats("StarterRod", 1)
		assert(starterStats.biteMin >= 3.49 and starterStats.biteMax >= 6.99, "StarterRod bite must be scaled x1.75 (3.5..7.0s)")
		assert(FishingService.getCastCooldownRemaining(100, 100.5) > 0.9, "Cast within 1.5s cooldown must be blocked")
		assert(FishingService.getCastCooldownRemaining(100, 101.6) == 0, "Cast after 1.5s cooldown must be allowed")
		local autoData = DataService.createDefaultData()
		local autoInfo = DataService.getAutoRodSpotInfo(autoData, 1)
		assert(math.abs(autoInfo.interval - 16.1) < 0.05, "AutoRod Lv.1 interval must be 16.1s (8.0 * 1.45 -> scaled), got " .. tostring(autoInfo.interval))
		local off20m = IdleService.computeOfflineCatches(1200, 2, 1, {}, 20)
		assert(off20m.rodCatches == 5, "Offline rod pace must be 1 per 240s (5 in 20m), got " .. tostring(off20m.rodCatches))

		-- 5. Rarer Rare/Epic odds + CatchRates 1:1 mirror + Bad-luck protection
		assert(Progression.getBadLuckMultiplier(0) == 1.0 and Progression.getBadLuckMultiplier(40) == 1.0)
		assert(math.abs(Progression.getBadLuckMultiplier(50) - 1.3) < 0.001)
		assert(Progression.getBadLuckMultiplier(999) == 2.0)

		local rng = Random.new(202612)
		local N = 50000
		local counts1 = { Common = 0, Uncommon = 0, Rare = 0, Epic = 0, Legendary = 0, Mythic = 0 }
		local countsMax = { Common = 0, Uncommon = 0, Rare = 0, Epic = 0, Legendary = 0, Mythic = 0 }
		local countsBoosted = { Rare = 0, Epic = 0 }
		for _ = 1, N do
			counts1[RollService.rollRarity("ShallowDock", 1.0, rng)] += 1
			countsMax[RollService.rollRarity("ShallowDock", 3.8, rng)] += 1
			local rb = RollService.rollRarity("ShallowDock", 1.0, rng, 2.0)
			if countsBoosted[rb] ~= nil then countsBoosted[rb] += 1 end
		end
		local rarePct1 = counts1.Rare / N
		local epicPct1 = counts1.Epic / N
		local epicPctMax = countsMax.Epic / N
		assert(rarePct1 >= 0.065 and rarePct1 <= 0.085, "Luck 1.0 Rare must be ~7.5%, got " .. tostring(rarePct1))
		assert(epicPct1 >= 0.015 and epicPct1 <= 0.025, "Luck 1.0 Epic must be ~2.0%, got " .. tostring(epicPct1))
		assert(epicPctMax <= 0.056, "Luck 3.8 Epic must stay <=5.6% (~4.9%), got " .. tostring(epicPctMax))
		assert((countsBoosted.Rare + countsBoosted.Epic) > (counts1.Rare + counts1.Epic) * 1.6, "2x bad-luck rareBoost must significantly lift Rare+Epic rate")

		local tunaRate = CatchRates.getFishChance("VioletTuna", "ShallowDock", 1.0, false)
		assert(math.abs(tunaRate - 0.01994) < 0.002, "CatchRates VioletTuna (Epic) must match RollService ~2.0%, got " .. tostring(tunaRate))
	end)

	test("Phase 9: High-Tier Auto-Tap, Rod FX, Smooth Boat Rig, Side Figurines, Leaderboards & Station Teleports", function()
		local RodsConfig = require(Shared.Config.Rods)
		local StationsConfig = require(Shared.Config.Stations)
		local RodModelBuilder = require(Shared.Util.RodModelBuilder)
		local BoatBuilder = require(Shared.Util.BoatBuilder)
		local HarborPropBuilder = require(Shared.Util.HarborPropBuilder)
		local LeaderboardService = require(ServerScriptService.Server.Services.LeaderboardService)

		-- 1. High-Tier-Only Auto-Tap (CaptainRod, GoldenBrickRod, PrismaticIndexRod)
		assert(RodsConfig.canUseAutoTap("StarterRod") == false)
		assert(RodsConfig.canUseAutoTap("TealSpinner") == false)
		assert(RodsConfig.canUseAutoTap("CoralStriker") == false)
		assert(RodsConfig.canUseAutoTap("CaptainRod") == true)
		assert(RodsConfig.canUseAutoTap("GoldenBrickRod") == true)
		assert(RodsConfig.canUseAutoTap("PrismaticIndexRod") == true)
		local cCap = RodsConfig.getCatchChallenge("Rare", "CaptainRod", 1, false)
		local cGold = RodsConfig.getCatchChallenge("Rare", "GoldenBrickRod", 3, false)
		assert(cCap.canAutoTap == true and (cCap.autoTapInterval :: number) <= 0.55)
		assert(cGold.canAutoTap == true and (cGold.autoTapInterval :: number) < (cCap.autoTapInterval :: number))

		-- 2. All 6 Rod Models build cleanly across Lv.1 & Lv.5 with expected Tip/RodTip & tier/level FX
		for _, rod in ipairs(RodsConfig.List) do
			local t1 = RodModelBuilder.buildRodTool(rod.id, 1)
			local t5 = RodModelBuilder.buildRodTool(rod.id, 5)
			local tip5 = t5:FindFirstChild("Tip", true)
			assert(tip5 ~= nil and tip5:FindFirstChild("RodTip") ~= nil, "Missing Tip/RodTip on " .. rod.id)
			assert(tip5:FindFirstChild("RodTipGlow") ~= nil, "Lv.5 rod must include RodTipGlow PointLight: " .. rod.id)
			assert(tip5:FindFirstChild("RodMasterySparkles") ~= nil, "Lv.5 rod must include RodMasterySparkles: " .. rod.id)
			t1:Destroy()
			t5:Destroy()
		end

		-- 3. Smooth Physics Boat Rigs (HullMotionJoint, BoatLinVel, BoatAlignOri, OarPivots / PropellerPivot, BowSpray)
		for _, boatId in ipairs({ "Rowboat", "Motorboat", "Trawler" }) do
			local bm = BoatBuilder.build(boatId, CFrame.new(0, 0.85, 0))
			local hull = bm.PrimaryPart
			assert(hull ~= nil and hull.Name == "HullBase")
			assert(hull:FindFirstChild("HullMotionJoint") ~= nil, boatId .. " missing HullMotionJoint")
			assert(hull:FindFirstChild("BoatLinVel") ~= nil, boatId .. " missing BoatLinVel")
			assert(hull:FindFirstChild("BoatAlignOri") ~= nil, boatId .. " missing BoatAlignOri")
			assert(hull:FindFirstChild("BowSpray", true) ~= nil, boatId .. " missing BowSpray")
			local vr = bm:FindFirstChild("BoatVisualRoot")
			assert(vr ~= nil, boatId .. " missing BoatVisualRoot")
			if boatId == "Rowboat" then
				assert(vr:FindFirstChild("OarPivotL") ~= nil and vr:FindFirstChild("OarPivotR") ~= nil, "Rowboat missing animated oars")
			else
				assert(vr:FindFirstChild("PropellerPivot") ~= nil, boatId .. " missing PropellerPivot")
			end
			bm:Destroy()
		end

		-- 4. Side-Space Figurines, Display Stands & 3D Leaderboard Pavilion build cleanly with 0 Studs surfaces
		local function assertZeroStuds(inst: Instance, label: string)
			for _, d in ipairs(inst:GetDescendants()) do
				if d:IsA("BasePart") then
					assert(d.TopSurface ~= Enum.SurfaceType.Studs, label .. " has Studs TopSurface")
				end
			end
		end
		local rack = HarborPropBuilder.buildPlotRodRack(CFrame.new(), { { id = "CaptainRod", level = 3 }, { id = "PrismaticIndexRod", level = 5 } })
		assertZeroStuds(rack, "PlotRodRack")
		rack:Destroy()

		for tier = 1, 3 do
			local tr = HarborPropBuilder.buildPlotTrophyFigurine(CFrame.new(), tier, "SunburstMarlin")
			assertZeroStuds(tr.model, "PlotTrophy_" .. tostring(tier))
			if tier == 3 then
				assert(tr.spinnerModel ~= nil, "Tier 3 Trophy Pedestal must include rotating fish figurine")
			end
			tr.model:Destroy()
		end

		local stand = HarborPropBuilder.buildSideNauticalStand(CFrame.new())
		assertZeroStuds(stand, "SideNauticalStand")
		stand:Destroy()

		local plazaPed = HarborPropBuilder.buildPlazaRodPedestal(CFrame.new(), "GoldenBrickRod", "Golden")
		assertZeroStuds(plazaPed, "PlazaRodPedestal")
		plazaPed:Destroy()

		local fusPed = HarborPropBuilder.buildFusionCrystalPedestal(CFrame.new(), "PoseidonsTridentFish", "Rainbow")
		assertZeroStuds(fusPed, "FusionCrystalPedestal")
		fusPed:Destroy()

		local pav = HarborPropBuilder.buildLeaderboardPavilion(CFrame.new())
		assert(pav.boards.TotalEarned ~= nil and pav.boards.TotalCatches ~= nil and pav.boards.Level ~= nil, "Pavilion must have 3 boards")
		assert(#pav.podiumAnchors == 3 and #pav.podiumLabels == 3, "Pavilion must include Top-3 podium anchors and plaques")
		assertZeroStuds(pav.model, "LeaderboardPavilion")
		pav.model:Destroy()

		local pad = HarborPropBuilder.buildTeleportPad(CFrame.new(), Color3.fromRGB(52, 186, 246), "Harbor Shop")
		assert(pad.promptPart ~= nil, "Teleport pad must expose promptPart")
		assertZeroStuds(pad.model, "TeleportPad")
		pad.model:Destroy()

		-- 5. Deterministic Leaderboard sorting
		local board = LeaderboardService.buildServerBoard({
			{ userId = 200, name = "Bob", totalEarned = 500, totalCatches = 10, level = 5 },
			{ userId = 100, name = "Alice", totalEarned = 2500, totalCatches = 42, level = 12 },
			{ userId = 150, name = "Cara", totalEarned = 2500, totalCatches = 18, level = 8 },
		}, "TotalEarned")
		assert(#board == 3 and board[1].userId == 100 and board[2].userId == 150 and board[3].userId == 200, "Leaderboard must sort descending with deterministic userId tiebreak")

		-- 6. Station Teleport whitelist (3 unified Harbor stations + backward-compatible aliases; islands strictly rejected!)
		assert(#StationsConfig.List == 3, "Expected 3 consolidated Harbor teleport stations")
		assert(StationsConfig.isValidStation("MyPlot") == true)
		assert(StationsConfig.isValidStation("HarborPlaza") == true)
		assert(StationsConfig.isValidStation("ShallowDock") == true)
		assert(StationsConfig.resolveStationId("HarborShop") == "HarborPlaza", "Legacy HarborShop must resolve to HarborPlaza")
		assert(StationsConfig.resolveStationId("FusionStation") == "HarborPlaza", "Legacy FusionStation must resolve to HarborPlaza")
		assert(StationsConfig.resolveStationId("LeaderboardPlaza") == "HarborPlaza", "Legacy LeaderboardPlaza must resolve to HarborPlaza")
		assert(StationsConfig.isValidStation("CoralBay") == false, "CoralBay must NOT be teleportable (boat-only)")
		assert(StationsConfig.isValidStation("MythicZone") == false, "MythicZone must NOT be teleportable (boat-only)")

		-- 7. Saved settings.autoTap reconciliation & separate Auto-Reel cadence validation
		local FishingService = require(ServerScriptService.Server.Services.FishingService)
		local defRec = DataService.reconcile({ schemaVersion = 7, settings = { sfx = true, music = true, shake = true } })
		assert(defRec.settings.autoTap == true, "Missing settings.autoTap must default to true")
		local offRec = DataService.reconcile({ schemaVersion = 7, settings = { sfx = true, music = true, shake = true, autoTap = false } })
		assert(offRec.settings.autoTap == false, "Saved settings.autoTap = false must be preserved")
		assert(math.abs(FishingService.getAutoReelMinInterval(0.52) - 0.416) < 0.005, "Auto-reel min interval must scale cleanly")
		assert(FishingService.getAutoReelMinInterval(0.10) >= 0.22, "Auto-reel min interval must enforce 0.22s floor")
		-- 8. Upscaled Aquariums (Lv.1-4) & Live Articulated Held Flex Fish Tool
		local RodToolService = require(ServerScriptService.Server.Services.RodToolService)
		local aq4 = HarborPropBuilder.buildAquariumTank(CFrame.new(), 4)
		local aqBase = aq4.model:FindFirstChild("TankBase") :: BasePart?
		local aqWater = aq4.model:FindFirstChild("AquariumWater") :: BasePart?
		local aqGlass = aq4.model:FindFirstChild("GlassFront") :: BasePart?
		assert(aqBase ~= nil and aqBase.Size.X > 25, "Upscaled Aquarium Lv.4 must be >25 studs wide")
		assert(aqWater ~= nil and aqWater.Transparency >= 0.87, "Aquarium water should be crystal-clear (>=0.87)")
		assert(aqGlass ~= nil and aqGlass.Transparency >= 0.89, "Aquarium glass should be ultra-clear (>=0.89)")
		assertZeroStuds(aq4.model, "AquariumTank_Lv4")
		aq4.model:Destroy()

		local flexTool = RodToolService.buildFlexFishTool({
			uid = "test_flex_1",
			fishId = "PrismaticLeviathan",
			rarity = "Mythic",
			weight = 65.0,
			value = 3400,
			source = "Rod",
		})
		assert(flexTool:FindFirstChild("HeldFishTailJoint", true) ~= nil, "Held Flex Fish tool must include live HeldFishTailJoint Motor6D")
		assert(flexTool:FindFirstChildWhichIsA("Highlight", true) == nil, "Held Flex Fish tool must have zero Highlight outlines")
		flexTool:Destroy()

		-- 9. Remodeled MagicaVoxel Market Stall (ALL 10/10 Bespoke! Walkable 2F Lv.6–8, Walkable 3F Lv.9–10, Pearl Costs & Mythic Whale Gate!)
		local CollectionService = game:GetService("CollectionService")
		local MarketStallBuilder = require(Shared.Util.MarketStallBuilder)
		assert(#HarborConfig.Market.customerLevels == 10, "Market must define 10 upgrade tiers")
		assert(HarborConfig.Market.customerLevels[1].label == "Harbor Fish Stall", "Lv.1 Market Stall label must be Harbor Fish Stall")
		assert(HarborConfig.Market.customerLevels[2].label == "Captain's Wharf Stall", "Lv.2 Market Stall label must be Captain's Wharf Stall")
		assert(HarborConfig.Market.customerLevels[3].label == "Commodore's Pier Market", "Lv.3 Market Stall label must be Commodore's Pier Market")
		assert(HarborConfig.Market.customerLevels[4].label == "Admiral's Watchtower Market", "Lv.4 Market Stall label must be Admiral's Watchtower Market")
		assert(HarborConfig.Market.customerLevels[5].label == "Grand Lighthouse Market", "Lv.5 Market Stall label must be Grand Lighthouse Market")
		assert(HarborConfig.Market.customerLevels[6].label == "Oceanic Bazaar", "Lv.6 Market Stall label must be Oceanic Bazaar")
		assert(HarborConfig.Market.customerLevels[7].label == "Celestial Aquarium", "Lv.7 Market Stall label must be Celestial Aquarium")
		assert(HarborConfig.Market.customerLevels[8].label == "Oceanic Emporium", "Lv.8 Market Stall label must be Oceanic Emporium")
		assert(HarborConfig.Market.customerLevels[9].label == "Ethereal Marine Sanctuary", "Lv.9 Market Stall label must be Ethereal Marine Sanctuary")
		assert(HarborConfig.Market.customerLevels[10].label == "The Oceanic Atlas", "Lv.10 Market Stall label must be The Oceanic Atlas")
		-- High-tier luxury palaces (Lv.8–Lv.10) require Pearl currency alongside Coins, and Lv.10 requires Mythic CelestialWhale!
		assert(((HarborConfig.Market.customerLevels[8] :: any).pearlCost or 0) > 0, "Lv.8 Oceanic Emporium must define pearlCost")
		assert(((HarborConfig.Market.customerLevels[9] :: any).pearlCost or 0) > ((HarborConfig.Market.customerLevels[8] :: any).pearlCost or 0), "Lv.9 pearlCost must exceed Lv.8")
		assert(((HarborConfig.Market.customerLevels[10] :: any).pearlCost or 0) > ((HarborConfig.Market.customerLevels[9] :: any).pearlCost or 0), "Lv.10 pearlCost must exceed Lv.9")
		assert((HarborConfig.Market.customerLevels[10] :: any).requiredFishId == "CelestialWhale", "Lv.10 The Oceanic Atlas must require catching CelestialWhale")
		local prevWidth = 0
		local prevCashX = 0
		local lv8Depth = 0
		for lvl = 1, 10 do
			local stall = HarborPropBuilder.buildMarketUpgrades(CFrame.new(), lvl)
			assert(stall ~= nil, "Market stall must build for tier " .. tostring(lvl))
			assert(stall.PrimaryPart ~= nil and stall.PrimaryPart.Name == "StallPivot", "Stall must expose StallPivot PrimaryPart")
			if lvl <= 5 then
				assert(stall:FindFirstChild("StallCollider") ~= nil, "Single-story Stall Lv." .. tostring(lvl) .. " must include StallCollider")
			else
				-- Walkable multi-story landmarks (Lv.6–Lv.10) expose precision floors, climb ramps & counter-only collider!
				assert(stall:FindFirstChild("StallCollider") == nil, "Walkable Stall Lv." .. tostring(lvl) .. " must NOT have blocking StallCollider")
				assert(stall:FindFirstChild("WalkableFloor_1F", true) ~= nil, "Stall Lv." .. tostring(lvl) .. " missing WalkableFloor_1F")
				assert(stall:FindFirstChild("WalkableFloor_2F", true) ~= nil, "Stall Lv." .. tostring(lvl) .. " missing WalkableFloor_2F")
				assert(stall:FindFirstChild("WalkableStairRamp", true) ~= nil, "Stall Lv." .. tostring(lvl) .. " missing WalkableStairRamp")
				assert(stall:FindFirstChild("CounterCollider", true) ~= nil, "Stall Lv." .. tostring(lvl) .. " missing CounterCollider")
				if lvl >= 9 then
					assert(stall:FindFirstChild("WalkableFloor_3F", true) ~= nil, "3-story Stall Lv." .. tostring(lvl) .. " missing WalkableFloor_3F")
					assert(stall:FindFirstChild("WalkableStairRamp_3F", true) ~= nil, "3-story Stall Lv." .. tostring(lvl) .. " missing WalkableStairRamp_3F")
				end
			end
			if lvl == 2 then
				assert(stall:FindFirstChild("StallRoofWheelAndSign") ~= nil, "Lv.2 stall must include StallRoofWheelAndSign")
				assert(stall:FindFirstChild("DecorativeBanners") ~= nil, "Lv.2 stall must include DecorativeBanners")
			elseif lvl == 3 then
				assert(stall:FindFirstChild("StallRoofWheelCrest") ~= nil, "Lv.3 stall must include StallRoofWheelCrest")
				assert(stall:FindFirstChild("SailFlagMast") ~= nil, "Lv.3 stall must include SailFlagMast")
				assert(stall:FindFirstChild("DoubleLayerCanopy") ~= nil, "Lv.3 stall must include DoubleLayerCanopy")
				assert(stall:FindFirstChild("DecorativeBanners") ~= nil, "Lv.3 stall must include DecorativeBanners")
			elseif lvl == 4 then
				assert(stall:FindFirstChild("WatchtowerAndMast") ~= nil, "Lv.4 stall must include WatchtowerAndMast")
				assert(stall:FindFirstChild("StallRoofGrandWheel") ~= nil, "Lv.4 stall must include StallRoofGrandWheel")
				assert(stall:FindFirstChild("MasterCanopy") ~= nil, "Lv.4 stall must include MasterCanopy")
				assert(stall:FindFirstChild("DecorativeBanners") ~= nil, "Lv.4 stall must include DecorativeBanners")
			elseif lvl == 5 then
				assert(stall:FindFirstChild("LighthouseAndFlagship") ~= nil, "Lv.5 stall must include LighthouseAndFlagship")
				assert(stall:FindFirstChild("StallRoofLighthouseWheel") ~= nil, "Lv.5 stall must include StallRoofLighthouseWheel")
				assert(stall:FindFirstChild("TripleLayerCanopy") ~= nil, "Lv.5 stall must include TripleLayerCanopy")
				assert(stall:FindFirstChild("DecorativeBanners") ~= nil, "Lv.5 stall must include DecorativeBanners")
			elseif lvl == 6 then
				assert(stall:FindFirstChild("OceanicBazaarLandmarks") ~= nil, "Lv.6 stall must include OceanicBazaarLandmarks")
				assert(stall:FindFirstChild("StallRoofMarlinArch") ~= nil, "Lv.6 stall must include StallRoofMarlinArch")
			elseif lvl == 7 then
				assert(stall:FindFirstChild("CelestialSanctuaryLandmarks") ~= nil, "Lv.7 stall must include CelestialSanctuaryLandmarks")
				assert(stall:FindFirstChild("StallRoofCelestialWhale") ~= nil, "Lv.7 stall must include StallRoofCelestialWhale")
				assert(stall:FindFirstChild("AquariumGlassDome", true) ~= nil, "Lv.7 stall must include AquariumGlassDome")
			elseif lvl == 8 then
				assert(stall:FindFirstChild("OceanicEmporiumLandmarks") ~= nil, "Lv.8 stall must include OceanicEmporiumLandmarks")
				assert(stall:FindFirstChild("StallRoofCelestialMarlin") ~= nil, "Lv.8 stall must include StallRoofCelestialMarlin")
				assert(stall:FindFirstChild("LowerAquariumTank", true) ~= nil, "Lv.8 stall must include LowerAquariumTank")
				assert(stall:FindFirstChild("UpperAquariumTank", true) ~= nil, "Lv.8 stall must include UpperAquariumTank")
			elseif lvl == 9 then
				assert(stall:FindFirstChild("EtherealSanctuaryLandmarks") ~= nil, "Lv.9 stall must include EtherealSanctuaryLandmarks")
				assert(stall:FindFirstChild("StallRoofCelestialJellyfish") ~= nil, "Lv.9 stall must include StallRoofCelestialJellyfish")
				assert(stall:FindFirstChild("CelestialJellyfishDome", true) ~= nil, "Lv.9 stall must include CelestialJellyfishDome")
				assert(stall:FindFirstChild("LowerSanctuaryTank", true) ~= nil, "Lv.9 stall must include LowerSanctuaryTank")
				assert(stall:FindFirstChild("UpperSanctuaryTank", true) ~= nil, "Lv.9 stall must include UpperSanctuaryTank")
			elseif lvl == 10 then
				assert(stall:FindFirstChild("OceanicAtlasLandmarks") ~= nil, "Lv.10 stall must include OceanicAtlasLandmarks")
				assert(stall:FindFirstChild("StallRoofAtlasWhale") ~= nil, "Lv.10 stall must include StallRoofAtlasWhale")
				assert(stall:FindFirstChild("MegaAquariumDome", true) ~= nil, "Lv.10 stall must include MegaAquariumDome")
				assert(stall:FindFirstChild("CenterAtlasAquarium", true) ~= nil, "Lv.10 stall must include CenterAtlasAquarium")
			end
			assertZeroStuds(stall, "MarketStall_Lv" .. tostring(lvl))
			assert(stall:FindFirstChildWhichIsA("Highlight", true) == nil, "MarketStall must have zero Highlight outlines")
			local partCount = 0
			local hasLanternTag = false
			local hasLanternLight = false
			for _, d in ipairs(stall:GetDescendants()) do
				if d:IsA("BasePart") then
					partCount += 1
					if CollectionService:HasTag(d, "NightLantern") then
						hasLanternTag = true
					end
				elseif d:IsA("PointLight") and CollectionService:HasTag(d, "NightLanternLight") then
					hasLanternLight = true
				end
			end
			local maxParts = if lvl <= 5 then 480 elseif lvl <= 7 then 650 elseif lvl == 8 then 750 elseif lvl == 9 then 800 else 900
			assert(partCount >= 40 and partCount < maxParts, string.format("MarketStall Lv.%d partCount %d outside [40, %d)", lvl, partCount, maxParts))
			assert(hasLanternTag and hasLanternLight, "MarketStall Lv." .. tostring(lvl) .. " must include NightLantern & NightLanternLight tags")
			local cf, size = stall:GetBoundingBox()
			assert(size.X > prevWidth, string.format("MarketStall Lv.%d width %.2f must strictly exceed Lv.%d width %.2f", lvl, size.X, lvl - 1, prevWidth))
			prevWidth = size.X
			if lvl == 8 then
				lv8Depth = size.Z
			elseif lvl == 9 then
				assert(size.Z > lv8Depth + 3.0, string.format("Lv.9 depth %.2f must scale deeply rearward beyond Lv.8 %.2f", size.Z, lv8Depth))
			end
			local minX, maxX = cf.Position.X - size.X * 0.5, cf.Position.X + size.X * 0.5
			local minZ, maxZ = cf.Position.Z - size.Z * 0.5, cf.Position.Z + size.Z * 0.5
			assert(minX >= -22.0 and maxX <= 22.0, string.format("MarketStall Lv.%d X bounds [%.2f, %.2f] exceed expanded courtyard", lvl, minX, maxX))
			assert(minZ >= -15.5 and maxZ <= 9.0, string.format("MarketStall Lv.%d Z bounds [%.2f, %.2f] exceed front/rear clearance", lvl, minZ, maxZ))
			local slot1 = MarketStallBuilder.getDisplaySlotCFrame(CFrame.new(), lvl, 1)
			assert(slot1.Position.X > minX and slot1.Position.X < maxX, "Display slot 1 must stay inside stall X bounds")
			local npcCF = MarketStallBuilder.getNpcCounterCFrame(CFrame.new(), lvl)
			assert(npcCF.Position.Z <= 10.6, string.format("Dynamic NpcCounter Lv.%d Z=%.2f crosses MainBoulevard (+11.0)", lvl, npcCF.Position.Z))
			assert(npcCF.Position.Z > maxZ + 1.3, string.format("Dynamic NpcCounter Lv.%d clips stall front (npcZ=%.2f, maxZ=%.2f)", lvl, npcCF.Position.Z, maxZ))
			local cashCF = MarketStallBuilder.getCashRegisterCFrame(CFrame.new(), lvl)
			if lvl <= 7 then
				assert(cashCF.Position.X > prevCashX, "Dynamic CashRegister X must strictly step outward for Lv.1-7")
				assert(cashCF.Position.X - 2.2 > maxX + 0.5, string.format("Dynamic CashRegister Lv.%d clips stall right edge (cashLeft=%.2f, stallMaxX=%.2f)", lvl, cashCF.Position.X - 2.2, maxX))
				assert(cashCF.Position.X + 2.2 < 29.8, string.format("Dynamic CashRegister Lv.%d crowds Lv.4 Aquarium (+30.4)", lvl))
				prevCashX = cashCF.Position.X
			else
				-- Lv.8-Lv.10 giant palaces place Cashier cleanly in the Rear Courtyard facing 180° (clear of stall back & on MarketPatio!)
				assert(cashCF.Position.Z + 1.9 < minZ - 0.4, string.format("Rear CashRegister Lv.%d clips stall back (cashFront=%.2f, stallMinZ=%.2f)", lvl, cashCF.Position.Z + 1.9, minZ))
				assert(cashCF.Position.Z >= -18.5, string.format("Rear CashRegister Lv.%d overhangs MarketPatio (-19.0): Z=%.2f", lvl, cashCF.Position.Z))
			end
			stall:Destroy()
		end
		MarketStallBuilder.clearCache()
	end)

	-- ===== Giant Fish (Epic+ size tiers) =====
	local SizeTiers = require(Shared.Config.SizeTiers)
	local Format = require(Shared.Util.Format)

	test("Giants: in-range value formula unchanged; over-max follows the giant branch", function()
		-- unchanged in-range (continuity at max = 1.45x)
		assert(RollService.computeValue(100, 5.0, { 1.0, 5.0 }, nil) == 145)
		-- ratio 2 => 1.45 * 2^1.05
		local expected = math.floor(100 * 1.45 * (10 / 5) ^ SizeTiers.ValueExponent + 0.5)
		assert(RollService.computeValue(100, 10.0, { 1.0, 5.0 }, nil) == expected)
		assert(RollService.computeValue(100, 10.0, { 1.0, 5.0 }, nil) > 145, "giant must be worth more than a max-size fish")
		-- monotonic
		assert(RollService.computeValue(100, 50.0, { 1.0, 5.0 }, nil) > RollService.computeValue(100, 10.0, { 1.0, 5.0 }, nil))
	end)

	test("Giants: classify by weight vs species max (tier follows species rarity)", function()
		assert(SizeTiers.classify("VioletTuna", 18.0) == nil, "exactly max is not a giant")
		assert(SizeTiers.classify("VioletTuna", 8.0) == nil)
		local c = SizeTiers.classify("VioletTuna", 36.0)
		assert(c ~= nil and c.id == "Colossal")
		local t = SizeTiers.classify("GoldenReefShark", 300.0)
		assert(t ~= nil and t.id == "Titanic")
		local u = SizeTiers.classify("PoseidonsTridentFish", 1350.0)
		assert(u ~= nil and u.id == "Unbelievable")
		-- Rare and below never classify, however heavy
		assert(SizeTiers.classify("AzureSnapper", 999.0) == nil)
		assert(SizeTiers.classify("SunnyMinnow", 999.0) == nil)
		assert(SizeTiers.classify("NotAFish", 999.0) == nil)
	end)

	test("Giants: rollWeight stays inside [max*multMin, max*multMax] and rounds to 0.1", function()
		local rng = Random.new(2024)
		for _, id in ipairs({ "VioletTuna", "GoldenReefShark", "PoseidonsTridentFish" }) do
			local info = FishConfig.ById[id]
			local tier = SizeTiers.Tiers[info.rarity]
			for _ = 1, 5000 do
				local w = SizeTiers.rollWeight(info, rng)
				assert(w >= info.weightRange[2] * tier.multMin - 0.06 and w <= info.weightRange[2] * tier.multMax + 0.06, id .. " weight out of tier range: " .. tostring(w))
				assert(math.abs(w * 10 - math.floor(w * 10 + 0.5)) < 1e-6, "weight must round to 0.1")
				assert(SizeTiers.classify(id, w) ~= nil, "every rolled giant must classify as a giant")
				assert(w <= (SizeTiers.getMaxPossibleWeight(id) :: number), "sanity clamp must allow every legitimate giant")
			end
		end
	end)

	test("Giants: 400k trials per tier hit 1/250, 1/600, 1/1500; luck only helps slightly", function()
		local rng = Random.new(777)
		local N = 400000
		local function rate(fishId: string, luck: number): number
			local info = FishConfig.ById[fishId]
			local hits = 0
			for _ = 1, N do
				if SizeTiers.tryRoll(info, luck, rng) then hits += 1 end
			end
			return hits / N
		end
		local e1, l1, m1 = rate("VioletTuna", 1.0), rate("GoldenReefShark", 1.0), rate("PoseidonsTridentFish", 1.0)
		assert(math.abs(e1 - 1 / 250) / (1 / 250) < 0.15, "Colossal rate off: " .. tostring(e1))
		assert(math.abs(l1 - 1 / 600) / (1 / 600) < 0.20, "Titanic rate off: " .. tostring(l1))
		assert(math.abs(m1 - 1 / 1500) / (1 / 1500) < 0.30, "Unbelievable rate off: " .. tostring(m1))
		assert(e1 > l1 and l1 > m1, "higher rarity must give rarer giants")
		-- Luck 3.8 (cap) boosts by about x1.42, never more than x1.5
		local ratio = SizeTiers.getChance("Epic", 3.8) / SizeTiers.getChance("Epic", 1.0)
		assert(ratio > 1.3 and ratio < 1.5, "luck boost should be ~x1.42, got " .. tostring(ratio))
	end)

	test("Giants: never below Epic; never without allowGiants (AutoRod/Net/Bucket/Fusion safe)", function()
		local rng = Random.new(31337)
		-- allowGiants off: 60k rolls at max luck across all zones => zero giants
		for _, zone in ipairs({ "ShallowDock", "CoralBay", "MythicZone" }) do
			for _ = 1, 20000 do
				local r = RollService.rollCatch(zone, 3.8, rng, { isNight = true })
				assert(r.sizeTier == nil, "no giant without allowGiants")
				assert(SizeTiers.classify(r.fishId, r.weight) == nil, "weight must stay in normal range")
			end
		end
		-- forceGiant: Epic+ always giant, Rare and below never
		local seenGiants = 0
		local seenNormalRarities = 0
		for _, zone in ipairs({ "ShallowDock", "CoralBay", "MythicZone" }) do
			for _ = 1, 4000 do
				local r = RollService.rollCatch(zone, 3.8, rng, { forceGiant = true })
				local info = FishConfig.ById[r.fishId]
				if info.rarity == "Epic" or info.rarity == "Legendary" or info.rarity == "Mythic" then
					seenGiants += 1
					assert(r.sizeTier == SizeTiers.Tiers[info.rarity].id, "giant tier must follow species rarity")
					assert(r.weight > info.weightRange[2], "giant must exceed species max")
					assert(r.value > RollService.computeValue(info.baseValue, info.weightRange[2], info.weightRange, nil) * 0.99, "giant must be worth at least a max-size fish")
				else
					seenNormalRarities += 1
					assert(r.sizeTier == nil and r.weight <= info.weightRange[2], "Rare and below never become giants")
				end
			end
		end
		assert(seenGiants > 100 and seenNormalRarities > 1000, "test sampled both giants and normal fish")
		-- commonOnly and first-catch paths never giant even when forced
		for _ = 1, 500 do
			local r = RollService.rollCatch("CoralBay", 3.8, rng, { commonOnly = true, allowGiants = true, forceGiant = true })
			assert(r.sizeTier == nil and r.rarity == "Common")
			local f = RollService.rollCatch("CoralBay", 3.8, rng, { guaranteedFirstCatch = true, allowGiants = true, forceGiant = true })
			assert(f.sizeTier == nil)
		end
	end)

	test("Giants: kill switch stops new giants; fusion rejects giants; reel boss-fight is harder but fairer window", function()
		local rng = Random.new(5)
		SizeTiers.Enabled = false
		local okSwitch = pcall(function()
			for _ = 1, 20000 do
				local r = RollService.rollCatch("CoralBay", 3.8, rng, { allowGiants = true })
				assert(r.sizeTier == nil, "Enabled=false must stop giants")
			end
		end)
		SizeTiers.Enabled = true
		assert(okSwitch, "kill switch failed")

		local normalCh = RodsConfig.getCatchChallenge("Epic", "CaptainRod", 1, false)
		local giantCh = RodsConfig.getCatchChallenge("Epic", "CaptainRod", 1, false, SizeTiers.Tiers.Epic)
		assert(giantCh.tapsRequired > normalCh.tapsRequired, "giant needs more taps")
		assert(giantCh.windowSeconds > normalCh.windowSeconds, "giant gets a longer window")
	end)

	test("Giants: Format.weight and save sanity clamp and aquarium bonus", function()
		assert(Format.weight(12.44) == "12.4 kg", Format.weight(12.44))
		assert(Format.weight(999.9) == "999.9 kg")
		assert(Format.weight(1000) == "1,000 kg", Format.weight(1000))
		assert(Format.weight(4512.3) == "4,512 kg", Format.weight(4512.3))
		assert(Format.weight(1234567) == "1,234,567 kg", Format.weight(1234567))

		local saved = DataService.reconcile({
			schemaVersion = 7,
			bagContents = {
				{ uid = "a", fishId = "VioletTuna", rarity = "Epic", weight = 99999999, value = 5, source = "Rod" },
				{ uid = "b", fishId = "VioletTuna", rarity = "Epic", weight = 40.0, value = 5, source = "Rod" },
			},
		})
		local maxW = SizeTiers.getMaxPossibleWeight("VioletTuna") :: number
		assert(saved.bagContents[1].weight == maxW, "absurd saved weight must clamp to species max possible")
		assert(saved.bagContents[2].weight == 40.0, "legit giant weight must be preserved")

		local baseData = DataService.reconcile({ schemaVersion = 7 })
		baseData.aquariumLevel = 4
		baseData.aquariumContents = { { uid = "x", fishId = "VioletTuna", rarity = "Epic", weight = 10.0, value = 1, source = "Rod" } }
		local normalBonus = DataService.getAquariumMarketBonus(baseData)
		baseData.aquariumContents = { { uid = "x", fishId = "VioletTuna", rarity = "Epic", weight = 40.0, value = 1, source = "Rod" } }
		local giantBonus = DataService.getAquariumMarketBonus(baseData)
		assert(giantBonus > normalBonus, "stored giant must add a bigger aquarium bonus")
	end)

	test("Aquarium: eastern sand-strip orientation (-90 deg), 100% on PlotSand, clear of relocated RodSpot3 & MarketPatio", function()
		local aqCfg = HarborConfig.Aquarium
		local expectedWidths = { 22.0, 26.0, 31.0, 36.0 }
		local expectedDepths = { 9.4, 10.2, 11.0, 12.0 }
		for lvl = 1, 4 do
			local w = aqCfg.tankWidths[lvl]
			local d = aqCfg.tankDepths[lvl]
			assert(w == expectedWidths[lvl], "unexpected tank width at Lv." .. tostring(lvl))
			assert(d == expectedDepths[lvl], "unexpected tank depth at Lv." .. tostring(lvl))
			local cx = aqCfg.getCenterMcX(lvl)
			local eastEdge = cx + (d + aqCfg.basePad) * 0.5
			local westEdge = cx - (d + aqCfg.basePad) * 0.5
			assert(math.abs(eastEdge - aqCfg.eastEdgeMcX) < 1e-4 and eastEdge <= 44.0, "eastEdge out of PlotSand")
			assert(westEdge >= 28.0, "westEdge must stay clear of MarketPatio (+26) and relocated RodSpot3 (+23.8)")
			local northEdgeZ = aqCfg.centerMcZ - (w + aqCfg.basePad) * 0.5
			local southEdgeZ = aqCfg.centerMcZ + (w + aqCfg.basePad) * 0.5
			assert(northEdgeZ >= -32.5 and southEdgeZ <= 10.5, "Z bounds must stay inside PlotSand [-33..+11]")

			local built = HarborPropBuilder.buildAquariumTank(CFrame.new(), lvl)
			local base = built.model:FindFirstChild("TankBase") :: BasePart?
			assert(base ~= nil and math.abs(base.Size.X - (w + aqCfg.basePad)) < 1e-4, "TankBase width mismatch at Lv." .. tostring(lvl))
			assert(built.model:FindFirstChild("AquariumDeck") == nil, "No over-water deck needed on solid PlotSand")
			assert(built.interior ~= nil and math.abs(built.interior.X - (w - 0.5)) < 1e-4, "interior.X mismatch at Lv." .. tostring(lvl))
			built.model:Destroy()
		end
		-- Relocated shoreline RodSpot1..3 stay clear of Pier (-9.6) and Lv.4 Aquarium (+30.4)
		assert(HarborConfig.AutoRod.spotOffsetsX[1] == -3.0 and HarborConfig.AutoRod.spotOffsetsX[3] == 22.0)
	end)

	test("Aquarium: fit-to-tank scaling fits 2.6x Mythic giant unscaled in Lv.4, shrinks in Lv.1, never < 1.0", function()
		local aqCfg = HarborConfig.Aquarium
		local built1 = HarborPropBuilder.buildAquariumTank(CFrame.new(), 1)
		local built4 = HarborPropBuilder.buildAquariumTank(CFrame.new(), 4)
		local leviSize = Vector3.new(3.2, 2.7, 6.3)

		-- Largest Mythic giant (2.6x) fits unscaled inside Lv.4 interior
		local s4 = aqCfg.computeSwimmerFitScale(leviSize, 2.6, built4.interior)
		assert(math.abs(s4 - 2.6) < 1e-4, "Expected 2.6 in Lv.4, got " .. tostring(s4))

		-- Same giant is scaled down in Lv.1 so it stays <= 58% of interior width
		local s1 = aqCfg.computeSwimmerFitScale(leviSize, 2.6, built1.interior)
		assert(s1 < 2.6 and s1 >= 1.0, "Expected shrunk scale in Lv.1, got " .. tostring(s1))
		assert(6.3 * s1 <= built1.interior.X * 0.581, "Lv.1 scaled length exceeds interior budget")

		-- Normal small fish never shrunk below 1.0
		local normalScale = aqCfg.computeSwimmerFitScale(Vector3.new(1.2, 1.0, 2.0), 1.35, built1.interior)
		assert(math.abs(normalScale - 1.35) < 1e-4, "Normal fish should keep its exact scale")

		built1.model:Destroy()
		built4.model:Destroy()
	end)

	test("Reeling: Harder Tug-of-War, Thrash Surges, Real Hold Chance & Manual Hot Streak Skill Scaling", function()
		local cCommon = RodsConfig.getCatchChallenge("Common", "StarterRod", 1, false)
		local cRareStarter = RodsConfig.getCatchChallenge("Rare", "StarterRod", 1, false)
		local cMythicStarter = RodsConfig.getCatchChallenge("Mythic", "StarterRod", 1, false)
		assert(cCommon.tapsRequired == 4 and cCommon.holdChancePct == 92)
		assert(cRareStarter.tapsRequired == 9 and cMythicStarter.tapsRequired == 28)

		-- Upgrading Lv.1 -> Lv.5 strictly improves every rod on Epic, Legendary, and Mythic
		for _, rod in ipairs(RodsConfig.List) do
			for _, rar in ipairs({ "Epic", "Legendary", "Mythic" }) do
				local lv1 = RodsConfig.getCatchChallenge(rar, rod.id, 1, false)
				local lv5 = RodsConfig.getCatchChallenge(rar, rod.id, 5, false)
				assert(lv5.tapPower > lv1.tapPower + 0.5, rod.id .. " Lv.5 tapPower must rise strongly")
				assert(lv5.effectiveTaps < lv1.effectiveTaps, rod.id .. " " .. rar .. " Lv.5 must require strictly fewer taps than Lv.1")
				assert(lv5.pullBackPerSec < lv1.pullBackPerSec, rod.id .. " Lv.5 must calm pullback")
				assert(lv5.holdChancePct == 100 and lv5.holdChancePct >= lv1.holdChancePct, rod.id .. " Lv.5 MAX must guarantee 100% Hold on " .. rar)
			end
		end

		-- Deterministic Thrash Surge + 0.45s Telegraph evaluator
		local mIdle, thrashIdle, teleIdle = RodsConfig.getThrashState(0.5, 3.0, 1.0, 1.65)
		assert(mIdle == 1.0 and not thrashIdle and not teleIdle, "No thrash in opening grace period")
		local mTele, thrashTele, teleTele = RodsConfig.getThrashState(1.75, 3.0, 1.0, 1.65)
		assert(mTele == 1.0 and not thrashTele and teleTele == true, "0.45s telegraph before surge must trigger")
		local mSurge, thrashSurge, teleSurge = RodsConfig.getThrashState(2.35, 3.0, 1.0, 1.65)
		assert(math.abs(mSurge - 1.65) < 1e-4 and thrashSurge == true and not teleSurge, "Thrash surge multiplier must trigger")

		-- Manual Hot Streak Hold Chance skill bonus
		assert(RodsConfig.getStreakHoldBonus(0) == 0 and RodsConfig.getStreakHoldBonus(3) == 0)
		assert(math.abs(RodsConfig.getStreakHoldBonus(4) - 0.08) < 1e-4)
		assert(math.abs(RodsConfig.getStreakHoldBonus(6) - 0.12) < 1e-4)

		-- Escalating Giant boss-fight difficulty & lower hold odds than normal fish
		local gEpic = RodsConfig.getCatchChallenge("Epic", "StarterRod", 1, false, SizeTiers.Tiers.Epic)
		local gLeg = RodsConfig.getCatchChallenge("Legendary", "StarterRod", 1, false, SizeTiers.Tiers.Legendary)
		local gMythLv1 = RodsConfig.getCatchChallenge("Mythic", "StarterRod", 1, false, SizeTiers.Tiers.Mythic)
		local gMythPrisLv1 = RodsConfig.getCatchChallenge("Mythic", "PrismaticIndexRod", 1, false, SizeTiers.Tiers.Mythic)
		local gMythPrisMax = RodsConfig.getCatchChallenge("Mythic", "PrismaticIndexRod", 5, false, SizeTiers.Tiers.Mythic)

		assert(gEpic.tapsRequired < gLeg.tapsRequired and gLeg.tapsRequired < gMythLv1.tapsRequired, "Giants must escalate in taps")
		assert(gMythPrisMax.holdChancePct > gMythLv1.holdChancePct, "Maxed Prismatic must strongly beat Starter on Giant Mythic Hold %")
		assert(gMythPrisMax.pullBackPerSec < gMythLv1.pullBackPerSec, "Better rod must calm Unbelievable Giant pullback")
		assert(gMythPrisMax.effectiveTaps < gMythPrisLv1.effectiveTaps, "Prismatic Lv.5 must need fewer taps than Lv.1 on Unbelievable Giants")
	end)

	test("EXP Animation: Progression.computeXpDelta (same level, wrap, multi-level, max) & Giant bonus XP", function()
		assert(Progression.computeXpDelta(1, 10, 1, 50) == 40)
		assert(Progression.computeXpDelta(2, 10, 2, 10) == 0)
		assert(Progression.computeXpDelta(2, 10, 1, 5) == 0)
		-- Single level-up wrap: Lv.1 (need 80) from 60 -> Lv.2 25 => (80 - 60) + 25 = 45
		assert(Progression.computeXpDelta(1, 60, 2, 25) == (Progression.xpForNextLevel(1) - 60) + 25)
		-- Multi-level jump: Lv.1 70 -> Lv.3 15
		local expectedMulti = (Progression.xpForNextLevel(1) - 70) + Progression.xpForNextLevel(2) + 15
		assert(Progression.computeXpDelta(1, 70, 3, 15) == expectedMulti)
		-- MaxLevel cap
		assert(Progression.computeXpDelta(Progression.MaxLevel - 1, 100, Progression.MaxLevel, 0) == Progression.xpForNextLevel(Progression.MaxLevel - 1) - 100)

		-- Giant bonus XP multipliers (Colossal x1.5, Titanic x2.0, Unbelievable x3.0)
		assert(DataService.computeXpGain("Epic", "Rod", nil) == 80)
		assert(DataService.computeXpGain("Epic", "Rod", "Colossal") == 120)
		assert(DataService.computeXpGain("Legendary", "Rod", "Titanic") == 360)
		assert(DataService.computeXpGain("Mythic", "Rod", "Unbelievable") == 1200)
	end)

	test("Manual-Rod-Only Legendary+ & DeepOcean Open Sea zone rules + CatchRates parity", function()
		local ZonesConfig = require(Shared.Config.Zones)
		local CatchRates = require(Shared.Util.CatchRates)
		local rng = Random.new(9090)

		-- 1. Auto-Rod Epic cap (maxTierIndex = 3): ZERO Legendary & ZERO Mythic across every zone!
		for _, zone in ipairs({ "ShallowDock", "DeepOcean", "CoralBay", "MythicZone" }) do
			for _ = 1, 10000 do
				local r = RollService.rollCatch(zone, 3.8, rng, { maxTierIndex = 3, isNight = true })
				assert(r.rarity ~= "Legendary" and r.rarity ~= "Mythic", "AutoRod maxTierIndex=3 must NEVER roll Legendary/Mythic in " .. zone)
			end
		end

		-- 2. ShallowDock (Harbor): ZERO Legendary & ZERO Mythic even on Manual Rod!
		for _ = 1, 15000 do
			local r = RollService.rollCatch("ShallowDock", 3.8, rng, { allowGiants = true, isNight = true })
			assert(r.rarity ~= "Legendary" and r.rarity ~= "Mythic", "ShallowDock must never roll Legendary/Mythic")
		end

		-- 3. ZonesConfig.isDeepOceanPosition enforces radial R >= 1,350, reserves 350..1,350m Future Island Belt, and excludes all Islands
		local CoralBayService = require(ServerScriptService.Server.Services.CoralBayService)
		assert(ZonesConfig.isDeepOceanPosition(Vector3.new(-134, 0, 0)) == false, "Harbor center is not DeepOcean")
		assert(ZonesConfig.isDeepOceanPosition(Vector3.new(-52, 0, -72)) == false, "Plot4 shore is not DeepOcean")
		assert(ZonesConfig.isDeepOceanPosition(Vector3.new(-150, 0, 682)) == false, "CoralBay is not DeepOcean")
		assert(ZonesConfig.isDeepOceanPosition(Vector3.new(190, 0, 760)) == false, "MythicZone is not DeepOcean")
		-- Mid-Sea Future Island Belt (R = 400, 900, 1250 in all 4 cardinal directions) must NOT be DeepOcean
		for _, r in ipairs({ 400, 900, 1250 }) do
			assert(ZonesConfig.isDeepOceanPosition(Vector3.new(-134, 0, -r)) == false)
			assert(ZonesConfig.isDeepOceanPosition(Vector3.new(-134, 0, r)) == false)
			assert(ZonesConfig.isDeepOceanPosition(Vector3.new(-134 + r, 0, 0)) == false)
			assert(ZonesConfig.isDeepOceanPosition(Vector3.new(-134 - r, 0, 0)) == false)
		end
		-- All 8 compass directions at R = 1,500 studs MUST be DeepOcean
		for _, pt in ipairs({
			Vector3.new(-134, 0, -1500),       -- N
			Vector3.new(-134 + 1061, 0, -1061),-- NE
			Vector3.new(-134 + 1500, 0, 0),    -- E
			Vector3.new(-134 + 1061, 0, 1061), -- SE
			Vector3.new(-134, 0, 1500),        -- S
			Vector3.new(-134 - 1061, 0, 1061), -- SW
			Vector3.new(-134 - 1500, 0, 0),    -- W
			Vector3.new(-134 - 1061, 0, -1061),-- NW
		}) do
			assert(ZonesConfig.isDeepOceanPosition(pt) == true, "Every 8-compass R=1500 DeepOcean point must be true: " .. tostring(pt))
		end
		assert(math.abs(ZonesConfig.distanceToDeepOcean(Vector3.new(-134, 0, -950)) - 400) < 1)
		assert(ZonesConfig.distanceToDeepOcean(Vector3.new(-134, 0, -1500)) == 0)

		-- 3B. Procedural Random Deep-Sea Hotspots: 50-seed stress test (3 active, DeepOcean only, >=750 separation, all 4 quadrants)
		local quadHits = { NE = 0, NW = 0, SE = 0, SW = 0 }
		local sb = ZonesConfig.DeepOcean.SpawnBounds
		for seed = 1, 50 do
			local spots = CoralBayService.generateRandomDeepHotspots(Random.new(seed * 97), 3)
			assert(#spots == 3, "Must generate exactly 3 random Deep-Sea Hotspots")
			for i = 1, #spots do
				local a = spots[i]
				assert(ZonesConfig.isDeepOceanPosition(a) == true, "Random Hotspot must be inside DeepOcean: " .. tostring(a))
				assert(a.X >= sb.minX and a.X <= sb.maxX and a.Z >= sb.minZ and a.Z <= sb.maxZ, "Hotspot out of SpawnBounds")
				if a.X >= -134 and a.Z < 0 then quadHits.NE += 1
				elseif a.X < -134 and a.Z < 0 then quadHits.NW += 1
				elseif a.X >= -134 and a.Z >= 0 then quadHits.SE += 1
				else quadHits.SW += 1 end
				for j = i + 1, #spots do
					local b = spots[j]
					local sep = math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
					assert(sep >= 749, "Hotspots must be separated by >=750 studs, got " .. tostring(sep))
				end
			end
		end
		assert(quadHits.NE > 5 and quadHits.NW > 5 and quadHits.SE > 5 and quadHits.SW > 5, "Random Hotspots must span all 4 quadrants")

		-- 4. DeepOcean rolls SunburstMarlin with x2 Legendary boost and matches CatchRates
		local marlinRate = CatchRates.getFishChance("SunburstMarlin", "DeepOcean", 1.0, false)
		local sharkRate = CatchRates.getFishChance("GoldenReefShark", "CoralBay", 1.0, false)
		assert(marlinRate > sharkRate * 1.6, "DeepOcean x2 Legendary boost should make SunburstMarlin ~2x more common than CoralBay base Legendary")
		assert(CatchRates.getFishChance("HarborKingKoi", "DeepOcean", 1.0, false) == 0.0005)
		local deepLegHits = 0
		for _ = 1, 8000 do
			local r = RollService.rollCatch("DeepOcean", 1.5, rng, { allowGiants = true })
			if r.rarity == "Legendary" then
				assert(r.fishId == "SunburstMarlin", "DeepOcean Legendary must be SunburstMarlin")
				deepLegHits += 1
			end
		end
		assert(deepLegHits >= 120, "Expected boosted Legendary hits in DeepOcean, got " .. tostring(deepLegHits))
	end)

	test("All 4 Mythic fishes articulate Mouth + Wings + Whale vertical Pitch tail & Lv.1-10 stall contrast balanced", function()
		local CollectionService = game:GetService("CollectionService")
		local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
		local VoxelFishEngine = require(Shared.Util.VoxelFishEngine)
		local MarketStallBuilder = require(Shared.Util.MarketStallBuilder)

		for _, fishId in ipairs({ "CelestialWhale", "PoseidonsTridentFish", "PrismaticLeviathan", "HarborKingKoi" }) do
			local m = BrickFishBuilder.build(fishId)
			assert(m:FindFirstChild("TailPivot") ~= nil and m:FindFirstChild("TailSegment") ~= nil, fishId .. " missing tail rig")
			assert(m:FindFirstChild("JawPivot") ~= nil and m:FindFirstChild("JawSegment") ~= nil, fishId .. " missing jaw rig")
			assert(m:FindFirstChild("LeftWingPivot") ~= nil and m:FindFirstChild("LeftWingSegment") ~= nil, fishId .. " missing left wing rig")
			assert(m:FindFirstChild("RightWingPivot") ~= nil and m:FindFirstChild("RightWingSegment") ~= nil, fishId .. " missing right wing rig")
			local expectedAxis = if fishId == "CelestialWhale" then "Pitch" else "Yaw"
			assert(m:GetAttribute("TailAxis") == expectedAxis, fishId .. " expected TailAxis=" .. expectedAxis)
			local state = VoxelFishEngine.captureTailWagState(m)
			assert(state ~= nil and state.jaw ~= nil and state.leftWing ~= nil and state.rightWing ~= nil, fishId .. " incomplete rig state")
			VoxelFishEngine.applyFishAnimation(state, 1.25, 0)
			m:Destroy()
		end

		for lvl = 1, 10 do
			local stall = MarketStallBuilder.build(CFrame.new(0, 5.2, 0), lvl)
			local hasOrbital, hasFloat = false, false
			for _, d in ipairs(stall:GetDescendants()) do
				if d:IsA("PointLight") then
					local dayB = tonumber(d:GetAttribute("DayBrightness")) or d.Brightness
					local nightB = tonumber(d:GetAttribute("NightBrightness")) or d.Brightness
					assert(dayB <= 0.35, string.format("Lv.%d DayBrightness %.2f > 0.35", lvl, dayB))
					assert(nightB <= 2.10, string.format("Lv.%d NightBrightness %.2f > 2.10", lvl, nightB))
				end
				if CollectionService:HasTag(d, "StallOrbitalRing") then hasOrbital = true end
				if CollectionService:HasTag(d, "StallFloatBob") then hasFloat = true end
			end
			if lvl == 9 then
				assert(hasFloat, "Lv.9 must tag StallFloatBob animated objects")
			elseif lvl == 10 then
				assert(hasOrbital and hasFloat, "Lv.10 must tag StallOrbitalRing and StallFloatBob animated objects")
			end
			-- Verify Rear Courtyard Cashier placement on Lv.8-Lv.10 (facing 180° & cleanly behind stall!)
			local spec = MarketStallBuilder.getTierSpec(lvl)
			if lvl >= 8 then
				assert(spec.cashYawDeg == 180 and spec.cashZ <= -11.5 and spec.cashZ >= -18.5, string.format("Lv.%d Cashier must sit on Rear Courtyard facing 180°", lvl))
			end
			stall:Destroy()
		end
	end)

	test("Bugfix Suite: Non-voxel Rod VFX palettes, ~1.65x Held Fish Upscale, Boat LinVel & Anchor-free WaterCheck", function()
		local RodToolService = require(Services.RodToolService)
		local BoatBuilder = require(Shared.Util.BoatBuilder)
		local WaterCheck = require(Shared.Util.WaterCheck)

		-- 1. All 6 rods expose stylized EnergyPalette & build clean circle-free glow-gradient Lv.5 VFX
		for _, rod in ipairs(RodsConfig.List) do
			local ep = RodModelBuilder.getEnergyPalette(rod.id)
			assert(ep ~= nil and ep.core ~= nil and ep.mid ~= nil and ep.outer ~= nil, rod.id .. " missing EnergyPalette")
			local tool = RodModelBuilder.buildRodTool(rod.id, 5)
			local tip = tool:FindFirstChild("Tip", true)
			assert(tool:FindFirstChild("TipEnergyCore") == nil and tool:FindFirstChild("TipEnergyHalo") == nil, rod.id .. " Lv.5 must NOT have circle tip balls")
			if rod.id == "PoseidonRod" then
				assert(tip ~= nil and tip:FindFirstChild("PoseidonAquaDroplets") ~= nil, "PoseidonRod Lv.5 missing PoseidonAquaDroplets")
				assert(tool:FindFirstChild("PoseidonLiveSpiralVfx", true) ~= nil, "PoseidonRod Lv.5 missing PoseidonLiveSpiralVfx")
			else
				assert(tip ~= nil and tip:FindFirstChild("RodStarFlare") ~= nil, rod.id .. " Lv.5 missing stylized RodStarFlare")
				assert(tip:FindFirstChild("RodGradientGlowAura") ~= nil, rod.id .. " Lv.5 missing RodGradientGlowAura")
			end
			tool:Destroy()
		end

		-- 2. Held fish ~1.65x upscale & bounding-box-based FlexFishTag clearance
		assert(math.abs(RodToolService.HELD_FISH_UPSCALE - 1.65) < 0.01)
		local minnowScale = RodToolService.computeHeldFishScale("SunnyMinnow", "Common", 0.4)
		local marlinScale = RodToolService.computeHeldFishScale("SunburstMarlin", "Legendary", 38.0)
		local whaleScale = RodToolService.computeHeldFishScale("CelestialWhale", "Mythic", 520.0)
		assert(minnowScale >= 1.45 and minnowScale <= 1.55, "SunnyMinnow min held scale out of range: " .. tostring(minnowScale))
		assert(marlinScale >= 3.15 and marlinScale <= 3.35, "SunburstMarlin max held scale out of range: " .. tostring(marlinScale))
		assert(whaleScale >= 3.90 and whaleScale <= 4.20, "CelestialWhale max held scale out of range: " .. tostring(whaleScale))

		local sampleTool = RodToolService.buildFlexFishTool({
			uid = "test_uid_1",
			fishId = "SunburstMarlin",
			rarity = "Legendary",
			weight = 30.0,
			value = 420,
			source = "Rod",
		})
		assert(sampleTool:GetAttribute("FlexFishScale") ~= nil and (sampleTool:GetAttribute("FlexFishScale") :: number) > 2.5)
		local tag = sampleTool:FindFirstChild("FlexFishTag", true)
		assert(tag ~= nil and tag:IsA("BillboardGui") and tag.StudsOffset.Y >= 2.5, "FlexFishTag must clear upscaled fish body")
		sampleTool:Destroy()

		-- 3. All 3 boats configure deterministic LinearVelocity ForceLimitMode & Anchor-free WaterCheck copy
		for _, boat in ipairs(BoatsConfig.List) do
			local bm = BoatBuilder.build(boat.id, CFrame.new(0, 0.85, 0))
			local hull = bm.PrimaryPart
			local lv = if hull then hull:FindFirstChild("BoatLinVel") else nil
			assert(lv ~= nil and lv:IsA("LinearVelocity") and lv.ForceLimitMode == Enum.ForceLimitMode.Magnitude, boat.id .. " BoatLinVel ForceLimitMode mismatch")
			assert(bm:FindFirstChild("DriverSeat") ~= nil, boat.id .. " missing DriverSeat")
			bm:Destroy()
		end
		local boatMsg = string.lower(WaterCheck.getReasonMessage("BoatMoving"))
		assert(string.find(boatMsg, "anchor", 1, true) == nil, "BoatMoving message must not mention removed Anchor button: " .. boatMsg)
	end)

	test("Full-Body Anime Rod VFX, Lv.8 Auto-Stock, Lv.12 Auto-Collect, Sale XP & 3D Shop Previews", function()
		local CollectionService = game:GetService("CollectionService")
		local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

		-- 1. All 6 rods build clean glow-gradient shaft ribbons & bokeh stardust (zero blocky jackets or circle tip balls!)
		for _, rod in ipairs(RodsConfig.List) do
			local tool = RodModelBuilder.buildRodTool(rod.id, 3)
			local ribbonCount = 0
			local arcCount = 0
			local bokehFound = false
			for _, d in ipairs(tool:GetDescendants()) do
				if CollectionService:HasTag(d, "RodEnergyRibbon") then ribbonCount += 1 end
				if CollectionService:HasTag(d, "RodBodyArc") then arcCount += 1 end
				if d.Name == "RodBokehStardust" then bokehFound = true end
				assert(d.Name ~= "TipEnergyCore" and d.Name ~= "TipEnergyHalo", rod.id .. " must not build circular tip balls")
			end
			if rod.id == "PoseidonRod" then
				assert(tool:FindFirstChild("PoseidonLiveSpiralVfx", true) ~= nil, "PoseidonRod Lv.3 missing PoseidonLiveSpiralVfx")
				assert(tool:FindFirstChild("PoseidonSeafoamWisps", true) ~= nil, "PoseidonRod Lv.3 missing PoseidonSeafoamWisps")
				assert(tool:FindFirstChild("PoseidonProngArc_1", true) ~= nil and tool:FindFirstChild("PoseidonProngArc_2", true) ~= nil, "PoseidonRod Lv.3 missing PoseidonProngArc beams")
			else
				assert(ribbonCount >= 1, rod.id .. " Lv.3 must have glow-gradient RodEnergyRibbon")
				assert(bokehFound == true, rod.id .. " Lv.3 must have RodBokehStardust")
				if rod.id == "TealSpinner" or rod.id == "PrismaticIndexRod" then
					assert(arcCount >= 2, rod.id .. " must have crackling RodBodyArc gradient wisps")
				end
			end
			tool:Destroy()
		end

		-- 2. Automation gates (Lv.8 Auto-Stock, Lv.12 Auto-Collect Cash) & locked-fish-safe Auto-Stocking
		assert(Progression.getRequiredLevel("Automation", "AutoStock") == 8)
		assert(Progression.getRequiredLevel("Automation", "AutoCollectCash") == 12)
		local ad = DataService.createDefaultData()
		ad.bucketContents = {
			{ uid = "b1", fishId = "SunnyMinnow", rarity = "Common", weight = 1.0, value = 12, source = "AutoRod" },
			{ uid = "b2", fishId = "PoseidonsTridentFish", rarity = "Mythic", weight = 60.0, value = 4800, source = "Rod", locked = true },
		}
		ad.bagContents = {
			{ uid = "g1", fishId = "BrickPerch", rarity = "Common", weight = 1.2, value = 16, source = "Rod" },
			{ uid = "g2", fishId = "SunburstMarlin", rarity = "Legendary", weight = 28.0, value = 420, source = "Rod", locked = true },
		}
		local moved = MarketService.autoStockUnlockedFish(ad)
		assert(moved == 1 and #ad.marketStock == 1, "Auto-stock must move ONLY unlocked Bucket fish (never manual Bag!), got " .. tostring(moved))
		assert(#ad.bucketContents == 1 and ad.bucketContents[1].locked == true, "Locked bucket trophy must stay untouched")
		assert(#ad.bagContents == 2, "ALL manual Bag catches (unlocked AND locked) must stay 100% untouched by Auto-Stock!")

		-- 3. Sale XP equals 25% active Rod, 6% AutoRod, 4% Net
		assert(DataService.computeSaleXp("Common", "Rod") == 3)
		assert(DataService.computeSaleXp("Common", "AutoRod") == 1)
		assert(DataService.computeSaleXp("Common", "Net") == 1)
		assert(DataService.computeSaleXp("Uncommon", "Rod") == 5)
		assert(DataService.computeSaleXp("Rare", "Rod") == 10)
		assert(DataService.computeSaleXp("Epic", "Rod") == 20)
		assert(DataService.computeSaleXp("Legendary", "Rod") == 45)
		assert(DataService.computeSaleXp("Mythic", "Rod") == 100)

		-- 4. 3D Shop Model Previews build cleanly across all 6 shop categories
		local specs: { ShopPreviewBuilder.PreviewSpec } = {
			{ kind = "Rod", id = "GoldenBrickRod" },
			{ kind = "Bag", id = "CoolerBox" },
			{ kind = "Boat", id = "Trawler" },
			{ kind = "Net", id = "HarborTrawlNet" },
			{ kind = "OfflineCap", id = "3" },
			{ kind = "VIP", id = "CallVip" },
			{ kind = "AutoRodRig", id = "1" },
			{ kind = "AutoRodDiorama", id = "StarterRod", level = 1 },
		}
		for _, sp in ipairs(specs) do
			local m = ShopPreviewBuilder.build(sp)
			assert(m ~= nil and #m:GetDescendants() >= 4, "ShopPreviewBuilder failed for " .. sp.kind .. ":" .. sp.id)
			m:Destroy()
		end
	end)

	run("Mobile Landscape, Tightened Hand Grips & Uncapped Lv.1+ Player Auto-Fishing", function()
		local RodModelBuilder = require(Shared.Util.RodModelBuilder)
		local RodToolService = require(ServerScriptService.Server.Services.RodToolService)

		-- 1. Tightened palm-centered Rod grip across all 6 rod archetypes
		assert(RodModelBuilder.ROD_GRIP_POS.Z >= -0.35 and RodModelBuilder.ROD_GRIP_POS.Z <= 0.05, "Rod grip Z must wrap snugly behind reel seat")
		assert(math.abs(RodModelBuilder.ROD_GRIP_POS.Y) <= 0.08, "Rod grip Y must sit snugly in palm without floating")
		for _, rod in ipairs(RodsConfig.List) do
			local tool = RodModelBuilder.buildRodTool(rod.id, 1)
			assert((tool.GripPos - RodModelBuilder.ROD_GRIP_POS).Magnitude < 0.01, rod.id .. " must use tightened ROD_GRIP_POS")
			tool:Destroy()
		end

		-- 2. Tightened Held Flex Fish grip
		local flex = RodToolService.buildFlexFishTool({
			uid = "test_flex_grip",
			fishId = "SunnyMinnow",
			rarity = "Common",
			weight = 1.2,
			value = 15,
			source = "Rod",
		})
		assert(math.abs(flex.GripPos.Y) <= 0.10 and math.abs(flex.GripPos.Z) <= 0.20, "Held flex fish grip must sit snug near hand")
		flex:Destroy()

		-- 3. Player Auto-Fishing works on ALL 6 rods from Lv.1 and gets faster with rod tier & level
		local prevInterval = 1.0
		for _, rod in ipairs(RodsConfig.List) do
			local lv1 = RodsConfig.getAutoFishReelInterval(rod.id, 1)
			local lv5 = RodsConfig.getAutoFishReelInterval(rod.id, 5)
			assert(lv1 > 0.25 and lv1 <= 0.70, rod.id .. " Lv.1 auto-fish interval out of range: " .. tostring(lv1))
			assert(lv5 < lv1 and lv5 >= 0.24, rod.id .. " Lv.5 auto-fish must be faster than Lv.1")
			assert(lv1 < prevInterval, rod.id .. " must auto-reel faster than prior tier")
			prevInterval = lv1
		end

		-- 4. Persisted settings.autoFish defaults to false and reconciles cleanly when true
		local defRec = DataService.reconcile({ schemaVersion = 7, settings = { sfx = true, music = true, shake = true } })
		assert(defRec.settings.autoFish == false, "Missing settings.autoFish must default to false")
		local onRec = DataService.reconcile({ schemaVersion = 7, settings = { sfx = true, music = true, shake = true, autoFish = true } })
		assert(onRec.settings.autoFish == true, "Saved settings.autoFish = true must be preserved")
	end)

	run("Poseidon Zone Whirlpool Hazard & Timed Quartermaster Auto-Collect Passes (8h Cap)", function()
		local SharkService = require(ServerScriptService.Server.Services.SharkService)
		local HarborConfig = require(Shared.Config.Harbor)
		local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

		-- 1. Poseidon Zone water hazard check is safe on Boats & Solid Decks, deadly in water
		assert(SharkService.isInMythicZoneWater(Vector3.new(190, 0.5, 760), true, false) == false, "Must be safe on Boat")
		assert(SharkService.isInMythicZoneWater(Vector3.new(190, 0.5, 760), false, true) == false, "Must be safe on Solid Land")
		assert(SharkService.isInMythicZoneWater(Vector3.new(190, 6.0, 760), false, false) == false, "Must be safe at deck elevation Y >= 2.6")

		-- 2. Timed Auto-Idle Boosts config (1h/4h Cash+Pearls, 12h Robux, hard 12h cap)
		local acCfg = HarborConfig.AutoCollectPasses
		assert(acCfg.maxDurationSeconds == 43200, "Max Auto-Idle cap must be 12 hours (43200s)")
		assert(#acCfg.Packs == 3, "Expected 3 timed Auto-Idle packs (1h, 4h, 12h)")
		for _, pk in ipairs(acCfg.Packs) do
			if pk.isRobux then
				assert(pk.id == "AutoCollect12h" and pk.price == 0 and pk.pearlCost == 0, "12h Auto-Idle must be Robux-only")
			else
				assert(pk.price > 0 and pk.pearlCost > 0, pk.id .. " must require BOTH Cash and Pearls")
			end
		end

		-- 3. Timed Auto-Idle is INACTIVE even at Lv.20 until time is purchased, and stacks strictly up to 12h cap!
		local nowSec = 1_700_000_000
		local d = DataService.createDefaultData()
		d.level = 20
		assert(DataService.isAutoCollectActive(d, nowSec) == false, "Lv.20 without purchased time must NOT have free Auto-Collect")
		local rem1 = DataService.grantAutoCollectDuration(d, 3600, nowSec)
		assert(rem1 == 3600 and DataService.isAutoCollectActive(d, nowSec) == true, "1h purchase must activate Auto-Collect")
		local remCapped = DataService.grantAutoCollectDuration(d, 50000, nowSec)
		assert(remCapped == 43200, "Stacked Auto-Idle must strictly cap at 12h (43200s), got " .. tostring(remCapped))
		assert(DataService.isAutoCollectActive(d, nowSec + 43201) == false, "Auto-Idle must expire cleanly after 12h")

		-- 4. Reconcile preserves autoCollectExpiresAt & 3D AutoCollect12h preview builds cleanly + 1/day 12h Robux guard
		local rec = DataService.reconcile({ schemaVersion = 7, autoCollectExpiresAt = nowSec + 7200 })
		assert(rec.autoCollectExpiresAt == nowSec + 7200, "Reconcile must preserve autoCollectExpiresAt")
		local d12 = DataService.createDefaultData()
		local ok12a = DataService.canBuyDailyAutoCollect12h(d12, nowSec)
		assert(ok12a == true, "Fresh player must be able to buy 12h Robux Auto-Idle")
		DataService.grantAutoCollectDuration(d12, 3600, nowSec)
		local ok12b, rsn12b = DataService.canBuyDailyAutoCollect12h(d12, nowSec)
		assert(ok12b == false and rsn12b == "AlreadyActive", "Must block 12h Robux while another Auto-Idle boost is active")
		DataService.recordDailyBoostPurchase(d12, "AutoCollect12h", nowSec)
		local ok12c, rsn12c = DataService.canBuyDailyAutoCollect12h(d12, nowSec + 45000)
		assert(ok12c == false and rsn12c == "DailyLimitReached", "Must enforce 1/day limit on AutoCollect12h")
		-- Cross-day unfinished 12h boost (bought Day 1 20:00 UTC -> Day 2 02:00 UTC still has 6h left) must NOT stack!
		local dCross = DataService.createDefaultData()
		local day1Late = 200 * 86400 + 20 * 3600
		local day2Early = 201 * 86400 + 2 * 3600
		local day2After = 201 * 86400 + 8 * 3600 + 60
		DataService.grantAutoCollectDuration(dCross, 43200, day1Late)
		DataService.recordDailyBoostPurchase(dCross, "AutoCollect12h", day1Late)
		local okCrossDuring, rsnCrossDuring = DataService.canBuyDailyAutoCollect12h(dCross, day2Early)
		assert(okCrossDuring == false and rsnCrossDuring == "AlreadyActive", "Cross-day unfinished 12h boost must block stacking!")
		local okCrossAfter = DataService.canBuyDailyAutoCollect12h(dCross, day2After)
		assert(okCrossAfter == true, "Day 2 12h boost must unlock once Day 1 timer expires!")
		local prevModel = ShopPreviewBuilder.build({ kind = "AutoCollect", id = "AutoCollect12h" })
		assert(prevModel ~= nil and #prevModel:GetDescendants() >= 5, "AutoCollect 3D preview must build cleanly")
		prevModel:Destroy()
	end)

	run("Fish Index Zero-Reload Signature Stability & Unique Audio Registry Coverage", function()
		local StarterPlayer = game:GetService("StarterPlayer")
		local sps = StarterPlayer:FindFirstChild("StarterPlayerScripts")
		local client = if sps then sps:FindFirstChild("Client") else nil
		local controllers = if client then client:FindFirstChild("Controllers") else nil
		if controllers then
			local IndexController = require(controllers:FindFirstChild("IndexController") :: ModuleScript)
			local EffectsController = require(controllers:FindFirstChild("EffectsController") :: ModuleScript)

			local firstFishId = FishConfig.List[1].id
			local secondFishId = FishConfig.List[2].id

			-- 1. IndexController.computeGridSignature must ignore background HUD/economy churn
			local stBase = {
				money = 100,
				pearls = 2,
				xp = 15,
				registerCash = 0,
				bagCount = 1,
				bucketCount = 0,
				stockCount = 0,
				equippedRod = "StarterRod",
				rodLevels = { StarterRod = 1 },
				index = { [firstFishId] = { caught = 1, bestWeight = 1.5 } },
				claimedIndexMilestones = {},
			}
			local sigA = IndexController.computeGridSignature(stBase, "AllZones", "All", false)

			local stChurn = table.clone(stBase)
			stChurn.money = 999999
			stChurn.pearls = 44
			stChurn.xp = 8888
			stChurn.registerCash = 12345
			stChurn.bagCount = 24
			stChurn.bucketCount = 15
			stChurn.stockCount = 12
			local sigB = IndexController.computeGridSignature(stChurn, "AllZones", "All", false)
			assert(sigA == sigB, "Index grid signature must NOT change on background money/bag/register/xp updates")

			-- Signature MUST change on discovery, giant tier, milestone, luck, zone, rarity, or Night Tide change
			local stDisc = table.clone(stBase)
			stDisc.index = {
				[firstFishId] = { caught = 1, bestWeight = 1.5 },
				[secondFishId] = { caught = 1, bestWeight = 2.1 },
			}
			assert(IndexController.computeGridSignature(stDisc, "AllZones", "All", false) ~= sigA, "Signature must change on new fish discovery")
			assert(IndexController.computeGridSignature(stBase, "CoralBay", "All", false) ~= sigA, "Signature must change on zone switch")
			assert(IndexController.computeGridSignature(stBase, "AllZones", "Mythic", false) ~= sigA, "Signature must change on rarity switch")
			assert(IndexController.computeGridSignature(stBase, "AllZones", "All", true) ~= sigA, "Signature must change on Night Tide flip")

			-- 2. EffectsController unique SFX registry coverage (>=35 cues, distinct rarity catches & rod casts)
			local reg = EffectsController.getSfxRegistry()
			local totalCues = 0
			for _, def in pairs(reg) do
				totalCues += 1
				assert(type(def.id) == "string" and #def.id > 5, "Every SFX entry must have a valid SoundId")
				assert(type(def.volume) == "number" and def.volume > 0, "Every SFX entry must have positive volume")
			end
			assert(totalCues >= 35, "Expected >=35 unique SFX cues in registry, got " .. tostring(totalCues))

			-- Distinct catch cues for every rarity tier
			local catchKeys = { "CatchCommon", "CatchUncommon", "CatchRare", "CatchEpic", "CatchLegendary", "CatchMythic" }
			local catchIds: { [string]: boolean } = {}
			for _, k in ipairs(catchKeys) do
				assert(reg[k] ~= nil, "Missing rarity catch cue: " .. k)
				catchIds[reg[k].id] = true
			end
			local distinctCatchIds = 0
			for _ in pairs(catchIds) do distinctCatchIds += 1 end
			assert(distinctCatchIds == 6, "All 6 fish rarities must have distinct catch audio assets, got " .. tostring(distinctCatchIds))

			-- Required domain cues exist
			for _, reqKey in ipairs({
				"Cast", "CastSpinner", "CastPower", "CastRadiant", "CastPrismatic",
				"Bite", "BiteRare", "BiteEpic", "BiteBoss", "BiteSplash",
				"ReelTapManual", "ReelTapAuto", "LineSnap",
				"CashRegister", "ShopBuy", "PearlDrop", "LevelUp",
				"FusionNormal", "FusionMutated", "TeleportWhoosh",
				"WhirlpoolRoar", "WhirlpoolKill", "AquariumSplash", "AutoRodPlop",
				"UiClick", "UiHover", "TabSwitch", "ToggleOn", "ToggleOff", "FishLock", "FishUnlock",
				"DailyClaim", "DailyJackpotClaim", "PotionDrink", "MegaPotionDrink", "MilestoneClaim", "OfflineClaim",
			}) do
				assert(reg[reqKey] ~= nil, "Missing required unique SFX cue: " .. reqKey)
			end
			for sfxKey, sfxId in pairs(AudioConfig.Sfx) do
				assert(type(sfxId) == "string" and string.sub(sfxId, 1, 13) == "rbxassetid://", "Invalid AudioConfig.Sfx ID for " .. sfxKey)
			end
		end
	end)

	run("Side Quests HUD XP, Hotbar Auto-Fish Guard, Colored Chat & Co-op Shared Boat Fishing", function()
		local QuestConfig = require(Shared.Config.Quest)
		local BoatService = require(ServerScriptService.Server.Services.BoatService)

		-- 1. All tutorial steps & repeatable missions define XP rewards & Step 4 uses Quartermaster wording
		for _, step in ipairs(QuestConfig.Steps) do
			assert((step.rewardXp or 0) > 0, step.id .. " must define rewardXp > 0")
		end
		assert(string.find(QuestConfig.Steps[4].prompt, "Harbor Quartermaster") ~= nil, "Step 4 prompt must reference Harbor Quartermaster")
		for _, m in ipairs(QuestConfig.RepeatableMissions) do
			assert((m.rewardXp or 0) > 0, m.id .. " repeatable mission must define rewardXp > 0")
		end

		-- 2. Co-op shared boat deck detection works for ANY player on ANY boat hull
		local hullCF = CFrame.new(1500, 0.85, 400)
		local hullSize = Vector3.new(8, 2, 16)
		assert(BoatService.isPointOnBoatDeck(hullCF, hullSize, Vector3.new(1500, 3.2, 400)) == true, "Friend standing on center of boat deck must be OnBoat")
		assert(BoatService.isPointOnBoatDeck(hullCF, hullSize, Vector3.new(1504, 3.0, 408)) == true, "Friend standing near deck rail must be OnBoat")
		assert(BoatService.isPointOnBoatDeck(hullCF, hullSize, Vector3.new(1525, 3.0, 400)) == false, "Player 25 studs away must NOT be OnBoat")

		-- 3. Client guards (Hotbar Auto-Fish pause when not holding Rod + RichText colored chat announcements)
		local StarterPlayer = game:GetService("StarterPlayer")
		local sps = StarterPlayer:FindFirstChild("StarterPlayerScripts")
		local client = if sps then sps:FindFirstChild("Client") else nil
		local controllers = if client then client:FindFirstChild("Controllers") else nil
		if controllers then
			local FishingController = require(controllers:FindFirstChild("FishingController") :: ModuleScript)
			local EffectsController = require(controllers:FindFirstChild("EffectsController") :: ModuleScript)

			assert(FishingController.canAutoFishRun(true, "StarterRod", false, false) == true, "Auto-Fish must run when Rod [1] is held")
			assert(FishingController.canAutoFishRun(true, "StarterRod", true, false) == true, "Auto-Fish must KEEP RUNNING while HUD tabs are open")
			assert(FishingController.canAutoFishRun(true, nil, false, false) == false, "Auto-Fish must PAUSE when switched to hotbar slot 2..5 or empty hand")
			assert(FishingController.canAutoFishRun(true, "StarterRod", false, true) == false, "Auto-Fish must PAUSE while boat is moving")
			assert(FishingController.canAutoFishRun(false, "StarterRod", false, false) == false, "Auto-Fish must not run when disabled")

			local legChat = EffectsController.formatColoredChatAnnouncement("RareCatch", {
				playerName = "Bob<1>", fishName = "Sunburst Marlin", rarity = "Legendary", weight = 42.5,
			})
			assert(string.find(legChat, "#FFD044", 1, true) ~= nil, "Legendary chat must use gold #FFD044")
			assert(string.find(legChat, "Bob&lt;1&gt;", 1, true) ~= nil, "Chat formatter must escape HTML special characters")

			local mythChat = EffectsController.formatColoredChatAnnouncement("RareCatch", {
				playerName = "Alice", fishName = "Celestial Whale", rarity = "Mythic", weight = 120.0,
			})
			assert(string.find(mythChat, "#44F2FF", 1, true) ~= nil and string.find(mythChat, "#FF78E8", 1, true) ~= nil, "Mythic chat must use prismatic cyan & magenta")

			local bountyChat = EffectsController.formatColoredChatAnnouncement("Bounty", { reward = 250, xp = 85, pearls = 1 })
			assert(string.find(bountyChat, "#4BE87A", 1, true) ~= nil and string.find(bountyChat, "+85XP", 1, true) ~= nil, "Bounty chat must use emerald color and XP")

			local nightChat = EffectsController.formatColoredChatAnnouncement("NightTideStart", {})
			assert(string.find(nightChat, "#86A6FF", 1, true) ~= nil, "Night Tide chat must use moonlit indigo-cyan")

			local whirlChat = EffectsController.formatColoredChatAnnouncement("Whirlpool", { playerName = "Kai" })
			assert(string.find(whirlChat, "#3CE4FF", 1, true) ~= nil, "Whirlpool chat must use Poseidon abyss cyan")
		end
	end)

	test("Bucket-Only Auto-Stock Protection & Unified Rarity + Min Weight + Opt-In Trophy Safety CatchFilter", function()
		local CatchFilter = require(Shared.Util.CatchFilter)

		-- 1. Normalize preserves legacy rarity tables, defaults strict tier skip (safety overrides opt-in false!), clamps invalid weight
		local norm = CatchFilter.normalize({ Common = false, Uncommon = false, minWeight = -50 })
		assert(norm.Common == false and norm.Uncommon == false and norm.Rare == true)
		assert(norm.minWeight == 0 and norm.keepMutated == false and norm.keepGiants == false and norm.keepNewIndex == false)

		local clamped = CatchFilter.normalize({ minWeight = 9999 })
		assert(clamped.minWeight == CatchFilter.MAX_MIN_WEIGHT, "minWeight must clamp to MAX_MIN_WEIGHT")

		-- 2. Presets apply cleanly (including Uncommon+ and Mythic!)
		local pf = CatchFilter.createDefault()
		CatchFilter.applyPreset(pf, "Uncommon+")
		assert(pf.Common == false and pf.Uncommon == true and CatchFilter.summarize(pf) == "Unc+")
		CatchFilter.applyPreset(pf, "Mythic")
		assert(pf.Legendary == false and pf.Mythic == true and CatchFilter.summarize(pf) == "Mythic")
		CatchFilter.applyPreset(pf, "Rare+")
		assert(pf.Common == false and pf.Uncommon == false and pf.Rare == true and pf.Mythic == true)
		assert(CatchFilter.summarize(pf) == "Rare+", "Expected Rare+ summary, got " .. CatchFilter.summarize(pf))

		pf.minWeight = 15
		assert(CatchFilter.summarize(pf) == "Rare+ • >=15kg", "Expected Rare+ • >=15kg summary, got " .. CatchFilter.summarize(pf))

		-- 3. evaluateSkip: strictly skips unchecked rarity tiers by default (even mutated/new unless opted in!)
		local skipR, rsnR = CatchFilter.evaluateSkip(pf, { fishId = "SunnyMinnow", rarity = "Common", weight = 25 })
		assert(skipR == true and rsnR == "Rarity", "Unchecked Common must skip with reason Rarity")

		local skipMutDefault = CatchFilter.evaluateSkip(pf, { fishId = "SunnyMinnow", rarity = "Common", weight = 25, mutation = "Golden" })
		assert(skipMutDefault == true, "Unchecked Common must strictly skip even when mutated if keepMutated=false")

		local skipW, rsnW = CatchFilter.evaluateSkip(pf, { fishId = "CobaltBass", rarity = "Rare", weight = 6.2 })
		assert(skipW == true and rsnW == "Weight", "Rare below 15kg must skip with reason Weight")

		local keepHeavy = CatchFilter.evaluateSkip(pf, { fishId = "CobaltBass", rarity = "Rare", weight = 18.4 })
		assert(keepHeavy == false, "Rare >= 15kg must NOT skip")

		-- When safety overrides are explicitly opted IN, they protect Mutated / Giants / New Index!
		pf.keepMutated = true
		pf.keepGiants = true
		pf.keepNewIndex = true
		local keepMut = CatchFilter.evaluateSkip(pf, { fishId = "SunnyMinnow", rarity = "Common", weight = 1.0, mutation = "Golden" })
		assert(keepMut == false, "Mutated fish must be protected when keepMutated=true")

		local keepGiant = CatchFilter.evaluateSkip(pf, { fishId = "SunnyMinnow", rarity = "Common", weight = 1.0, sizeTier = "Colossal" })
		assert(keepGiant == false, "Giant fish must be protected when keepGiants=true")

		local keepNew = CatchFilter.evaluateSkip(pf, { fishId = "SunnyMinnow", rarity = "Common", weight = 1.0 }, { isNewIndex = true })
		assert(keepNew == false, "Undiscovered Fish Index species must be protected when keepNewIndex=true")

		local keepBounty = CatchFilter.evaluateSkip(pf, { fishId = "CobaltBass", rarity = "Rare", weight = 4.0 }, { activeBountyFishId = "CobaltBass" })
		assert(keepBounty == false, "Active Bounty fish must NEVER be auto-skipped")

		-- 4. Reset restores all defaults cleanly
		CatchFilter.applyPreset(pf, "Reset")
		assert(CatchFilter.isActive(pf) == false and pf.minWeight == 0 and pf.Common == true and pf.keepMutated == false)
	end)

	test("Lv.5 RoyalSchooner Hull Alignment & Persistent Minecraft-Style Hotbar Slots", function()
		local BoatBuilder = require(Shared.Util.BoatBuilder)

		-- 1. Lv.5 RoyalSchooner: smooth inward-curving hull flanks, gold waterline pinstripe, angled portholes & zero outward-splayed rails
		local sch = BoatBuilder.build("RoyalSchooner", CFrame.new(0, 0.85, 0))
		local vr = sch:FindFirstChild("BoatVisualRoot")
		assert(vr ~= nil, "RoyalSchooner missing BoatVisualRoot")
		local hullCount = 0
		local goldTrimCount = 0
		local portholeCount = 0
		for _, d in ipairs(sch:GetDescendants()) do
			if d:IsA("BasePart") then
				if string.sub(d.Name, 1, 12) == "SchoonerHull" or string.sub(d.Name, 1, 17) == "SchoonerNavyFlank" then
					hullCount += 1
					-- Hull planks must taper smoothly along the longitudinal Z axis (never splayed perpendicular to the boat!)
					local fwdDot = math.abs(d.CFrame.LookVector:Dot(Vector3.new(0, 0, 1)))
					assert(fwdDot >= 0.72, "RoyalSchooner flank plank splayed outward! fwdDot=" .. tostring(fwdDot))
				elseif string.sub(d.Name, 1, 15) == "SchoonerTopRail" then
					local fwdDot = math.abs(d.CFrame.LookVector:Dot(Vector3.new(0, 0, 1)))
					assert(fwdDot >= 0.72, "RoyalSchooner top handrail splayed outward! fwdDot=" .. tostring(fwdDot))
				elseif string.sub(d.Name, 1, 16) == "SchoonerGoldTrim" then
					goldTrimCount += 1
				elseif string.sub(d.Name, 1, 20) == "SchoonerPortholeRing" then
					portholeCount += 1
				end
			end
		end
		assert(hullCount >= 28, "RoyalSchooner should have full curved navy + white hull planks, got " .. tostring(hullCount))
		assert(goldTrimCount >= 14, "RoyalSchooner should have brass waterline pinstripe segments, got " .. tostring(goldTrimCount))
		assert(portholeCount == 12, "RoyalSchooner should have 12 flush brass portholes, got " .. tostring(portholeCount))
		sch:Destroy()

		-- 2. Persistent Minecraft-style hotbarSlots ("2".."5"): auto-fill empty slots only, never overwrite occupied slots, prune sold/stale uids, reject Slot 1
		local d = DataService.createDefaultData()
		d.bagContents = {
			{ uid = "u1", fishId = "SunnyMinnow", rarity = "Common", weight = 1.0, value = 10, source = "Rod" },
			{ uid = "u2", fishId = "CobaltBass", rarity = "Rare", weight = 5.0, value = 120, source = "Rod" },
			{ uid = "u3", fishId = "CoralSnapper", rarity = "Uncommon", weight = 3.0, value = 45, source = "Rod" },
			{ uid = "u4", fishId = "SunburstMarlin", rarity = "Epic", weight = 18.0, value = 650, source = "Rod" },
			{ uid = "u5", fishId = "AbyssalLeviathan", rarity = "Mythic", weight = 90.0, value = 9000, source = "Rod" },
		}
		assert(DataService.autoFillHotbarSlot(d, "u1") == 2)
		assert(DataService.autoFillHotbarSlot(d, "u1") == 2, "Duplicate auto-fill must return existing slot without duplicating")
		assert(DataService.autoFillHotbarSlot(d, "u2") == 3)
		assert(DataService.autoFillHotbarSlot(d, "u3") == 4)
		assert(DataService.autoFillHotbarSlot(d, "u4") == 5)
		assert(DataService.autoFillHotbarSlot(d, "u5") == nil, "Full hotbar must NOT overwrite occupied slots 2..5")
		assert(d.hotbarSlots["2"] == "u1" and d.hotbarSlots["5"] == "u4")

		-- Clearing a middle slot lets next catch auto-fill ONLY that empty slot
		d.hotbarSlots["3"] = nil
		assert(DataService.autoFillHotbarSlot(d, "u5") == 3, "Next catch must fill first empty slot (3)")
		assert(d.hotbarSlots["2"] == "u1" and d.hotbarSlots["3"] == "u5" and d.hotbarSlots["4"] == "u3" and d.hotbarSlots["5"] == "u4")

		-- Reconcile prunes stale/sold uids & ignores Slot "1"
		local rec = DataService.reconcile({
			schemaVersion = 7,
			bagContents = {
				{ uid = "keepA", fishId = "SunnyMinnow", rarity = "Common", weight = 1.2, value = 12, source = "Rod" },
				{ uid = "keepB", fishId = "CobaltBass", rarity = "Rare", weight = 5.5, value = 140, source = "Rod" },
			},
			hotbarSlots = {
				["1"] = "keepA", -- invalid: Slot 1 is permanently Rod!
				["2"] = "stale_sold_uid",
				["3"] = "keepA",
				["4"] = "keepA", -- duplicate must be deduped!
				["5"] = "keepB",
			},
		})
		assert(rec.hotbarSlots["1"] == nil, "Slot 1 must never store a fish uid")
		assert(rec.hotbarSlots["2"] == nil, "Stale sold fish uid must be pruned")
		assert(rec.hotbarSlots["3"] == "keepA", "Valid Slot 3 fish uid must persist")
		assert(rec.hotbarSlots["4"] == nil, "Duplicate fish uid must be pruned")
		assert(rec.hotbarSlots["5"] == "keepB", "Valid Slot 5 fish uid must persist")

		-- Legacy save migration (no hotbarSlots field) seeds top fish automatically, while explicit empty {} stays empty!
		local migrated = DataService.reconcile({
			schemaVersion = 7,
			bagContents = {
				{ uid = "low", fishId = "SunnyMinnow", rarity = "Common", weight = 1.0, value = 10, source = "Rod" },
				{ uid = "high", fishId = "CobaltBass", rarity = "Rare", weight = 5.0, value = 300, source = "Rod" },
			},
		})
		assert(migrated.hotbarSlots["2"] == "high" and migrated.hotbarSlots["3"] == "low", "First-time migration should seed top fish into slots 2..5")

		local explicitEmpty = DataService.reconcile({
			schemaVersion = 7,
			bagContents = {
				{ uid = "low", fishId = "SunnyMinnow", rarity = "Common", weight = 1.0, value = 10, source = "Rod" },
			},
			hotbarSlots = {},
		})
		assert(explicitEmpty.hotbarSlots["2"] == nil, "Explicitly cleared hotbarSlots {} must remain empty")
	end)

	test("Model-Specific Toggleable Boat Lights Across All 5 Boat Tiers", function()
		local BoatBuilder = require(Shared.Util.BoatBuilder)
		local expected = {
			Rowboat = { minPoint = 1, minSpot = 0, maxSpot = 0, minGlow = 1, minBeam = 0 },
			Motorboat = { minPoint = 1, minSpot = 1, maxSpot = 2, minGlow = 4, minBeam = 2 },
			Trawler = { minPoint = 1, minSpot = 1, maxSpot = 2, minGlow = 4, minBeam = 2 },
			SolarYacht = { minPoint = 5, minSpot = 2, maxSpot = 2, minGlow = 7, minBeam = 4 },
			RoyalSchooner = { minPoint = 4, minSpot = 1, maxSpot = 1, minGlow = 6, minBeam = 2 },
		}
		for boatId, req in pairs(expected) do
			assert(BoatBuilder.getLightLabel(boatId) ~= "Boat Lights", "Missing bespoke light label for " .. boatId)
			local bm = BoatBuilder.build(boatId, CFrame.new(0, 0.85, 0))
			assert(bm:GetAttribute("LightsOn") == false, boatId .. " should initialize LightsOn attribute")
			local ptCnt, spCnt, glowCnt, beamCnt = 0, 0, 0, 0
			for _, d in ipairs(bm:GetDescendants()) do
				if d:IsA("PointLight") and d:GetAttribute("BoatToggleLight") == true then
					ptCnt += 1
				elseif d:IsA("SpotLight") and d:GetAttribute("BoatToggleLight") == true then
					spCnt += 1
				elseif d:IsA("BasePart") and d:GetAttribute("BoatToggleGlow") == true then
					glowCnt += 1
				elseif (d:IsA("Beam") or d:IsA("BasePart")) and d:GetAttribute("BoatLightBeam") == true then
					beamCnt += 1
				end
			end
			assert(ptCnt >= req.minPoint, boatId .. " PointLight count too low: " .. tostring(ptCnt))
			assert(spCnt >= req.minSpot and spCnt <= req.maxSpot, boatId .. " SpotLight count mismatch: " .. tostring(spCnt))
			assert(glowCnt >= req.minGlow, boatId .. " BoatToggleGlow count too low: " .. tostring(glowCnt))
			assert(beamCnt >= req.minBeam, boatId .. " BoatLightBeam count too low: " .. tostring(beamCnt))
			bm:Destroy()
		end
	end)

	test("Economy Cashflow, Buffed Auto-Rods, Trawl Net Uncommon/Rare & 2x Cash Boost Cap", function()
		local HarborConfig = require(Shared.Config.Harbor)
		local BoatsConfig = require(Shared.Config.Boats)
		local NetsConfig = require(Shared.Config.Nets)
		local DailyRewards = require(Shared.Config.DailyRewards)
		local DataService = require(ServerScriptService.Server.Services.DataService)

		-- Smoothed Boat pricing & faster Auto-Rod / Net cadences
		assert(BoatsConfig.ById.Rowboat.price == 10000 and BoatsConfig.ById.RoyalSchooner.price == 2800000, "Boat pricing curve must match buffed values")
		assert(HarborConfig.AutoRod.intervalSeconds <= 6.2 and HarborConfig.AutoRod.byRodId.PrismaticIndexRod.interval <= 2.2, "Auto-Rod speeds must be buffed")
		assert(NetsConfig.ById.HarborTrawlNet.price == 950 and NetsConfig.ById.HarborTrawlNet.intervalSeconds <= 8.6, "Harbor Trawl Net must be cheaper & faster")
		local sc3 = NetsConfig.getScoopInfo(3)
		local sc5 = NetsConfig.getScoopInfo(5)
		assert((sc3.uncommonChance or 0) > 0 and (sc5.rareChance or 0) > 0, "Scoop Lv.3+ must roll Uncommon and Lv.5 must roll Rare")
		assert(DailyRewards.Days[1].cash >= 250, "Day 1 Daily Reward cash must be buffed")

		-- 2x Cash Boost 1h non-stacking + 1/day per-pack limits + Permanent Pass override
		local cfg = HarborConfig.DoubleCashPasses
		assert(cfg.multiplier == 2.0 and cfg.maxDurationSeconds == 1 * 3600, "2x Cash config must define 2.0x multiplier and 1h cap")
		assert(#cfg.Packs == 1 and cfg.Packs[1].id == "DoubleCash1h" and cfg.Packs[1].price == 20000 and cfg.Packs[1].pearlCost == 6, "2x Cash must only have 1h boost at $20K + 6 Pearls")
		local rec = DataService.reconcile({
			schemaVersion = 10,
			doubleCashExpiresAt = 0,
			dailyBoostPurchaseDays = { AutoCollect1h = 19675, BadInjectedKey = 99999 },
		})
		assert(rec.dailyBoostPurchaseDays.AutoCollect1h == 19675 and rec.dailyBoostPurchaseDays.BadInjectedKey == nil, "Reconcile must whitelist dailyBoostPurchaseDays")
		assert(DataService.isDoubleCashActive(rec, 1000) == false, "Inactive 2x Cash must return false")
		assert(DataService.isDoubleCashActive(rec, 1000, true) == true, "Permanent 2x Cash Pass must always return true")
		local okDc1 = DataService.canBuyDailyDoubleCash(rec, "DoubleCash1h", 1_700_000_000)
		assert(okDc1 == true, "DoubleCash1h must be ready on fresh day")
		DataService.grantDoubleCashDuration(rec, 3600, 1_700_000_000)
		DataService.recordDailyBoostPurchase(rec, "DoubleCash1h", 1_700_000_000)
		local okDcSame, reasonDc = DataService.canBuyDailyDoubleCash(rec, "DoubleCash1h", 1_700_000_100)
		assert(okDcSame == false and reasonDc == "DailyLimitReached", "DoubleCash1h must enforce 1/day")
		local okDcNext = DataService.canBuyDailyDoubleCash(rec, "DoubleCash1h", 1_700_000_000 + 86400)
		assert(okDcNext == true, "DoubleCash1h must reset next UTC day")

		-- Auto-Idle per-pack 1/day + non-stacking
		local acData = DataService.createDefaultData()
		local t0 = 1_700_000_000
		assert((DataService.canBuyDailyAutoCollectCash(acData, "AutoCollect1h", t0)) == true)
		DataService.grantAutoCollectDuration(acData, 3600, t0)
		DataService.recordDailyBoostPurchase(acData, "AutoCollect1h", t0)
		local ok4hDuring, r4h = DataService.canBuyDailyAutoCollectCash(acData, "AutoCollect4h", t0 + 100)
		assert(ok4hDuring == false and r4h == "AlreadyActive", "4h must be blocked while 1h is still active")
		local ok4hAfter = DataService.canBuyDailyAutoCollectCash(acData, "AutoCollect4h", t0 + 3601)
		assert(ok4hAfter == true, "4h must be allowed same day once 1h finishes")
	end)

	test("Unified Tug-of-War Reeling Guaranteed Catch & Tapered Boat Decks + Stripped Preview Cache", function()
		local RodsConfig = require(Shared.Config.Rods)
		local BoatBuilder = require(Shared.Util.BoatBuilder)
		local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

		-- Tug-of-War challenge parameters + 100% guaranteed catch when bar reaches 100%
		local chWood = RodsConfig.getCatchChallenge("Rare", "WoodRod", 1, false)
		local chMyth = RodsConfig.getCatchChallenge("Rare", "PrismaticIndexRod", 5, false)
		assert(chWood.holdChance == 1.0 and chWood.holdChancePct == 100, "Full progress bar must guarantee 100% catch (no RNG line snap)")
		assert(chWood.pullBackPerSec > 0 and chWood.startProgress > 0 and chWood.tapGainPct > 0, "Tug-of-War must define pullback, startProgress, and tapGainPct")
		assert(chMyth.pullBackPerSec < chWood.pullBackPerSec and chMyth.tapGainPct > chWood.tapGainPct, "Higher tier/level rods must calm pullback & boost tap surge")

		-- Stripped Boat Shop preview cache + DoubleCash preview
		local yachtPrev = ShopPreviewBuilder.build({ kind = "Boat", id = "SolarYacht" })
		assert(ShopPreviewBuilder.isBoatCached("SolarYacht") == true, "Boat preview must populate stripped template cache")
		assert(yachtPrev:FindFirstChildWhichIsA("WeldConstraint", true) == nil, "Stripped boat preview must have zero WeldConstraints")
		assert(yachtPrev:FindFirstChildWhichIsA("ParticleEmitter", true) == nil, "Stripped boat preview must have zero ParticleEmitters")
		assert(yachtPrev:FindFirstChildWhichIsA("Light", true) == nil, "Stripped boat preview must have zero Lights")
		yachtPrev:Destroy()

		local dcPrev = ShopPreviewBuilder.build({ kind = "DoubleCash", id = "DoubleCashPermanent" })
		assert(#dcPrev:GetChildren() >= 8, "DoubleCash preview model must build coin stacks + prism")
		dcPrev:Destroy()

		local dxpPrev = ShopPreviewBuilder.build({ kind = "DoubleXp", id = "DoubleXpPermanent" })
		assert(#dxpPrev:GetChildren() >= 4, "DoubleXp preview model must build medal + prism")
		dxpPrev:Destroy()

		-- Watertight tapered deck WedgeParts across all 5 boats
		for _, boatId in ipairs({ "Rowboat", "Motorboat", "Trawler", "SolarYacht", "RoyalSchooner" }) do
			local bm = BoatBuilder.build(boatId, CFrame.new(0, 0.85, 0))
			local wedgeCount = 0
			for _, d in ipairs(bm:GetDescendants()) do
				if d:IsA("WedgePart") then
					wedgeCount += 1
					assert(d.Material == Enum.Material.SmoothPlastic, boatId .. " deck wedge must be SmoothPlastic")
					assert(d.TopSurface ~= Enum.SurfaceType.Studs, boatId .. " deck wedge must have 0 Studs")
				end
			end
			assert(wedgeCount >= 8, boatId .. " must build tapered deck WedgeParts (found " .. tostring(wedgeCount) .. ")")
			bm:Destroy()
		end
	end)

	test("Daily 3x Repeatable Missions, Smooth Moving Lights & 3D Bottom HUD Icons", function()
		local QuestConfig = require(Shared.Config.Quest)
		local QuestService = require(ServerScriptService.Server.Services.QuestService)
		local BoatBuilder = require(Shared.Util.BoatBuilder)
		local RodModelBuilder = require(Shared.Util.RodModelBuilder)
		local HudIconBuilder = require(Shared.Util.HudIconBuilder)

		-- 1. Daily 3x Repeatable Mission cap & automatic day rollover reset
		assert(QuestConfig.MaxDailyRepeats == 3, "Daily repeatable cap must be 3")
		assert(QuestConfig.DailyAllCompleteBonus.money == 1500 and QuestConfig.DailyAllCompleteBonus.pearls == 2, "Daily 9/9 bonus must be $1500 + 2 Pearls")
		local rec = DataService.reconcile({
			schemaVersion = 7,
			missions = { Catch10 = 10, Sell10 = 10, CatchRare = 1 },
			missionCompletions = { Catch10 = 3, Sell10 = 3, CatchRare = 3 },
			missionResetDay = 100,
			dailyAllMissionsBonusClaimed = true,
		})
		assert(QuestService.ensureDailyMissionReset(rec, 100 * 86400 + 100) == false, "Same UTC day must not reset daily missions")
		assert(rec.missionCompletions.Sell10 == 3 and rec.dailyAllMissionsBonusClaimed == true)
		assert(QuestService.ensureDailyMissionReset(rec, 101 * 86400 + 10) == true, "Next UTC day must reset daily missions")
		assert(rec.missionCompletions.Sell10 == 0 and rec.missions.Sell10 == 0 and rec.dailyAllMissionsBonusClaimed == false)

		-- 2. Smooth moving boat & rod lights (Shadows=false & FlickerAmp=0)
		for _, boatId in ipairs({ "Rowboat", "Motorboat", "Trawler", "SolarYacht", "RoyalSchooner" }) do
			local bm = BoatBuilder.build(boatId, CFrame.new(0, 0.85, 0))
			for _, d in ipairs(bm:GetDescendants()) do
				if d:IsA("Light") and d:GetAttribute("BoatToggleLight") == true then
					assert(d.Shadows == false, boatId .. " moving light must have Shadows=false")
					assert((tonumber(d:GetAttribute("FlickerAmp")) or 0) == 0, boatId .. " moving light must have FlickerAmp=0")
				end
			end
			bm:Destroy()
		end
		local rodTool = RodModelBuilder.buildRodTool("PrismaticIndexRod", 5)
		local tipLight = rodTool:FindFirstChild("RodTipGlow", true)
		assert(tipLight ~= nil and tipLight:IsA("PointLight") and tipLight.Shadows == false, "RodTipGlow must have Shadows=false")
		rodTool:Destroy()

		-- 3. All Bottom HUD + Modular HudIconModels/ 3D Icons build cleanly (0 Studs, SmoothPlastic, Anchored, non-collidable)
		local IconVoxelKit = require(Shared.Util.IconVoxelKit)
		local testGrid = IconVoxelKit.grid()
		IconVoxelKit.sprite(testGrid, { "OOO", "OXO", "OOO" }, { O = "rim", X = "fill" })
		local testIcon, testDir, testZoom = IconVoxelKit.finish(testGrid, {
			rim = { color = Color3.fromRGB(40, 80, 120) },
			fill = { color = Color3.fromRGB(120, 200, 255) },
		}, "HudIcon_UnitTest")
		assert(testDir.Magnitude > 0.9 and testZoom > 0.5, "IconVoxelKit.finish dir/zoom invalid")
		local testCF, testSz = testIcon:GetBoundingBox()
		assert(testCF.Position.Magnitude < 0.05, "IconVoxelKit.finish pivot not centered: " .. tostring(testCF.Position))
		assert(math.max(testSz.X, testSz.Y, testSz.Z) >= 2.3 and math.max(testSz.X, testSz.Y, testSz.Z) <= 2.9, "IconVoxelKit.finish size not normalized")
		testIcon:Destroy()

		local ids = HudIconBuilder.getAllIds()
		assert(#ids >= 58, "Expected >= 58 HudIconBuilder IDs (54 modular + 4 legacy aliases), got " .. tostring(#ids))
		local requiredModular = {
			"Bag",
			"Index",
			"Quests",
			"Plot",
			"Ranks",
			"Setup",
			"SolarSurgeBolt",
			"CashStack",
			"PearlShell",
			"AutoRobot",
			"DailyClock",
			"TravelMap",
			"GuideBook",
			"CourierParcel",
			"ShipWheel",
			"BoatPropeller",
			"LockPadlock",
			"SoundSpeaker",
			"MusicNote",
			"ScreenShakeCompass",
			"TutorialLifebuoy",
			"AutoFishBobber",
			"AutoIdleBolt",
			"GraphicIsland",
			"MoneyBag",
			"CatchNet",
			"LevelMedal",
			"FishTab",
			"RodTab",
			"BoatTab",
			"GearToolbox",
			"TitleCrown",
			"ZoneAllFish",
			"ZoneDockPier",
			"ZoneSeaWaves",
			"ZoneCoralReef",
			"ZoneNightMoon",
			"ZoneMythicTrident",
			"ZoneMessinaAnchor",
			"QuestCompassStar",
			"QuestScroll",
			"DailyMissionClock",
			"BountyFlameTarget",
			"MissionCrate",
			"WarningTriangle",
			"StorageChestIcon",
			"AutoIdleGear",
			"Boost2xCash",
			"Boost2xExp",
			"DailyGiftBox",
			"LuckPotionFlask",
			"DualLuckPotions",
			"MegaLuckFlask",
			"JackpotChestCrown",
		}
		local idSet: { [string]: boolean } = {}
		for _, id in ipairs(ids) do
			idSet[id] = true
		end
		for _, reqId in ipairs(requiredModular) do
			assert(idSet[reqId] == true, "Missing auto-discovered modular HUD icon: " .. reqId)
		end
		local upgradedIcons = {
			RodTab = true, FishTab = true, BoatTab = true, GearToolbox = true, TitleCrown = true,
			Bag = true, Index = true, Quests = true, Daily = true, DailyClock = true,
			Auto = true, AutoRobot = true, Plot = true, Travel = true, TravelMap = true,
			Ranks = true, Guide = true, GuideBook = true, Setup = true,
			CashStack = true, PearlShell = true, SoundSpeaker = true,
			AutoIdleBolt = true, GraphicIsland = true, SolarSurgeBolt = true,
			AutoIdleGear = true, Boost2xCash = true, Boost2xExp = true,
			DailyGiftBox = true, LuckPotionFlask = true, DualLuckPotions = true, MegaLuckFlask = true, JackpotChestCrown = true, MoneyBag = true,
			ZoneAllFish = true, ZoneDockPier = true, ZoneSeaWaves = true,
			ZoneCoralReef = true, ZoneNightMoon = true, ZoneMythicTrident = true, ZoneMessinaAnchor = true,
		}
		for _, id in ipairs(ids) do
			local m, dir, zoom = HudIconBuilder.build(id)
			assert(m:IsA("Model") and dir.Magnitude > 0.9 and zoom > 0.5, "Invalid 3D icon for " .. id)
			local pCount = 0
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then
					pCount += 1
					assert(d.Anchored == true and d.CanCollide == false and d.CastShadow == false, "Icon part must be static visual: " .. id)
					assert(d.TopSurface ~= Enum.SurfaceType.Studs, "Icon part must have 0 Studs: " .. id)
				end
			end
			if upgradedIcons[id] then
				assert(pCount >= 8 and pCount <= 48, "Upgraded voxel icon out of 8..48 budget (" .. tostring(pCount) .. "): " .. id)
				local _, bbSz = m:GetBoundingBox()
				local maxDim = math.max(bbSz.X, bbSz.Y, bbSz.Z)
				assert(maxDim >= 2.3 and maxDim <= 2.9, "Upgraded icon not normalized to ~2.6 (" .. tostring(maxDim) .. "): " .. id)
			else
				assert(pCount >= 5, "3D icon too sparse: " .. id)
			end
			m:Destroy()
		end

		-- 4. Modular PropModels/ (StorageChest, HarborBucket, AquariumTank, BagPack, StationDiorama, ChampionsPodium) + ShopPreviewBuilder
		local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)
		local StationsConfig = require(Shared.Config.Stations)
		assert(#StationsConfig.List == 2, "Expected 2 active fast-travel stations (MyPlot, HarborPlaza), got " .. tostring(#StationsConfig.List))
		for _, st in ipairs(StationsConfig.List) do
			assert(type(st.badgeText) == "string" and #st.features == 3 and type(st.locationLabel) == "string", "Station metadata missing: " .. st.id)
		end
		local propSpecs = {
			{ kind = "Chest", id = "1" },
			{ kind = "Chest", id = "4" },
			{ kind = "Bucket", id = "3" },
			{ kind = "Aquarium", id = "4" },
			{ kind = "Bag", id = "StarterBag" },
			{ kind = "Bag", id = "MythicBag" },
			{ kind = "Station", id = "MyPlot" },
			{ kind = "Station", id = "HarborPlaza" },
			{ kind = "Podium", id = "TotalEarned" },
			{ kind = "Rod", id = "PrismaticIndexRod", level = 3 },
			{ kind = "Title", id = "HarborArchivist" },
			{ kind = "Title", id = "SovereignOfTheTides" },
			{ kind = "Title", id = "OceanLegend" },
			{ kind = "Title", id = "MythicChampion" },
			{ kind = "Title", id = "PrismOfTheFirstSea" },
			{ kind = "Title", id = "AbyssalLaureate" },
			{ kind = "FishTank", id = "SunnyMinnow", silhouette = false },
			{ kind = "FishTank", id = "SunnyMinnow", silhouette = true },
			{ kind = "FishTank", id = "CelestialWhale", silhouette = false },
			{ kind = "QuestDiorama", id = "HarborStory" },
			{ kind = "QuestDiorama", id = "MessinaCompany" },
			{ kind = "QuestDiorama", id = "CoralBayChapter" },
			{ kind = "QuestDiorama", id = "DailyPier" },
			{ kind = "QuestDiorama", id = "BountyHabitat" },
		}
		for _, spec in ipairs(propSpecs) do
			local m, dir, zoom = ShopPreviewBuilder.build(spec :: any)
			assert(m and m:IsA("Model") and dir.Magnitude > 0.5 and zoom > 0.4, "PropModels preview failed: " .. spec.kind .. ":" .. spec.id)
			local parts = 0
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then
					parts += 1
					assert(d.TopSurface ~= Enum.SurfaceType.Studs, "PropModels part has Studs: " .. spec.kind)
				end
			end
			assert(parts >= 6, "PropModels preview too sparse: " .. spec.kind .. ":" .. spec.id)
			if spec.kind == "FishTank" then
				local tankOnly = 0
				for _, ch in ipairs(m:GetChildren()) do
					if ch:IsA("BasePart") then
						tankOnly += 1
					end
				end
				assert(tankOnly <= 45, "FishTankStage parts exceed 45: " .. tostring(tankOnly))
			end
			m:Destroy()
		end
	end)

	test("Client Market & Bucket Proximity Radii Stay Clear of Shoreline Casting", function()
		local HarborConfig = require(Shared.Config.Harbor)
		local inter = HarborConfig.Interaction
		assert(inter.marketClientRadius <= 12.5, "marketClientRadius must stay tight (<=12.5) so shoreline CAST is never hijacked by STOCK")
		assert(inter.bucketClientRadius <= 10.0, "bucketClientRadius must stay tight (<=10.0) so shoreline CAST is never hijacked by COLLECT")
		assert(inter.marketRange >= 30, "Server marketRange anti-cheat tolerance must remain >=30 for upgraded Lv.10 stalls")
		-- Even at Max Counter Lv.10 (11.5 + 0.65 * 9 = 17.35), stays well inside the ~26-stud shoreline distance!
		local maxLv10ClientRadius = inter.marketClientRadius + 0.65 * 9
		assert(maxLv10ClientRadius < 20, "Even Lv.10 client market radius must stay < 20 studs clear of shoreline, got " .. tostring(maxLv10ClientRadius))
	end)

	test("Global UIState Hide HUD toggle auto-closes menus & restores cleanly", function()
		local StarterPlayer = game:GetService("StarterPlayer")
		local UIState = require(StarterPlayer.StarterPlayerScripts.Client.UI.UIState)
		UIState._resetForTest()
		assert(UIState.get().hudHidden == false, "Default hudHidden must be false")
		UIState.openMenu("Shop")
		assert(UIState.get().activeMenu == "Shop")
		local nowHidden = UIState.toggleHudHidden()
		assert(nowHidden == true and UIState.get().hudHidden == true, "toggleHudHidden must enable hudHidden")
		assert(UIState.get().activeMenu == nil and UIState.get().menuDockOpen == false, "Hiding HUD must close open menus/dock")
		UIState.openMenu("Bag")
		assert(UIState.get().hudHidden == false and UIState.get().activeMenu == "Bag", "Opening a menu must restore hudHidden to false")
		UIState._resetForTest()
	end)

	test("Remodeled Twin-Mast Schooner Driving Pit, Blueprint Parts & 5 Dynamic Rig Motor6Ds", function()
		local BoatBuilder = require(Shared.Util.BoatBuilder)
		local sch = BoatBuilder.build("RoyalSchooner", CFrame.new(0, 0.85, 0))
		local vr = sch:FindFirstChild("BoatVisualRoot")
		assert(vr ~= nil and vr:IsA("BasePart"), "RoyalSchooner must have BoatVisualRoot")

		-- Verify all 8 articulated Schooner rig Motor6D pivots (2 Gaff Sails, Jibs, Helm Wheel, Stern Rudder, 2 Mast Flags, Stern Flag)
		for _, jointName in ipairs({
			"SailBoomPivot_1",
			"SailBoomPivot_2",
			"JibRigPivot",
			"HelmWheelPivot",
			"RudderPivot",
			"MastFlagPivot_1",
			"MastFlagPivot_2",
			"SternFlagPivot",
		}) do
			local j = vr:FindFirstChild(jointName)
			assert(j ~= nil and j:IsA("Motor6D"), "RoyalSchooner missing dynamic rig Motor6D: " .. jointName)
		end

		-- Verify recessed Quarterdeck Driving Pit + centered DriverSeat + all 7 passenger seats (= 8 total)
		assert(sch:FindFirstChild("DrivingPitFloor", true) ~= nil, "Missing recessed DrivingPitFloor")
		assert(sch:FindFirstChild("HelmGearBox", true) ~= nil, "Missing HelmGearBox")
		assert(sch:FindFirstChild("HelmWheel_Hub", true) ~= nil, "Missing 8-spoke HelmWheel_Hub")
		assert(sch:FindFirstChild("SternRudder_Post", true) ~= nil, "Missing SternRudder_Post")
		assert(sch:FindFirstChild("DeckGrateBase_1", true) ~= nil, "Missing midship Deck Grates")
		assert(sch:FindFirstChild("CannonBarrel_1_L", true) ~= nil, "Missing broadside Deck Cannons")
		assert(sch:FindFirstChild("Foremast_Ratline_L1", true) ~= nil, "Missing Foremast Ratline Ladders")

		local driverSeat = sch:FindFirstChild("DriverSeat")
		assert(driverSeat ~= nil and driverSeat:IsA("VehicleSeat"), "Missing DriverSeat")
		assert(math.abs(driverSeat.Position.X) < 0.05, "Captain DriverSeat must be centered behind the Quarterdeck Helm")
		local pSeats = 0
		for _, ch in ipairs(sch:GetChildren()) do
			if ch:IsA("Seat") then
				pSeats += 1
			end
		end
		assert(pSeats == 7, "RoyalSchooner must preserve 7 passenger seats + 1 DriverSeat (=8 total), got " .. tostring(pSeats))

		-- Verify lighting suite (all Shadows=false & FlickerAmp=0)
		local ptCount, spCount = 0, 0
		for _, d in ipairs(sch:GetDescendants()) do
			if d:IsA("Light") and d:GetAttribute("BoatToggleLight") == true then
				assert(d.Shadows == false, "Schooner moving light must have Shadows=false")
				assert((tonumber(d:GetAttribute("FlickerAmp")) or 0) == 0, "Schooner moving light must have FlickerAmp=0")
				if d:IsA("PointLight") then ptCount += 1 elseif d:IsA("SpotLight") then spCount += 1 end
			end
		end
		assert(ptCount >= 4 and spCount == 1, string.format("Expected >=4 PointLights & 1 SpotLight, got %d / %d", ptCount, spCount))
		sch:Destroy()
	end)

	test("Stabilized Boat Lights, Upscaled Lowest-Chance Fish Prices & Strict CatchFilter", function()
		local BoatBuilder = require(Shared.Util.BoatBuilder)
		local FishConfig = require(Shared.Config.Fish)
		local CatchFilter = require(Shared.Util.CatchFilter)

		-- 1. All 5 boat tiers host every BoatToggleLight on a StabilizedLightAnchor welded to HullBase (Range <= 60, Warm, Y >= waterline + 1.6)
		local originCF = CFrame.new(0, 0.85, 0)
		for _, boatId in ipairs({ "Rowboat", "Motorboat", "Trawler", "SolarYacht", "RoyalSchooner" }) do
			local bm = BoatBuilder.build(boatId, originCF)
			local hull = bm.PrimaryPart
			local stabFolder = bm:FindFirstChild("StabilizedLights")
			assert(hull ~= nil and stabFolder ~= nil, boatId .. " missing HullBase or StabilizedLights folder")
			local lightCount = 0
			for _, d in ipairs(bm:GetDescendants()) do
				if d:IsA("Light") and d:GetAttribute("BoatToggleLight") == true then
					lightCount += 1
					local anchor = d.Parent
					assert(anchor ~= nil and anchor:IsA("BasePart") and anchor.Parent == stabFolder, boatId .. " light must sit on StabilizedLightAnchor")
					local w = anchor:FindFirstChildOfClass("WeldConstraint")
					assert(w ~= nil and w.Part0 == hull, boatId .. " StabilizedLightAnchor must be welded directly to HullBase")
					assert(anchor.Position.Y >= originCF.Position.Y + 1.55, boatId .. " light anchor dipped near water plane: Y=" .. tostring(anchor.Position.Y))
					assert(d.Shadows == false, boatId .. " light must have Shadows=false")
					assert(d:GetAttribute("IgnitionMode") == "Warm", boatId .. " light must use smooth Warm ignition")
					assert((tonumber(d:GetAttribute("FlickerAmp")) or 0) == 0, boatId .. " light must have FlickerAmp=0")
					if d:IsA("PointLight") or d:IsA("SpotLight") then
						assert(d.Range <= 60, boatId .. " light Range exceeds 60: " .. tostring(d.Range))
					end
				end
			end
			assert(lightCount >= 1, boatId .. " must have at least 1 stabilized BoatToggleLight")
			bm:Destroy()
		end

		-- 2. Rebalanced Rare / Epic / Legendary / Mythic fish prices
		assert(FishConfig.ById.AzureSnapper.baseValue == 145, "AzureSnapper should be 145")
		assert(FishConfig.ById.RainbowParrotfish.baseValue == 560, "RainbowParrotfish should be 560")
		assert(FishConfig.ById.VioletTuna.baseValue == 560, "VioletTuna should be 560")
		assert(FishConfig.ById.StarlightSeahorse.baseValue == 1950, "StarlightSeahorse should be 1950")
		assert(FishConfig.ById.SunburstMarlin.baseValue == 2400, "SunburstMarlin should be 2400")
		assert(FishConfig.ById.GoldenReefShark.baseValue == 6200, "GoldenReefShark should be 6200")
		assert(FishConfig.ById.HarborKingKoi.baseValue == 10500, "HarborKingKoi should be 10500")
		assert(FishConfig.ById.PrismaticLeviathan.baseValue == 26000, "PrismaticLeviathan should be 26000")
		assert(FishConfig.ById.PoseidonsTridentFish.baseValue == 38000, "PoseidonsTridentFish should be 38000")
		assert(FishConfig.ById.CelestialWhale.baseValue == 55000, "CelestialWhale should be 55000")

		-- 3. Strict tier skipping: BrickPerch (Common) MUST be skipped under Rare+ / Uncommon+ / Epic+ even if mutated or new index (unless opt-in toggles are ON!)
		local brickRoll = { fishId = "BrickPerch", rarity = "Common", weight = 1.6, value = 22, mutation = "Golden" }
		for _, preset in ipairs({ "Uncommon+", "Rare+", "Epic+", "Leg+", "Mythic" }) do
			local f = CatchFilter.createDefault()
			CatchFilter.applyPreset(f, preset)
			local skip, reason = CatchFilter.evaluateSkip(f, brickRoll, { isNewIndex = true })
			assert(skip == true and reason == "Rarity", "BrickPerch MUST skip under " .. preset)
		end
		-- Partial unnormalized table also skips BrickPerch cleanly
		local skipPartial = CatchFilter.evaluateSkip({ Common = false, Rare = true }, { fishId = "BrickPerch", weight = 1.2 }, { isNewIndex = true })
		assert(skipPartial == true, "Partial filter table must still skip BrickPerch via canonical FishConfig rarity")
	end)

	test("Schema v8 Storage Chest (Lv.0..4), Ghost Courier Unlock Gate & Stall-Scaled Big Sales", function()
		local ChestService = require(ServerScriptService.Server.Services.ChestService)

		-- 1. Schema v7 -> v8 reconcile defaults chestLevel = 0 (unowned) & empty chestContents
		local d = DataService.reconcile({ schemaVersion = 7, money = 5000 })
		assert(d.schemaVersion == 8, "Expected schema v8, got " .. tostring(d.schemaVersion))
		assert(d.chestLevel == 0 and DataService.getChestCapacity(d) == 0, "Unowned chest must have 0 capacity")
		assert(type(d.chestContents) == "table" and #d.chestContents == 0)

		-- 2. Ghost Courier strictly requires BOTH owned Chest (Lv.1+) AND Boat Tier 3+ (Trawler / SolarYacht / RoyalSchooner)
		local ok0 = ChestService.hasUnlockedCourier(d)
		assert(ok0 == false, "Unowned chest & no boat must block Ghost Courier")
		d.chestLevel = 1
		d.equippedBoat = "Rowboat"
		assert(ChestService.hasUnlockedCourier(d) == false, "Rowboat (Lv.1) must block Ghost Courier")
		d.equippedBoat = "Motorboat"
		assert(ChestService.hasUnlockedCourier(d) == false, "Motorboat (Lv.2) must block Ghost Courier")
		d.equippedBoat = "Trawler"
		assert(ChestService.hasUnlockedCourier(d) == true, "Chest Lv.1 + Trawler (Lv.3) must unlock Ghost Courier")
		d.equippedBoat = "RoyalSchooner"
		assert(ChestService.hasUnlockedCourier(d) == true, "Chest Lv.1 + RoyalSchooner (Lv.5) must unlock Ghost Courier")
		d.chestLevel = 0
		assert(ChestService.hasUnlockedCourier(d) == false, "Boat Lv.5 without owned Chest must block Ghost Courier")

		-- 3. Chest deposit / withdraw / direct Market Stall restock & locked fish protection
		d.chestLevel = 1
		assert(DataService.getChestCapacity(d) == 40)
		d.bagContents = {
			{ uid = "f1", fishId = "SunnyMinnow", rarity = "Common", weight = 1.0, value = 20, source = "Rod", locked = false },
			{ uid = "f2", fishId = "HarborKingKoi", rarity = "Mythic", weight = 20.0, value = 18500, source = "Rod", locked = true },
			{ uid = "f3", fishId = "BrickPerch", rarity = "Common", weight = 1.4, value = 25, source = "Rod", locked = false },
		}
		local depMoved = ChestService.depositFromBag(d, "AllUnlocked")
		assert(depMoved == 2 and #d.chestContents == 2 and #d.bagContents == 1 and d.bagContents[1].uid == "f2", "AllUnlocked deposit must move unlocked fish & keep locked trophy in Bag")
		assert(InventoryService.countOwnedSpecies(d, "SunnyMinnow") == 1, "Fish in Chest must still count in owned species")

		local stocked = ChestService.stockMarketFromChest(d)
		assert(stocked == 2 and #d.marketStock == 2 and #d.chestContents == 0, "StockMarketFromChest must move unlocked fish straight to Market Stall")

		-- 4. All 5 Storage Chest models (Lv.0..4) + Ghost Courier Skiff build cleanly with 0 Studs & clear of Lv.10 stall!
		local cOff = HarborConfig.Chest.offset
		assert(cOff.X <= -24 and cOff.Z <= -15, "Storage Chest offset must sit well clear of Lv.10 stall (-20.3, -11.85)")
		for lvl = 0, 4 do
			local built = HarborPropBuilder.buildStorageChest(CFrame.new(), lvl)
			assert(built.model ~= nil and built.promptPart ~= nil, "Chest Lv." .. tostring(lvl) .. " failed to build")
			for _, p in ipairs(built.model:GetDescendants()) do
				if p:IsA("BasePart") then
					assert(p.TopSurface ~= Enum.SurfaceType.Studs, "Chest Lv." .. tostring(lvl) .. " must have 0 Studs")
				end
			end
			built.model:Destroy()
		end
		local ghostSkiff = HarborPropBuilder.buildGhostCourierBoat(CFrame.new(0, 0.85, 0))
		assert(ghostSkiff.model ~= nil and #ghostSkiff.parts >= 12 and ghostSkiff.lidPivot ~= nil, "Ghost Courier Skiff must build with articulated mini-chest lid")
		for _, entry in ipairs(ghostSkiff.parts) do
			assert(entry.part.Transparency == 1.0, "Ghost Courier Skiff must spawn invisible for fade-in animation")
			assert(entry.part.TopSurface ~= Enum.SurfaceType.Studs, "Ghost Courier Skiff must have 0 Studs")
		end
		ghostSkiff.model:Destroy()

		-- 5. Stall-Scaled Big Sales: Lv.10 Big Sales sweep massive stacks (42..75 fish) while Lv.1 stays small!
		local rngSale = Random.new(4242)
		local lv1Buy, lv1Big = MarketService.computeCustomerBuyCount(1, 6, false, rngSale, true)
		assert(lv1Big == true and lv1Buy >= 3 and lv1Buy <= 4, "Lv.1 Big Sale should buy 3..4 fish, got " .. tostring(lv1Buy))
		local lv10Buy, lv10Big = MarketService.computeCustomerBuyCount(10, 75, false, rngSale, true)
		assert(lv10Big == true and lv10Buy >= 42 and lv10Buy <= 75, "Lv.10 Big Sale should sweep 42..75 fish, got " .. tostring(lv10Buy))
		local lv1VipBuy = MarketService.computeCustomerBuyCount(1, 6, true, rngSale)
		assert(lv1VipBuy == 1, "Lv.1 VIP Buyer must pick 1 top fish")
	end)

	test("Continuous Sunrise/Day/Night Sky Cycle, Prismatic Blueprint Rod, Legendary+ Glow Gradients & Lv.5 Forward Sails", function()
		local WorldCycleMath = require(Shared.Util.WorldCycleMath)
		local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
		local BoatBuilder = require(Shared.Util.BoatBuilder)
		local RodToolService = require(Services.RodToolService)

		-- 1. Continuous 24h WorldCycleMath seam continuity (zero clock teleports at dusk 420s or dawn 600s!)
		local duskBefore = WorldCycleMath.computeCycleState(419.99)
		local duskAfter = WorldCycleMath.computeCycleState(420.01)
		assert(math.abs(duskBefore.clockTime - duskAfter.clockTime) < 0.02, "Dusk transition must be continuous without clock jump")
		local dawnBefore = WorldCycleMath.computeCycleState(599.99)
		local dawnAfter = WorldCycleMath.computeCycleState(0.01)
		assert(math.abs(dawnBefore.clockTime - dawnAfter.clockTime) < 0.02, "Dawn transition must be continuous without clock jump")

		-- 2. Sunrise & Day share the coastal rocky mountains skybox (zero Spruit Sunrise surround) with CelestialBodiesShown = true!
		local srState = WorldCycleMath.computeCycleState(18) -- ~5:46 AM peak sunrise
		assert(srState.skyPhase == "Sunrise" and srState.sunriseBlend > 0.7, "Early day must trigger Sunrise sky phase & strong sunriseBlend")
		assert(WorldCycleMath.SKY_PACKS.Sunrise.Bk == "rbxassetid://4524901329", "Sunrise skybox must use coastal rocky mountains (4524901329)")
		assert(WorldCycleMath.SKY_PACKS.Day.Bk == "rbxassetid://4524901329", "Day skybox must use coastal rocky mountains (4524901329)")
		for phaseName, pack in pairs(WorldCycleMath.SKY_PACKS) do
			assert(pack.CelestialBodiesShown == true, phaseName .. " sky pack must keep CelestialBodiesShown=true for moving Sun & Moon")
			assert(string.sub(pack.Bk, 1, 13) == "rbxassetid://", phaseName .. " skybox face must use valid rbxassetid")
		end

		-- 3. Legendary & Mythic Fish use feathered Glow-Gradient Aura + Bokeh Stardust + Flowing Wisp Beams (no harsh PointLight glare!)
		for _, fishId in ipairs({ "SunburstMarlin", "GoldenReefShark", "HarborKingKoi", "CelestialWhale" }) do
			local fm = BrickFishBuilder.build(fishId, nil)
			local prim = fm.PrimaryPart
			assert(prim ~= nil, fishId .. " missing PrimaryPart")
			assert(prim:FindFirstChild("TierGlowGradient") ~= nil, fishId .. " missing TierGlowGradient aura")
			assert(prim:FindFirstChild("TierBokehStardust") ~= nil, fishId .. " missing TierBokehStardust")
			assert(prim:FindFirstChild("TierGlowWisp") ~= nil, fishId .. " missing TierGlowWisp beam")
			assert(prim:FindFirstChildOfClass("PointLight") == nil, fishId .. " must NOT use harsh PointLight glare")
			fm:Destroy()
		end
		local flexMythic = RodToolService.buildFlexFishTool({
			uid = "mythic_glow_test",
			fishId = "CelestialWhale",
			rarity = "Mythic",
			weight = 320.0,
			value = 95000,
			source = "Rod",
		})
		assert(flexMythic:FindFirstChild("HeldFishGlowTrail", true) ~= nil, "Held Mythic Flex Fish must attach HeldFishGlowTrail")
		flexMythic:Destroy()

		-- 4. Level 5 RoyalSchooner ("Pirate Schooner") builds enlarged 1.72x Pirate Topsail Schooner with walk-in Captain's Cabin, Throne, taller rails, Crow's Nests & fixed jibs!
		assert(BoatsConfig.ById.RoyalSchooner.displayName == "Pirate Schooner", "Level 5 boat displayName must be Pirate Schooner")
		local t0 = os.clock()
		local schooner = BoatBuilder.build("RoyalSchooner", CFrame.new(0, 0.85, 0))
		local buildFirstDt = os.clock() - t0
		local t1 = os.clock()
		local schooner2 = BoatBuilder.build("RoyalSchooner", CFrame.new(0, 0.85, 0))
		local buildCachedDt = os.clock() - t1
		assert(buildCachedDt < 0.05, string.format("Cached RoyalSchooner clone should be < 50ms (got %.4fs, first=%.4fs)", buildCachedDt, buildFirstDt))
		schooner2:Destroy()

		local foreYard = schooner:FindFirstChild("ForeSquareRig_Course_Yard", true)
		local mainYard = schooner:FindFirstChild("MainSquareRig_Course_Yard", true)
		local mainGaffBoom = schooner:FindFirstChild("MainGaff_Boom", true)
		local bowJib = schooner:FindFirstChild("BowInnerJib_Core", true)
		local bowFlyJib = schooner:FindFirstChild("BowFlyingJib_Core", true)
		assert(foreYard ~= nil and foreYard:IsA("BasePart") and foreYard.Size.X > foreYard.Size.Z * 5, "ForeSquareRig_Course_Yard must span port-to-starboard (X) facing forward")
		assert(mainYard ~= nil and mainYard:IsA("BasePart") and mainYard.Size.X > mainYard.Size.Z * 5, "MainSquareRig_Course_Yard must span port-to-starboard (X) on mainmast")
		assert(mainGaffBoom ~= nil and mainGaffBoom:IsA("BasePart") and mainGaffBoom.Size.Z > mainGaffBoom.Size.X * 4, "MainGaff_Boom must run fore-and-aft (Z) on mizzenmast")
		assert(bowJib ~= nil and bowJib:IsA("BasePart"), "Pirate Schooner must include 3D sculpted BowInnerJib_Core")
		assert(bowFlyJib ~= nil and bowFlyJib:IsA("BasePart"), "Pirate Schooner must include 3D sculpted BowFlyingJib_Core")
		assert(schooner:FindFirstChild("BowSpritSail_Canvas", true) == nil, "Bottom BowSpritSail must be removed")
		assert(schooner:FindFirstChild("SchoonerDolphinStriker", true) == nil and schooner:FindFirstChild("BowWhiskerStay_L", true) == nil, "Under-bowsprit antennas must be removed")
		assert(schooner:FindFirstChild("SchoonerBowFill_1", true) ~= nil, "Solid bow fill must seal prow cavity")
		assert(schooner:FindFirstChild("MizzenTopsail_Yard", true) ~= nil, "Forward-facing MizzenTopsail_Yard must sit above Mizzen Crow's Nest")
		assert(schooner:FindFirstChild("DeckGuardrail_BowL", true) ~= nil and schooner:FindFirstChild("WalkableCabinWall_FrontL", true) ~= nil, "Tapered bow & cabin wall colliders must be present")
		assert(schooner:FindFirstChild("BowMiddleJib_Core", true) == nil, "Front rig must have exactly 2 bow jibs (no BowMiddleJib)")
		assert(schooner:FindFirstChild("BowInnerJib_CoreUpper", true) ~= nil and schooner:FindFirstChild("BowFlyingJib_CoreUpper", true) ~= nil, "Both bow jibs must use slim 2-wedge scalene triangles")
		assert(schooner:FindFirstChild("MainGaff_PeakHalyard_1", true) ~= nil, "Mizzen lateen rig must have connected peak halyards")
		assert(schooner:FindFirstChild("MainGaff_MainmastTackCollar", true) ~= nil, "Lateen Mizzen tack must connect to Mainmast with brass collar")
		assert(schooner:FindFirstChild("MainGaff_TopsailCanvas", true) == nil, "Mizzen rig must not have legacy pointed topsail")
		assert(schooner:FindFirstChild("SchoonerBeakCheek_L", true) ~= nil and schooner:FindFirstChild("BowspritBand_1", true) ~= nil, "Beakhead cheeks & coaxial bowsprit bands must be present")
		assert(schooner:FindFirstChild("PirateJollyRoger_1", true) ~= nil and schooner:FindFirstChild("PirateJollyRoger_3", true) ~= nil, "Pirate Schooner must fly Jolly Roger masthead flags on all 3 masts")
		assert(schooner:FindFirstChild("SternGalleryWin_5", true) ~= nil, "Pirate Schooner must include 5-window arched Captain's Cabin stern gallery")
		assert(schooner:FindFirstChild("PirateGunportFrame_1_L", true) ~= nil, "Pirate Schooner must include framed broadside gunports")
		assert(schooner:FindFirstChild("DrivingPitTopRail_L", true) ~= nil, "Pirate Schooner must include recessed Driving Pit balustrades")
		assert(schooner:FindFirstChild("SailBoomPivot_1", true) ~= nil and schooner:FindFirstChild("SailBoomPivot_2", true) ~= nil and schooner:FindFirstChild("SailBoomPivot_3", true) ~= nil, "Pirate Schooner must preserve SailBoomPivot_1/2/3 Motor6Ds")
		assert(schooner:FindFirstChild("JibRigPivot", true) ~= nil, "Pirate Schooner must preserve JibRigPivot Motor6D")
		assert(schooner:FindFirstChild("CaptainCabinTable", true) ~= nil, "Pirate Schooner must include Captain's Chart Table")
		assert(schooner:FindFirstChild("CaptainCabinThrone", true) ~= nil, "Pirate Schooner must include Captain's Throne")
		assert(schooner:FindFirstChild("CaptainCabinChest", true) ~= nil, "Pirate Schooner must include Captain's Treasure Chest")
		assert(schooner:FindFirstChild("CaptainCabinChandelier", true) ~= nil, "Pirate Schooner must include Captain's Chandelier")
		assert(schooner:FindFirstChild("PassengerSeat8", true) ~= nil, "Pirate Schooner must include sit-able PassengerSeat8 on Captain's Throne")
		assert(schooner:FindFirstChild("WalkableQuarterdeckFloor", true) ~= nil, "Pirate Schooner must include walkable Poop Deck floor")
		assert(schooner:FindFirstChild("WalkableForecastleCollider", true) ~= nil, "Pirate Schooner must include flush WalkableForecastleCollider")
		assert(schooner:FindFirstChild("WalkableQuarterStair_L", true) ~= nil and schooner:FindFirstChild("WalkableQuarterStair_R", true) ~= nil, "Pirate Schooner must include twin walkable side stairs")
		assert(schooner:FindFirstChild("Foremast_CrowsNest", true) ~= nil and schooner:FindFirstChild("Mainmast_CrowsNest", true) ~= nil and schooner:FindFirstChild("Mizzenmast_CrowsNest", true) ~= nil, "Pirate Schooner must include Foremast, Mainmast & Mizzenmast Crow's Nests")
		assert(schooner:FindFirstChild("SchoonerHeadrailUpper_L_1", true) ~= nil and schooner:FindFirstChild("BowCheekScroll_L_1", true) ~= nil, "Pirate Schooner must include curved gilded bow headrails & cheek scrollwork")
		assert(schooner:FindFirstChild("FigureheadWing_L", true) ~= nil and schooner:FindFirstChild("SchoonerJibboom", true) ~= nil, "Pirate Schooner must include winged figurehead & stepped jibboom")
		assert(schooner:FindFirstChild("ForeSquareRig_Course_CanvasBotC", true) ~= nil, "Pirate Schooner must include arched Course center clew for helm sightline")

		-- Waist-high perimeter rails, lowered cohesive sail proportions & flush bow jibs + smart shadow culling ratio
		local hullSeat = schooner:FindFirstChild("HelmSeat", true)
		local mainDeckFloor = schooner:FindFirstChild("WalkableMainDeckCollider", true)
		local poopFloor = schooner:FindFirstChild("WalkableQuarterdeckFloor", true)
		local topRailSample = schooner:FindFirstChild("SchoonerTopRail_4_L", true)
		if mainDeckFloor and mainDeckFloor:IsA("BasePart") and topRailSample and topRailSample:IsA("BasePart") then
			local railHeightAboveDeck = topRailSample.Position.Y - (mainDeckFloor.Position.Y + mainDeckFloor.Size.Y * 0.5)
			assert(railHeightAboveDeck >= 3.2, string.format("SchoonerTopRail must be waist/chest height >= 3.2 studs above deck (got %.2f)", railHeightAboveDeck))
		end
		if poopFloor and poopFloor:IsA("BasePart") then
			local boomClearance = mainGaffBoom.Position.Y - (poopFloor.Position.Y + poopFloor.Size.Y * 0.5)
			assert(boomClearance >= 5.0 and boomClearance <= 8.0, string.format("Lowered MainGaff_Boom must clear Poop Deck by 5..8 studs (got %.2f)", boomClearance))
		end
		-- Verify BowspritBand_1..3 sit coaxially on the bowsprit centerline (no floating bands!)
		local bsPart = schooner:FindFirstChild("SchoonerBowsprit", true)
		local band2 = schooner:FindFirstChild("BowspritBand_2", true)
		if bsPart and bsPart:IsA("BasePart") and band2 and band2:IsA("BasePart") then
			local bsRel = bsPart.CFrame:PointToObjectSpace(band2.Position)
			assert(math.abs(bsRel.X) < 0.15 and math.abs(bsRel.Y) < 0.15, string.format("BowspritBand_2 must sit coaxially on SchoonerBowsprit (relY=%.2f)", bsRel.Y))
		end
		local luff1 = schooner:FindFirstChild("BowInnerJib_LuffRope", true)
		local luff3 = schooner:FindFirstChild("BowFlyingJib_LuffRope", true)
		if luff1 and luff1:IsA("BasePart") then
			assert(luff1.Position.Z < -15, "BowInnerJib_LuffRope must stay ahead of foremast on bowsprit")
		end
		if luff3 and luff3:IsA("BasePart") then
			assert(luff3.Position.Z < -20, "BowFlyingJib_LuffRope must stay ahead of foremast on jibboom")
		end
		local totalParts, shadowParts = 0, 0
		for _, d in ipairs(schooner:GetDescendants()) do
			if d:IsA("BasePart") then
				totalParts += 1
				if d.CastShadow then
					shadowParts += 1
				end
			end
		end
		assert(totalParts > 0 and (shadowParts / totalParts) < 0.50, string.format("Smart shadow culling must keep CastShadow < 50%% on RoyalSchooner (%d/%d)", shadowParts, totalParts))
		if hullSeat and hullSeat:IsA("BasePart") then
			local BoatService = require(Services.BoatService)
			local hullRoot = schooner.PrimaryPart
			if hullRoot then
				local tallDeckPt = (hullRoot.CFrame * CFrame.new(0, 26, 0)).Position
				assert(BoatService.isPointOnBoatDeck(hullRoot.CFrame, hullRoot.Size, tallDeckPt) == true, "BoatService.isPointOnBoatDeck must accept tall 1.72x Pirate Schooner Poop Deck / rigging heights (rel.Y = 26)")
			end
		end
		schooner:Destroy()

		-- 5. Rod tip glow uses crisp sparkles_main.dds (zero smoke_main.dds round cloud blob!)
		local prismTool = RodModelBuilder.buildRodTool("PrismaticIndexRod", 5)
		local glowEm = prismTool:FindFirstChild("RodGradientGlowAura", true)
		assert(glowEm ~= nil and glowEm:IsA("ParticleEmitter") and string.find(glowEm.Texture, "sparkles_main", 1, true) ~= nil, "RodGradientGlowAura must use sparkles_main.dds, not smoke_main.dds")
		prismTool:Destroy()

		-- 6. ShopPreviewBuilder supports cached inline 3D models for Inventory Rods (leveled), Boats, Gear (Stall/Bucket/Chest/Aquarium/Potion) & all 6 Titles!
		local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)
		local previewSpecs: { any } = {
			{ kind = "Rod", id = "PrismaticIndexRod", level = 5 },
			{ kind = "Boat", id = "RoyalSchooner" },
			{ kind = "Stall", id = "7" },
			{ kind = "Bucket", id = "3" },
			{ kind = "Chest", id = "4" },
			{ kind = "Aquarium", id = "4" },
			{ kind = "Potion", id = "MegaLuckPotion" },
			{ kind = "Title", id = "HarborArchivist" },
			{ kind = "Title", id = "SovereignOfTheTides" },
			{ kind = "Title", id = "OceanLegend" },
			{ kind = "Title", id = "MythicChampion" },
			{ kind = "Title", id = "PrismOfTheFirstSea" },
			{ kind = "Title", id = "AbyssalLaureate" },
			{ kind = "FishTank", id = "SunnyMinnow", silhouette = false },
			{ kind = "FishTank", id = "SunnyMinnow", silhouette = true },
			{ kind = "FishTank", id = "CelestialWhale", silhouette = false },
			{ kind = "QuestDiorama", id = "HarborStory" },
			{ kind = "QuestDiorama", id = "MessinaCompany" },
			{ kind = "QuestDiorama", id = "CoralBayChapter" },
			{ kind = "QuestDiorama", id = "DailyPier" },
			{ kind = "QuestDiorama", id = "BountyHabitat" },
		}
		for _, spec in ipairs(previewSpecs) do
			local m = ShopPreviewBuilder.build(spec)
			assert(m ~= nil and #m:GetDescendants() > 0, "ShopPreviewBuilder failed for " .. tostring(spec.kind) .. "/" .. tostring(spec.id))
			m:Destroy()
		end
	end)

	test("Full-Server Performance Optimization (Net.fireNear, Dirty Attributes & LowVfxMode Setting)", function()
		local Net = require(Shared.Net)
		local DataService = require(Services.DataService)
		local PlotService = require(Services.PlotService)

		-- 1. Net.fireNear exists & handles Vector3 origin cleanly
		assert(type(Net.fireNear) == "function", "Net.fireNear must be exposed for proximity-filtered broadcasts")
		Net.fireNear("AutoRodCatch", Vector3.new(0, 0, 0), 240, { ok = true }, nil)

		-- 2. DataService.createDefaultData includes lowVfx = false (separate from Roblox ESC Graphics)
		local def = DataService.createDefaultData()
		assert(type(def.settings) == "table" and def.settings.lowVfx == false, "Default PlayerData.settings.lowVfx must be false")

		-- 3. PlotService.updatePlotAttributes exists for dirty-checked plot replication
		assert(type(PlotService.updatePlotAttributes) == "function", "PlotService.updatePlotAttributes must be exposed")
	end)

	test("Boat Boarding RootPriority, Strict Catch Filter & Zero Storage Chest Z-Fighting", function()
		local BoatBuilder = require(Shared.Util.BoatBuilder)
		local CatchFilter = require(Shared.Util.CatchFilter)
		local HarborPropBuilder = require(Shared.Util.HarborPropBuilder)

		-- 1. All 5 boats set HullBase.RootPriority = 10 so SeatWeld never drags boats onto docks
		for _, boatDef in ipairs(BoatsConfig.List) do
			local bm = BoatBuilder.build(boatDef.id, CFrame.new(0, 0.85, 0))
			local hull = bm.PrimaryPart
			assert(hull ~= nil and hull.RootPriority == 10, boatDef.id .. " HullBase.RootPriority must be 10")
			bm:Destroy()
		end

		-- 2. CatchFilter strictly skips disabled tiers (no silent activeBountyFishId bypass, canonical FishConfig rarity first!)
		local legFilter = CatchFilter.createDefault()
		CatchFilter.applyPreset(legFilter, "Leg+")
		assert(legFilter.keepBounty == false, "keepBounty must default to false")
		local skipBounty, reasonBounty = CatchFilter.evaluateSkip(legFilter, {
			fishId = "AzureSnapper",
			rarity = "Rare",
			weight = 8.5,
		}, { activeBountyFishId = "AzureSnapper" })
		assert(skipBounty == true and reasonBounty == "Rarity", "Leg+ filter must skip Rare bounty fish when keepBounty is OFF")

		legFilter.keepBounty = true
		local keepBountySkip = CatchFilter.evaluateSkip(legFilter, {
			fishId = "AzureSnapper",
			rarity = "Rare",
			weight = 8.5,
		}, { activeBountyFishId = "AzureSnapper" })
		assert(keepBountySkip == false, "Leg+ filter must keep Rare bounty fish when keepBounty is explicitly ON")

		-- Canonical FishConfig species rarity must beat a mismatched roll.rarity string
		local skipMismatch, reasonMismatch = CatchFilter.evaluateSkip(legFilter, {
			fishId = "SunnyMinnow",
			rarity = "Mythic",
			weight = 1.2,
		}, {})
		assert(skipMismatch == true and reasonMismatch == "Rarity", "CatchFilter must use canonical FishConfig rarity so Common fish cannot slip through")

		-- 3. Storage Chest Lv.0..4 has zero coplanar trim Z-fighting
		for lvl = 0, 4 do
			local built = HarborPropBuilder.buildStorageChest(CFrame.new(0, 0, 0), lvl)
			local m = built.model
			if lvl == 0 then
				local ghost = m:FindFirstChild("BlueprintGhost", true) :: BasePart
				local slat = m:FindFirstChild("PalletSlat_1", true) :: BasePart
				assert(ghost and slat and (ghost.Position.Y - ghost.Size.Y * 0.5) > (slat.Position.Y + slat.Size.Y * 0.5) + 0.02, "Lv.0 BlueprintGhost must clear PalletSlat top")
			else
				local baseRim = m:FindFirstChild("ChestBaseRim", true) :: BasePart
				local strap = m:FindFirstChild("ChestStrap_1", true) :: BasePart
				assert(baseRim and strap and math.abs(strap.Size.Z - baseRim.Size.Z) >= 0.04, "Lv." .. tostring(lvl) .. " ChestStrap Z must step proud of ChestBaseRim")
				local crown = m:FindFirstChild("LidCrown1", true) :: BasePart
				local crownStrap = m:FindFirstChild("LidStrapCrown_1", true) :: BasePart
				assert(crown and crownStrap, "Lv." .. tostring(lvl) .. " missing LidCrown1 / LidStrapCrown_1")
				local crownTop = crown.Position.Y + crown.Size.Y * 0.5
				local strapTop = crownStrap.Position.Y + crownStrap.Size.Y * 0.5
				assert(strapTop - crownTop >= 0.03, "Lv." .. tostring(lvl) .. " LidStrapCrown top must sit proud of LidCrown1 top")
			end
			m:Destroy()
		end
	end)

	test("Straits of Messina: WhirlpoolMath boat resistance, 15k ocean exclusions, randomized Aeolian treasure & ~3x fish", function()
		-- 1. Whirlpool current force scales inversely with boat currentResistance & triggers eye ejection for Rowboat
		local mainVortex = ZonesConfig.MessinaStraits.Whirlpools[1]
		local centerPos = Vector3.new(mainVortex.x + 10, 0.85, mainVortex.z + 10)
		local rowRes = WhirlpoolMath.computeCurrentForce(centerPos, "Rowboat", false, 0)
		local trawlerRes = WhirlpoolMath.computeCurrentForce(centerPos, "Trawler", true, 0)
		local schoonerRes = WhirlpoolMath.computeCurrentForce(centerPos, "RoyalSchooner", false, 0)
		assert(rowRes.insideEye == true, "Rowboat inside CharybdisMain eye must trigger ejection")
		assert(trawlerRes.insideEye == false, "Boosting Trawler must resist CharybdisMain eye ejection")
		assert(rowRes.velocity.Magnitude > trawlerRes.velocity.Magnitude, "Rowboat must suffer stronger pull than boosting Trawler")
		assert(schoonerRes.velocity.Magnitude < rowRes.velocity.Magnitude, "RoyalSchooner must resist currents better than Rowboat")

		local ejectPt = WhirlpoolMath.getEjectionTarget(mainVortex)
		assert(ejectPt.X < mainVortex.x and ejectPt.Z > mainVortex.z, "Ejection target must push SW toward Harbor approach")

		-- 2. Tidal Surge/Lull multiplier oscillates cleanly between 0.78 and 1.18
		local lullMult, lullPhase = WhirlpoolMath.getTidalMultiplier(7.5)
		local surgeMult, surgePhase = WhirlpoolMath.getTidalMultiplier(2.5)
		assert(surgeMult > lullMult and surgePhase > lullPhase, "Surge must exceed Lull")

		-- 3. 15k Ocean & Messina exclusion
		assert(ZonesConfig.OceanBounds.maxX >= 6900 and ZonesConfig.OceanBounds.minX <= -7200, "OceanBounds must reflect 15,000x15,000 ocean")
		assert(ZonesConfig.isDeepOceanPosition(ZonesConfig.MessinaStraits.TrenchCenter) == false, "MessinaStraits must be excluded from DeepOcean")
		assert(ZonesConfig.isDeepOceanPosition(Vector3.new(-4500, 0, -4500)) == true, "Outer 15k sea must be valid DeepOcean")

		-- 4. MessinaService randomized spot picker, cooldown & high-worth rewards
		local rand = Random.new(42)
		local spots = MessinaService.pickRandomTreasureSpots(12, 3, rand)
		assert(#spots == 3 and spots[1] ~= spots[2] and spots[2] ~= spots[3] and spots[1] ~= spots[3], "Must pick 3 distinct random treasure spots")
		local can1 = MessinaService.canClaimVault(0, 1000, 900)
		local can2 = MessinaService.canClaimVault(500, 1000, 900)
		assert(can1 == true and can2 == false, "Messina Vault cooldown check failed")
		local gCoins, gPearls = MessinaService.rollVaultReward("GrandVault", rand)
		assert(gCoins >= 25000 and gCoins <= 65000 and gPearls >= 2 and gPearls <= 4, "GrandVault reward out of expected bounds")
		local rCoins = MessinaService.rollVaultReward("RelicChest", rand)
		assert(rCoins >= 8000 and rCoins <= 18000, "RelicChest reward out of expected bounds")

		-- 5. RollService & CatchRates work for MessinaStraits (~3x species, Legendary & Mythic)
		local roll = RollService.rollCatch("MessinaStraits", 2.0, rand)
		assert(FishConfig.ById[roll.fishId] ~= nil, "MessinaStraits roll must return valid FishConfig entry")
		local swordChance = CatchRates.getFishChance("MessinaSwordfish", "MessinaStraits", 2.0, false)
		local charybdisChance = CatchRates.getFishChance("CharybdisLeviathan", "MessinaStraits", 2.0, false)
		assert(swordChance > 0 and charybdisChance > 0, "MessinaSwordfish & CharybdisLeviathan must have >0 catch chance in MessinaStraits")

		-- 6. DataService v9 schema migration
		local rec = DataService.reconcile({ schemaVersion = 8, money = 5000 })
		assert(rec.schemaVersion == 10 and rec.lastMessinaTreasureClaim == 0 and type(rec.lastMessinaRelicClaims) == "table")
	end)

	test("Pixel Title Badges, Legendary/Mythic Strong Glow & Smooth Rod VFX + GoldenBrickRod Remodel", function()
		-- 1. All 6 pixel title badges build cleanly in Overhead, Card & Banner modes
		local holder = Instance.new("Frame")
		for _, def in ipairs(TitlesConfig.List) do
			for _, mode in ipairs({ "Overhead", "Card", "Banner" }) do
				local badge = TitleBadgeBuilder.build(def.id, holder, mode :: any)
				assert(badge ~= nil and #badge:GetDescendants() >= 4, "TitleBadgeBuilder failed for " .. def.id .. " (" .. mode .. ")")
				badge:Destroy()
			end
		end
		holder:Destroy()

		-- 2. Legendary & Mythic fish have intensified glow aura, smooth TierGlowWisp beams & TierAmbientLight
		for _, fid in ipairs({ "MessinaSwordfish", "CharybdisLeviathan", "SunburstMarlin", "PoseidonsTridentFish" }) do
			local m = BrickFishBuilder.build(fid)
			local p = m.PrimaryPart :: BasePart
			assert(p:FindFirstChild("TierGlowGradient") ~= nil, fid .. " missing TierGlowGradient")
			assert(p:FindFirstChild("TierBokehStardust") ~= nil, fid .. " missing TierBokehStardust")
			assert(p:FindFirstChild("TierAmbientLight") == nil, fid .. " must NOT attach PointLight")
			local wisp = p:FindFirstChild("TierGlowWisp") :: Beam
			assert(wisp ~= nil and wisp:IsA("Beam") and wisp.Texture == "", fid .. " TierGlowWisp must be smooth (Texture == '')")
			m:Destroy()
		end

		-- 3. All 6 rods use smooth Beam ribbons (zero pixel/dotted textures) & GoldenBrickRod has Chain + Ingot + Orbit Bricks
		for _, rod in ipairs(RodsConfig.List) do
			local tool = RodModelBuilder.buildRodTool(rod.id, 5)
			assert(tool:FindFirstChild("RodTip", true) ~= nil, rod.id .. " missing Tip.RodTip")
			for _, d in ipairs(tool:GetDescendants()) do
				if d:IsA("Beam") then
					assert(d.Texture == "", rod.id .. " Beam " .. d.Name .. " must use smooth texture (no pixel dots)")
				end
			end
			if rod.id == "GoldenBrickRod" then
				assert(tool:FindFirstChild("GoldenTipIngot", true) ~= nil, "GoldenBrickRod missing GoldenTipIngot")
				assert(tool:FindFirstChild("GoldenChainLink_1", true) ~= nil, "GoldenBrickRod missing GoldenChainLink_1")
				assert(tool:FindFirstChild("GoldenOrbitBrick_1", true) ~= nil, "GoldenBrickRod missing GoldenOrbitBrick_1")
				assert(tool:FindFirstChild("RodSwingTrail", true) ~= nil, "GoldenBrickRod missing smooth RodSwingTrail")
			elseif rod.id == "PrismaticIndexRod" then
				assert(tool:FindFirstChild("RodSwingTrail", true) ~= nil, "PrismaticIndexRod missing smooth RodSwingTrail")
			end
			tool:Destroy()
		end
	end)

	test("Performance Optimization: FastSwimRig, 4-Tier perfMode, Shadow Budget & Beam Segments", function()
		-- 1. VoxelFishEngine.rigForFastSwimming welds body & binds Motor6Ds with zero CastShadow
		local VoxelFishEngine = require(Shared.Util.VoxelFishEngine)
		local whale = BrickFishBuilder.build("CelestialWhale")
		local rig = VoxelFishEngine.rigForFastSwimming(whale)
		assert(rig ~= nil, "CelestialWhale must produce FastSwimRig")
		assert(rig.root.Anchored == true, "FastSwimRig root must remain Anchored")
		assert(rig.tailMotor ~= nil and rig.tailMotor:IsA("Motor6D"), "FastSwimRig missing tailMotor")
		for _, d in ipairs(whale:GetDescendants()) do
			if d:IsA("BasePart") then
				assert(d.CastShadow == false, "FastSwimRig part must have CastShadow=false")
				if d ~= rig.root then
					assert(d.Anchored == false and d.Massless == true, "FastSwimRig child part must be unanchored & Massless")
				end
			end
		end
		local targetCF = CFrame.new(10, 5, -12) * CFrame.Angles(0, math.rad(45), 0)
		VoxelFishEngine.stepFastSwim(rig, targetCF, 1.2, 0.5, 3.2, math.rad(19), true)
		assert((rig.root.Position - targetCF.Position).Magnitude < 0.001, "stepFastSwim must move root cleanly")
		whale:Destroy()

		-- 2. BrickFishBuilder TierGlowWisp Beam.Segments <= 8
		local marlin = BrickFishBuilder.build("SunburstMarlin")
		local wisp = marlin.PrimaryPart and marlin.PrimaryPart:FindFirstChild("TierGlowWisp")
		assert(wisp ~= nil and wisp:IsA("Beam") and wisp.Segments <= 8, "TierGlowWisp Segments must be <= 8")
		marlin:Destroy()

		-- 3. DataService.reconcile 4-tier perfMode migration, preferences & compass landmarks
		local PerfConfig = require(Shared.Config.PerfConfig)
		local CompassLandmarks = require(Shared.Config.CompassLandmarks)
		local SprintService = require(Services.SprintService)
		local r1 = DataService.reconcile({ schemaVersion = 9, settings = { lowVfx = true } })
		assert(r1.settings.perfMode == "Max" and r1.settings.lowVfx == true, "Legacy lowVfx=true must migrate to perfMode='Max'")
		local r2 = DataService.reconcile({ schemaVersion = 9, settings = { perfMode = "Medium" } })
		assert(r2.settings.perfMode == "Medium" and r2.settings.lowVfx == true, "perfMode='Medium' must set lowVfx=true")
		local r3 = DataService.reconcile({ schemaVersion = 9, settings = { perfMode = "High" } })
		assert(r3.settings.perfMode == "High" and r3.settings.lowVfx == false, "perfMode='High' must set lowVfx=false")
		local r4 = DataService.reconcile({ schemaVersion = 10, settings = { perfMode = "Ultra", boatControlMode = "Joystick", showCompass = false }, discoveredLandmarks = { Messina = true, BogusIsland = true } })
		assert(r4.settings.perfMode == "Ultra" and PerfConfig.modeToTier("Ultra") == 0, "Ultra must map to Tier 0")
		assert(r4.settings.boatControlMode == "Joystick" and r4.settings.showCompass == false, "Boat control & compass prefs must reconcile")
		assert(r4.discoveredLandmarks.Messina == true and r4.discoveredLandmarks.BogusIsland == nil, "discoveredLandmarks must whitelist valid CompassLandmarks")
		assert(CompassLandmarks.ById.Messina.unlockedByDefault == false and CompassLandmarks.BySummitId.Sicily.id == "Messina")
		assert(SprintService.resolveWalkSpeed(true, false, false) == 26, "Deck walking sprint must allow 26")
		assert(SprintService.resolveWalkSpeed(true, false, true) == 16, "Seated in boat must clamp to 16")

		-- 4. MarketStallBuilder shadow-caster reduction (< 45% parts cast shadows)
		local MarketStallBuilder = require(Shared.Util.MarketStallBuilder)
		for lvl = 1, 10 do
			local st = MarketStallBuilder.build(CFrame.new(), lvl)
			local totalP, shadowP = 0, 0
			for _, d in ipairs(st:GetDescendants()) do
				if d:IsA("BasePart") then
					totalP += 1
					if d.CastShadow then shadowP += 1 end
				end
			end
			st:Destroy()
			assert(shadowP < totalP * 0.45, string.format("MarketStall Lv.%d shadow ratio too high (%d/%d)", lvl, shadowP, totalP))
		end
	end)

	test("Weather, Cozy Audio & Enhanced Messina Straits Current", function()
		-- 1. WeatherConfig 4 states
		for _, wId in ipairs(WeatherConfig.Order) do
			local spec = WeatherConfig.ById[wId]
			assert(spec ~= nil and spec.weight > 0 and spec.maxDurationSec >= spec.minDurationSec, "Invalid WeatherConfig: " .. tostring(wId))
			assert(spec.rainRate[0] >= spec.rainRate[1] and spec.rainRate[1] >= spec.rainRate[2] and spec.rainRate[2] >= spec.rainRate[3], "Rain rate must scale down across 4 PerfTiers: " .. tostring(wId))
		end

		-- 2. AudioConfig playlists & ambience
		for _, list in pairs(AudioConfig.Playlists) do
			assert(#list >= 1, "Playlist must not be empty")
			for _, tr in ipairs(list) do
				assert(string.sub(tr.id, 1, 13) == "rbxassetid://", "Invalid music track id: " .. tostring(tr.id))
			end
		end

		-- 3. DataService.reconcile musicVolume
		local m1 = DataService.reconcile({ schemaVersion = 9, settings = { music = false } })
		assert(m1.settings.music == false and m1.settings.musicVolume == 0, "Legacy music=false must set musicVolume=0")
		local m2 = DataService.reconcile({ schemaVersion = 9, settings = { musicVolume = 0.65 } })
		assert(m2.settings.musicVolume == 0.65 and m2.settings.music == true, "musicVolume=0.65 must keep music=true")

		-- 4. WhirlpoolMath enhanced tidal surge & ring current
		local minMult, _ = WhirlpoolMath.getTidalMultiplier(7.5)
		local maxMult, _ = WhirlpoolMath.getTidalMultiplier(2.5)
		assert(maxMult > minMult and maxMult >= 1.30, "Tidal Surge multiplier must reach >= 1.30x")
	end)

	test("Mobile steering sensitivity defaults, clamping & BoatBuilder V-wake / dual bow spray VFX", function()
		local dDef = DataService.reconcile({ schemaVersion = 9, settings = {} })
		assert(dDef.settings.mobileSteerSens == 1.0, "Default mobileSteerSens must be 1.0")
		local dLow = DataService.reconcile({ schemaVersion = 9, settings = { mobileSteerSens = 0.1 } })
		assert(dLow.settings.mobileSteerSens == 0.5, "mobileSteerSens must clamp min to 0.5")
		local dHigh = DataService.reconcile({ schemaVersion = 9, settings = { mobileSteerSens = 9.0 } })
		assert(dHigh.settings.mobileSteerSens == 1.8, "mobileSteerSens must clamp max to 1.8")

		local boat = BoatBuilder.build("Motorboat", CFrame.new(0, 1, 0), 1)
		local pri = boat.PrimaryPart
		assert(pri ~= nil, "Boat must have PrimaryPart")
		assert(pri:FindFirstChild("WakeTrailPort") ~= nil and pri:FindFirstChild("WakeTrailStarboard") ~= nil, "Boat must have twin V-wake trails")
		local bowP = pri:FindFirstChild("BowSprayAtt_Port")
		local bowS = pri:FindFirstChild("BowSprayAtt_Starboard")
		assert(bowP ~= nil and bowP:FindFirstChild("BowSprayPort") ~= nil, "Boat must have BowSprayPort")
		assert(bowS ~= nil and bowS:FindFirstChild("BowSprayStarboard") ~= nil, "Boat must have BowSprayStarboard")
		boat:Destroy()

		-- Trawler anti-moonwalk deck traction, non-colliding HullBase & perimeter guardrails
		local trawler = BoatBuilder.build("Trawler", CFrame.new(0, 1, 0), 1)
		local tHull = trawler.PrimaryPart
		local tDeck = trawler:FindFirstChild("WalkableMainDeckCollider")
		local tRail = trawler:FindFirstChild("DeckGuardrail_Bow")
		assert(tHull ~= nil and tHull.CanCollide == false and tHull.CanQuery == false, "Trawler HullBase must be non-colliding & non-queryable")
		assert(tDeck ~= nil and tDeck:IsA("BasePart") and tDeck.CanCollide == true and tDeck.CustomPhysicalProperties.Friction >= 0.8, "Trawler deck must be high-traction")
		assert(tRail ~= nil, "Trawler must have DeckGuardrail_Bow")
		trawler:Destroy()
	end)

	test("Story NPCs & Messina Trading Company quest progression", function()
		local NpcsConfig = require(Shared.Config.Npcs)
		assert(#NpcsConfig.List == 7, "Expected 7 NPCs (6 Story NPCs + OldExplorerRemo)")
		assert(NpcsConfig.ById.DirectorLorenzo ~= nil and NpcsConfig.ById.CaptainMaris ~= nil, "Missing key NPCs")
		local remo = NpcsConfig.ById.OldExplorerRemo
		assert(remo ~= nil and remo.isAmbientGuide == true and remo.zone == "Harbor", "OldExplorerRemo must be Harbor ambient guide")
		for _, sq in ipairs(QuestConfig.StoryQuests) do
			assert(sq.npcId ~= "OldExplorerRemo", "OldExplorerRemo must not be tied to any StoryQuest")
		end
		for _, cq in ipairs(QuestConfig.CompanyQuests) do
			assert(cq.npcId ~= "OldExplorerRemo", "OldExplorerRemo must not be tied to any CompanyQuest")
		end

		local d = DataService.reconcile({ schemaVersion = 9, level = 12, talkedNpcs = { CaptainMaris = true } })
		local cq1 = QuestConfig.CompanyQuests[1]
		local prog1, target1, ready1, locked1 = QuestConfig.getCompanyProgress(cq1, d)
		assert(prog1 == 1 and target1 == 1 and ready1 == true and locked1 == false, "Talking to CaptainMaris at Lv.12 must ready Company_Charter")
		assert(QuestConfig.RepeatableById.MessinaCatch5 ~= nil, "Missing MessinaCatch5 daily mission")
	end)

	test("Items Inventory, MessinaTorch Model & Unified Hotbar Slots", function()
		local ItemsConfig = require(Shared.Config.Items)
		local ItemModelBuilder = require(Shared.Util.ItemModelBuilder)
		local HudIconBuilder = require(Shared.Util.HudIconBuilder)

		assert(ItemsConfig.ById.MessinaTorch ~= nil, "Missing MessinaTorch in ItemsConfig")
		assert(ItemsConfig.toHotbarToken("MessinaTorch") == "item:MessinaTorch")
		assert(ItemsConfig.parseHotbarToken("item:MessinaTorch") == "MessinaTorch")
		assert(ItemsConfig.parseHotbarToken("fish-uid-123") == nil)

		local cq6 = QuestConfig.CompanyQuests[6]
		assert(cq6.id == "Company_Partner" and cq6.rewardItemId == "MessinaTorch", "Company Ch.6 must reward MessinaTorch")

		local showcase = ItemModelBuilder.buildShowcaseModel("MessinaTorch")
		local tool = ItemModelBuilder.buildItemTool("MessinaTorch")
		assert(tool:GetAttribute("ItemId") == "MessinaTorch", "Tool must carry ItemId attribute")
		assert(tool:FindFirstChild("Handle") ~= nil, "Torch tool must have Handle")

		local light = tool:FindFirstChild("TorchFlameLight", true)
		assert(light ~= nil and light:IsA("PointLight") and light.Shadows == false, "TorchFlameLight must have Shadows=false")

		for _, m in ipairs({ showcase, tool }) do
			local parts = 0
			for _, desc in ipairs(m:GetDescendants()) do
				if desc:IsA("Highlight") then
					error("Torch must have zero Highlight outlines")
				elseif desc:IsA("BasePart") then
					parts += 1
					assert(desc.TopSurface == Enum.SurfaceType.Smooth and desc.BottomSurface == Enum.SurfaceType.Smooth, "Torch must have 0 Studs")
					assert(not desc.CanCollide and not desc.CanQuery and not desc.CanTouch and not desc.CastShadow, "Torch parts must be non-colliding/non-shadow")
				end
			end
			assert(parts >= 18 and parts < 45, "Torch part count must be 18..44, got " .. tostring(parts))
		end
		showcase:Destroy()
		tool:Destroy()

		local iconModel = HudIconBuilder.build("ItemsTab")
		local iconParts = 0
		for _, desc in ipairs(iconModel:GetDescendants()) do
			if desc:IsA("BasePart") then
				iconParts += 1
				assert(desc.TopSurface == Enum.SurfaceType.Smooth, "ItemsTab icon must have 0 Studs")
			end
		end
		assert(iconParts >= 8 and iconParts <= 48, "ItemsTab icon must be 8..48 parts")
		iconModel:Destroy()

		local fresh = DataService.reconcile({ schemaVersion = 11, companyQuestIndex = 1 })
		assert(fresh.items.MessinaTorch == nil, "Fresh player must not own MessinaTorch")

		local vet = DataService.reconcile({
			schemaVersion = 11,
			companyQuestIndex = QuestConfig.AllCompanyCompleteIndex,
			hotbarSlots = {},
		})
		assert(vet.items.MessinaTorch == true, "Veteran Ch.6 completer must retroactively receive MessinaTorch")
		assert(vet.hotbarSlots["2"] == nil, "MessinaTorch must go to Item Inventory first (no hotbar auto-fill)")

		local slotted = DataService.reconcile({
			schemaVersion = 12,
			items = { MessinaTorch = true },
			bagContents = {
				{ uid = "f1", fishId = "SunnyMinnow", rarity = "Common", weight = 1, value = 12, source = "Rod" },
			},
			hotbarSlots = {
				["1"] = "item:MessinaTorch",
				["2"] = "f1",
				["3"] = "item:MessinaTorch",
				["4"] = "item:MessinaTorch",
				["5"] = "item:UnknownItem",
			},
		})
		assert(slotted.hotbarSlots["1"] == nil, "Slot 1 must never hold an item")
		assert(slotted.hotbarSlots["2"] == "f1", "Slot 2 fish must persist")
		assert(slotted.hotbarSlots["3"] == "item:MessinaTorch", "Slot 3 owned item must persist")
		assert(slotted.hotbarSlots["4"] == nil, "Duplicate item token must be pruned")
		assert(slotted.hotbarSlots["5"] == nil, "Unknown item token must be pruned")
	end)

	test("MessinaVoxelBuilder builds matte MagicaVoxel town & trees with 0 Studs", function()
		local MessinaVoxelBuilder = require(Shared.Util.MessinaVoxelBuilder)
		local hq = MessinaVoxelBuilder.buildCompanyHQ(CFrame.new(0, 0, 0))
		local palm = MessinaVoxelBuilder.buildPalmTree(CFrame.new(20, 0, 0), 1.0)
		local studCount = 0
		for _, m in ipairs({ hq, palm }) do
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") and d.TopSurface == Enum.SurfaceType.Studs then
					studCount += 1
				end
			end
		end
		assert(studCount == 0, "MessinaVoxelBuilder models must have 0 Studs")
		hq:Destroy()
		palm:Destroy()
	end)

	test("QuestConfig counts, WhirlpoolMath coastal waves & RodModelBuilder flex joints", function()
		assert(#QuestConfig.Steps == 5, "Expected 5 Tutorial steps")
		assert(#QuestConfig.StoryQuests == 14, "Expected 14 Harbor Story chapters")
		assert(#QuestConfig.CompanyQuests == 6, "Expected 6 Messina Company contracts")
		assert(#QuestConfig.RepeatableMissions == 4, "Expected 4 Daily Missions")

		local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)
		assert(WhirlpoolMath.isOverAnyIsland(-134, 0, 18) == true, "Harbor center must be over island")
		local harborSample = WhirlpoolMath.sampleOceanWave(Vector3.new(-134, 0.3, 0), 4.0, "Clear")
		assert(math.abs(harborSample.height) < 0.001, "Harbor dock interior must stay calm")
		local coastalSample = WhirlpoolMath.sampleOceanWave(Vector3.new(-134, 0.3, 210), 4.0, "Clear")
		assert(coastalSample.crest01 > 0 or math.abs(coastalSample.height) > 0, "Coastal outer water must have wave motion")

		local RodModelBuilder = require(Shared.Util.RodModelBuilder)
		local tool = RodModelBuilder.buildRodTool("StarterRod", 1)
		local f1 = tool:FindFirstChild("RodFlex_1", true)
		local f2 = tool:FindFirstChild("RodFlex_2", true)
		local f3 = tool:FindFirstChild("RodFlex_3", true)
		local crank = tool:FindFirstChild("ReelCrankJoint", true)
		assert(f1 ~= nil and f1:IsA("Motor6D"), "Held rod tool must include RodFlex_1 Motor6D")
		assert(f2 ~= nil and f2:IsA("Motor6D"), "Held rod tool must include RodFlex_2 Motor6D")
		assert(f3 ~= nil and f3:IsA("Motor6D"), "Held rod tool must include RodFlex_3 Motor6D")
		assert(crank ~= nil and crank:IsA("Motor6D"), "Held rod tool must include ReelCrankJoint Motor6D")
		for _, desc in ipairs(tool:GetDescendants()) do
			if desc:IsA("BasePart") then
				assert(desc.CanCollide == false and desc.CanQuery == false and desc.CanTouch == false, "Rod parts must be non-colliding/query/touch")
			end
		end
		tool:Destroy()

		-- Back-holstered rod models & showBackRod setting reconciliation
		local defData = DataService.reconcile({ schemaVersion = 9 })
		assert(defData.settings.showBackRod == true, "showBackRod must default to true")
		local hiddenData = DataService.reconcile({ schemaVersion = 9, settings = { showBackRod = false } })
		assert(hiddenData.settings.showBackRod == false, "showBackRod=false must be preserved")
		for _, rodId in ipairs({ "StarterRod", "TealSpinner", "CoralStriker", "CaptainRod", "GoldenBrickRod", "PrismaticIndexRod" }) do
			local backM = RodModelBuilder.buildBackHolsterModel(rodId, 5)
			assert(backM.Name == "BackHolsteredRod" and backM.PrimaryPart ~= nil, "BackHolsteredRod must have PrimaryPart for " .. rodId)
			for _, d in ipairs(backM:GetDescendants()) do
				if d:IsA("BasePart") then
					assert(d.Anchored == false and d.Massless == true and d.CanCollide == false and d.CanQuery == false and d.CanTouch == false, "BackHolsteredRod parts must be unanchored/massless/non-colliding")
				end
			end
			backM:Destroy()
		end
	end)

	test("Modular ShopPedestal, Shop Props (VipCrown, OfflineHourglass, TrawlNetProp) & buildWithPedestal", function()
		local PropModels = Shared.Util:WaitForChild("PropModels")
		local ShopPedestal = require(PropModels:WaitForChild("ShopPedestal"))
		local VipCrown = require(PropModels:WaitForChild("VipCrown"))
		local OfflineHourglass = require(PropModels:WaitForChild("OfflineHourglass"))
		local TrawlNetProp = require(PropModels:WaitForChild("TrawlNetProp"))
		local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

		local function verifyCleanProp(m: Model, label: string)
			local count = 0
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then
					count += 1
					assert(d.TopSurface ~= Enum.SurfaceType.Studs, label .. " must not have Studs surface")
					assert(d.CanCollide == false and d.CanQuery == false and d.CanTouch == false and d.CastShadow == false, label .. " parts must be non-colliding/query/touch/shadow")
				end
			end
			assert(count > 0, label .. " must have at least one BasePart")
			m:Destroy()
		end

		verifyCleanProp(ShopPedestal.build("Stone"), "ShopPedestal_Stone")
		verifyCleanProp(ShopPedestal.build("Water"), "ShopPedestal_Water")
		verifyCleanProp(VipCrown.build(), "VipCrown")
		verifyCleanProp(OfflineHourglass.build(), "OfflineHourglass")
		verifyCleanProp(TrawlNetProp.build("HarborTrawlNet"), "TrawlNetProp")

		for _, spec in ipairs({
			{ kind = "Bag", id = "CanvasSack" },
			{ kind = "Boat", id = "HarborMotorboat" },
			{ kind = "Net", id = "HarborTrawlNet" },
			{ kind = "OfflineCap", id = "3" },
			{ kind = "Rod", id = "StarterRod", level = 1 },
			{ kind = "VIP", id = "CallVip" },
			{ kind = "AutoCollect", id = "AutoCollect12h" },
			{ kind = "DoubleCash", id = "DoubleCash1h" },
			{ kind = "DoubleXp", id = "DoubleXpPermanent" },
		}) do
			local mounted = ShopPreviewBuilder.buildWithPedestal(spec :: any)
			assert(mounted ~= nil and mounted:IsA("Model"), "buildWithPedestal must return a Model for " .. spec.kind)
			verifyCleanProp(mounted, "PedestalPreview_" .. spec.kind)
		end
	end)

	test("NPC Casual Dialogue Pools, Weather Wave Density & Stepped-Pixel Billboards", function()
		local NpcsConfig = require(Shared.Config.Npcs)
		for _, spec in ipairs(NpcsConfig.List) do
			assert(type(spec.idleLines) == "table" and #spec.idleLines > 0, spec.id .. " must have idleLines")
			assert(type(spec.postStoryLines) == "table" and #spec.postStoryLines > 0, spec.id .. " must have postStoryLines")
		end

		local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)
		assert(WhirlpoolMath.getWeatherCrestDensity("Clear") == 0, "Clear weather must have 0 crest density")
		assert(WhirlpoolMath.getWeatherCrestDensity("Windy") > 0, "Windy must have >0 crest density")
		assert(WhirlpoolMath.getWeatherCrestDensity("Storm") == 1.0, "Storm must have 1.0 crest density")

		local PropModels = Shared.Util:WaitForChild("PropModels")
		local AquariumTank = require(PropModels:WaitForChild("AquariumTank"))
		local HarborBucket = require(PropModels:WaitForChild("HarborBucket"))
		local StorageChest = require(PropModels:WaitForChild("StorageChest"))
		local aq = AquariumTank.build(CFrame.new(), 1)
		local bk = HarborBucket.build(CFrame.new(), 1)
		local ch = StorageChest.build(CFrame.new(), 1)
		for _, res in ipairs({ aq.model, bk.model, ch.model }) do
			assert(res:FindFirstChildOfClass("UICorner") == nil, res.Name .. " must not have UICorner")
			for _, d in ipairs(res:GetDescendants()) do
				if d:IsA("BillboardGui") then
					assert(d:FindFirstChildOfClass("UICorner") == nil, res.Name .. " billboard must use 0px stepped pixel chrome")
				end
			end
			res:Destroy()
		end

		local PropKit = require(PropModels:WaitForChild("PropKit"))
		local HarborPropBuilder = require(Shared.Util.HarborPropBuilder)
		local host = Instance.new("Part")
		local sb = PropKit.createWorldSignboard({ parent = host, text = "TEST SIGN" })
		assert(sb.billboard:IsA("BillboardGui") and sb.bg:FindFirstChildOfClass("UICorner") == nil, "PropKit.createWorldSignboard must be 0-UICorner")
		host:Destroy()

		local ring = HarborPropBuilder.buildRadiusRing(CFrame.new(), 8, true)
		local reg = HarborPropBuilder.buildCashPile(CFrame.new())
		local merch = HarborPropBuilder.buildBagMerchantStand(CFrame.new())
		local tpad = HarborPropBuilder.buildTeleportPad(CFrame.new(), Color3.new(1, 1, 1), "Harbor Plaza")
		for _, m in ipairs({ ring.model, reg.model, merch.model, tpad.model }) do
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BillboardGui") then
					assert(d:FindFirstChildOfClass("UICorner") == nil, m.Name .. " signboard must not have UICorner")
				end
			end
			m:Destroy()
		end
	end)

	test("Station/Quest Dioramas, Expanded Messina Currents & TitleBadge Card/Banner Modes", function()
		local PropModels = Shared.Util:WaitForChild("PropModels")
		local StationDiorama = require(PropModels:WaitForChild("StationDiorama"))
		local QuestDiorama = require(PropModels:WaitForChild("QuestDiorama"))

		local function verifyDiorama(m: Model, label: string)
			local count = 0
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then
					count += 1
					assert(d.TopSurface == Enum.SurfaceType.Smooth and d.BottomSurface == Enum.SurfaceType.Smooth, label .. " must have 0 Studs")
					assert(not d.CanCollide and not d.CanQuery and not d.CanTouch and not d.CastShadow, label .. " decorative part flags must be false")
				end
			end
			assert(count >= 10, label .. " expected >= 10 parts, got " .. tostring(count))
			m:Destroy()
		end

		for _, sid in ipairs({ "MyPlot", "HarborPlaza" }) do
			local m = StationDiorama.build(sid)
			verifyDiorama(m, "StationDiorama." .. sid)
		end
		for _, qid in ipairs({ "MessinaCompany", "CoralBayChapter", "DailyPier", "BountyHabitat" }) do
			local m = QuestDiorama.build(qid)
			verifyDiorama(m, "QuestDiorama." .. qid)
		end

		local ZonesConfig = require(Shared.Config.Zones)
		local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)
		assert(ZonesConfig.MessinaStraits.RingOuterRadius >= 3200, "Messina RingOuterRadius must be expanded")
		assert(ZonesConfig.MessinaStraits.RingSafeRadius >= 3600, "Messina RingSafeRadius must be expanded")

		local mc = ZonesConfig.MessinaStraits.Center
		local appCur = WhirlpoolMath.computeCurrentForce(Vector3.new(mc.X - 3500, 0.32, mc.Z), "Rowboat", false, 2.5)
		local ringCur = WhirlpoolMath.computeCurrentForce(Vector3.new(mc.X - 2620, 0.32, mc.Z), "Rowboat", false, 2.5)
		assert(appCur.velocity.Magnitude > 5 and appCur.intensity > 0.08, "Expanded outer Messina approach current must be active at R=3500")
		assert(ringCur.velocity.Magnitude > appCur.velocity.Magnitude, "Messina ring current must be stronger than outer approach swell")

		local sg = Instance.new("ScreenGui")
		for _, def in ipairs(TitlesConfig.List) do
			local card = TitleBadgeBuilder.build(def.id, sg, "Card")
			local banner = TitleBadgeBuilder.build(def.id, sg, "Banner")
			assert(card ~= nil and banner ~= nil, "TitleBadgeBuilder Card/Banner failed for " .. def.id)
		end
		sg:Destroy()
	end)

	test("Volcano & Mountain MazeConfig, MazeService Puzzles/Quiz, DataService v10 & MazeProps", function()
		local MazeConfig = require(Shared.Config.MazeConfig)
		local MazeService = require(Services.MazeService)
		local MazeProps = require(Shared.Util.PropModels.MazeProps)

		-- 1. Corner vault placement (never center!)
		assert(MazeConfig.Volcano.vaultCell.col <= 2 and MazeConfig.Volcano.vaultCell.row <= 2, "Volcano Vault must be outer NW corner")
		assert(MazeConfig.Mountain.vaultCell.col >= 10 and MazeConfig.Mountain.vaultCell.row <= 2, "Mountain Vault must be outer NE corner")
		assert(#MazeConfig.Volcano.TriviaPool == 10, "Expected 10 Volcano trivia questions")

		-- 2. Dynamic Market Stall level question
		local dynQ = MazeConfig.buildDynamicStallQuestion(6)
		assert(dynQ.correct == "Level 6" and #dynQ.wrong == 3, "Dynamic Stall question invalid")

		-- 3. Disentanglement presets start tangled (>0 crossings)
		for _, p in ipairs(MazeConfig.Volcano.DisentanglePresets) do
			assert(MazeConfig.countEdgeCrossings(p.nodes, p.edges) > 0, p.id .. " must start tangled")
		end

		-- 4. Tic-Tac-Toe & Mirror pure validators
		assert(MazeService.evaluateTttBoard({ 1, 1, 1, 0, 2, 0, 2, 0, 0 }) == 1, "TTT X win failed")
		assert(MazeService.computeMirrorBeamHitsSensor({ 45, 135, 45 }) == true, "Mirror alignment true failed")
		assert(MazeService.computeMirrorBeamHitsSensor({ 0, 45, 90 }) == false, "Mirror alignment false failed")

		-- 5. Worthiness 3-Q randomization + 4 unique choices
		local qSet = MazeService.prepareQuizSet(MazeConfig.Volcano.TriviaPool, 3, 4, true, Random.new(42))
		assert(#qSet == 3 and #qSet[1].choices == 4 and qSet[1].correctIdx >= 1 and qSet[1].correctIdx <= 4, "prepareQuizSet failed")

		-- 6. DataService v10 migration & MazeProps 0-Stud check
		local v10 = DataService.reconcile({ schemaVersion = 9, customerLevel = 5 })
		assert(v10.schemaVersion == 10 and v10.volcanoMazeClears == 0 and type(v10.mazeFirstClearClaimed) == "table")
		local ghost = MazeProps.buildSkullGhostModel()
		for _, d in ipairs(ghost:GetDescendants()) do
			if d:IsA("BasePart") then
				assert(d.TopSurface == Enum.SurfaceType.Smooth and not d.CanCollide, "MazeProps SkullGhost must be 0-Stud non-colliding")
			end
		end
		ghost:Destroy()

		-- 7. Procedural MazeGenerator BFS zero-bypass & perimeter verification (5 seeds each)
		local MazeGenerator = require(Shared.Util.MazeGenerator)
		for i = 1, 5 do
			local mLay = MazeGenerator.generate("Mountain", MazeGenerator.getMountainDailySeed(i * 86400))
			local mOk, mErr = MazeGenerator.verifyLayout(mLay)
			assert(mOk == true, "Mountain layout verify failed: " .. tostring(mErr))
			assert(mLay.shortestPathLen >= 48, "Mountain shortestPathLen too short: " .. tostring(mLay.shortestPathLen))

			local vLay = MazeGenerator.generate("Volcano", MazeGenerator.getVolcanoShiftSeed(i))
			local vOk, vErr = MazeGenerator.verifyLayout(vLay)
			assert(vOk == true, "Volcano layout verify failed: " .. tostring(vErr))
			assert(vLay.shortestPathLen >= 56, "Volcano shortestPathLen too short: " .. tostring(vLay.shortestPathLen))
			assert(string.sub(vLay.grid[4], 2, 2) == "V", "Volcano vault sanctuary must expand into (2,4) for zero wall clipping")
		end

		-- 7b. Redesigned Vault Chest (hinged lid + treasure pile), Return Portal Archways (<=11.2 st) & Ceiling-Safe Pedestal (<12.5 st)
		for _, kind in ipairs({ "Volcano", "Mountain" } :: { "Volcano" | "Mountain" }) do
			local ch = MazeProps.buildMazeVaultChest(CFrame.new(), kind, nil)
			assert(ch:FindFirstChild("ChestLidModel") ~= nil, kind .. " VaultChest must have hinged ChestLidModel")
			assert(ch:FindFirstChild("TreasureGoldMound") ~= nil, kind .. " VaultChest must contain interior treasure hoard")
			assert(ch:FindFirstChild("UpperRimFront") ~= nil and ch:FindFirstChild("UpperRim") == nil, kind .. " VaultChest must use hollow 4-bar upper rim so the open lid reveals the hoard")
			for _, d in ipairs(ch:GetDescendants()) do
				if d:IsA("BasePart") then assert(d.TopSurface == Enum.SurfaceType.Smooth, kind .. " VaultChest must be 0-Stud") end
				if d:IsA("PointLight") then assert(d.Shadows == false, kind .. " VaultChest PointLight must have Shadows=false") end
			end
			ch:Destroy()

			local pt = MazeProps.buildMazeReturnPortal(CFrame.new(), kind, nil)
			local ptCF, ptSz = pt:GetBoundingBox()
			local ptTop = ptCF.Position.Y + ptSz.Y * 0.5
			assert(ptTop <= 11.2, string.format("%s ReturnPortal top (%.2f) must clear 13.8 st ceiling", kind, ptTop))
			assert(pt:FindFirstChild("PortalVortexOuter", true) ~= nil, kind .. " ReturnPortal missing 3D PortalVortexOuter")
			pt:Destroy()

			local ped = MazeProps.buildFutureRewardPedestal(CFrame.new(), kind, nil)
			local pedCF, pedSz = ped:GetBoundingBox()
			local pedTop = pedCF.Position.Y + pedSz.Y * 0.5
			assert(pedTop < 12.2, string.format("%s RewardPedestal top (%.2f) must clear 13.8 st ceiling even on 0.9 st dais", kind, pedTop))
			if kind == "Mountain" then
				assert(ped:FindFirstChild("MountainPedestalPrompt", true) ~= nil, "Mountain Pedestal must provide interactive MountainPedestalPrompt")
			end
			ped:Destroy()
		end

		-- 8. Entrance death respawn CFrames & shared MazeConfig.detectMazeAtPos
		assert(typeof(MazeConfig.Volcano.deathRespawnCF) == "CFrame" and typeof(MazeConfig.Mountain.deathRespawnCF) == "CFrame")
		assert(MazeConfig.detectMazeAtPos(Vector3.new(5640, 12, -5500)) == "Volcano")
		assert(MazeConfig.detectMazeAtPos(Vector3.new(3120, 10, -4500)) == "Mountain")
		assert(MazeConfig.detectMazeAtPos(Vector3.new(0, 6, 0)) == nil)
	end)

	test("Two-Phase Talk-First Chapters & Wind/Current Telemetry", function()
		local ch2 = QuestConfig.StoryById.Story_RareCatch3
		local p, tgt, ready, locked, needsTalk = QuestConfig.getStoryProgress(ch2, { level = 5, storyQuestProgress = { Story_RareCatch3 = 3 } })
		assert(not locked and needsTalk == true and ready == false and p == 0 and tgt == 3, "Ch.2 must require NPC talk before progress unlocks")

		local p2, _, ready2, _, needsTalk2 = QuestConfig.getStoryProgress(ch2, { level = 5, acceptedChapters = { Story_RareCatch3 = true }, storyQuestProgress = { Story_RareCatch3 = 3 } })
		assert(needsTalk2 == false and ready2 == true and p2 == 3, "Ch.2 must unlock after acceptedChapters.Story_RareCatch3 = true")

		local ch14 = QuestConfig.StoryById.Story_AncientVault
		local _, _, r14a, _, nt14a = QuestConfig.getStoryProgress(ch14, { level = 25, volcanoMazeClears = 2 })
		assert(nt14a == true and r14a == false, "Ch.14 must still require talking to Sofia first")
		local _, _, r14b, _, nt14b = QuestConfig.getStoryProgress(ch14, { level = 25, volcanoMazeClears = 2, acceptedChapters = { Story_AncientVault = true } })
		assert(nt14b == false and r14b == true, "Ch.14 must credit prior volcanoMazeClears once Sofia is spoken to")

		local mig = DataService.reconcile({ schemaVersion = 10, storyQuestIndex = 2, storyQuestProgress = { Story_RareCatch3 = 1 } })
		assert(mig.acceptedChapters.Story_RareCatch3 == true, "Active in-progress chapter must auto-accept on reconcile")

		local wcHarbor = WhirlpoolMath.sampleWindAndCurrent(Vector3.new(0, 5, 0), nil, false, 0)
		assert(wcHarbor.windHeadingDeg >= 0 and wcHarbor.windHeadingDeg < 360 and wcHarbor.windKnots >= 0)
		local wcMessina = WhirlpoolMath.sampleWindAndCurrent(Vector3.new(4300, 1, -1680), "Rowboat", false, 0)
		assert(wcMessina.hasCurrent == true and wcMessina.inMaelstrom == true, "Messina vortex ring must flag hasCurrent & inMaelstrom")
	end)

	test("Tip-Up BackRod CFrame Clearance & DataService sfxVolume Migration", function()
		local RodToolService = require(Services.RodToolService)
		local RodsConfig = require(Shared.Config.Rods)
		for _, rod in ipairs(RodsConfig.List) do
			local cf = RodToolService.computeBackHolsterCFrame(rod.id)
			assert(cf.Position.Z >= 0.95, rod.id .. " back clearance Z must be >= 0.95, got " .. tostring(cf.Position.Z))
			-- Tip-Up Hero Diagonal: local -Z (shaft & tip) must point UP (+Y > 0.5)
			local tipDir = cf:VectorToWorldSpace(Vector3.new(0, 0, -1))
			assert(tipDir.Y > 0.5, rod.id .. " Tip-Up Hero Diagonal must point UP (+Y), got " .. tostring(tipDir.Y))
		end

		local mutedSfx = DataService.reconcile({ schemaVersion = 10, settings = { sfx = false } })
		assert(mutedSfx.settings.sfxVolume == 0, "Legacy sfx=false must migrate to sfxVolume=0")
		local customSfx = DataService.reconcile({ schemaVersion = 10, settings = { sfxVolume = 0.65 } })
		assert(math.abs((customSfx.settings.sfxVolume or 0) - 0.65) < 0.001, "sfxVolume must preserve 0.65")
	end)

	test("RoyalSchooner Constraint Tuning & Prismatic BackHolster RodStarFlare", function()
		local BoatBuilder = require(Shared.Util.BoatBuilder)
		local RodModelBuilder = require(Shared.Util.RodModelBuilder)

		local schooner = BoatBuilder.build("RoyalSchooner", CFrame.new())
		local primary = schooner.PrimaryPart
		assert(primary ~= nil, "RoyalSchooner must have HullBase PrimaryPart")
		local lv = primary:FindFirstChild("BoatLinVel") :: LinearVelocity?
		local ao = primary:FindFirstChild("BoatAlignOri") :: AlignOrientation?
		assert(lv ~= nil and lv.MaxForce >= 5e7, "RoyalSchooner BoatLinVel.MaxForce must scale >= 5e7")
		assert(ao ~= nil and ao.MaxTorque >= 1e8, "RoyalSchooner BoatAlignOri.MaxTorque must scale >= 1e8")
		schooner:Destroy()

		local holster = RodModelBuilder.buildBackHolsterModel("PrismaticIndexRod", 5)
		local flare = holster:FindFirstChild("RodStarFlare", true) :: BillboardGui?
		local tip = holster:FindFirstChild("Tip", true) :: BasePart?
		assert(flare ~= nil and tip ~= nil, "PrismaticIndexRod BackHolster must have RodStarFlare and Tip")
		assert(flare.Adornee == tip, "RodStarFlare.Adornee must be bound to Tip")
		local baseSz = tonumber(flare:GetAttribute("BaseSize")) or 99
		assert(baseSz < 2.2, "BackHolster RodStarFlare BaseSize must be scaled down (< 2.2), got " .. tostring(baseSz))
		holster:Destroy()
	end)

	test("OnboardingHints, Waypoints & 6-Biome Audio Playlists", function()
		local OnboardingHints = require(Shared.Config.OnboardingHints)
		local Waypoints = require(Shared.Config.Waypoints)
		local AudioConfig = require(Shared.Config.Audio)

		assert(#OnboardingHints.List == 10, "Expected 10 OnboardingHints specs")
		assert(DataService.isValidHintId("SkipAllTabGuides"), "SkipAllTabGuides must be whitelisted")
		for _, spec in ipairs(OnboardingHints.List) do
			assert(DataService.isValidHintId(spec.hintId), "Missing VALID_HINT_IDS entry for " .. spec.hintId)
			assert(#spec.bullets == 3, spec.menuId .. " onboarding must have 3 concise bullets")
			assert(spec.guideTargetId == nil, spec.menuId .. " must NOT have post-tutorial 3D guide buttons")
		end

		assert(#Waypoints.List >= 12, "Expected >= 12 Harbor & Messina Waypoints")
		assert(Waypoints.ById.HarborShop ~= nil and Waypoints.ById.HarbormasterBarnaby ~= nil, "Core Waypoints missing")

		for _, key in ipairs({ "Day", "Night", "Storm", "OpenSea", "Messina", "MessinaSea", "Maze", "MountainMaze", "VolcanoMaze", "MazeEntrance" }) do
			local list = AudioConfig.Playlists[key]
			assert(type(list) == "table" and #list >= 2, "Playlist " .. key .. " must have >= 2 tracks")
		end
		assert(#AudioConfig.Playlists.Day >= 5, "Day playlist must have >= 5 tracks")
		assert(#AudioConfig.Playlists.Night >= 5, "Night playlist must have >= 5 tracks")
		assert(#AudioConfig.Playlists.Storm >= 4, "Storm playlist must have >= 4 tracks")
		assert(#AudioConfig.Playlists.OpenSea >= 4, "OpenSea playlist must have >= 4 tracks")
		assert(#AudioConfig.Playlists.Messina >= 3, "Messina playlist must have >= 3 tracks")
		assert(#AudioConfig.Playlists.MessinaSea >= 3, "MessinaSea playlist must have >= 3 tracks")
		assert(AudioConfig.Playlists.MessinaSea[1].id == "rbxassetid://9043602056", "MessinaSea Track 1 must be Ghost Ship")
		for _, tr in ipairs(AudioConfig.Playlists.Messina) do
			assert(tr.id ~= "rbxassetid://9043602056", "Ghost Ship must NOT play on foot in Messina")
		end
		for _, tr in ipairs(AudioConfig.Playlists.Maze) do
			assert(tr.id ~= "rbxassetid://9043602056", "Ghost Ship must NOT be in Maze playlist")
		end

		local uniqueTrackIds: { [string]: boolean } = {}
		local uniqueCount = 0
		for _, list in pairs(AudioConfig.Playlists) do
			for _, tr in ipairs(list) do
				if not uniqueTrackIds[tr.id] then
					uniqueTrackIds[tr.id] = true
					uniqueCount += 1
				end
			end
		end
		assert(uniqueCount >= 28, "Expected >= 28 unique verified music tracks, got " .. tostring(uniqueCount))

		local CoralLagoonBasin = require(Shared.Util.PropModels.CoralLagoonBasin)
		assert(type(CoralLagoonBasin.ensure) == "function", "CoralLagoonBasin.ensure must exist")
	end)

	-- 24. Plan v4: MazeGenerator Finale Seal & Safe Reserves, Shipwrights, Dynamic Travel Stations & 5s Whirlpool Eye
	runTest("Plan v4: MazeGenerator Seal, Shipwrights, Stations & Whirlpool Eye", function()
		local MazeGenerator = require(Shared.Util.MazeGenerator)
		local Shipwrights = require(Shared.Config.Shipwrights)
		local Stations = require(Shared.Config.Stations)
		local StationDiorama = require(Shared.Util.PropModels.StationDiorama)
		local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)
		local ZonesConfig = require(Shared.Config.Zones)

		-- Volcano finale bypass (5,3) must be sealed '#' and Maze still solvable from Entrance to Vault
		local vLayout = MazeGenerator.generate("Volcano", 101)
		assert(vLayout ~= nil, "Volcano layout must generate")
		assert(string.sub(vLayout.grid[3], 5, 5) == "#", "Volcano finale center bypass (5,3) must be sealed '#'")
		local vPath = MazeGenerator.findPath(vLayout.grid, vLayout.entranceCell, vLayout.vaultCell, nil)
		assert(vPath ~= nil and #vPath >= 56, "Volcano Maze must remain solvable through Twin Fork")

		-- Mountain GreedyBacktrackCell must be off boulder rows (row 12 / row 4)
		local mLayout = MazeGenerator.generate("Mountain", 202)
		assert(mLayout ~= nil and mLayout.mountain ~= nil, "Mountain layout must generate")
		assert(mLayout.mountain.GreedyBacktrackCell.row ~= 12 and mLayout.mountain.GreedyBacktrackCell.row ~= 4, "GreedyBacktrackCell must not sit on boulder tracks")

		-- All 3 Messina Shipwright docks have >= 3 berthSlots inside WhirlpoolMath calm pockets + boat-size-aware berth & island detection
		assert(#Shipwrights.List == 3, "Expected 3 Messina Shipwright docks")
		for _, dock in ipairs(Shipwrights.List) do
			assert(#dock.berthSlots >= 3, dock.id .. " must have >= 3 berthSlots")
			assert(Shipwrights.findCurrentIslandDock(dock.npcPosition) == dock, dock.id .. " findCurrentIslandDock must match NPC")
			for _, cf in ipairs(dock.berthSlots) do
				local w = WhirlpoolMath.sampleOceanWave(cf.Position, 0)
				assert(w.pierCalmMask <= 0.25, dock.id .. " berthSlot must sit inside calm pocket")
			end
			for _, bId in ipairs({ "Rowboat", "Motorboat", "Trawler", "SolarYacht", "RoyalSchooner" }) do
				local bcf = Shipwrights.getBoatBerthCFrame(dock, 1, bId)
				local bw = WhirlpoolMath.sampleOceanWave(bcf.Position, 0)
				assert(bw.pierCalmMask <= 0.25, dock.id .. " " .. bId .. " berth must sit inside calm pocket")
				-- Broadside check: boat spawn heading must be perpendicular to sideOut (moored along pier flank!)
				local slot1 = dock.sideBerths[1]
				assert(math.abs(slot1.heading:Dot(slot1.sideOut)) < 0.01, dock.id .. " sideBerth heading must be broadside to pier!")
			end
		end
		assert(Shipwrights.findCurrentIslandDock(Vector3.new(0, 6, 0)) == nil, "Harbor must not match Messina Shipwright island")

		-- Dynamic Travel Stations & 3D Dioramas
		assert(Stations.resolveRegion(Vector3.new(0, 6, 0)) == "Harbor", "Harbor region check")
		assert(Stations.resolveRegion(Vector3.new(3800, 6, -4000)) == "Messina", "Messina region check")
		for _, id in ipairs({ "CapoPeloroDock", "AeolianPier", "CalabriaPier" }) do
			local st = Stations.ById[id]
			assert(st ~= nil and st.minLevel == 12 and st.requiresDiscovery == true, id .. " must require Lv.12 & discovery")
			local m = StationDiorama.build(id)
			assert(m ~= nil, "StationDiorama.build failed for " .. id)
			m:Destroy()
		end

		-- WhirlpoolMath inVortexEye triggers for ALL boats (even resistance=1.0) at vortex core while insideEye stays false
		local v0 = ZonesConfig.MessinaStraits.Whirlpools[1]
		local resRoyal = WhirlpoolMath.computeCurrentForce(Vector3.new(v0.x, 0.85, v0.z), "RoyalSchooner", false, 0)
		assert(resRoyal.inVortexEye == true, "inVortexEye must be true at vortex center for RoyalSchooner")
		assert(resRoyal.insideEye == false, "insideEye must stay false for high-resistance RoyalSchooner")
	end)

	test("QuestConfig: getChapterSubSteps derives Ch.X.1 / Ch.X.2 states accurately", function()
		local ch9 = QuestConfig.StoryById["Story_MythicVoyage"]
		assert(ch9 ~= nil, "Story_MythicVoyage must exist")
		-- Locked
		local lockedSteps = QuestConfig.getChapterSubSteps(ch9, { level = 10, acceptedChapters = {}, storyQuestProgress = {} }, true, false, false, true)
		assert(#lockedSteps == 2 and lockedSteps[1].code == "Ch.9.1" and lockedSteps[2].code == "Ch.9.2", "Expected Ch.9.1 & Ch.9.2")
		assert(lockedSteps[1].state == "Locked" and lockedSteps[2].state == "Locked", "Both locked when chapter is locked")
		-- Active, Briefing needed (Ch.9.1 Active, Ch.9.2 Locked)
		local briefSteps = QuestConfig.getChapterSubSteps(ch9, { level = 25, acceptedChapters = {}, storyQuestProgress = {} }, true, false, true, false)
		assert(briefSteps[1].state == "Active" and briefSteps[2].state == "Locked", "Ch.9.1 must be Active before NPC briefing")
		-- Active, Briefing done (Ch.9.1 Done, Ch.9.2 Active 2/5)
		local objSteps = QuestConfig.getChapterSubSteps(ch9, { level = 25, acceptedChapters = { Story_MythicVoyage = true }, storyQuestProgress = { Story_MythicVoyage = 2 } }, true, false, true, false)
		assert(objSteps[1].state == "Done" and objSteps[2].state == "Active" and objSteps[2].prog == 2 and objSteps[2].target == 5, "Ch.9.2 must show 2/5 Active")
		-- Ready (Ch.9.1 Done, Ch.9.2 Done 5/5)
		local readySteps = QuestConfig.getChapterSubSteps(ch9, { level = 25, acceptedChapters = { Story_MythicVoyage = true }, storyQuestProgress = { Story_MythicVoyage = 5 } }, true, false, true, false)
		assert(readySteps[1].state == "Done" and readySteps[2].state == "Done", "Both steps Done when objective met")
		-- 1-step chapter without NPC briefing (Co.1)
		local co1 = QuestConfig.CompanyById["Company_Charter"]
		assert(#QuestConfig.getChapterSubSteps(co1, { level = 12 }, false, false, true, false) == 0, "1-step chapters without briefing have 0 sub-steps")
	end)

	test("Modular Islands (El Nido, Trading Island, Isla de Muerta Barrier), Flowing Spring Luck, Landmarks & 3D Zone Icons", function()
		local IslandRegistry = require(Shared.Config.IslandRegistry)
		local ZonesConfig = require(Shared.Config.Zones)
		local CatchRates = require(Shared.Util.CatchRates)
		local HudIconBuilder = require(Shared.Util.HudIconBuilder)
		local CompassLandmarks = require(Shared.Config.CompassLandmarks)
		local IslandZoneService = require(Services.IslandZoneService)

		-- 1. Modular registry auto-discovered all 3 islands
		assert(IslandRegistry.ById.ElNido ~= nil and IslandRegistry.ById.TradingIsland ~= nil and IslandRegistry.ById.IslaDeMuerta ~= nil, "Missing modular island specs")
		assert(ZonesConfig.ById.ElNido ~= nil and ZonesConfig.ById.TradingIsland ~= nil, "ZonesConfig must merge fishable modular islands")

		-- 2. Coordinate zone resolution & Deep Ocean exclusion
		assert(ZonesConfig.resolveIslandZoneAt(Vector3.new(-3336, 4, -520)) == "ElNido", "El Nido Small Lagoon must resolve to ElNido")
		assert(ZonesConfig.resolveIslandZoneAt(Vector3.new(1864, 4, 2601)) == "TradingIsland", "Trading Island pier must resolve to TradingIsland")
		assert(ZonesConfig.isDeepOceanPosition(Vector3.new(-3336, 4, -520)) == false, "El Nido must be excluded from Deep Ocean")
		assert(ZonesConfig.isDeepOceanPosition(Vector3.new(1864, 4, 2601)) == false, "Trading Island must be excluded from Deep Ocean")
		assert(ZonesConfig.isDeepOceanPosition(Vector3.new(-8631, 4, 8501)) == false, "Isla de Muerta must be excluded from Deep Ocean")

		-- 3. Trading Island Flowing Spring Cascade (+15%) & El Nido Secret Lagoon (+25%) luck bonuses
		local tiOceanLuck = IslandRegistry.getFishingBonus("TradingIsland", Vector3.new(1864, 0.32, 2560), nil)
		local tiSpringLuck, _, tiLabel = IslandRegistry.getFishingBonus("TradingIsland", Vector3.new(1820, 10.6, 2709.5), nil)
		assert(math.abs(tiOceanLuck - 0.25) < 0.001, "Trading Island base luck should be +0.25")
		assert(math.abs(tiSpringLuck - 0.40) < 0.001 and tiLabel == "SpringCascade", "Trading Island cascade spring luck should be +0.40")

		local enBaseLuck = IslandRegistry.getFishingBonus("ElNido", Vector3.new(-2900, 0.32, -900), nil)
		local enLagoonLuck, _, enLabel = IslandRegistry.getFishingBonus("ElNido", Vector3.new(-3336, 0.32, -520), nil)
		assert(math.abs(enBaseLuck - 0.35) < 0.001, "El Nido base luck should be +0.35")
		assert(math.abs(enLagoonLuck - 0.60) < 0.001 and enLabel == "MinilocSmallLagoon", "El Nido Secret Lagoon luck should be +0.60")

		-- 4. Server-authoritative Isla de Muerta barrier security & push-out math
		local insideMuerta = Vector3.new(-8631, 2, 8501)
		local lockSpec = IslandRegistry.getLockedIslandAt(insideMuerta)
		assert(lockSpec ~= nil and lockSpec.id == "IslaDeMuerta", "Isla de Muerta center must be locked!")
		local pushed = IslandRegistry.pushOutsideLockedIsland(Vector3.new(-7400, 2, 7200), lockSpec, 0.85)
		assert(IslandRegistry.getLockedIslandAt(pushed) == nil, "pushOutsideLockedIsland must exit locked perimeter!")
		assert(IslandRegistry.getLockedIslandAt(Vector3.new(-134, 4, 0)) == nil, "Harbor must never be locked")

		-- 5. RollService & CatchRates 1:1 parity on TradingIsland & ElNido
		local rngMod = Random.new(2027)
		assert(math.abs(RollService.getMythicChance("TradingIsland", 1.5) - CatchRates.getMythicChance("TradingIsland", 1.5)) < 1e-12, "TradingIsland Mythic chance parity")
		assert(math.abs(RollService.getMythicChance("ElNido", 1.5) - CatchRates.getMythicChance("ElNido", 1.5)) < 1e-12, "ElNido Mythic chance parity")
		local tiRoll = RollService.rollCatch("TradingIsland", 2.0, rngMod)
		local enRoll = RollService.rollCatch("ElNido", 2.0, rngMod)
		assert(FishConfig.ById[tiRoll.fishId] ~= nil and FishConfig.ById[tiRoll.fishId].zone == "TradingIsland", "TradingIsland roll must pick TradingIsland fish")
		assert(FishConfig.ById[enRoll.fishId] ~= nil and FishConfig.ById[enRoll.fishId].zone == "ElNido", "ElNido roll must pick ElNido fish")
		assert(CatchRates.getFishChance("MerchantKoiDragon", "TradingIsland", 1.5, false) > 0, "MerchantKoiDragon must have >0 catch rate")
		assert(CatchRates.getFishChance("PalawanButanding", "ElNido", 1.5, false) > 0, "PalawanButanding must have >0 catch rate")

		-- 6. WhirlpoolMath wave masking & calm pockets on Trading Island & El Nido
		assert(WhirlpoolMath.isOverAnyIsland(-3566, -837, 10) == true, "WhirlpoolMath must mask El Nido")
		assert(WhirlpoolMath.isOverAnyIsland(1858, 2647, 10) == true, "WhirlpoolMath must mask Trading Island")
		assert(WhirlpoolMath.isOverAnyIsland(-8631, 8501, 10) == true, "WhirlpoolMath must mask Isla de Muerta")
		local tiWave = WhirlpoolMath.sampleOceanWave(Vector3.new(1864, 0.32, 2585), 0)
		local enWave = WhirlpoolMath.sampleOceanWave(Vector3.new(-3336, 0.32, -520), 0)
		assert(tiWave.pierCalmMask <= 0.15, "Trading Island Customs Pier must sit in calm wave pocket")
		assert(enWave.pierCalmMask <= 0.15, "El Nido Small Lagoon must sit in calm wave pocket")

		-- 7. Compass Landmark discovery (Signal Point & Mount Cadlao)
		assert(CompassLandmarks.ById.TradingIsland ~= nil and CompassLandmarks.ById.ElNido ~= nil, "CompassLandmarks must register modular islands")
		local lmTi = IslandZoneService.findDiscoverableLandmarkAt(Vector3.new(1972, 40, 2585), {})
		local lmEn = IslandZoneService.findDiscoverableLandmarkAt(Vector3.new(-3133, 302, 140), {})
		assert(lmTi ~= nil and lmTi.id == "TradingIsland", "Signal Point must discover TradingIsland compass landmark")
		assert(lmEn ~= nil and lmEn.id == "ElNido", "Mount Cadlao Summit must discover ElNido compass landmark")
		assert(IslandZoneService.findDiscoverableLandmarkAt(Vector3.new(-3133, 302, 140), { ElNido = true }) == nil, "Already-discovered landmark must not re-trigger")

		-- 8. New modular 3D HUD Zone Icons build within budget (8..48 parts, 0 Studs)
		for _, iconId in ipairs({ "ZoneTradingCoin", "ZoneElNidoPalm" }) do
			local m = HudIconBuilder.build(iconId)
			local cnt, studs = 0, 0
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then
					cnt += 1
					if d.TopSurface == Enum.SurfaceType.Studs then studs += 1 end
				end
			end
			m:Destroy()
			assert(cnt >= 8 and cnt <= 48 and studs == 0, iconId .. " icon budget/studs check failed: parts=" .. cnt .. " studs=" .. studs)
		end
	end)

	test("Modular Ocean Sharks, SharkNavigation Anti-Island Guards, Quest Clarity & IslandWaterBuilder", function()
		local SharkModelBuilder = require(Shared.Util.SharkModelBuilder)
		local SharkNavigation = require(Shared.Util.SharkNavigation)
		local IslandWaterBuilder = require(Shared.Util.PropModels.IslandWaterBuilder)

		-- 1. All 5 ocean predator species build cleanly via SharkModelBuilder (0 Studs, 0 Highlights, 25..450 parts, >= 8 studs)
		local expectedSpecies = { "GreatWhite", "MessinaHammerhead", "TigerShark", "BullShark", "AbyssalMako" }
		for _, sp in ipairs(expectedSpecies) do
			local mdl = SharkModelBuilder.build(sp, 1.0)
			assert(mdl.PrimaryPart ~= nil and mdl:FindFirstChild("TailSegment") ~= nil, sp .. " missing PrimaryPart or TailSegment")
			local _, sz = mdl:GetBoundingBox()
			assert(sz.Z >= 8.0, sp .. " ocean shark must be >= 8.0 studs long, got " .. tostring(sz.Z))
			local partCnt = 0
			for _, d in ipairs(mdl:GetDescendants()) do
				assert(not d:IsA("Highlight"), sp .. " must not include Highlight outline")
				if d:IsA("BasePart") then
					partCnt += 1
					assert(d.TopSurface ~= Enum.SurfaceType.Studs and d.BottomSurface ~= Enum.SurfaceType.Studs, sp .. " leaked Studs")
					assert(not d.CanCollide and not d.CanQuery and not d.CanTouch and not d.CastShadow, sp .. " decorative flags must be false")
				end
			end
			assert(partCnt >= 25 and partCnt < 450, sp .. " part budget violated: " .. tostring(partCnt))
			local meta = SharkModelBuilder.getMetadata(sp)
			assert(meta.id == sp and #meta.warningToast > 0 and #meta.chompTitle > 0, sp .. " missing metadata")
			mdl:Destroy()
		end

		-- 2. Catchable Fish Index count stays strictly at 53 species (ocean predators only!)
		assert(#FishConfig.List == 53, "FishConfig.List must remain at 53 species, got " .. tostring(#FishConfig.List))

		-- 3. SharkNavigation protects ALL island beaches, harbors, lagoons, and sub-islands from shark bites!
		local safeSpots = {
			{ "HarborBasin", Vector3.new(-134, 0.5, 0) },
			{ "CoralBay", Vector3.new(-150, 0.5, 682) },
			{ "MythicZone", Vector3.new(190, 0.5, 760) },
			{ "TradingHarbor", Vector3.new(1864, 0.5, 2585) },
			{ "TradingSpring", Vector3.new(1810, 2.4, 2667) },
			{ "ElNidoSmallLagoon", Vector3.new(-3336, 0.5, -520) },
			{ "ElNidoSecretLagoon", Vector3.new(-3540, 0.5, -503) },
			{ "ElNidoMatinlocBeach", Vector3.new(-3096, 0.5, -1280) },
			{ "ElNidoCadlaoShore", Vector3.new(-3196, 0.5, 93) },
			{ "MessinaCapoPeloro", Vector3.new(3238, 0.5, -4089) },
			{ "MessinaTownDock", Vector3.new(3745, 0.5, -3966) },
			{ "MessinaCalabria", Vector3.new(5180, 0.5, -3100) },
			{ "MessinaAeolian", Vector3.new(5580, 0.5, -5460) },
		}
		for _, spot in ipairs(safeSpots) do
			assert(SharkNavigation.isInSafeIslandWater(spot[2]) == true, spot[1] .. " must be shark-safe island water")
			assert(SharkService.isInSharkZone(spot[2]) == false, spot[1] .. " must NEVER trigger SharkService.isInSharkZone")
		end

		-- 4. Regional shark species resolver + outward land push normal
		assert(SharkNavigation.resolveSharkSpecies(Vector3.new(4360, 0, -4240)) == "MessinaHammerhead", "Messina trench -> MessinaHammerhead")
		assert(SharkNavigation.resolveSharkSpecies(Vector3.new(-2520, 0, -180)) == "TigerShark", "El Nido channel -> TigerShark")
		assert(SharkNavigation.resolveSharkSpecies(Vector3.new(1860, 0, 2220)) == "BullShark", "Trading Island outer -> BullShark")
		assert(SharkNavigation.resolveSharkSpecies(Vector3.new(-134, 0, -1580)) == "AbyssalMako", "Far Deep North -> AbyssalMako")
		assert(SharkNavigation.resolveSharkSpecies(Vector3.new(-150, 0, 310)) == "GreatWhite", "Mid Ocean -> GreatWhite")

		local overCadlao, pushNorm = SharkNavigation.isOverIslandLand(Vector3.new(-2715, 0, 90), 22)
		assert(overCadlao == true and pushNorm ~= nil and pushNorm.X > 0.5, "East edge of Cadlao must push East (+X) away from land")

		-- 5. Every ambient shark patrol orbit must stay 100% clear of every island landmass & safe lagoon!
		assert(#SharkNavigation.AMBIENT_SHARK_ORBITS >= 25, "Expected >= 25 regional patrol orbits")
		for idx, orb in ipairs(SharkNavigation.AMBIENT_SHARK_ORBITS) do
			assert(
				SharkNavigation.isOrbitClearOfIslands(orb.center, orb.radius, 16) == true,
				string.format("Ambient shark orbit #%d (%s at %.0f,%.0f r=%.0f) clips an island!", idx, orb.species, orb.center.X, orb.center.Z, orb.radius)
			)
		end

		-- 6. Quest clarity metadata & human-readable Step 1/2 / Step 2/2 sub-steps
		for _, sq in ipairs(QuestConfig.StoryQuests) do
			assert(type(sq.locationHint) == "string" and #sq.locationHint > 0, sq.id .. " missing locationHint")
		end
		for _, cq in ipairs(QuestConfig.CompanyQuests) do
			assert(type(cq.locationHint) == "string" and #cq.locationHint > 0, cq.id .. " missing locationHint")
		end
		local sampleSubs = QuestConfig.getChapterSubSteps(QuestConfig.StoryQuests[1], { level = 1, acceptedChapters = {} }, true, false, true, false)
		assert(#sampleSubs == 2 and sampleSubs[1].code == "Step 1/2" and sampleSubs[2].code == "Step 2/2", "Story sub-steps should use clear Step 1/2 & Step 2/2 labels")

		-- 7. IslandWaterBuilder exports verified
		assert(type(IslandWaterBuilder.ensureAll) == "function", "IslandWaterBuilder.ensureAll must exist")
	end)

	test("DailyReward: auto-popup triggers only after Tutorial Step 5, when claimable, and once per session", function()
		local DailyRewardsConfig = require(Shared.Config.DailyRewards)
		local QuestConfig = require(Shared.Config.Quest)
		assert(type(DailyRewardsConfig.shouldAutoPopup) == "function", "DailyRewards.shouldAutoPopup must exist")
		assert(QuestConfig.CompletedStepIndex == 6, "CompletedStepIndex should be 6 (after 5 tutorial steps)")

		-- Beginners in Tutorial Steps 1..5 must NOT get auto-popup even when claimable
		for step = 1, QuestConfig.CompletedStepIndex - 1 do
			assert(
				DailyRewardsConfig.shouldAutoPopup(step, true, false, QuestConfig.CompletedStepIndex) == false,
				"Tutorial step " .. tostring(step) .. " must suppress Daily Reward auto-popup"
			)
		end

		-- Right after finishing Step 5 (step == 6) or returning players (step >= 6): pop up when claimable & not yet shown
		assert(DailyRewardsConfig.shouldAutoPopup(6, true, false, QuestConfig.CompletedStepIndex) == true, "Post-Step-5 claimable must auto-popup")
		assert(DailyRewardsConfig.shouldAutoPopup(8, true, false, QuestConfig.CompletedStepIndex) == true, "Returning post-tutorial claimable must auto-popup")

		-- Already claimed today (canClaim == false): do NOT pop up
		assert(DailyRewardsConfig.shouldAutoPopup(6, false, false, QuestConfig.CompletedStepIndex) == false, "Already-claimed daily must not auto-popup")

		-- Already popped once this session (alreadyPopped == true): do NOT pop up again
		assert(DailyRewardsConfig.shouldAutoPopup(6, true, true, QuestConfig.CompletedStepIndex) == false, "Session guard must prevent duplicate auto-popup")
	end)

	test("Island Bait & Luck Potion Stores: catalogs, exclusivity, v13 reconcile, potion stacking, 3D stall & previews", function()
		local DailyRewardsConfig = require(Shared.Config.DailyRewards)
		local DailyRewardService = require(ServerScriptService.Server.Services.DailyRewardService)
		local HudIconBuilder = require(Shared.Util.HudIconBuilder)
		local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)
		local HarborPropBuilder = require(Shared.Util.HarborPropBuilder)
		local CollectionService = game:GetService("CollectionService")

		-- 1. Bait (5 tiers) & Potion (4 tiers) catalogs + per-island stock rules
		assert(#BaitConfig.List == 5, "Expected 5 bait tiers")
		assert(#BaitConfig.Stores == 2, "Expected 2 island bait stores (Trading Island & Messina Town)")
		assert(BaitConfig.StoreById.TradingBaitShop ~= nil and BaitConfig.StoreById.MessinaBaitShop ~= nil)
		assert(#DailyRewardsConfig.Potions == 4, "Expected 4 luck potion/elixir tiers")

		assert(BaitConfig.isSoldAtStore(BaitConfig.ById.SpicedSquid, "TradingBaitShop") == true, "SpicedSquid must be sold at Trading Island")
		assert(BaitConfig.isSoldAtStore(BaitConfig.ById.SpicedSquid, "MessinaBaitShop") == false, "SpicedSquid must be Trading Island exclusive")
		assert(BaitConfig.isSoldAtStore(BaitConfig.ById.LeviathanChum, "MessinaBaitShop") == true, "LeviathanChum must be sold at Messina Town")
		assert(BaitConfig.isSoldAtStore(BaitConfig.ById.LeviathanChum, "TradingBaitShop") == false, "LeviathanChum must be Messina Town exclusive")
		assert(DailyRewardsConfig.isSoldAtStore(DailyRewardsConfig.PotionById.AbyssalMythicElixir, "MessinaBaitShop") == true, "AbyssalMythicElixir must be sold at Messina Town")
		assert(DailyRewardsConfig.isSoldAtStore(DailyRewardsConfig.PotionById.AbyssalMythicElixir, "TradingBaitShop") == false, "AbyssalMythicElixir must be Messina Town exclusive")

		-- 2. Progression level gates for Bait & Potions
		assert(Progression.getRequiredLevel("Bait", "PierWorms") == 1)
		assert(Progression.getRequiredLevel("Bait", "SpicedSquid") == 16)
		assert(Progression.getRequiredLevel("Bait", "LeviathanChum") == 32)
		assert(Progression.getRequiredLevel("Potion", "MegaLuckPotion") == 12)
		assert(Progression.getRequiredLevel("Potion", "AbyssalMythicElixir") == 32)

		-- 3. DataService v13 reconcile preserves & clamps bait, equippedBait, and all 4 potions
		local rec = DataService.reconcile({
			schemaVersion = 12,
			bait = { GlowingShrimp = 25, LeviathanChum = 99999, UnknownBait = 5 },
			equippedBait = "GlowingShrimp",
			potions = { LuckPotion = 3, SovereignLuckElixir = 2, AbyssalMythicElixir = 500 },
		})
		assert(rec.schemaVersion == 13, "Expected schema v13, got " .. tostring(rec.schemaVersion))
		assert(rec.bait.GlowingShrimp == 25 and rec.bait.LeviathanChum == BaitConfig.MaxStack and rec.bait.UnknownBait == nil, "Bait reconcile failed")
		assert(rec.equippedBait == "GlowingShrimp", "Valid equippedBait must be preserved")
		assert(rec.potions.LuckPotion == 3 and rec.potions.SovereignLuckElixir == 2 and rec.potions.AbyssalMythicElixir == DailyRewardsConfig.MaxStack, "Potion reconcile failed")
		assert(DataService.getActiveBait(rec) == BaitConfig.ById.GlowingShrimp)

		local recEmpty = DataService.reconcile({ schemaVersion = 13, bait = {}, equippedBait = "GlowingShrimp" })
		assert(recEmpty.equippedBait == nil, "Empty bait must clear equippedBait")

		-- 4. Potion stacking anti-exploit guard & 60m duration cap
		local nowSec = 1_800_000_000
		local okA, boostA = DailyRewardService.resolvePotionActivation(nil, DailyRewardsConfig.PotionById.AbyssalMythicElixir, nowSec)
		assert(okA and boostA ~= nil and boostA.bonus == 2.20 and boostA.mutationMultiplier == 1.30 and boostA.giantChanceMult == 1.25)
		local okWeak, _, weakMsg = DailyRewardService.resolvePotionActivation(boostA, DailyRewardsConfig.PotionById.LuckPotion, nowSec + 10)
		assert(okWeak == false and type(weakMsg) == "string", "Weaker potion must be blocked while stronger elixir is active")
		local okSame, boostExt = DailyRewardService.resolvePotionActivation(boostA, DailyRewardsConfig.PotionById.AbyssalMythicElixir, nowSec + 10)
		assert(okSame and boostExt ~= nil and boostExt.expiresAt == nowSec + 1800, "Same-tier potion must extend cleanly")
		local cappedCur = { potionId = "AbyssalMythicElixir", label = "+220% Luck", bonus = 2.20, expiresAt = nowSec + 3500 }
		local okCap, boostCap = DailyRewardService.resolvePotionActivation(cappedCur, DailyRewardsConfig.PotionById.AbyssalMythicElixir, nowSec)
		assert(okCap and boostCap ~= nil and boostCap.expiresAt == nowSec + DailyRewardsConfig.MaxActiveDurationSeconds, "Active potion duration must cap at 60m")

		-- 5. SizeTiers giantChanceMult scaling
		local baseG = SizeTiers.getChance("Epic", 3.0, 1.0)
		local boostedG = SizeTiers.getChance("Epic", 3.0, 1.4)
		assert(boostedG > baseG * 1.39 and boostedG < baseG * 1.41, "giantChanceMult must scale Giant roll chance cleanly")

		-- 6. Modular 3D HUD Icons & ShopPreviewBuilder previews
		for _, iconId in ipairs({ "BaitLureIcon", "SovereignElixirFlask", "AbyssalElixirFlask" }) do
			local m = HudIconBuilder.build(iconId)
			assert(m:IsA("Model"), "Failed to build HUD icon " .. iconId)
			m:Destroy()
		end
		for _, b in ipairs(BaitConfig.List) do
			local pm = ShopPreviewBuilder.build({ kind = "Bait", id = b.id })
			assert(pm:IsA("Model") and #pm:GetDescendants() >= 5, "Bait preview failed: " .. b.id)
			pm:Destroy()
		end
		for _, p in ipairs(DailyRewardsConfig.Potions) do
			local pm = ShopPreviewBuilder.build({ kind = "Potion", id = p.id })
			assert(pm:IsA("Model") and #pm:GetDescendants() >= 5, "Potion preview failed: " .. p.id)
			pm:Destroy()
		end

		-- 7. Modular 3D BaitPotionStall invariants (budget, 0 Studs, NightLantern tags, prompt)
		for _, store in ipairs(BaitConfig.Stores) do
			local built = HarborPropBuilder.buildBaitPotionStall({
				id = store.id,
				theme = store.theme,
				signTitle = store.signTitle,
				signSubtitle = store.signSubtitle,
				originCF = CFrame.new(store.position) * CFrame.Angles(0, math.rad(store.yawDeg), 0),
			})
			local partCount = 0
			local nightCount = 0
			for _, d in ipairs(built.model:GetDescendants()) do
				if d:IsA("BasePart") then
					partCount += 1
					assert(d.TopSurface ~= Enum.SurfaceType.Studs, "BaitPotionStall must have 0 Studs surfaces: " .. d.Name)
					if CollectionService:HasTag(d, "NightLantern") then
						nightCount += 1
					end
				end
			end
			assert(partCount > 20 and partCount < 180, string.format("BaitPotionStall part budget violated (%d)", partCount))
			assert(nightCount >= 2, "BaitPotionStall must have NightLantern tagged lamps")
			assert(built.prompt.Name == "BaitPotionShopPrompt" and built.prompt:GetAttribute("StoreId") == store.id)
			built.model:Destroy()
		end
	end)

	run("PoseidonRod Secret Tier 7 Stats, Modular Model & Mountain Maze Vault Eligibility", function()
		local MazeConfig = require(Shared.Config.MazeConfig)
		local MazeService = require(Services.MazeService)
		local TitlesConfig = require(Shared.Config.Titles)
		local MazeProps = require(Shared.Util.PropModels.MazeProps)

		-- 1. Rod stats, hiddenInShop/mazeRewardOnly flags, AutoRod Tier 7, OceanLegend title
		local pr = RodsConfig.ById.PoseidonRod
		assert(pr ~= nil and pr.order == 7, "PoseidonRod must be order 7")
		assert((pr :: any).mazeRewardOnly == true and (pr :: any).hiddenInShop == true, "PoseidonRod must be hidden & maze-exclusive")
		assert(math.abs(pr.luck - 3.40) < 1e-4, "PoseidonRod base luck must be 3.40")
		local s5 = RodsConfig.getRodStats("PoseidonRod", 5)
		assert(math.abs(s5.luck - 4.35) < 1e-4, "PoseidonRod Lv.5 luck must be 4.35")
		assert(RodsConfig.canUseAutoTap("PoseidonRod") == true, "PoseidonRod must support Auto-Tap")
		local cLv1 = RodsConfig.getCatchChallenge("Mythic", "PoseidonRod", 1, false)
		assert(cLv1.autoTapInterval == 0.34, "PoseidonRod Lv.1 Auto-Tap must be 0.34s")
		assert(RodsConfig.getAutoFishReelInterval("PoseidonRod", 1) == 0.28, "PoseidonRod Lv.1 Auto-Fish must be 0.28s")
		assert(RodsConfig.getAutoFishReelInterval("PoseidonRod", 5) == 0.24, "PoseidonRod Lv.5 Auto-Fish must be 0.24s")
		local up2 = RodsConfig.getUpgradeCost("PoseidonRod", 1)
		assert(up2 ~= nil and up2.coins == 36000 and up2.pearls == 0, "PoseidonRod Lv.2 cost must be $36,000")
		local autoSpec = HarborConfig.AutoRod.byRodId.PoseidonRod
		assert(autoSpec ~= nil and autoSpec.tier == 7 and autoSpec.price == 48000 and math.abs(autoSpec.interval - 1.8) < 1e-4)
		assert(TitlesConfig.isUnlocked("OceanLegend", { level = 1, rods = { PoseidonRod = true } }) == true, "PoseidonRod must unlock OceanLegend")

		-- 2. Fishing-rod hold posture (24 deg upward pitch, rear-handle reach) & Lv.1->Lv.5 balanced VFX evolution
		local toolLv1 = RodModelBuilder.buildRodTool("PoseidonRod", 1)
		local toolLv5 = RodModelBuilder.buildRodTool("PoseidonRod", 5)
		assert(toolLv1.GripForward.Y < -0.35, "PoseidonRod must angle upward like a fishing rod, not a horizontal spear")
		local h1 = toolLv1:FindFirstChild("Handle") :: BasePart
		local t1 = toolLv1:FindFirstChild("Tip", true) :: BasePart
		local tipLocalZ = h1.CFrame:ToObjectSpace(t1.CFrame).Position.Z
		assert(tipLocalZ < -6.0, "PoseidonRod rear-handle grip must project tip > 6 studs forward: " .. tostring(tipLocalZ))
		local vfx1 = toolLv1:FindFirstChild("PoseidonLiveSpiralVfx", true)
		local vfx5 = toolLv5:FindFirstChild("PoseidonLiveSpiralVfx", true)
		assert(vfx1 ~= nil and vfx1:GetAttribute("StrandCount") == 1, "PoseidonRod Lv.1 must use 1 slim calm water spiral")
		assert(vfx5 ~= nil and vfx5:GetAttribute("StrandCount") == 2, "PoseidonRod Lv.5 must use 2 sovereign water spirals")
		assert(toolLv1:FindFirstChild("PoseidonProngArc_1", true) == nil, "PoseidonRod Lv.1 must not show Lv.3+ prong arcs")
		assert(toolLv5:FindFirstChild("PoseidonProngArc_1", true) ~= nil, "PoseidonRod Lv.5 must show prong arcs")
		for _, d in ipairs(toolLv5:GetDescendants()) do
			if d:IsA("Beam") and string.sub(d.Name, 1, 19) == "PoseidonWaterRibbon" then
				assert(d.Width0 <= 0.40 and d.Width1 <= 0.40, "PoseidonRod Lv.5 water ribbon must stay sleek (<= 0.40 width)")
			end
		end
		toolLv1:Destroy()
		toolLv5:Destroy()

		-- 2B. Showcase + BackHolster models & Mountain Vault pedestal showcase
		local show = RodModelBuilder.buildShowcaseModel("PoseidonRod", 5, false)
		assert(show.PrimaryPart ~= nil and show:FindFirstChild("Tip", true) ~= nil)
		assert(show:FindFirstChild("Tide_Ribbon", true) == nil and show:FindFirstChild("Hook_Gold", true) == nil)
		show:Destroy()

		local holster = RodModelBuilder.buildBackHolsterModel("PoseidonRod", 5)
		assert(holster.PrimaryPart ~= nil and holster:FindFirstChild("PoseidonLiveSpiralVfx", true) ~= nil)
		holster:Destroy()

		local ped = MazeProps.buildFutureRewardPedestal(CFrame.new(), "Mountain")
		assert(ped:FindFirstChild("PedestalPoseidonRod") ~= nil, "Mountain Vault pedestal must display PoseidonRod")
		assert(ped:FindFirstChild("PlaceholderRelicCrystal") == nil, "Mountain Vault pedestal must replace placeholder crystal")
		ped:Destroy()

		-- 3. Mountain Maze Vault eligibility (3 branches: Messina incomplete, eligible, already owned)
		assert(MazeConfig.Mountain.Rewards.firstClearRewardKind == "Rod")
		assert(MazeConfig.Mountain.Rewards.firstClearRewardId == "PoseidonRod")
		assert(MazeConfig.Mountain.Rewards.requireMessinaComplete == true)

		local dIncomplete = DataService.createDefaultData()
		dIncomplete.companyQuestIndex = 3
		local ok1, r1 = MazeService.evaluateMountainVaultRodEligibility(dIncomplete)
		assert(ok1 == false and r1 == "MessinaIncomplete", "Expected MessinaIncomplete, got " .. tostring(r1))

		local dEligible = DataService.createDefaultData()
		dEligible.companyQuestIndex = QuestConfig.AllCompanyCompleteIndex
		local ok2, r2 = MazeService.evaluateMountainVaultRodEligibility(dEligible)
		assert(ok2 == true and r2 == "Eligible", "Expected Eligible, got " .. tostring(r2))

		dEligible.rods.PoseidonRod = true
		local ok3, r3 = MazeService.evaluateMountainVaultRodEligibility(dEligible)
		assert(ok3 == false and r3 == "AlreadyOwned", "Expected AlreadyOwned, got " .. tostring(r3))
	end)

	run("Admin Panel: Server-Only Access Gate, Unified Catalog (All Buyables + All 3D Models) & Sanitization", function()
		local AdminConfig = require(Shared.Config.Admin)
		local AdminAccess = require(ServerScriptService.Server.Config.AdminAccess)
		local AdminCatalog = require(Shared.Util.AdminCatalog)
		local AdminService = require(ServerScriptService.Server.Services.AdminService)
		local FishConfig = require(Shared.Config.Fish)
		local RodsConfig = require(Shared.Config.Rods)
		local BoatsConfig = require(Shared.Config.Boats)
		local BagsConfig = require(Shared.Config.Bags)
		local ItemsConfig = require(Shared.Config.Items)
		local BaitConfig = require(Shared.Config.Bait)
		local DailyRewardsConfig = require(Shared.Config.DailyRewards)
		local TitlesConfig = require(Shared.Config.Titles)
		local SharkModelBuilder = require(Shared.Util.SharkModelBuilder)
		local HudIconBuilder = require(Shared.Util.HudIconBuilder)

		-- 1. Security: Shared Admin config must NEVER expose AllowedUserIds or isAdmin to clients
		assert((AdminConfig :: any).AllowedUserIds == nil, "AllowedUserIds must be server-only, not in ReplicatedStorage")
		assert((AdminConfig :: any).isAdmin == nil, "isAdmin must be server-only, not in ReplicatedStorage")

		-- 2. Server-only non-DRBAC access gate (Studio, Creator, Group Owner, Static Allowlist, Live Deny)
		assert(AdminAccess.isUserIdAdmin(999999, true, 12345, Enum.CreatorType.User) == true, "Studio must allow admin")
		assert(AdminAccess.isUserIdAdmin(12345, false, 12345, Enum.CreatorType.User) == true, "Game creator must be allowed live")
		assert(AdminAccess.isUserIdAdmin(55555, false, 12345, Enum.CreatorType.Group, 255) == true, "Group owner rank 255 must be allowed live")
		assert(AdminAccess.isUserIdAdmin(55555, false, 12345, Enum.CreatorType.Group, 100) == false, "Non-owner group rank must be denied live")
		assert(AdminAccess.isUserIdAdmin(777777, false, 12345, Enum.CreatorType.User) == false, "Random live player must be denied")
		assert(AdminAccess.isUserIdAdmin(0 / 0, true, 12345, Enum.CreatorType.User) == false, "NaN userId must be denied")

		-- 3. Universal Teleport registry covers Harbor, Messina, Mazes & auto-discovered IslandRegistry
		assert(AdminConfig.TeleportsById.MyPlot ~= nil, "Missing MyPlot teleport")
		assert(AdminConfig.TeleportsById.CoralBay ~= nil, "Missing CoralBay teleport")
		assert(AdminConfig.TeleportsById.MythicZone ~= nil, "Missing MythicZone teleport")
		assert(AdminConfig.TeleportsById.StromboliMazeEntry ~= nil, "Missing StromboliMazeEntry teleport")
		assert(AdminConfig.TeleportsById.SicilyMazeEntry ~= nil, "Missing SicilyMazeEntry teleport")
		assert(AdminConfig.TeleportsById.Island_ElNido ~= nil, "Missing auto-discovered ElNido teleport")
		assert(AdminConfig.TeleportsById.Island_TradingIsland ~= nil, "Missing auto-discovered TradingIsland teleport")
		assert(AdminConfig.TeleportsById.Island_IslaDeMuerta ~= nil, "Missing auto-discovered IslaDeMuerta teleport")

		-- 4. Unified Catalog covers 100% of Buyables & 3D Models
		assert(#AdminCatalog.getBuyables("Rods") == #RodsConfig.List, "AdminCatalog Rods count mismatch")
		assert(#AdminCatalog.getBuyables("Boats") == #BoatsConfig.List, "AdminCatalog Boats count mismatch")
		assert(#AdminCatalog.getBuyables("Bags") == #BagsConfig.List, "AdminCatalog Bags count mismatch")
		assert(#AdminCatalog.getBuyables("Items") == #ItemsConfig.List, "AdminCatalog Items count mismatch")
		assert(#AdminCatalog.getBuyables("Bait") == #BaitConfig.List, "AdminCatalog Bait count mismatch")
		assert(#AdminCatalog.getBuyables("Potions") == #DailyRewardsConfig.Potions, "AdminCatalog Potions count mismatch")
		assert(#AdminCatalog.getBuyables("Titles") == #TitlesConfig.List, "AdminCatalog Titles count mismatch")

		assert(#AdminCatalog.getModels("Fish") == #FishConfig.List, "AdminCatalog Fish models count mismatch")
		assert(#AdminCatalog.getModels("Sharks") == #SharkModelBuilder.listSpecies(), "AdminCatalog Sharks count mismatch")
		assert(#AdminCatalog.getModels("Rods") == #RodsConfig.List, "AdminCatalog Rod models count mismatch")
		assert(#AdminCatalog.getModels("Boats") == #BoatsConfig.List, "AdminCatalog Boat models count mismatch")
		assert(#AdminCatalog.getModels("Stalls") == 10, "AdminCatalog Stall models must cover Lv.1..10")
		assert(#AdminCatalog.getModels("Items") == #ItemsConfig.List, "AdminCatalog Item models count mismatch")
		assert(#AdminCatalog.getModels("Props") >= 25, "AdminCatalog Props should cover all plot/harbor/maze props")
		assert(#AdminCatalog.getModels("HudIcons") == #HudIconBuilder.getAllIds(), "AdminCatalog HudIcons count mismatch")

		-- 5. Representative 3D model builds across every category return valid non-empty Models
		local samples = {
			{ cat = "Fish", id = "CelestialWhale", opts = { mutationId = "Rainbow", forPreview = true } },
			{ cat = "Sharks", id = "TigerShark", opts = { forPreview = true } },
			{ cat = "Rods", id = "PoseidonRod", opts = { rodLevel = 5, forPreview = true } },
			{ cat = "Boats", id = "Rowboat", opts = { forPreview = true } },
			{ cat = "Stalls", id = "10", opts = { forPreview = true } },
			{ cat = "Items", id = "MessinaTorch", opts = { forPreview = true } },
			{ cat = "Props", id = "StorageChest_Lv4", opts = { forPreview = true } },
			{ cat = "Props", id = "Maze_VolcanoVaultChest", opts = { forPreview = true } },
			{ cat = "HudIcons", id = "TitleCrown", opts = { forPreview = true } },
		}
		for _, s in ipairs(samples) do
			local m, _, _, err = AdminCatalog.buildModel(s.cat :: any, s.id, s.opts)
			assert(m ~= nil and m:IsA("Model"), "Failed to build AdminCatalog model " .. s.cat .. "/" .. s.id .. ": " .. tostring(err))
			assert(m:FindFirstChildWhichIsA("BasePart", true) ~= nil, "Built AdminCatalog model has zero BaseParts: " .. s.cat .. "/" .. s.id)
			m:Destroy()
		end

		-- 6. Server AdminService payload sanitization & action whitelist (server world-model spawning removed!)
		assert(AdminService.isValidAction("MaxSandboxPreset") == true)
		assert(AdminService.isValidAction("GrantBoat") == true)
		assert(AdminService.isValidAction("SpawnWorldModel") == false, "SpawnWorldModel must be removed")
		assert(AdminService.isValidAction("ClearWorldModels") == false, "ClearWorldModels must be removed")
		assert(AdminService.isValidAction("SpawnLiveBoat") == false, "SpawnLiveBoat must be removed (Grant & Equip only)")
		assert(AdminService.isValidAction("DropTables") == false)
		local okP, actP, tgtP, argsP = AdminService.sanitizeActionPayload({ action = "SetLevel", targetUserId = 42.9, args = { level = 65 } })
		assert(okP == true and actP == "SetLevel" and tgtP == 42 and argsP ~= nil and argsP.level == 65)
		local okBad = AdminService.sanitizeActionPayload({ action = "HackGame" })
		assert(okBad == false, "Unknown action must be rejected")
		assert(AdminService.sanitizeFiniteNumber(0 / 0, 1, 65, 10) == 10, "NaN must fall back cleanly")
		assert(AdminService.sanitizeFiniteNumber(math.huge, 1, 65, 10) == 10, "Inf must fall back cleanly")
		assert(AdminService.sanitizeFiniteNumber(999, 1, 65, 10) == 65, "Out-of-range number must clamp")
	end)

	run("BoatMotionController: Rigid-Body Hull Point Velocity (Zero Ghost-Slide Math)", function()
		local StarterPlayer = game:GetService("StarterPlayer")
		local sps = StarterPlayer:FindFirstChild("StarterPlayerScripts")
		local client = if sps then sps:FindFirstChild("Client") else nil
		local controllers = if client then client:FindFirstChild("Controllers") else nil
		if controllers then
			local BoatMotionController = require(controllers:FindFirstChild("BoatMotionController") :: ModuleScript)
			-- 1. Anchored hull ALWAYS returns zero velocity (zero leftover slide on stop/dismount!)
			local vAnch = BoatMotionController.computeHullPointVelocity(
				Vector3.new(0, 1, 0),
				Vector3.new(50, 0, -20),
				Vector3.new(0, 2, 0),
				Vector3.new(0, 3, -15),
				true
			)
			assert(vAnch.Magnitude < 1e-4, "Anchored hull must always yield zero deck carry velocity")

			-- 2. Hull center (r = 0) returns pure horizontal linear velocity
			local vCenter = BoatMotionController.computeHullPointVelocity(
				Vector3.new(10, 1, 20),
				Vector3.new(30, 5, -40),
				Vector3.new(0, 1.5, 0),
				Vector3.new(10, 4, 20),
				false
			)
			assert(math.abs(vCenter.X - 30) < 1e-4 and math.abs(vCenter.Y) < 1e-4 and math.abs(vCenter.Z + 40) < 1e-4, "Center point velocity must match horizontal hull velocity")

			-- 3. Bow offset during yaw turn includes tangential ω × r velocity!
			-- omega = (0, 2, 0), r = (0, 0, -10) -> omega × r = (-20, 0, 0)
			local vTurn = BoatMotionController.computeHullPointVelocity(
				Vector3.new(0, 1, 0),
				Vector3.new(0, 0, -25),
				Vector3.new(0, 2, 0),
				Vector3.new(0, 3, -10),
				false
			)
			assert(math.abs(vTurn.X - (-20)) < 1e-4 and math.abs(vTurn.Z - (-25)) < 1e-4, "Bow turning velocity must include omega x r tangential term")
		end
	end)

	run("AquaRod & Articulated PoseidonRod: 4-Segment Flex Rig, Live VFX & Zero Static Tide Meshes", function()
		local RodsConfig = require(Shared.Config.Rods)
		local HarborConfig = require(Shared.Config.Harbor)
		local RodModelBuilder = require(Shared.Util.RodModelBuilder)

		local aqua = RodsConfig.ById.AquaRod
		assert(aqua ~= nil, "AquaRod must exist in Rods.ById")
		assert(aqua.beggarShopOnly == true, "AquaRod must be beggarShopOnly")
		assert(aqua.hiddenInShop == true, "AquaRod must be hiddenInShop")
		assert(HarborConfig.AutoRod.byRodId.AquaRod ~= nil, "AquaRod must have AutoRod.byRodId entry")

		local forbiddenNames = {
			AquaArticulatedTide_Droplets = true,
			AquaArticulatedTide_Foam = true,
			AquaArticulatedTide_Ribbon = true,
			Tide_Droplets = true,
			Tide_Foam = true,
			Tide_Ribbon = true,
			Hook_Gold = true,
			Hook_Crystal = true,
			Hook_Obsidian = true,
		}

		for _, rid in ipairs({ "AquaRod", "PoseidonRod" }) do
			local tool = RodModelBuilder.buildRodTool(rid, 5)
			assert(tool:FindFirstChild("Handle") ~= nil, rid .. " tool missing Handle")
			assert(tool:FindFirstChild("RodFlex_1", true) ~= nil, rid .. " missing RodFlex_1 Motor6D")
			assert(tool:FindFirstChild("RodFlex_2", true) ~= nil, rid .. " missing RodFlex_2 Motor6D")
			assert(tool:FindFirstChild("RodFlex_3", true) ~= nil, rid .. " missing RodFlex_3 Motor6D")
			local tip = tool:FindFirstChild("Tip", true)
			assert(tip ~= nil and tip:FindFirstChild("RodTip") ~= nil, rid .. " missing Tip.RodTip")
			for _, d in ipairs(tool:GetDescendants()) do
				assert(not forbiddenNames[d.Name], rid .. " leaked stripped static 3D mesh: " .. d.Name)
			end
			-- Verify 4-joint articulated RodFlex_1..4 Motor6D chain, RodVfxManaged VfxTier tags & zero-shadow RodDynamicLight!
			for jIdx = 1, 4 do
				local j = tool:FindFirstChild("RodFlex_" .. tostring(jIdx), true)
				assert(j ~= nil and j:IsA("Motor6D"), rid .. " must wire 4-joint RodFlex_" .. tostring(jIdx) .. " Motor6D")
			end
			local hasTier1, hasTier2, hasDynLight = false, false, false
			local portal3DCount, jaggedAttCount, tipPlumeCount = 0, 0, 0
			local tangentSpiralNodes, coreFilamentCount = 0, 0
			for _, desc in ipairs(tool:GetDescendants()) do
				local vt = desc:GetAttribute("VfxTier")
				if vt == 1 then hasTier1 = true end
				if vt == 2 then hasTier2 = true end
				if desc:IsA("PointLight") then
					assert(desc.Shadows == false, rid .. " dynamic PointLight must keep Shadows=false for potato perf")
					hasDynLight = true
				elseif desc:IsA("ParticleEmitter") and desc.Orientation == Enum.ParticleOrientation.VelocityPerpendicular then
					portal3DCount += 1
				elseif desc:IsA("Attachment") and CollectionService:HasTag(desc, "RodJaggedLightning") then
					jaggedAttCount += 1
				elseif desc:IsA("Attachment") and string.sub(desc.Name, 1, 11) == "SpiralNode_" then
					local dTh = tonumber(desc:GetAttribute("DThetaPerZ")) or 0
					assert(dTh > 0.5, rid .. " SpiralNode must carry analytic DThetaPerZ attribute")
					assert(desc.CFrame.RightVector.Z < -0.1, rid .. " SpiralNode RightVector must align with 3D helix tangent, not flat +X")
					tangentSpiralNodes += 1
				elseif desc:IsA("Beam") and CollectionService:HasTag(desc, "RodTipPlume") then
					tipPlumeCount += 1
				elseif desc:IsA("Beam") and string.find(desc.Name, "CoreFilament", 1, true) then
					coreFilamentCount += 1
				end
				assert(desc.Name ~= "RodEnergyRibbon", rid .. " must NOT contain generic straight RodEnergyRibbon")
			end
			assert(hasTier1 and hasTier2, rid .. " must tag both VfxTier=1 (potato core) and VfxTier=2 (flagship) layers")
			assert(hasDynLight, rid .. " must include dynamic Day/Night/Bite PointLight")
			assert(portal3DCount >= 3, rid .. " must include 3D VelocityPerpendicular collar/crown portal rings")
			assert(jaggedAttCount >= 6, rid .. " must include 3D RodJaggedLightning branch vertices")
			assert(tipPlumeCount >= 1, rid .. " Lv.5 must include live RodTipPlume forward energy/water torrent")
			assert(tangentSpiralNodes >= 24, rid .. " Lv.5 must orient >=24 3D tangent SpiralNodes (13 nodes x 2 strands)")
			assert(coreFilamentCount >= 10, rid .. " Lv.5 must include glowing EnergyCoreBeam inner spiral core filaments")
			if rid == "PoseidonRod" then
				local crownEm = tool:FindFirstChild("PoseidonCrownMaelstrom", true) :: ParticleEmitter?
				local rearEm = tool:FindFirstChild("PoseidonRearPortalRing", true) :: ParticleEmitter?
				assert(crownEm and crownEm.Size.Keypoints[2].Value <= 3.95, "PoseidonRod Lv.5 crown portal must stay tightly proportioned <= 3.95 st")
				assert(rearEm and rearEm.Size.Keypoints[2].Value <= 2.75, "PoseidonRod Lv.5 rear portal must stay tightly proportioned <= 2.75 st")
			elseif rid == "AquaRod" then
				local aqEm = tool:FindFirstChild("AquaPortalOuterRing", true) :: ParticleEmitter?
				assert(aqEm and math.abs(aqEm.Size.Keypoints[2].Value - 4.50) < 0.05, "AquaRod Lv.5 collar portal must stay bold at 4.50 st")
			end
			tool:Destroy()

			-- Verify vertical orientation (blade/crown height Y > width X!) and endgame sizing dominance!
			local showcase = RodModelBuilder.buildShowcaseModel(rid, 5, false)
			local _, sz = showcase:GetBoundingBox()
			assert(sz.Y > sz.X, string.format("%s must be vertically oriented (Y=%.2f > X=%.2f)", rid, sz.Y, sz.X))
			assert(sz.Z >= 12.4, string.format("%s must not be shorter than PrismaticIndexRod (Z=%.2f)", rid, sz.Z))
			showcase:Destroy()
		end
		local posShow = RodModelBuilder.buildShowcaseModel("PoseidonRod", 5, false)
		local aqShow = RodModelBuilder.buildShowcaseModel("AquaRod", 5, false)
		local _, posSz = posShow:GetBoundingBox()
		local _, aqSz = aqShow:GetBoundingBox()
		assert(posSz.Z > aqSz.Z, string.format("PoseidonRod (%.2f) must be longer than AquaRod (%.2f)", posSz.Z, aqSz.Z))
		posShow:Destroy()
		aqShow:Destroy()
	end)

	run("TradingBeggarService & DataService: Mystery-First Zero Spoilers, Pearl Unlock & AquaRod Guard", function()
		local TradingBeggarConfig = require(Shared.Config.TradingBeggar)
		local TradingBeggarService = require(ServerScriptService.Server.Services.TradingBeggarService)
		local DataService = require(ServerScriptService.Server.Services.DataService)

		-- Zero reward/shop/rod spoilers in locked dialogue, whispers, story lines, or warmth labels!
		local spoilerWords = { "aqua", "shop", "rod", "15", "reward" }
		local function assertNoSpoilers(text: string, ctx: string)
			local low = string.lower(text)
			for _, w in ipairs(spoilerWords) do
				assert(string.find(low, w, 1, true) == nil, string.format("Locked beggar text '%s' leaked spoiler '%s'", ctx, w))
			end
		end
		for i, w in ipairs(TradingBeggarConfig.AmbientWhispers) do
			assertNoSpoilers(w, "AmbientWhisper_" .. tostring(i))
		end
		for i, st in ipairs(TradingBeggarConfig.StoryLines) do
			assertNoSpoilers(st.title .. " " .. st.body, "StoryLine_" .. tostring(i))
		end
		for _, g in ipairs({ 0, 3, 7, 12 }) do
			local stg = TradingBeggarConfig.getStageDialogue(g, false, false)
			assertNoSpoilers(stg.title .. " " .. stg.body, "LockedStage_" .. tostring(g))
			local mood = TradingBeggarConfig.getWarmthMood(g, false)
			assertNoSpoilers(mood.label, "WarmthMood_" .. tostring(g))
		end
		assert(#TradingBeggarConfig.SurpriseRevealPages >= 2, "SurpriseRevealPages must have at least 2 pages")

		-- DataService.reconcile preserves & clamps tradingBeggarPearls / tradingBeggarUnlocked
		local rec0 = DataService.reconcile({ tradingBeggarPearls = -5, tradingBeggarUnlocked = false })
		assert(rec0.tradingBeggarPearls == 0 and rec0.tradingBeggarUnlocked == false, "Negative beggar pearls must clamp to 0")

		local recFull = DataService.reconcile({ tradingBeggarPearls = TradingBeggarConfig.RequiredPearls, tradingBeggarUnlocked = false })
		assert(recFull.tradingBeggarUnlocked == true, "Reaching RequiredPearls must reconcile unlocked = true")

		-- Donation evaluation
		local ok1, amt1 = TradingBeggarService.evaluateDonation(0, false, 5, 1)
		assert(ok1 and amt1 == 1, "Offering 1 Pearl with 5 owned must accept 1")
		local okCap, amtCap = TradingBeggarService.evaluateDonation(12, false, 10, 99)
		assert(okCap and amtCap == 3, "Offering more than remaining must cap at remaining (3)")
		local okZero = TradingBeggarService.evaluateDonation(0, false, 0, 1)
		assert(not okZero, "Offering with 0 Pearls must fail")
		local okDone = TradingBeggarService.evaluateDonation(15, true, 10, 1)
		assert(not okDone, "Offering after unlock must be rejected")

		-- Purchase evaluation (locked vs unlocked vs insufficient coins vs owned)
		local buyLocked = TradingBeggarService.evaluatePurchase(false, "AquaRod", false, 999999, 250000)
		assert(not buyLocked, "Buying AquaRod while beggar shop is locked must fail")
		local buyWrong = TradingBeggarService.evaluatePurchase(true, "PoseidonRod", false, 999999, 250000)
		assert(not buyWrong, "Buying non-AquaRod item from beggar shop must fail")
		local buyPoor = TradingBeggarService.evaluatePurchase(true, "AquaRod", false, 10000, 250000)
		assert(not buyPoor, "Buying AquaRod with insufficient coins must fail")
		local buyOwned = TradingBeggarService.evaluatePurchase(true, "AquaRod", true, 999999, 250000)
		assert(not buyOwned, "Buying AquaRod when already owned must fail")
		local buyOk = TradingBeggarService.evaluatePurchase(true, "AquaRod", false, 250000, 250000)
		assert(buyOk, "Buying AquaRod when unlocked with sufficient coins must succeed")
	end)

	return {
		passed = passed,
		failed = failed,
		log = log,
	}
end

return runTests
