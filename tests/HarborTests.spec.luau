--!strict

-- Automated verification suite for Run a Fishing Harbor (run inside Studio via MCP).
-- Tests both the core MVP systems and the Harbor Plots / Spring Auto Rod + Bucket / NPC Market systems:
-- 1. Config integrity (20 fish, 5 rods, 2 nets, 2 zones, 4 quest steps, 8 plots, 3 rod spots, 16 NPC pool).
-- 2. Value formula exact hand-calculated cases.
-- 3. 200,000 mutation rolls match doc table & Glitched stays off without event.
-- 4. Nets (commonOnly = true) strictly return Common fish with no mutations across 5,000 rolls.
-- 5. Luck cap holds & preserves rarity hierarchy.
-- 6. Schema v1 -> v2 migration converts autoRod=true -> autoRods=1 cleanly while preserving money/inventory.
-- 7. Bucket transfer respects bag capacity (partial transfer leaves remainder in bucket).
-- 8. Market stock respects 20-fish cap, customer purchase removes exact fish & adds exact value to registerCash, collect zeroes register.
-- 9. Offline catches enforce 2h/3h/4h cap AND remaining bucket free space.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishConfig = require(Shared.Config.Fish)
local RodsConfig = require(Shared.Config.Rods)
local NetsConfig = require(Shared.Config.Nets)
local ZonesConfig = require(Shared.Config.Zones)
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

	test("Config counts (20 fish, 5 rods, 2 nets, 2 zones, 4 quest steps, 8 plots, 16 NPC rigs)", function()
		assert(#FishConfig.List == 20, "Expected 20 fish")
		assert(#RodsConfig.List == 5, "Expected 5 rods")
		assert(#NetsConfig.List == 2, "Expected 2 nets")
		assert(#ZonesConfig.List == 2, "Expected 2 zones")
		assert(#QuestConfig.Steps == 4, "Expected 4 quest steps")
		assert(HarborConfig.MaxPlots == 8, "Expected 8 plots")
		assert(HarborConfig.AutoRod.maxSpots == 3, "Expected 3 auto rod spots")
		assert(CustomersConfig.PoolSize == 16, "Expected 16 NPC rigs")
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
			if m then
				counts[m] += 1
			end
		end
		assert(counts.Glitched == 0, "Glitched rolled with eventActive = false")
		local survival = 1.0
		for _, mut in ipairs(MutationsConfig.List) do
			if not mut.eventOnly then
				local expected = mut.chance * survival
				local actual = counts[mut.id] / N
				assert(math.abs(actual - expected) / expected <= 0.12, mut.id .. " out of tolerance")
				survival *= (1 - mut.chance)
			end
		end
		local gHits = 0
		for _ = 1, 50000 do
			if RollService.rollMutation(rng, true) == "Glitched" then
				gHits += 1
			end
		end
		assert(gHits > 5, "Glitched did not roll with eventActive = true")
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
		for _, r in ipairs(RarityConfig.Order) do
			counts[r] = 0
		end
		for _ = 1, 20000 do
			counts[RollService.rollRarity("ShallowDock", 999, rng)] += 1
		end
		assert(
			counts.Common > counts.Uncommon
				and counts.Uncommon > counts.Rare
				and counts.Rare > counts.Epic
				and counts.Epic > counts.Legendary
				and counts.Legendary > counts.Mythic
		)
	end)

	test("Schema v1 -> v2 migration converts autoRod=true to autoRods=1 and preserves money", function()
		local v1Save = {
			schemaVersion = 1,
			money = 555,
			autoRod = true,
			bag = "CanvasSack",
			rods = { StarterRod = true, TealSpinner = true },
			equippedRod = "TealSpinner",
		}
		local migrated = DataService.reconcile(v1Save)
		assert(migrated.schemaVersion == 2, "Expected schemaVersion 2")
		assert(migrated.autoRods == 1, "Expected autoRods == 1, got " .. tostring(migrated.autoRods))
		assert(migrated.money == 555, "Money should be preserved")
		assert(migrated.bucketLevel == 1 and #migrated.bucketContents == 0, "Bucket defaults invalid")
		assert(migrated.customerLevel == 1 and #migrated.marketStock == 0 and migrated.registerCash == 0, "Market defaults invalid")
	end)

	test("Bucket transfer respects bag capacity and leaves remainder in bucket", function()
		local data = DataService.createDefaultData()
		data.bag = "PocketBucket" -- cap 5
		-- Put 2 fish already in bag (3 free slots left)
		for i = 1, 2 do
			table.insert(data.bagContents, { uid = "b" .. i, fishId = "SunnyMinnow", rarity = "Common", weight = 1, value = 12, source = "Rod" })
		end
		-- Put 7 fish in bucket
		for i = 1, 7 do
			table.insert(data.bucketContents, { uid = "k" .. i, fishId = "BrickPerch", rarity = "Common", weight = 1.5, value = 16, source = "AutoRod" })
		end

		local moved, remaining = BucketService.transferBucketToBag(data)
		assert(moved == 3, "Expected 3 moved, got " .. moved)
		assert(remaining == 4, "Expected 4 left in bucket, got " .. remaining)
		assert(#data.bagContents == 5, "Bag should be at cap 5")
		assert(#data.bucketContents == 4, "Bucket should hold 4 remaining")
	end)

	test("Market stock (cap 20), NPC purchase removes fish & adds value to register, collect zeroes register", function()
		local data = DataService.createDefaultData()
		data.bag = "CargoContainer" -- cap 100
		for i = 1, 25 do
			table.insert(data.bagContents, { uid = "f" .. i, fishId = "AzureSnapper", rarity = "Rare", weight = 4, value = 60, source = "Rod" })
		end

		local stocked = MarketService.stockFishFromBag(data, "All", nil)
		assert(stocked == 20, "Expected stock cap 20, got " .. stocked)
		assert(#data.marketStock == 20 and #data.bagContents == 5, "Stock/bag counts wrong after cap")

		-- With 20 stocked (>= multiBuyThreshold 10), NPC buys 2-3 fish
		local bought, totalVal = MarketService.executeCustomerPurchase(data, Random.new(7))
		assert(#bought >= 2 and #bought <= 3, "Expected multi-buy 2..3 fish, got " .. #bought)
		assert(totalVal == #bought * 60, "Expected exact value " .. (#bought * 60) .. ", got " .. totalVal)
		assert(data.registerCash == totalVal, "Register cash mismatch")
		assert(#data.marketStock == 20 - #bought, "Stock count didn't decrease by bought count")

		local collected = MarketService.collectRegisterCash(data)
		assert(collected == totalVal and data.registerCash == 0, "Collect register cash failed")
	end)

	test("Offline catches cap by 2h/3h/4h time AND remaining bucket free space", function()
		-- 10h elapsed with 2h cap, 1 rod, 40 bucket space -> capped to 2h (60 catches) clipped to 40 free space
		local sCap = IdleService.computeOfflineCatches(10 * 3600, 2, 1, {}, 40)
		assert(sCap.cappedSeconds == 7200, "2h time cap failed")
		assert(sCap.fishCount == 40, "Bucket free space cap failed: " .. sCap.fishCount)

		-- Short 10 min elapsed with 1 rod -> 5 catches (< 10 bucket free)
		local sShort = IdleService.computeOfflineCatches(600, 2, 1, {}, 10)
		assert(sShort.fishCount == 5, "Expected 5 catches in 10 min, got " .. sShort.fishCount)

		-- 4h hard ceiling even if capHours=99
		local sHard = IdleService.computeOfflineCatches(24 * 3600, 99, 2, { SmallPierNet = true }, 100)
		assert(sHard.capHours == 4 and sHard.cappedSeconds == 14400, "Hard 4h cap failed")

		-- 0 bucket free space => 0 catches
		local sFull = IdleService.computeOfflineCatches(3600, 2, 3, { SmallPierNet = true }, 0)
		assert(sFull.fishCount == 0, "Full bucket should add 0 offline catches")
	end)

	return {
		passed = passed,
		failed = failed,
		log = log,
	}
end

return runTests
