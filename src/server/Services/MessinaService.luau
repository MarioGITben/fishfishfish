--!strict

-- Server-authoritative Straits of Messina & Aeolian Treasure Island Service:
-- 1. Randomized Aeolian Treasure Island Vault + 2 Relic Chests across 12 curated spawn spots (relocates on claim/rotation).
-- 2. Rotating 4-minute Swordfish Trench Boiling Current (+35% luck) inside the strait.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local ZonesConfig = require(Shared.Config.Zones)
local IslandRegistry = require(Shared.Config.IslandRegistry)
local CompassLandmarks = require(Shared.Config.CompassLandmarks)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local FishingService = require(script.Parent.FishingService)

local MessinaService = {}

local rng = Random.new()
local activeSpotIndices: { number } = { 1, 5, 9 } -- [1] = GrandVault, [2] = Relic_1, [3] = Relic_2
local currentBoilingSpot: Vector3 = ZonesConfig.MessinaStraits.TrenchCenter

-- Pure testable helper: picks `count` distinct spot indices from `1..spotCount`
function MessinaService.pickRandomTreasureSpots(spotCount: number, count: number, rand: Random?): { number }
	local r = rand or rng
	local n = math.max(1, math.floor(spotCount))
	local want = math.clamp(math.floor(count), 1, n)
	local pool: { number } = {}
	for i = 1, n do
		table.insert(pool, i)
	end
	for i = n, 2, -1 do
		local j = r:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	local out: { number } = {}
	for i = 1, want do
		table.insert(out, pool[i])
	end
	return out
end

-- Pure testable helper: cooldown check
function MessinaService.canClaimVault(lastClaimTime: number, now: number, cooldownSec: number?): (boolean, number)
	local cd = cooldownSec or ZonesConfig.MessinaStraits.TreasureCooldown or 900
	local elapsed = math.max(0, now - lastClaimTime)
	if elapsed >= cd then
		return true, 0
	end
	return false, math.ceil(cd - elapsed)
end

-- Pure testable helper: high-worth Aeolian treasure payout
function MessinaService.rollVaultReward(chestKind: "GrandVault" | "RelicChest", rand: Random?): (number, number)
	local r = rand or rng
	local cfg = ZonesConfig.MessinaStraits
	if chestKind == "GrandVault" then
		local coins = r:NextInteger(cfg.GrandVaultMinCoins, cfg.GrandVaultMaxCoins)
		local pearls = r:NextInteger(cfg.GrandVaultMinPearls, cfg.GrandVaultMaxPearls)
		return coins, pearls
	end
	local coins = r:NextInteger(cfg.RelicMinCoins, cfg.RelicMaxCoins)
	local pearls = if r:NextNumber() < (cfg.RelicPearlChance or 0.45) then 1 else 0
	return coins, pearls
end

local function getMessinaRoot(): Instance?
	return workspace:FindFirstChild("MessinaStraitsZone")
end

local function getSpotPart(idx: number): BasePart?
	local root = getMessinaRoot()
	local island = if root then root:FindFirstChild("AeolianTreasureIsland") else nil
	local spots = if island then island:FindFirstChild("TreasureSpots") else nil
	if not spots then
		return nil
	end
	local p = spots:FindFirstChild("TreasureSpot_" .. tostring(idx))
	return if p and p:IsA("BasePart") then p else nil
end

local function isSpotClear(spot: BasePart): boolean
	local checkCF = CFrame.new(spot.Position + Vector3.new(0, 4.0, 0))
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	local root = getMessinaRoot()
	local aeo = if root then root:FindFirstChild("AeolianTreasureIsland") else nil
	if aeo then
		for _, ch in ipairs(aeo:GetChildren()) do
			if ch:IsA("BasePart") or ch.Name == "TreasureSpots"
				or ch.Name == "MessinaGrandVault" or ch.Name == "AeolianRelicChest_1" or ch.Name == "AeolianRelicChest_2" then
				table.insert(ignore, ch)
			end
		end
	end
	params.FilterDescendantsInstances = ignore
	local hits = workspace:GetPartBoundsInBox(checkCF, Vector3.new(10, 7, 10), params)
	for _, h in ipairs(hits) do
		if h.CanCollide and h.Transparency < 0.95 then
			return false
		end
	end
	return true
end

local function positionTreasureModel(modelName: string, spotIdx: number)
	local root = getMessinaRoot()
	local island = if root then root:FindFirstChild("AeolianTreasureIsland") else nil
	if not island then
		return
	end
	local model = island:FindFirstChild(modelName)
	local spot = getSpotPart(spotIdx)
	if not model or not spot then
		return
	end
	-- Ground-snap downward so chests never float or bury beneath terrain/grass!
	local groundY = spot.Position.Y + spot.Size.Y * 0.5
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.IgnoreWater = true
	local ignore: { Instance } = { model }
	for _, nm in ipairs({ "MessinaGrandVault", "AeolianRelicChest_1", "AeolianRelicChest_2", "TreasureSpots" }) do
		local c = island:FindFirstChild(nm)
		if c then table.insert(ignore, c) end
	end
	rp.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(spot.Position + Vector3.new(0, 12, 0), Vector3.new(0, -24, 0), rp)
	if hit then
		groundY = hit.Position.Y
	end
	local targetCF = CFrame.new(Vector3.new(spot.Position.X, groundY + 1.5, spot.Position.Z))
		* (spot.CFrame - spot.CFrame.Position)
	if model:IsA("Model") then
		model:PivotTo(targetCF)
	elseif model:IsA("BasePart") then
		model.CFrame = targetCF
	end
end

local function syncTreasureLocations()
	positionTreasureModel("MessinaGrandVault", activeSpotIndices[1] or 1)
	positionTreasureModel("AeolianRelicChest_1", activeSpotIndices[2] or 5)
	positionTreasureModel("AeolianRelicChest_2", activeSpotIndices[3] or 9)

	local positions: { { id: string, x: number, y: number, z: number } } = {}
	local names = { "MessinaGrandVault", "AeolianRelicChest_1", "AeolianRelicChest_2" }
	for i, name in ipairs(names) do
		local spot = getSpotPart(activeSpotIndices[i] or i)
		if spot then
			table.insert(positions, {
				id = name,
				x = math.floor(spot.Position.X + 0.5),
				y = math.floor(spot.Position.Y + 2),
				z = math.floor(spot.Position.Z + 0.5),
			})
		end
	end
	local ok, json = pcall(HttpService.JSONEncode, HttpService, positions)
	workspace:SetAttribute("MessinaTreasuresJson", if ok then json else "[]")
end

local function relocateSingleChest(slotIndex: number)
	local totalSpots = ZonesConfig.MessinaStraits.TreasureSpotCount or 12
	local used: { [number]: boolean } = {}
	for i, idx in ipairs(activeSpotIndices) do
		if i ~= slotIndex then
			used[idx] = true
		end
	end
	local candidates: { number } = {}
	for i = 1, totalSpots do
		if not used[i] and i ~= activeSpotIndices[slotIndex] then
			local sp = getSpotPart(i)
			if not sp or isSpotClear(sp) then
				table.insert(candidates, i)
			end
		end
	end
	if #candidates == 0 then
		for i = 1, totalSpots do
			if not used[i] and i ~= activeSpotIndices[slotIndex] then
				table.insert(candidates, i)
			end
		end
	end
	if #candidates > 0 then
		activeSpotIndices[slotIndex] = candidates[rng:NextInteger(1, #candidates)]
	end
	syncTreasureLocations()
end

local function rotateBoilingCurrent()
	local center = ZonesConfig.MessinaStraits.TrenchCenter
	local ox = rng:NextNumber(-260, 260)
	local oz = rng:NextNumber(-160, 160)
	currentBoilingSpot = Vector3.new(math.floor(center.X + ox + 0.5), 0.32, math.floor(center.Z + oz + 0.5))
	workspace:SetAttribute("MessinaBoilingSpot", currentBoilingSpot)
end

function MessinaService.getMessinaBonusForPos(pos: Vector3): (number, number)
	local cfg = ZonesConfig.MessinaStraits
	local extraLuck = cfg.BaseLuckBonus or 0.45
	local dx = pos.X - currentBoilingSpot.X
	local dz = pos.Z - currentBoilingSpot.Z
	local r = cfg.BoilingCurrentRadius or 85
	if (dx * dx + dz * dz) <= (r * r) then
		extraLuck += cfg.BoilingCurrentLuckBonus or 0.35
	end
	return extraLuck, 1.0
end

local CHEST_SLOTS: { [string]: { slot: number, kind: "GrandVault" | "RelicChest", label: string } } = {
	MessinaGrandVault = { slot = 1, kind = "GrandVault", label = "Aeolian Grand Vault" },
	AeolianRelicChest_1 = { slot = 2, kind = "RelicChest", label = "Aeolian Relic Chest" },
	AeolianRelicChest_2 = { slot = 3, kind = "RelicChest", label = "Aeolian Relic Chest" },
}

function MessinaService.handleClaimTreasure(player: Player, chestId: any)
	if not RateLimiter.allow(player, "ClaimMessinaTreasure", 1.0) then
		return
	end
	if type(chestId) ~= "string" then
		return
	end
	local meta = CHEST_SLOTS[chestId]
	if not meta then
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end

	local root = getMessinaRoot()
	local island = if root then root:FindFirstChild("AeolianTreasureIsland") else nil
	local chestInst = if island then island:FindFirstChild(chestId) else nil
	local chestPos: Vector3? = nil
	if chestInst then
		if chestInst:IsA("Model") then
			chestPos = chestInst:GetPivot().Position
		elseif chestInst:IsA("BasePart") then
			chestPos = chestInst.Position
		end
	end

	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp or not chestPos or (hrp.Position - chestPos).Magnitude > 22 then
		Net.get("ActionError"):FireClient(player, {
			code = "TooFarTreasure",
			message = "Walk closer to the Aeolian Treasure chest to open it!",
		})
		return
	end

	local now = os.time()
	if meta.kind == "GrandVault" then
		local ok, rem = MessinaService.canClaimVault(data.lastMessinaTreasureClaim or 0, now)
		if not ok then
			local mins = math.ceil(rem / 60)
			Net.get("ActionError"):FireClient(player, {
				code = "TreasureCooldown",
				message = string.format("Aeolian Grand Vault recharges in %d min!", mins),
			})
			return
		end
		data.lastMessinaTreasureClaim = now
	else
		local lastRelic = if data.lastMessinaRelicClaims then (data.lastMessinaRelicClaims[chestId] or 0) else 0
		local ok, rem = MessinaService.canClaimVault(lastRelic, now, 600)
		if not ok then
			local mins = math.ceil(rem / 60)
			Net.get("ActionError"):FireClient(player, {
				code = "TreasureCooldown",
				message = string.format("Relic Chest recharges in %d min!", mins),
			})
			return
		end
		data.lastMessinaRelicClaims = data.lastMessinaRelicClaims or {}
		data.lastMessinaRelicClaims[chestId] = now
	end

	local coins, pearls = MessinaService.rollVaultReward(meta.kind, rng)
	DataService.addMoney(player, coins)
	if pearls > 0 then
		DataService.addPearls(player, pearls)
	end
	if type(data.companyQuestProgress) ~= "table" then
		data.companyQuestProgress = {}
	end
	if data.acceptedChapters and data.acceptedChapters.Company_AeolianRelic then
		data.companyQuestProgress.Company_AeolianRelic = 1
	end
	if meta.kind == "GrandVault" and data.acceptedChapters and data.acceptedChapters.Story_AncientVault then
		if type(data.storyQuestProgress) ~= "table" then
			data.storyQuestProgress = {}
		end
		data.storyQuestProgress.Story_AncientVault = 1
	end
	DataService.syncClient(player)

	local pearlSuffix = if pearls > 0 then string.format(" + %d Pearls!", pearls) else "!"
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "Treasure",
		itemId = chestId,
		displayName = string.format("🏛️ %s! +$%d%s", meta.label, coins, pearlSuffix),
	})

	-- Relocate the claimed chest to a fresh random spot on Aeolian Treasure Island after 3s
	task.delay(3.0, function()
		relocateSingleChest(meta.slot)
	end)
end

function MessinaService.Init()
	FishingService.setMessinaBonusProvider(MessinaService.getMessinaBonusForPos)

	Net.get("ClaimMessinaTreasure").OnServerEvent:Connect(function(player, chestId)
		MessinaService.handleClaimTreasure(player, chestId)
	end)

	Net.get("UnlockCompassLandmark").OnServerEvent:Connect(function(player, landmarkId)
		if not RateLimiter.allow(player, "UnlockCompassLandmark", 1.0) then
			return
		end
		if type(landmarkId) ~= "string" then
			return
		end
		local lm = CompassLandmarks.ById[landmarkId]
		if not lm or lm.unlockedByDefault then
			return
		end
		local islSpec = IslandRegistry.ById[landmarkId]
		if islSpec and islSpec.locked and islSpec.locked.enabled == true then
			return
		end
		local data = DataService.get(player)
		if not data then
			return
		end
		if type(data.discoveredLandmarks) ~= "table" then
			data.discoveredLandmarks = {}
		end
		if data.discoveredLandmarks[landmarkId] == true then
			return
		end
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hrp then
			return
		end
		-- Verify proximity to live SummitSpyglass (fallback to configured unlockPosition)
		local anchorPos = lm.unlockPosition
		if landmarkId == "Messina" then
			local mz = workspace:FindFirstChild("MessinaStraitsZone")
			local cp = if mz then mz:FindFirstChild("CapoPeloro") else nil
			local sg = if cp then cp:FindFirstChild("SummitSpyglass") else nil
			if sg and sg:IsA("BasePart") then
				anchorPos = sg.Position
			end
		end
		if not anchorPos or (hrp.Position - anchorPos).Magnitude > (lm.unlockRadius or 32) then
			return
		end
		data.discoveredLandmarks[landmarkId] = true
		DataService.saveNow(player)
		DataService.syncClient(player)
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Compass",
			itemId = landmarkId,
			displayName = lm.unlockToast or ("🧭 Discovered " .. lm.label .. "!"),
		})
	end)
end

function MessinaService.Start()
	activeSpotIndices = MessinaService.pickRandomTreasureSpots(ZonesConfig.MessinaStraits.TreasureSpotCount or 12, 3, rng)
	syncTreasureLocations()
	rotateBoilingCurrent()

	-- Periodically relocate uncollected Aeolian chests every 10 minutes
	task.spawn(function()
		local rotSec = ZonesConfig.MessinaStraits.TreasureRotateSeconds or 600
		while true do
			task.wait(rotSec)
			activeSpotIndices = MessinaService.pickRandomTreasureSpots(ZonesConfig.MessinaStraits.TreasureSpotCount or 12, 3, rng)
			syncTreasureLocations()
		end
	end)

	-- Rotate Swordfish Trench Boiling Current every 4 minutes
	task.spawn(function()
		local rotSec = ZonesConfig.MessinaStraits.BoilingCurrentRotateSeconds or 240
		while true do
			task.wait(rotSec)
			rotateBoilingCurrent()
		end
	end)
end

return MessinaService
