--!strict

-- Automated verification suite for Run a Fishing Harbor (run inside Studio via MCP).
-- Covers: Core MVP + Harbor Plots/AutoRod/Bucket/NPC Market + Coral Bay Expansion (Boats, Sharks, Island).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishConfig = require(Shared.Config.Fish)
local RodsConfig = require(Shared.Config.Rods)
local NetsConfig = require(Shared.Config.Nets)
local BoatsConfig = require(Shared.Config.Boats)
local BadgesConfig = require(Shared.Config.Badges)
local QuestConfig = require(Shared.Config.Quest)
local HarborConfig = require(Shared.Config.Harbor)
local CustomersConfig = require(Shared.Config.Customers)
local MutationsConfig = require(Shared.Config.Mutations)
local RarityConfig = require(Shared.Config.Rarity)

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local DataService = require(Services.DataService)
local RollService = require(Services.RollService)
local BucketService = require(Services.BucketService)
local MarketService = require(Services.MarketService)
local IdleService = require(Services.IdleService)
local CoralBayService = require(Services.CoralBayService)
local SharkService = require(Services.SharkService)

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

	test("Config integrity (23 fish, 13 Coral Bay, 5 rods, 2 nets, 3 boats, 8 plots, 16 NPCs)", function()
		assert(#FishConfig.List == 23, "Expected 23 fish, got " .. #FishConfig.List)
		assert(#FishConfig.ByZone.CoralBay == 13, "Expected 13 Coral Bay fish, got " .. #FishConfig.ByZone.CoralBay)
		assert(#RodsConfig.List == 5, "Expected 5 rods")
		assert(#NetsConfig.List == 2, "Expected 2 nets")
		assert(#BoatsConfig.List == 3, "Expected 3 boats")
		assert(BoatsConfig.ById.Rowboat.price == 600 and BoatsConfig.ById.Motorboat.price == 2000 and BoatsConfig.ById.Trawler.price == 5500)
		assert(BadgesConfig.ById.FishFood ~= nil and BadgesConfig.ById.FirstVoyage ~= nil)
		assert(#QuestConfig.Steps == 4 and HarborConfig.MaxPlots == 8 and CustomersConfig.PoolSize == 16)
	end)

	test("Value formula matches hand-calculated cases", function()
		assert(RollService.computeValue(100, 1.0, { 1.0, 5.0 }, nil) == 80)
		assert(RollService.computeValue(100, 3.0, { 1.0, 5.0 }, nil) == 100)
		assert(RollService.computeValue(100, 5.0, { 1.0, 5.0 }, nil) == 120)
		assert(RollService.computeValue(100, 3.0, { 1.0, 5.0 }, "Shiny") == 200)
		assert(RollService.computeValue(100, 5.0, { 1.0, 5.0 }, "Glitched") == 3000)
	end)

	test("200k mutation rolls match doc table & Glitched is event-only", function()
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
			local r1 = RollService.rollCatch("ShallowDock", 2.5, rng, { commonOnly = true })
			assert(r1.rarity == "Common" and r1.mutation == nil)
			local r2 = RollService.rollCatch("CoralBay", 2.5, rng, { commonOnly = true })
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

	test("Schema v1/v2 -> v3 migration preserves money, autoRods & adds boats/badges/settings", function()
		local v2Save = {
			schemaVersion = 2,
			money = 1234,
			autoRods = 2,
			bucketLevel = 2,
			customerLevel = 2,
			registerCash = 90,
		}
		local m = DataService.reconcile(v2Save)
		assert(m.schemaVersion == 3 and m.money == 1234 and m.autoRods == 2 and m.registerCash == 90)
		assert(type(m.boats) == "table" and m.equippedBoat == nil and m.sharkWarned == false)
		assert(type(m.settings) == "table" and m.settings.sfx == true and m.settings.shake == true)
	end)

	test("Boat cooler bonus expands bag capacity on Coral Bay", function()
		local d = DataService.createDefaultData()
		d.bag = "CanvasSack" -- 12
		d.boats.Rowboat = true
		d.equippedBoat = "Rowboat" -- +5
		assert(DataService.getBagCapacity(d, false) == 12)
		assert(DataService.getBagCapacity(d, true) == 17)
		d.boats.Trawler = true
		d.equippedBoat = "Trawler" -- +25
		assert(DataService.getBagCapacity(d, true) == 37)
	end)

	test("Island Quick-Sell pays exact 70% discount & Fading Luck decays 0.35 -> 0", function()
		local bag = {
			{ uid = "1", fishId = "ReefClownfish", rarity = "Common", weight = 1, value = 100, source = "Rod" :: "Rod" },
			{ uid = "2", fishId = "RainbowParrotfish", rarity = "Rare", weight = 5, value = 200, source = "Rod" :: "Rod" },
		}
		assert(CoralBayService.computeIslandQuickSellValue(bag) == 210, "Expected 70% of 300 = 210")
		assert(math.abs(CoralBayService.computeFadingLuck(1000, 1000) - 0.35) < 0.001)
		assert(math.abs(CoralBayService.computeFadingLuck(1000, 1150) - 0.175) < 0.001)
		assert(CoralBayService.computeFadingLuck(1000, 1400) == 0)
	end)

	test("Treasure Cove 10-minute cooldown & SharkZone box check", function()
		local ok1, rem1 = CoralBayService.canClaimTreasure(0, 1000)
		assert(ok1 == true and rem1 == 0)
		local ok2, rem2 = CoralBayService.canClaimTreasure(900, 1000)
		assert(ok2 == false and rem2 == 500)
		assert(SharkService.isPointInBox(CFrame.new(0, 0, 100), Vector3.new(20, 10, 20), Vector3.new(5, 2, 105)) == true)
		assert(SharkService.isPointInBox(CFrame.new(0, 0, 100), Vector3.new(20, 10, 20), Vector3.new(50, 2, 105)) == false)
	end)

	test("Bucket transfer, Market stock/purchase/cashout, and Offline catch caps intact", function()
		local d = DataService.createDefaultData()
		d.bag = "PocketBucket"
		for i = 1, 7 do table.insert(d.bucketContents, { uid = "k" .. i, fishId = "BrickPerch", rarity = "Common", weight = 1.5, value = 16, source = "AutoRod" }) end
		local moved, rem = BucketService.transferBucketToBag(d)
		assert(moved == 5 and rem == 2)
		local stocked = MarketService.stockFishFromBag(d, "All", nil)
		local bought, val = MarketService.executeCustomerPurchase(d, Random.new(5))
		local cash = MarketService.collectRegisterCash(d)
		assert(stocked == 5 and #bought == 1 and val == 16 and cash == 16 and d.registerCash == 0)
		local off = IdleService.computeOfflineCatches(10 * 3600, 2, 1, {}, 20)
		assert(off.cappedSeconds == 7200 and off.fishCount == 20)
	end)

	return {
		passed = passed,
		failed = failed,
		log = log,
	}
end

return runTests
