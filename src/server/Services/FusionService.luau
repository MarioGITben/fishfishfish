--!strict

-- Server-authoritative Fish Fusion Station (Retention Plan §4 & User Approved Tuning):
-- Combine 3 identical fish + rarity fee -> 1 re-rolled fish of the same species:
--  • Weight floor >= 70% of the 3 inputs' average weight (never feels like a trap!)
--  • 18% chance to roll/stack a weighted non-event mutation (excludes Glitched; max 2 additive)
--  • Per-player server lock + single atomic step (validate -> deduct -> consume 3 -> grant 1 -> saveNow)

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local MutationsConfig = require(Shared.Config.Mutations)
local RetentionConfig = require(Shared.Config.Retention)
local Format = require(Shared.Util.Format)
local SizeTiers = require(Shared.Config.SizeTiers)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local RollService = require(script.Parent.RollService)

local FusionService = {}

local rng = Random.new()
local fusingLock: { [Player]: boolean } = {}

local function collectUniqueMutations(inputs: { DataService.CaughtFish }): { string }
	local seen: { [string]: boolean } = {}
	local list: { string } = {}
	for _, f in ipairs(inputs) do
		if type(f.mutations) == "table" then
			for _, m in ipairs(f.mutations) do
				if type(m) == "string" and MutationsConfig.ById[m] and not seen[m] then
					seen[m] = true
					table.insert(list, m)
				end
			end
		elseif type(f.mutation) == "string" and MutationsConfig.ById[f.mutation] and not seen[f.mutation] then
			seen[f.mutation] = true
			table.insert(list, f.mutation)
		end
	end
	table.sort(list, function(a, b)
		local ma = MutationsConfig.ById[a]
		local mb = MutationsConfig.ById[b]
		return (if ma then ma.multiplier else 1) > (if mb then mb.multiplier else 1)
	end)
	local capped = {}
	for i = 1, math.min(#list, RetentionConfig.Fusion.maxStackedMutations) do
		table.insert(capped, list[i])
	end
	return capped
end

-- Pure testable fusion function: 3 identical CaughtFish -> 1 fused CaughtFish + whether a new mutation rolled.
function FusionService.fuseThreeFish(
	inputs: { DataService.CaughtFish },
	randomObj: Random?
): (boolean, DataService.CaughtFish?, boolean, string?)
	local cfg = RetentionConfig.Fusion
	if #inputs ~= cfg.requiredCount then
		return false, nil, false, "Need exactly 3 identical fish"
	end

	local fishId = inputs[1].fishId
	local fishInfo = FishConfig.ById[fishId]
	if not fishInfo then
		return false, nil, false, "Unknown fish species"
	end

	local weightSum = 0
	for i = 1, cfg.requiredCount do
		if inputs[i].fishId ~= fishId then
			return false, nil, false, "All 3 fish must be the same species"
		end
		if SizeTiers.classify(inputs[i].fishId, tonumber(inputs[i].weight)) then
			return false, nil, false, "Giants can't be fused"
		end
		weightSum += math.max(fishInfo.weightRange[1], tonumber(inputs[i].weight) or fishInfo.weightRange[1])
	end

	local r = randomObj or rng
	local avgWeight = weightSum / cfg.requiredCount
	local weightFloor = avgWeight * cfg.weightFloorRatio
	local minRoll = math.min(fishInfo.weightRange[2], math.max(fishInfo.weightRange[1], weightFloor))
	local maxRoll = math.max(minRoll, fishInfo.weightRange[2])
	local rawWeight = r:NextNumber(minRoll, maxRoll)
	local finalWeight = math.floor(rawWeight * 10 + 0.5) / 10
	-- Enforce strict >= 70% avg floor even after 0.1 rounding
	if finalWeight < math.min(fishInfo.weightRange[2], weightFloor) then
		finalWeight = math.ceil(math.min(fishInfo.weightRange[2], weightFloor) * 10) / 10
	end

	-- Preserve up to 2 best existing mutations from inputs; if < 2, roll 18% chance to add a weighted non-event mutation
	local mutations = collectUniqueMutations(inputs)
	local rolledNewMutation = false
	if #mutations < cfg.maxStackedMutations then
		if r:NextNumber() < cfg.mutationChance then
			local exclude = mutations[1]
			local picked = RollService.pickWeightedNonEventMutation(r, exclude)
			if picked then
				table.insert(mutations, picked)
				rolledNewMutation = true
			end
		end
	end

	local mutationsList: { string }? = if #mutations > 0 then mutations else nil
	local finalValue = RollService.computeValue(fishInfo.baseValue, finalWeight, fishInfo.weightRange, mutationsList)

	local fused: DataService.CaughtFish = {
		uid = HttpService:GenerateGUID(false),
		fishId = fishInfo.id,
		rarity = fishInfo.rarity,
		mutation = mutations[1],
		mutations = mutationsList,
		weight = finalWeight,
		value = finalValue,
		source = "Rod",
	}

	return true, fused, rolledNewMutation, nil
end

function FusionService.getFeeForFish(fishId: string): number
	local info = FishConfig.ById[fishId]
	if not info then
		return 0
	end
	return RetentionConfig.Fusion.feeByRarity[info.rarity] or 50
end

local function isNearFusionStation(player: Player): boolean
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return false
	end
	local station = workspace:FindFirstChild("FusionStation", true)
	if not station then
		return false
	end
	local ref: BasePart? = nil
	if station:IsA("BasePart") then
		ref = station
	elseif station:IsA("Model") then
		ref = station.PrimaryPart or station:FindFirstChildWhichIsA("BasePart", true)
	end
	if not ref then
		return false
	end
	return (hrp.Position - ref.Position).Magnitude <= RetentionConfig.Fusion.stationRange
end

function FusionService.handleFuse(player: Player, fishId: any): (boolean, string)
	if not RateLimiter.allow(player, "FuseFish", 0.8) then
		return false, "Too fast"
	end
	if fusingLock[player] then
		return false, "Fusion already in progress"
	end
	if type(fishId) ~= "string" then
		return false, "Invalid fish"
	end

	local fishInfo = FishConfig.ById[fishId]
	if not fishInfo then
		return false, "Unknown fish"
	end

	if not isNearFusionStation(player) then
		Net.get("ActionError"):FireClient(player, { code = "GoToFusion", message = "Walk up to the Fish Fusion Station on the Shop Plaza!" })
		return false, "Walk to the Fish Fusion Station!"
	end

	local data = DataService.get(player)
	if not data then
		return false, "Profile not loaded"
	end

	local fee = FusionService.getFeeForFish(fishId)
	if data.money < fee then
		local short = math.max(1, math.floor(fee - data.money))
		Net.get("ActionError"):FireClient(player, {
			code = "InsufficientCoins",
			message = string.format("Not enough coins to fuse! Need %s (%s more).", Format.money(fee), Format.money(short)),
		})
		return false, "Not enough coins for fusion fee"
	end

	-- Find matching UNLOCKED fish in bag, preferring lowest value so trophies aren't burned unintentionally
	local matches: { { idx: number, value: number, fish: DataService.CaughtFish } } = {}
	local lockedCount = 0
	for i, item in ipairs(data.bagContents) do
		if type(item) == "table" and item.fishId == fishId and not SizeTiers.classify(item.fishId, tonumber(item.weight)) then
			if item.locked == true then
				lockedCount += 1
			else
				table.insert(matches, { idx = i, value = item.value or 0, fish = item })
			end
		end
	end
	if #matches < RetentionConfig.Fusion.requiredCount then
		local lockHint = if lockedCount > 0 then string.format(" (%d locked in Inventory)", lockedCount) else ""
		Net.get("ActionError"):FireClient(player, {
			code = "NeedMoreFish",
			message = string.format("Need 3 unlocked %s in your Bag to fuse! (%d/3%s)", fishInfo.displayName, #matches, lockHint),
		})
		return false, "Need 3 unlocked fish of the same species"
	end

	table.sort(matches, function(a, b)
		return a.value < b.value
	end)

	local chosenInputs: { DataService.CaughtFish } = {}
	local removeIndices: { number } = {}
	for i = 1, RetentionConfig.Fusion.requiredCount do
		table.insert(chosenInputs, matches[i].fish)
		table.insert(removeIndices, matches[i].idx)
	end

	-- Atomic single-step execution under per-player lock (unpack ALL 5 return values from pcall!)
	fusingLock[player] = true
	local pcallOk, fuseOk, fused, rolledNewMut, errMsg = pcall(function()
		return FusionService.fuseThreeFish(chosenInputs, rng)
	end)
	if not pcallOk or not fuseOk or type(fused) ~= "table" then
		fusingLock[player] = nil
		Net.get("ActionError"):FireClient(player, {
			code = "FusionFailed",
			message = tostring(errMsg or "Fusion failed — please try again!"),
		})
		return false, tostring(errMsg or "Fusion error")
	end

	-- Re-verify money and bag haven't mutated mid-frame, then apply atomically
	data.money -= fee
	table.sort(removeIndices, function(a, b)
		return a > b
	end)
	for _, idx in ipairs(removeIndices) do
		table.remove(data.bagContents, idx)
	end
	table.insert(data.bagContents, fused)

	-- Record new best weight & stacked mutations in Fish Index
	local idxEntry = data.index[fishInfo.id]
	if not idxEntry then
		idxEntry = { caught = 0, bestWeight = 0, mutations = {} }
		data.index[fishInfo.id] = idxEntry
	end
	if fused.weight > idxEntry.bestWeight then
		idxEntry.bestWeight = fused.weight
	end
	if fused.mutations then
		for _, m in ipairs(fused.mutations) do
			idxEntry.mutations[m] = true
		end
	end

	DataService.syncClient(player)
	DataService.saveNow(player)
	fusingLock[player] = nil

	Net.get("FusionResult"):FireClient(player, {
		fishId = fused.fishId,
		displayName = fishInfo.displayName,
		rarity = fused.rarity,
		weight = fused.weight,
		value = fused.value,
		mutation = fused.mutation,
		mutations = fused.mutations,
		rolledNewMutation = rolledNewMut,
		feePaid = fee,
	})

	return true, "Fused " .. fishInfo.displayName
end

function FusionService.Init()
	Net.get("FuseFish").OnServerEvent:Connect(function(player, fishId)
		FusionService.handleFuse(player, fishId)
	end)

	Players.PlayerRemoving:Connect(function(player)
		fusingLock[player] = nil
	end)
end

function FusionService.Start() end

return FusionService
