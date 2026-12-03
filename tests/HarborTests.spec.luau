--!strict

-- Automated verification suite for Run a Fishing Harbor (run inside Studio via MCP).
-- Tests:
-- 1. Mutation roll distribution over 200,000 rolls matches doc table (±12% relative tolerance).
-- 2. Glitched mutation never rolls when eventActive = false, and rolls when eventActive = true.
-- 3. Value formula matches hand-calculated min/mid/max weight + mutation multiplier cases.
-- 4. Nets (commonOnly = true) strictly return Common fish with no mutations across 5,000 rolls.
-- 5. Luck cap holds and never breaks rarity ordering.
-- 6. Offline earnings cap enforces 2h base, 3h/4h upgrades, and never exceeds 4h.
-- 7. Config integrity: 20 fish, 5 rods, 2 nets, 2 zones, 4 guided quest steps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishConfig = require(Shared.Config.Fish)
local RodsConfig = require(Shared.Config.Rods)
local NetsConfig = require(Shared.Config.Nets)
local ZonesConfig = require(Shared.Config.Zones)
local QuestConfig = require(Shared.Config.Quest)
local MutationsConfig = require(Shared.Config.Mutations)
local RarityConfig = require(Shared.Config.Rarity)

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local RollService = require(Services.RollService)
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

	test("Config counts match MVP checklist (20 fish, 5 rods, 2 nets, 2 zones, 4 quest steps)", function()
		assert(#FishConfig.List == 20, "Expected 20 fish, got " .. #FishConfig.List)
		assert(#RodsConfig.List == 5, "Expected 5 rods, got " .. #RodsConfig.List)
		assert(#NetsConfig.List == 2, "Expected 2 nets, got " .. #NetsConfig.List)
		assert(#ZonesConfig.List == 2, "Expected 2 zones, got " .. #ZonesConfig.List)
		assert(#QuestConfig.Steps == 4, "Expected 4 quest steps, got " .. #QuestConfig.Steps)
	end)

	test("Value formula matches hand-calculated cases", function()
		-- Min weight => 0.8x base
		assert(RollService.computeValue(100, 1.0, { 1.0, 5.0 }, nil) == 80, "Min weight failed")
		-- Mid weight => 1.0x base
		assert(RollService.computeValue(100, 3.0, { 1.0, 5.0 }, nil) == 100, "Mid weight failed")
		-- Max weight => 1.2x base
		assert(RollService.computeValue(100, 5.0, { 1.0, 5.0 }, nil) == 120, "Max weight failed")
		-- Shiny (x2) at mid weight => 200
		assert(RollService.computeValue(100, 3.0, { 1.0, 5.0 }, "Shiny") == 200, "Shiny failed")
		-- Glitched (x25) at max weight => 3000
		assert(RollService.computeValue(100, 5.0, { 1.0, 5.0 }, "Glitched") == 3000, "Glitched failed")
	end)

	test("Mutation distribution over 200,000 rolls matches doc table & Glitched stays off without event", function()
		local rng = Random.new(42)
		local N = 200000
		local counts = { Shiny = 0, Golden = 0, Giant = 0, Rainbow = 0, Glitched = 0 }

		for _ = 1, N do
			local m = RollService.rollMutation(rng, false)
			if m then
				counts[m] = (counts[m] or 0) + 1
			end
		end

		assert(counts.Glitched == 0, "Glitched rolled while eventActive = false!")

		-- Because mutations are rolled rarest-first, effective probability of each is:
		-- p_eff(i) = chance_i * product_{j < i} (1 - chance_j)
		local survival = 1.0
		for _, mut in ipairs(MutationsConfig.List) do
			if not mut.eventOnly then
				local expectedRate = mut.chance * survival
				local actualRate = counts[mut.id] / N
				local relErr = math.abs(actualRate - expectedRate) / expectedRate
				assert(
					relErr <= 0.12,
					string.format("%s rate %.5f outside 12%% of expected %.5f", mut.id, actualRate, expectedRate)
				)
				survival *= (1 - mut.chance)
			end
		end

		-- Verify Glitched CAN roll when eventActive = true
		local glitchedHits = 0
		for _ = 1, 50000 do
			if RollService.rollMutation(rng, true) == "Glitched" then
				glitchedHits += 1
			end
		end
		assert(glitchedHits > 5, "Glitched did not roll with eventActive = true (got " .. glitchedHits .. ")")
	end)

	test("Nets (commonOnly = true) strictly return Common fish with no mutations", function()
		local rng = Random.new(1337)
		for _ = 1, 5000 do
			local r1 = RollService.rollCatch("ShallowDock", 2.5, rng, { commonOnly = true })
			assert(r1.rarity == "Common", "ShallowDock net returned non-common: " .. r1.rarity)
			assert(r1.mutation == nil, "Net returned mutation!")

			local r2 = RollService.rollCatch("CoralBay", 2.5, rng, { commonOnly = true })
			assert(r2.rarity == "Common", "CoralBay net returned non-common: " .. r2.rarity)
		end
	end)

	test("Luck cap holds and preserves rarity hierarchy", function()
		local rng = Random.new(999)
		local counts: { [string]: number } = {}
		for _, r in ipairs(RarityConfig.Order) do
			counts[r] = 0
		end
		for _ = 1, 20000 do
			local r = RollService.rollRarity("ShallowDock", 999, rng) -- absurd luck must clamp to MaxLuckCap
			counts[r] += 1
		end
		assert(counts.Common > counts.Uncommon, "Common should outnumber Uncommon even at max luck")
		assert(counts.Uncommon > counts.Rare, "Uncommon should outnumber Rare")
		assert(counts.Rare > counts.Epic, "Rare should outnumber Epic")
		assert(counts.Epic > counts.Legendary, "Epic should outnumber Legendary")
		assert(counts.Legendary > counts.Mythic, "Legendary should outnumber Mythic")
	end)

	test("Offline earnings enforce 2h base, 3h/4h upgrades, and hard 4h ceiling", function()
		local s2 = IdleService.computeOfflineEarnings(10 * 3600, 2, true, {})
		assert(s2.cappedSeconds == 2 * 3600, "2h cap failed: " .. s2.cappedSeconds)
		assert(s2.coins > 0, "AutoRod offline coins should be > 0")

		local s3 = IdleService.computeOfflineEarnings(10 * 3600, 3, true, {})
		assert(s3.cappedSeconds == 3 * 3600, "3h cap failed")
		assert(s3.coins > s2.coins, "3h cap should pay more than 2h cap")

		local sOver = IdleService.computeOfflineEarnings(24 * 3600, 99, true, { SmallPierNet = true })
		assert(sOver.capHours == 4 and sOver.cappedSeconds == 4 * 3600, "Hard 4h ceiling failed")

		local sNone = IdleService.computeOfflineEarnings(5 * 3600, 2, false, {})
		assert(sNone.coins == 0, "No idle gear should earn 0 offline")
	end)

	return {
		passed = passed,
		failed = failed,
		log = log,
	}
end

return runTests
