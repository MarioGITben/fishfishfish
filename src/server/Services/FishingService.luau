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

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local RollService = require(script.Parent.RollService)
local InventoryService = require(script.Parent.InventoryService)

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
local MAX_CAST_DISTANCE = 32

local FishingService = {}

local states: { [Player]: CastState } = {}
local generationByPlayer: { [Player]: number } = {}
local rng = Random.new()

local function nextGeneration(player: Player): number
	local gen = (generationByPlayer[player] or 0) + 1
	generationByPlayer[player] = gen
	return gen
end

local function clearState(player: Player)
	nextGeneration(player)
	states[player] = nil
end

local function findNearestFishingZone(rootPos: Vector3): (string?, Vector3?)
	local tagged = CollectionService:GetTagged("FishingArea")
	local bestZone: string? = nil
	local bestDist = math.huge
	local bestPoint: Vector3? = nil

	for _, inst in ipairs(tagged) do
		if inst:IsA("BasePart") then
			local localPos = inst.CFrame:PointToObjectSpace(rootPos)
			local half = inst.Size * 0.5
			local clamped = Vector3.new(
				math.clamp(localPos.X, -half.X, half.X),
				math.clamp(localPos.Y, -half.Y, half.Y),
				math.clamp(localPos.Z, -half.Z, half.Z)
			)
			local closestWorld = inst.CFrame:PointToWorldSpace(clamped)
			local dist = (closestWorld - rootPos).Magnitude
			if dist < bestDist then
				bestDist = dist
				bestZone = (inst:GetAttribute("ZoneId") :: string?) or "ShallowDock"
				-- Splash point slightly into the water surface
				bestPoint = Vector3.new(closestWorld.X, inst.Position.Y + half.Y, closestWorld.Z)
			end
		end
	end

	if bestZone and bestDist <= MAX_CAST_DISTANCE then
		return bestZone, bestPoint
	end

	return nil, nil
end

function FishingService.handleCast(player: Player)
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
		return
	end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root then
		return
	end

	local zoneId, waterPoint = findNearestFishingZone(root.Position)
	if not zoneId or not waterPoint then
		Net.get("FishEscaped"):FireClient(player, { reason = "TooFarFromWater" })
		return
	end

	if not data.zones[zoneId] then
		Net.get("FishEscaped"):FireClient(player, { reason = "ZoneLocked", zoneId = zoneId })
		return
	end

	local rod = RodsConfig.ById[data.equippedRod] or RodsConfig.List[1]
	local isFirstCatch = (data.stats.totalCatches == 0)

	local gen = nextGeneration(player)
	local token = HttpService:GenerateGUID(false)
	local biteDelay = if isFirstCatch then 1.5 else rng:NextNumber(rod.biteMin, rod.biteMax)
	local biteWindow = if isFirstCatch then BITE_WINDOW_FIRST_CATCH else BITE_WINDOW_NORMAL

	-- Push splash point 6 studs out in front of player clamped over water
	local forward = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if forward.Magnitude > 0.01 then
		forward = forward.Unit
	end
	local splashPos = Vector3.new(
		(waterPoint.X * 0.65) + (root.Position.X + forward.X * 10) * 0.35,
		waterPoint.Y,
		(waterPoint.Z * 0.65) + (root.Position.Z + forward.Z * 10) * 0.35
	)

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
	local roll = RollService.rollCatch(zoneId, rod.luck, rng, {
		guaranteedFirstCatch = isFirstCatch,
		eventActive = false,
	})

	local added, _, isNewIndex, leveledUp = InventoryService.addCatch(player, roll, "Rod")
	if not added then
		Net.get("FishEscaped"):FireClient(player, { reason = "BagFull" })
		return
	end

	Net.get("CatchResult"):FireClient(player, {
		fishId = roll.fishId,
		displayName = roll.displayName,
		rarity = roll.rarity,
		mutation = roll.mutation,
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
	Net.get("Cast").OnServerEvent:Connect(function(player)
		FishingService.handleCast(player)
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
