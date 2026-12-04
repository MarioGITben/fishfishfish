--!strict

-- Server-authoritative Cast -> Bite -> Reel loop (doc Part 1 §1, §7 & Part 2 §8).

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local RodsConfig = require(Shared.Config.Rods)
local RarityConfig = require(Shared.Config.Rarity)
local BaitConfig = require(Shared.Config.Bait)
local WaterCheck = require(Shared.Util.WaterCheck)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local RollService = require(script.Parent.RollService)
local InventoryService = require(script.Parent.InventoryService)
local RodToolService = require(script.Parent.RodToolService)

type CastState = {
	phase: "Casting" | "Biting",
	zoneId: string,
	token: string,
	biteStartTime: number,
	biteWindow: number,
	isFirstCatch: boolean,
	waterPoint: Vector3,
	generation: number,
}

local BITE_WINDOW_NORMAL = 1.4
local BITE_WINDOW_FIRST_CATCH = 4.0 -- Generous window so first catch in 10s is guaranteed
local LATENCY_TOLERANCE = 0.35

local FishingService = {}

local states: { [Player]: CastState } = {}
local generationByPlayer: { [Player]: number } = {}
local rng = Random.new()
local coralBonusProvider: ((Player, Vector3) -> (number, number))? = nil

function FishingService.setCoralBonusProvider(fn: (Player, Vector3) -> (number, number))
	coralBonusProvider = fn
end

local function nextGeneration(player: Player): number
	local gen = (generationByPlayer[player] or 0) + 1
	generationByPlayer[player] = gen
	return gen
end

local function clearState(player: Player)
	nextGeneration(player)
	states[player] = nil
end

local function sendCastError(player: Player, code: string, message: string)
	Net.get("ActionError"):FireClient(player, {
		code = code,
		message = message,
	})
end

function FishingService.handleCast(player: Player, aimedPos: any?)
	if not RateLimiter.allow(player, "Cast", 0.4) then
		return
	end

	local data = DataService.get(player)
	if not data then
		return
	end

	if states[player] ~= nil then
		return
	end

	if InventoryService.isBagFull(player) then
		Net.get("FishEscaped"):FireClient(player, { reason = "BagFull" })
		sendCastError(player, "BagFull", "Your bag is full! Stock fish at your Market Stall first.")
		return
	end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not character or not root then
		return
	end

	-- Seamless UX: if player was flexing a 3D fish in hand and taps Cast, auto-swap back to their Fishing Rod!
	local heldTool = character:FindFirstChildOfClass("Tool")
	if not heldTool or heldTool:GetAttribute("RodId") == nil then
		RodToolService.giveEquippedRod(player)
	end

	-- Strict 6-layer server-authoritative open-water verification (NEVER trust client coords!)
	local safeAim: Vector3? = if typeof(aimedPos) == "Vector3" then aimedPos else nil
	local check = WaterCheck.validateCast(character, safeAim)
	if not check.ok or not check.zoneId or not check.splashPos then
		local reason = check.reason or "NotOpenWater"
		Net.get("FishEscaped"):FireClient(player, { reason = reason })
		sendCastError(player, reason, WaterCheck.getReasonMessage(reason))
		return
	end

	local zoneId = check.zoneId
	local splashPos = check.splashPos

	-- Every open harbor/ocean water surface ("ShallowDock", "DeepOcean") is fishable;
	-- "CoralBay" and "MythicZone" are gated by arriving via boat!
	if zoneId ~= "CoralBay" and zoneId ~= "MythicZone" and zoneId ~= "ShallowDock" and zoneId ~= "DeepOcean" and not data.zones[zoneId] then
		Net.get("FishEscaped"):FireClient(player, { reason = "ZoneLocked", zoneId = zoneId })
		sendCastError(player, "ZoneLocked", "Unlock this fishing zone first!")
		return
	end
	if zoneId == "CoralBay" and not DataService.isOnCoralBay(player) and not (character:GetAttribute("OnBoat") == true) then
		Net.get("FishEscaped"):FireClient(player, { reason = "NeedBoat" })
		sendCastError(player, "NeedBoat", "Buy a Boat at the Harbor Shop to sail to Coral Bay!")
		return
	end
	if zoneId == "MythicZone" and not DataService.isOnMythicZone(player) and not (character:GetAttribute("OnBoat") == true) then
		Net.get("FishEscaped"):FireClient(player, { reason = "NeedBoat" })
		sendCastError(player, "NeedBoat", "Buy a Boat at the Harbor Shop to sail to the Mythic Zone!")
		return
	end

	local rod = RodsConfig.ById[data.equippedRod] or RodsConfig.List[1]
	local isFirstCatch = (data.stats.totalCatches == 0)

	local gen = nextGeneration(player)
	local token = HttpService:GenerateGUID(false)
	local biteDelay = if isFirstCatch then 1.5 else rng:NextNumber(rod.biteMin, rod.biteMax)
	local biteWindow = if isFirstCatch then BITE_WINDOW_FIRST_CATCH else BITE_WINDOW_NORMAL

	local state: CastState = {
		phase = "Casting",
		zoneId = zoneId,
		token = token,
		biteStartTime = 0,
		biteWindow = biteWindow,
		isFirstCatch = isFirstCatch,
		waterPoint = splashPos,
		generation = gen,
	}
	states[player] = state

	Net.get("CastAccepted"):FireClient(player, {
		zoneId = zoneId,
		splashPos = splashPos,
		isFirstCatch = isFirstCatch,
	})

	-- Wait for bite on server
	task.delay(biteDelay, function()
		local current = states[player]
		if not current or current.generation ~= gen or not player.Parent then
			return
		end

		current.phase = "Biting"
		current.biteStartTime = os.clock()

		Net.get("Bite"):FireClient(player, {
			token = current.token,
			window = current.biteWindow,
			splashPos = current.waterPoint,
			isFirstCatch = current.isFirstCatch,
		})

		-- Timeout if player doesn't reel in time
		task.delay(current.biteWindow + LATENCY_TOLERANCE, function()
			local stillBiting = states[player]
			if stillBiting and stillBiting.generation == gen and stillBiting.phase == "Biting" then
				clearState(player)
				Net.get("FishEscaped"):FireClient(player, { reason = "TooSlow" })
			end
		end)
	end)
end

function FishingService.handleReel(player: Player, token: any)
	if not RateLimiter.allow(player, "Reel", 0.2) then
		return
	end

	local current = states[player]
	if not current then
		return
	end

	-- Pulling early before a bite cancels cast
	if current.phase ~= "Biting" then
		clearState(player)
		Net.get("FishEscaped"):FireClient(player, { reason = "TooEarly" })
		return
	end

	if type(token) ~= "string" or token ~= current.token then
		return -- invalid / forged token rejected silently
	end

	local elapsed = os.clock() - current.biteStartTime
	if elapsed > (current.biteWindow + LATENCY_TOLERANCE) then
		clearState(player)
		Net.get("FishEscaped"):FireClient(player, { reason = "TooSlow" })
		return
	end

	local zoneId = current.zoneId
	local splashPos = current.waterPoint
	local isFirstCatch = current.isFirstCatch
	clearState(player)

	local data = DataService.get(player)
	if not data then
		return
	end

	local rod = RodsConfig.ById[data.equippedRod] or RodsConfig.List[1]
	local effectiveLuck = rod.luck
	local mutMult = 1.0
	local extraPearlChance = 0
	local valueMult = 1.0

	-- Consume 1 unit of equipped Bait (if any) to boost rarity, mutation & Pearl drop!
	if data.equippedBait then
		local qty = data.bait[data.equippedBait] or 0
		local baitInfo = BaitConfig.ById[data.equippedBait]
		if baitInfo and qty > 0 then
			data.bait[data.equippedBait] = qty - 1
			if data.bait[data.equippedBait] <= 0 then
				data.bait[data.equippedBait] = 0
				data.equippedBait = nil
			end
			effectiveLuck += baitInfo.luckBonus
			mutMult = baitInfo.mutationMultiplier
			extraPearlChance = baitInfo.pearlChanceBonus
		end
	end

	if zoneId == "CoralBay" and coralBonusProvider then
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local pos = if hrp then hrp.Position else splashPos
		local extraLuck, extraValMult = coralBonusProvider(player, pos)
		effectiveLuck += extraLuck
		valueMult = extraValMult
	end

	local isNight = workspace:GetAttribute("IsNightTide") == true
	local roll = RollService.rollCatch(zoneId, effectiveLuck, rng, {
		guaranteedFirstCatch = isFirstCatch,
		eventActive = false,
		isNight = isNight,
		mutationChanceMultiplier = mutMult,
	})
	if valueMult > 1.0 then
		roll.value = math.max(1, math.floor(roll.value * valueMult + 0.5))
	end

	local added, _, isNewIndex, leveledUp = InventoryService.addCatch(player, roll, "Rod")
	if not added then
		Net.get("FishEscaped"):FireClient(player, { reason = "BagFull" })
		return
	end

	-- Roll Pearl drop on Rare+ catches (guarantees 1 Pearl on very first Rare+ catch!)
	local isFirstRare = RarityConfig.RareOrBetter[roll.rarity] == true and not data.firstRarePearlGranted
	local pearlsWon = RollService.rollPearlDrop(roll.rarity, extraPearlChance, isFirstRare, rng)
	if pearlsWon > 0 then
		if isFirstRare then
			data.firstRarePearlGranted = true
		end
		DataService.addPearls(player, pearlsWon)
		Net.get("PearlDropped"):FireClient(player, {
			amount = pearlsWon,
			source = roll.rarity,
			guaranteed = isFirstRare,
		})
	end

	Net.get("CatchResult"):FireClient(player, {
		fishId = roll.fishId,
		displayName = roll.displayName,
		rarity = roll.rarity,
		mutation = roll.mutation,
		mutations = roll.mutations,
		weight = roll.weight,
		value = roll.value,
		isFirstCatch = isFirstCatch,
		isNewIndex = isNewIndex,
		leveledUp = leveledUp,
		splashPos = splashPos,
		source = "Rod",
	})

	-- Server-wide announcement for Legendary & Mythic catches (doc Part 2 §8)
	local tier = RarityConfig.Tiers[roll.rarity]
	if tier and tier.announceServer then
		Net.get("RareAnnouncement"):FireAllClients({
			playerName = player.DisplayName,
			fishName = roll.displayName,
			rarity = roll.rarity,
			mutation = roll.mutation,
			weight = roll.weight,
		})
	end
end

function FishingService.Init()
	Net.get("Cast").OnServerEvent:Connect(function(player, aimedPos)
		FishingService.handleCast(player, aimedPos)
	end)

	Net.get("Reel").OnServerEvent:Connect(function(player, token)
		FishingService.handleReel(player, token)
	end)

	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		generationByPlayer[player] = nil
	end)
end

function FishingService.Start() end

return FishingService
