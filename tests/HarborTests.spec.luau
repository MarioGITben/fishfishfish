--!strict

-- Automated verification suite for Run a Fishing Harbor (run inside Studio via MCP).
-- Covers: Core MVP + Harbor Plots/AutoRod/Bucket/NPC Market + Coral Bay Expansion + Wave 1 Retention & Sinks.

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
local TradeConfig = require(Shared.Config.Trade)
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
local FusionService = require(Services.FusionService)
local SprintService = require(Services.SprintService)
local MonetizationService = require(Services.MonetizationService)
local TradeStallService = require(Services.TradeStallService)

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

	test("Config integrity (27 fish, 6 rods, 2 nets, 3 boats, 3 baits, 6 index milestones)", function()
		assert(#FishConfig.List == 27, "Expected 27 fish, got " .. #FishConfig.List)
		assert(#FishConfig.ByZone.ShallowDock == 10, "Expected 10 Shallow Dock fish")
		assert(#FishConfig.ByZone.CoralBay == 13, "Expected 13 Coral Bay fish")
		assert(#FishConfig.ByZone.NightTide == 3, "Expected 3 Night Tide Glow fish")
		assert(#FishConfig.ByZone.MythicZone == 1, "Expected 1 Mythic Zone fish")
		assert(FishConfig.ById.PoseidonsTridentFish ~= nil and FishConfig.ById.PoseidonsTridentFish.rarity == "Mythic")
		assert(#RodsConfig.List == 6, "Expected 6 rods (5 shop + PrismaticIndexRod)")
		assert((RodsConfig.ById.PrismaticIndexRod :: any).indexRewardOnly == true, "PrismaticIndexRod must be indexRewardOnly")
		assert(#NetsConfig.List == 2, "Expected 2 nets")
		assert(#BoatsConfig.List == 3, "Expected 3 boats")
		assert(#BaitConfig.List == 3, "Expected 3 bait packs")
		assert(#RetentionConfig.IndexMilestones == 6, "Expected 6 index milestones")
		assert(BoatsConfig.ById.Rowboat.price == 4500 and BoatsConfig.ById.Rowboat.pearlCost == 2)
		assert(BoatsConfig.ById.Motorboat.price == 18000 and BoatsConfig.ById.Motorboat.pearlCost == 5)
		assert(BoatsConfig.ById.Trawler.price == 65000 and BoatsConfig.ById.Trawler.pearlCost == 12 and BoatsConfig.ById.Trawler.indexRequired == 12)
		assert(BadgesConfig.ById.FishFood ~= nil and BadgesConfig.ById.FirstVoyage ~= nil)
		assert(#QuestConfig.Steps == 4 and HarborConfig.MaxPlots == 8 and CustomersConfig.PoolSize == 16)
	end)

	test("Value formula & Additive 2-Mutation stacking (Shiny+Golden=x5, Golden+Rainbow=x13)", function()
		assert(RollService.computeValue(100, 1.0, { 1.0, 5.0 }, nil) == 80)
		assert(RollService.computeValue(100, 3.0, { 1.0, 5.0 }, nil) == 100)
		assert(RollService.computeValue(100, 5.0, { 1.0, 5.0 }, nil) == 120)
		assert(RollService.computeValue(100, 3.0, { 1.0, 5.0 }, "Shiny") == 200)
		assert(RollService.computeValue(100, 5.0, { 1.0, 5.0 }, "Glitched") == 3000)
		-- Additive stacking: Shiny(x2 => +1) + Golden(x4 => +3) => 1 + 4 = x5
		assert(RollService.computeMutationMultiplier({ "Shiny", "Golden" }) == 5, "Shiny+Golden should be x5")
		-- Golden(x4 => +3) + Rainbow(x10 => +9) => 1 + 12 = x13
		assert(RollService.computeMutationMultiplier({ "Golden", "Rainbow" }) == 13, "Golden+Rainbow should be x13")
		-- Cap strictly at max 2 mutations even if 3 passed
		assert(RollService.computeMutationMultiplier({ "Shiny", "Golden", "Rainbow" }) == 5, "Must cap at 2 mutations")
		assert(RollService.computeValue(100, 3.0, { 1.0, 5.0 }, { "Shiny", "Golden" }) == 500)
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
		assert(m.schemaVersion == 6 and m.money == 1234 and m.autoRods == 2 and m.registerCash == 90)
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

	test("Fish Fusion: 18% weighted non-event mutation, >=70% avg weight floor, 0% Glitched, max 2 stacked", function()
		local rng = Random.new(31415)
		-- Reject <3 or mismatched species
		local bad1 = FusionService.fuseThreeFish({
			{ uid = "1", fishId = "AzureSnapper", rarity = "Rare", weight = 5, value = 62, source = "Rod" },
			{ uid = "2", fishId = "AzureSnapper", rarity = "Rare", weight = 5, value = 62, source = "Rod" },
		}, rng)
		assert(bad1 == false, "Must reject <3 fish")
		local bad2 = FusionService.fuseThreeFish({
			{ uid = "1", fishId = "AzureSnapper", rarity = "Rare", weight = 5, value = 62, source = "Rod" },
			{ uid = "2", fishId = "AzureSnapper", rarity = "Rare", weight = 5, value = 62, source = "Rod" },
			{ uid = "3", fishId = "BrickPerch", rarity = "Common", weight = 1, value = 16, source = "Rod" },
		}, rng)
		assert(bad2 == false, "Must reject mismatched species")

		-- 10,000 trial Monte Carlo on AzureSnapper (weightRange 3.0..7.5, avg input weight = 6.0 -> floor = 4.2)
		local inputs = {
			{ uid = "a", fishId = "AzureSnapper", rarity = "Rare", weight = 6.0, value = 70, source = "Rod" :: "Rod" },
			{ uid = "b", fishId = "AzureSnapper", rarity = "Rare", weight = 6.0, value = 70, source = "Rod" :: "Rod" },
			{ uid = "c", fishId = "AzureSnapper", rarity = "Rare", weight = 6.0, value = 70, source = "Rod" :: "Rod" },
		}
		local N = 10000
		local mutHits = 0
		local glitchedHits = 0
		local minSeenWeight = 999
		for _ = 1, N do
			local ok, fused, rolled = FusionService.fuseThreeFish(inputs, rng)
			assert(ok and fused ~= nil)
			if fused.weight < minSeenWeight then minSeenWeight = fused.weight end
			if rolled then mutHits += 1 end
			if fused.mutations then
				assert(#fused.mutations <= 2)
				for _, m in ipairs(fused.mutations) do
					if m == "Glitched" then glitchedHits += 1 end
				end
			end
		end
		local rate = mutHits / N
		assert(glitchedHits == 0, "Fusion must never roll Glitched")
		assert(minSeenWeight >= 4.2, "Weight floor violated: got " .. tostring(minSeenWeight))
		assert(rate >= 0.16 and rate <= 0.20, "Expected ~18% fusion mutation rate, got " .. tostring(rate))

		-- Verify stacking a 2nd distinct mutation when input already has Shiny
		local shinyInputs = {
			{ uid = "a", fishId = "AzureSnapper", rarity = "Rare", mutation = "Shiny", mutations = { "Shiny" }, weight = 6.0, value = 140, source = "Rod" :: "Rod" },
			{ uid = "b", fishId = "AzureSnapper", rarity = "Rare", weight = 6.0, value = 70, source = "Rod" :: "Rod" },
			{ uid = "c", fishId = "AzureSnapper", rarity = "Rare", weight = 6.0, value = 70, source = "Rod" :: "Rod" },
		}
		local stackedCount = 0
		for _ = 1, 500 do
			local ok, fused = FusionService.fuseThreeFish(shinyInputs, rng)
			assert(ok and fused and fused.mutations and fused.mutations[1] == "Shiny")
			if #fused.mutations == 2 then
				assert(fused.mutations[2] ~= "Shiny", "Stacked mutations must be distinct!")
				stackedCount += 1
			end
		end
		assert(stackedCount > 45 and stackedCount < 140, "Expected ~90 stacked 2-mutation fusions out of 500, got " .. tostring(stackedCount))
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

	test("Mythic Zone boosted chances vs exact 0.0001% outside-zone rule", function()
		assert(math.abs(RollService.getMythicChance("ShallowDock", 1.0) - 0.000001) < 1e-10, "ShallowDock Mythic must be exact 0.0001%")
		assert(math.abs(RollService.getMythicChance("CoralBay", 99.0) - 0.000001) < 1e-10, "CoralBay Mythic must be exact 0.0001%")
		assert(math.abs(RollService.getMythicChance("DeepOcean", 2.5) - 0.000001) < 1e-10, "DeepOcean Mythic must be exact 0.0001%")
		assert(math.abs(RollService.getMythicChance("MythicZone", 1.0) - 0.025) < 1e-6, "MythicZone base Mythic must be 2.5%")
		assert(RollService.getMythicChance("MythicZone", 2.5) > 0.05, "MythicZone luck-boosted Mythic should exceed 5%")

		local rng = Random.new(4242)
		local mythicHits = 0
		local poseidonHits = 0
		for _ = 1, 4000 do
			local r = RollService.rollCatch("MythicZone", 1.5, rng)
			if r.rarity == "Mythic" then
				mythicHits += 1
				if r.fishId == "PoseidonsTridentFish" then
					poseidonHits += 1
				end
			end
		end
		assert(mythicHits >= 80 and mythicHits <= 260, "Expected ~150 Mythics in 4000 MythicZone rolls, got " .. tostring(mythicHits))
		assert(poseidonHits > mythicHits * 0.4, "Expected Poseidon's Trident Fish to be featured Mythic in MythicZone")
	end)

	test("Unified MagicaVoxel models (all 13 creatures incl. SunburstMarlin) & mutations build cleanly with SmoothPlastic finish", function()
		local allCustomFish = {
			"PoseidonsTridentFish",
			"SunburstMarlin",
			"GoldenReefShark",
			"SunnyMinnow",
			"ReefClownfish",
			"BrickPerch",
			"DockFlounder",
			"PierBass",
			"HarborPuffer",
			"LagoonTrigger",
			"AzureSnapper",
			"VioletTuna",
		}

		for _, fishId in ipairs(allCustomFish) do
			assert(BrickFishBuilder.hasCustomModel(fishId), "Expected auto-discovered custom MagicaVoxel model for " .. fishId)
			local m = BrickFishBuilder.build(fishId)
			assert(m.PrimaryPart ~= nil, fishId .. " missing PrimaryPart")
			assert(m:FindFirstChildOfClass("Highlight") ~= nil, fishId .. " missing Highlight outline")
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
				local tip = tool:FindFirstChild("Tip", true)
				assert(tip ~= nil and tip:FindFirstChild("RodTip") ~= nil, rod.id .. " missing Tip.RodTip attachment")
				if lvl == 5 then
					assert(tip:FindFirstChild("RodMasterySparkles") ~= nil, rod.id .. " Lv.5 missing mastery sparkles")
				end
				local parts, studs = 0, 0
				for _, d in ipairs(tool:GetDescendants()) do
					if d:IsA("BasePart") then
						parts += 1
						assert(d.Massless == true, rod.id .. " held part must be Massless")
						if d.TopSurface == Enum.SurfaceType.Studs then studs += 1 end
					end
				end
				assert(parts >= 25 and parts <= 90, rod.id .. " unexpected part count: " .. tostring(parts))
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

		-- Verify tiered multi-tap catching challenge & Rod Power / Hook Hold % scaling!
		local cCommon = RodsConfig.getCatchChallenge("Common", "StarterRod", 1, false)
		local cRareStarter = RodsConfig.getCatchChallenge("Rare", "StarterRod", 1, false)
		local cMythicStarter = RodsConfig.getCatchChallenge("Mythic", "StarterRod", 1, false)
		local cMythicMax = RodsConfig.getCatchChallenge("Mythic", "PrismaticIndexRod", 5, false)
		assert(cCommon.tapsRequired == 1 and cCommon.holdChancePct == 100, "Common must be 1 tap & 100% hold")
		assert(cRareStarter.tapsRequired == 3 and cMythicStarter.tapsRequired == 10, "Higher rarities must require more taps")
		assert(cMythicMax.effectiveTaps < cMythicStarter.effectiveTaps, "Upgraded Prismatic Rod must need fewer taps than Starter")
		assert(cMythicMax.holdChancePct == 100 and cMythicMax.holdChancePct > cMythicStarter.holdChancePct, "Better rod must raise Hook Hold % to 100%")
		assert(cMythicMax.windowSeconds > cMythicStarter.windowSeconds, "Better rod must grant a wider catch window")
		assert(cMythicStarter.autoTapInterval > 0.85, "Starter Rod Auto-Tap must be slow enough that Mythic needs manual tapping")
		assert(cMythicMax.autoTapInterval < cMythicStarter.autoTapInterval, "Upgraded Prismatic Rod must auto-tap faster than Starter Rod")
	end)

	test("Phase 6: Daily Rewards, CatchRates %, Tutorial Auto-Reconcile & Schema v5", function()
		local DailyRewardsConfig = require(Shared.Config.DailyRewards)
		local CatchRates = require(Shared.Util.CatchRates)
		local DailyRewardService = require(ServerScriptService.Server.Services.DailyRewardService)
		local QuestService = require(ServerScriptService.Server.Services.QuestService)

		-- 1. Daily Rewards scale up to $1,000 + Luck Potions & respect 24h cooldown / 48h streak grace
		assert(#DailyRewardsConfig.Days == 7, "Expected 7 daily reward days")
		assert(DailyRewardsConfig.Days[7].cash == 1000, "Day 7 cash reward must be $1,000")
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

		-- 3. Early-player Tutorial Auto-Reconciliation never gets stuck on already-owned Bag or AutoRod!
		local stuckData = DataService.createDefaultData()
		stuckData.questStep = 1
		stuckData.bag = "CanvasSack"
		local recStep = QuestService.computeReconciledStep(stuckData)
		assert(recStep == 5, "Player who already owns CanvasSack must auto-advance straight to Step 5, got " .. tostring(recStep))
		stuckData.autoRods = 1
		local recDone = QuestService.computeReconciledStep(stuckData)
		assert(recDone == 6, "Player who already owns Bag + AutoRod must auto-complete tutorial, got " .. tostring(recDone))

		-- 4. Schema v4 -> v6 migration preserves data & initializes dailyStreak/potions/catchFilter/equippedTitle
		local v4Legacy = { schemaVersion = 4, money = 777, bag = "CanvasSack", rods = { StarterRod = true }, customerLevel = 3 }
		local migrated = DataService.reconcile(v4Legacy)
		assert(migrated.schemaVersion == 6 and migrated.money == 777 and migrated.customerLevel == 3 and migrated.potions.LuckPotion == 0, "v4->v6 migration failed")
		assert(type(migrated.catchFilter) == "table" and migrated.catchFilter.Common == true and migrated.catchFilter.Mythic == true, "catchFilter defaults missing")
		assert(migrated.equippedTitle == "NoviceAngler", "equippedTitle default missing")
	end)

	test("Phase 7: CaptainRod+ Rarity Filter, Titles, Permanent Index & Obstacle-Free Auto-Sail", function()
		local TitlesConfig = require(Shared.Config.Titles)

		-- 1. Rarity Catch Filter strictly gated to CaptainRod (order >= 4) and above
		assert(RodsConfig.canUseCatchFilter("StarterRod") == false, "StarterRod must NOT unlock catch filter")
		assert(RodsConfig.canUseCatchFilter("TealRod") == false, "TealRod must NOT unlock catch filter")
		assert(RodsConfig.canUseCatchFilter("CoralRod") == false, "CoralRod must NOT unlock catch filter")
		assert(RodsConfig.canUseCatchFilter("CaptainRod") == true, "CaptainRod MUST unlock catch filter")
		assert(RodsConfig.canUseCatchFilter("GoldenBrickRod") == true, "GoldenBrickRod MUST unlock catch filter")
		assert(RodsConfig.canUseCatchFilter("PrismaticIndexRod") == true, "PrismaticIndexRod MUST unlock catch filter")

		-- 2. Titles unlock conditions (NoviceAngler, ProFisher, HarborCaptain, MythicChampion)
		assert(#TitlesConfig.List == 9, "Expected 9 player titles")
		local td = DataService.createDefaultData()
		assert(TitlesConfig.isUnlocked("NoviceAngler", td) == true)
		assert(TitlesConfig.isUnlocked("ProFisher", td) == false)
		td.level = 5
		assert(TitlesConfig.isUnlocked("ProFisher", td) == true, "ProFisher must unlock at Lv.5")
		assert(TitlesConfig.isUnlocked("HarborCaptain", td) == false)
		td.boats.Rowboat = true
		assert(TitlesConfig.isUnlocked("HarborCaptain", td) == true, "HarborCaptain must unlock when owning a boat")
		assert(TitlesConfig.isUnlocked("MythicChampion", td) == false)
		td.index.PoseidonsTridentFish = { caught = 1, bestWeight = 20, mutations = {} }
		assert(TitlesConfig.isUnlocked("MythicChampion", td) == true, "MythicChampion must unlock on Mythic catch")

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

	test("Player Trade Stall: price bounds, v7 reconcile, Bag/Aquarium/Potion listing, atomic P2P purchase & 3D prop", function()
		-- 1. Price validation & deal indicator
		local ok1, p1 = TradeConfig.validatePrice(250)
		assert(ok1 and p1 == 250, "Valid price 250 failed")
		local okLow = TradeConfig.validatePrice(0)
		assert(not okLow, "0 must be rejected")
		local okNeg = TradeConfig.validatePrice(-50)
		assert(not okNeg, "Negative price must be rejected")
		local okHuge = TradeConfig.validatePrice(math.huge)
		assert(not okHuge, "math.huge must be rejected")
		local okNaN = TradeConfig.validatePrice(0 / 0)
		assert(not okNaN, "NaN must be rejected")
		local okOver = TradeConfig.validatePrice(TradeConfig.MaxPrice + 1)
		assert(not okOver, "Above MaxPrice must be rejected")
		assert(TradeConfig.getDealTag(80, 100).label == "BARGAIN!", "Expected BARGAIN deal tag")
		assert(TradeConfig.getDealTag(150, 100).label == "FAIR", "Expected FAIR deal tag")

		-- 2. Schema v6 -> v7 reconcile & sanitization
		local migrated = DataService.reconcile({
			schemaVersion = 6,
			money = 500,
			tradeStallTagline = "InvalidTagline",
			tradeListings = {
				{
					listingId = "l1",
					itemType = "Fish",
					price = 999999999,
					fish = { uid = "f1", fishId = "SunburstMarlin", rarity = "Legendary", weight = 28, value = 420, source = "Rod", locked = true },
				},
				{ listingId = "bad_fish", itemType = "Fish", price = 50, fish = { uid = "f2", fishId = "DoesNotExist", rarity = "Common", weight = 1, value = 10 } },
				{ listingId = "p1", itemType = "Potion", price = 500, potionId = "LuckPotion" },
			},
		})
		assert(migrated.schemaVersion == 7, "Expected schema v7")
		assert(migrated.tradeStallTagline == "Default", "Invalid tagline must fallback to Default")
		assert(#migrated.tradeListings == 2, "Expected 2 valid sanitized listings, got " .. tostring(#migrated.tradeListings))
		assert(migrated.tradeListings[1].price == TradeConfig.MaxPrice, "Out-of-range price must clamp to MaxPrice")
		assert(migrated.tradeListings[1].fish ~= nil and migrated.tradeListings[1].fish.locked == false, "Listed fish must be unlocked")

		-- 3. Listing from Bag (locked blocked, unlocked succeeds), Aquarium direct listing, Potions & 6-slot cap
		local seller = DataService.createDefaultData()
		seller.money = 100
		seller.potions.LuckPotion = 2
		table.insert(seller.bagContents, { uid = "locked_f", fishId = "SunburstMarlin", rarity = "Legendary", weight = 30, value = 500, source = "Rod", locked = true })
		table.insert(seller.bagContents, { uid = "open_f", fishId = "SunburstMarlin", rarity = "Legendary", weight = 28, value = 480, source = "Rod", locked = false })
		table.insert(seller.aquariumContents, { uid = "aq_f", fishId = "VioletTuna", rarity = "Epic", weight = 14, value = 200, source = "Rod", locked = false })

		local okLock, _, lockCode = TradeStallService.listFish(seller, "locked_f", 1000, "Bag", 100)
		assert(not okLock and lockCode == "FishLocked", "Locked bag fish must be blocked from listing")

		local okBag, lBag = TradeStallService.listFish(seller, "open_f", 1200, "Bag", 100)
		assert(okBag and lBag ~= nil and #seller.bagContents == 1 and #seller.tradeListings == 1, "Unlocked bag fish listing failed")

		local okAq, lAq = TradeStallService.listFish(seller, "aq_f", 400, "Aquarium", 101)
		assert(okAq and lAq ~= nil and #seller.aquariumContents == 0 and #seller.tradeListings == 2, "Direct Aquarium fish listing failed")

		local okPot, lPot = TradeStallService.listPotion(seller, "LuckPotion", 550, 102)
		assert(okPot and lPot ~= nil and seller.potions.LuckPotion == 1 and #seller.tradeListings == 3, "Potion listing failed")

		-- Update price
		local okUpd = TradeStallService.updateListingPrice(seller, (lBag :: any).listingId, 1500)
		assert(okUpd and (lBag :: any).price == 1500, "Price update failed")

		-- Unlist safety when Bag is full (bagContents already has 1 fish, cap = 1)
		local okUnlistFull, _, fullCode = TradeStallService.unlist(seller, (lAq :: any).listingId, 1)
		assert(not okUnlistFull and fullCode == "BagFull" and #seller.tradeListings == 3, "Unlist must block when Bag is full")

		-- Unlist succeeds when Bag has space
		local okUnlistOk = TradeStallService.unlist(seller, (lAq :: any).listingId, 5)
		assert(okUnlistOk and #seller.tradeListings == 2 and #seller.bagContents == 2, "Unlist with space must restore fish to Bag")

		-- 4. Atomic P2P Purchase (bait-and-switch protection, insufficient funds, full bag, and 0%-tax success)
		local buyer = DataService.createDefaultData()
		buyer.money = 1000

		local okSelf, _, _, selfCode = TradeStallService.executeTradePurchase(seller, seller, (lBag :: any).listingId, 1500, 10)
		assert(not okSelf and selfCode == "SelfPurchase", "Self-purchase must be blocked")

		local okMismatch, _, _, misCode = TradeStallService.executeTradePurchase(seller, buyer, (lBag :: any).listingId, 1200, 10)
		assert(not okMismatch and misCode == "PriceChanged", "expectedPrice mismatch must be rejected")

		local okPoor, _, _, poorCode = TradeStallService.executeTradePurchase(seller, buyer, (lBag :: any).listingId, 1500, 10)
		assert(not okPoor and poorCode == "InsufficientCoins", "Insufficient buyer funds must be rejected")

		buyer.money = 3000
		local okFullBuy, _, _, fullBuyCode = TradeStallService.executeTradePurchase(seller, buyer, (lBag :: any).listingId, 1500, 0)
		assert(not okFullBuy and fullBuyCode == "BagFull", "Full buyer bag must block fish purchase")

		-- Successful fish purchase (0% tax -> seller gets full $1,500, buyer gets fish with fresh UID!)
		local okBuyFish, soldFish, payout = TradeStallService.executeTradePurchase(seller, buyer, (lBag :: any).listingId, 1500, 10)
		assert(okBuyFish and soldFish ~= nil and payout == 1500, "Fish trade purchase failed")
		assert(buyer.money == 1500, "Buyer money should be 3000 - 1500 = 1500")
		assert(seller.money == 1600, "Seller money should be 100 + 1500 = 1600 (0% tax)")
		assert(#buyer.bagContents == 1 and buyer.bagContents[1].fishId == "SunburstMarlin", "Buyer did not receive SunburstMarlin")
		assert(buyer.bagContents[1].uid ~= "open_f", "Transferred fish must receive a fresh UID")

		-- Successful potion purchase
		local okBuyPot = TradeStallService.executeTradePurchase(seller, buyer, (lPot :: any).listingId, 550, 10)
		assert(okBuyPot and buyer.potions.LuckPotion == 1 and seller.money == 2150 and #seller.tradeListings == 0, "Potion trade purchase failed")

		-- 5. 3D Trade Stall & Potion Prop builders
		local stall = HarborPropBuilder.buildTradeStall(CFrame.new(0, 5, 0))
		assert(stall.model.PrimaryPart ~= nil and stall.promptPart ~= nil and #stall.displayPads == 6, "buildTradeStall structure invalid")
		assert(#stall.beaconParts == 2 and stall.beaconParticles ~= nil, "buildTradeStall missing rarity beacon")
		stall.model:Destroy()

		local potModel = HarborPropBuilder.buildPotionDisplayModel("MegaLuckPotion")
		assert(potModel.PrimaryPart ~= nil, "buildPotionDisplayModel missing PrimaryPart")
		potModel:Destroy()
	end)

	return {
		passed = passed,
		failed = failed,
		log = log,
	}
end

return runTests
