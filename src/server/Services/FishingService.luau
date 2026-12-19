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
local Progression = require(Shared.Config.Progression)
local WeatherConfig = require(Shared.Config.Weather)
local IslandRegistry = require(Shared.Config.IslandRegistry)
local SizeTiers = require(Shared.Config.SizeTiers)
local WaterCheck = require(Shared.Util.WaterCheck)
local CatchFilter = require(Shared.Util.CatchFilter)
local CatchRates = require(Shared.Util.CatchRates)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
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
	waterPart: BasePart?,
	generation: number,
	hookedRoll: any?,
	tapsRequired: number,
	tapPower: number,
	progress: number, -- Normalized 0.0 .. 1.0 Tug-of-War progress (1.0 = 100% GUARANTEED catch!)
	pullBackPerSec: number,
	tapGainPct: number,
	lastProgressTick: number,
	manualStreak: number,
	lastManualTapAt: number,
	holdChance: number,
	thrashPeriod: number,
	thrashDuration: number,
	thrashMult: number,
	canAutoTap: boolean,
	autoTapInterval: number,
	extraPearlChance: number,
	lastTapBroadcast: number,
	effectiveLuck: number,
	isNight: boolean,
}

local BITE_WINDOW_NORMAL = 1.9
local BITE_WINDOW_FIRST_CATCH = 4.0 -- Generous window so first catch in 10s is guaranteed
local LATENCY_TOLERANCE = 0.45

local FishingService = {}

local states: { [Player]: CastState } = {}
local generationByPlayer: { [Player]: number } = {}
local lastCastEnd: { [Player]: number } = {}
local dryStreakByPlayer: { [Player]: number } = {}
local rng = Random.new()
local coralBonusProvider: ((Player, Vector3) -> (number, number))? = nil
local deepOceanBonusProvider: ((Vector3) -> (number, number, number))? = nil
local messinaBonusProvider: ((Vector3) -> (number, number))? = nil
local islandBonusProvider: ((string, Vector3, BasePart?) -> (number, number, string?))? = nil

-- Pure, unit-tested cast cooldown check (seconds left, 0 when ready)
function FishingService.getCastCooldownRemaining(lastEndAt: number?, now: number): number
	if not lastEndAt then
		return 0
	end
	local rem = Progression.Wait.CastCooldownSeconds - (now - lastEndAt)
	return if rem > 0 then rem else 0
end

-- Pure, unit-tested server-authoritative minimum cadence for Auto-Tap reel ticks
function FishingService.getAutoReelMinInterval(interval: number?): number
	return math.max(0.22, (interval or 0.52) * 0.80)
end

function FishingService.setCoralBonusProvider(fn: (Player, Vector3) -> (number, number))
	coralBonusProvider = fn
end

function FishingService.setDeepOceanBonusProvider(fn: (Vector3) -> (number, number, number))
	deepOceanBonusProvider = fn
end

function FishingService.setMessinaBonusProvider(fn: (Vector3) -> (number, number))
	messinaBonusProvider = fn
end

function FishingService.setIslandBonusProvider(fn: (string, Vector3, BasePart?) -> (number, number, string?))
	islandBonusProvider = fn
end

local function nextGeneration(player: Player): number
	local gen = (generationByPlayer[player] or 0) + 1
	generationByPlayer[player] = gen
	return gen
end

local function broadcastFishingFx(player: Player, payload: { [string]: any })
	payload.userId = player.UserId
	local ch = player.Character
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	local originPos = if typeof(payload.pos) == "Vector3"
		then payload.pos
		elseif hrp and hrp:IsA("BasePart") then hrp.Position
		else nil
	if originPos then
		Net.fireNear("PlayerFishingFx", originPos, 220, payload, player)
	else
		Net.get("PlayerFishingFx"):FireAllClients(payload)
	end
end

local function clearState(player: Player, silent: boolean?)
	nextGeneration(player)
	local had = states[player] ~= nil
	states[player] = nil
	if had then
		lastCastEnd[player] = os.clock()
		if not silent then
			broadcastFishingFx(player, { phase = "End" })
		end
	end
end

local function sendCastError(player: Player, code: string, message: string)
	Net.get("ActionError"):FireClient(player, {
		code = code,
		message = message,
	})
end

function FishingService.cancelCast(player: Player, reason: string?)
	if states[player] ~= nil then
		clearState(player)
		Net.get("FishEscaped"):FireClient(player, { reason = reason or "UnequippedRod" })
	end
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

	-- Server-authoritative cast cooldown (skipped on very first catch so onboarding stays instant)
	if data.stats.totalCatches > 0 then
		local cdRem = FishingService.getCastCooldownRemaining(lastCastEnd[player], os.clock())
		if cdRem > 0.05 then
			sendCastError(player, "CastCooldown", string.format("Re-baiting your hook... (%.1fs)", cdRem))
			return
		end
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

	-- Strict held-rod check: players MUST have a Fishing Rod equipped in hand (Slot [1]) to cast!
	-- Prevents Auto-Fish or rogue cast events from fishing while flexing a fish on hotbar slots [2..5] or empty hand.
	local heldTool = character:FindFirstChildOfClass("Tool")
	if not heldTool or heldTool:GetAttribute("RodId") == nil then
		Net.get("FishEscaped"):FireClient(player, { reason = "NoRodEquipped" })
		sendCastError(player, "NoRodEquipped", "Equip your Fishing Rod [1] to fish!")
		return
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
	local waterPart = check.waterPart

	-- Server-authoritative locked-island security check (blocks casting inside Isla de Muerta or any sealed island!)
	local lockedHit = IslandRegistry.getLockedIslandAt(root.Position) or IslandRegistry.getLockedIslandAt(splashPos)
	if lockedHit then
		Net.get("FishEscaped"):FireClient(player, { reason = "LockedIsland" })
		sendCastError(player, "LockedIsland", lockedHit.message)
		return
	end

	-- Every open harbor/ocean water surface ("ShallowDock", "DeepOcean") is fishable;
	-- Co-op Friendly: any player riding/standing on ANY boat (their own OR a friend's boat, even if their own boat is parked at Harbor!)
	-- or standing physically on Coral Bay / Mythic Zone / Modular Island land can fish out of the harbor seamlessly!
	if character:GetAttribute("DrivingBoat") == true then
		Net.get("FishEscaped"):FireClient(player, { reason = "DrivingBoat" })
		return
	end
	if character:GetAttribute("BoatMoving") == true then
		Net.get("FishEscaped"):FireClient(player, { reason = "BoatMoving" })
		sendCastError(player, "BoatMoving", "Wait for the boat to stop moving before casting!")
		return
	end
	local modIslandSpec = IslandRegistry.ById[zoneId]
	local isOpenModularZone = modIslandSpec ~= nil and modIslandSpec.isFishableZone == true
	if zoneId ~= "CoralBay" and zoneId ~= "MythicZone" and zoneId ~= "ShallowDock" and zoneId ~= "DeepOcean" and zoneId ~= "MessinaStraits" and not isOpenModularZone and not data.zones[zoneId] then
		Net.get("FishEscaped"):FireClient(player, { reason = "ZoneLocked", zoneId = zoneId })
		sendCastError(player, "ZoneLocked", "Unlock this fishing zone first!")
		return
	end
	local onAnyBoat = (character:GetAttribute("OnBoat") == true)
	if isOpenModularZone and not onAnyBoat and not IslandRegistry.isInsideIslandBounds(zoneId, root.Position, 55) then
		Net.get("FishEscaped"):FireClient(player, { reason = "NeedBoat" })
		sendCastError(player, "NeedBoat", string.format("Sail to %s to fish these waters!", modIslandSpec.displayName))
		return
	end
	local function isPhysicallyInsideIsland(islandName: string, boundsName: string, pos: Vector3): boolean
		local isl = workspace:FindFirstChild(islandName)
		local bnd = if isl then isl:FindFirstChild(boundsName, true) else nil
		if bnd and bnd:IsA("BasePart") then
			local rel = bnd.CFrame:PointToObjectSpace(pos)
			local half = bnd.Size * 0.5
			return math.abs(rel.X) <= (half.X + 35) and math.abs(rel.Z) <= (half.Z + 35) and pos.Y >= 2.2
		end
		return false
	end
	if zoneId == "DeepOcean" and not onAnyBoat then
		Net.get("FishEscaped"):FireClient(player, { reason = "NeedBoat" })
		sendCastError(player, "NeedBoat", "Sail out on a Boat (yours or a friend's!) to fish Deep Ocean waters!")
		return
	end
	local isInsideMessinaRegion = root.Position.X >= 1800 and root.Position.X <= 5950 and root.Position.Z >= -5950 and root.Position.Z <= -2700
	if zoneId == "MessinaStraits" and not DataService.isOnMessinaStraits(player) and not onAnyBoat and not isInsideMessinaRegion then
		Net.get("FishEscaped"):FireClient(player, { reason = "NeedBoat" })
		sendCastError(player, "NeedBoat", "Sail across the Charybdis Whirlpools to fish the Straits of Messina!")
		return
	end
	if zoneId == "CoralBay" and not DataService.isOnCoralBay(player) and not onAnyBoat and not isPhysicallyInsideIsland("CoralBayIsland", "CoralBayBounds", root.Position) then
		Net.get("FishEscaped"):FireClient(player, { reason = "NeedBoat" })
		sendCastError(player, "NeedBoat", "Sail on a Boat (yours or a friend's!) to fish at Coral Bay!")
		return
	end
	if zoneId == "MythicZone" and not DataService.isOnMythicZone(player) and not onAnyBoat and not isPhysicallyInsideIsland("MythicZoneIsland", "MythicZoneBounds", root.Position) then
		Net.get("FishEscaped"):FireClient(player, { reason = "NeedBoat" })
		sendCastError(player, "NeedBoat", "Sail on a Boat (yours or a friend's!) to fish in the Mythic Zone!")
		return
	end
	if zoneId == "MythicZone" then
		local mythicLock = Progression.describeLock("Zone", "MythicZone", data.level)
		if mythicLock then
			Net.get("FishEscaped"):FireClient(player, { reason = "LevelLocked" })
			sendCastError(player, "LevelLocked", "Mythic Zone " .. string.lower(mythicLock) .. "!")
			return
		end
	end

	local rodLevel = DataService.getRodLevel(data, data.equippedRod)
	local rodStats = RodsConfig.getRodStats(data.equippedRod, rodLevel)
	local castBait = DataService.getActiveBait(data)
	local baitBiteMult = if castBait then math.clamp(castBait.biteSpeedMult, 0.5, 1.0) else 1.0
	local isFirstCatch = (data.stats.totalCatches == 0)

	local gen = nextGeneration(player)
	local token = HttpService:GenerateGUID(false)
	local weatherSpec = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear"))
	local effBiteMin = math.max(Progression.Wait.BiteDelayFloorMin, rodStats.biteMin * baitBiteMult)
	local effBiteMax = math.max(Progression.Wait.BiteDelayFloorMax, rodStats.biteMax * baitBiteMult)
	local biteDelay = if isFirstCatch then 1.5 else rng:NextNumber(effBiteMin, effBiteMax) * weatherSpec.biteSpeedMult
	local biteWindow = if isFirstCatch then BITE_WINDOW_FIRST_CATCH else BITE_WINDOW_NORMAL

	local state: CastState = {
		phase = "Casting",
		zoneId = zoneId,
		token = token,
		biteStartTime = 0,
		biteWindow = biteWindow,
		isFirstCatch = isFirstCatch,
		waterPoint = splashPos,
		waterPart = waterPart,
		generation = gen,
		hookedRoll = nil,
		tapsRequired = 1,
		tapPower = 1,
		progress = 0,
		pullBackPerSec = 0.14,
		tapGainPct = 0.25,
		lastProgressTick = 0,
		manualStreak = 0,
		lastManualTapAt = 0,
		holdChance = 1.0,
		thrashPeriod = 0,
		thrashDuration = 0,
		thrashMult = 1.0,
		canAutoTap = false,
		autoTapInterval = 0.52,
		extraPearlChance = 0,
		lastTapBroadcast = 0,
		effectiveLuck = 1.0,
		isNight = false,
	}
	states[player] = state

	Net.get("CastAccepted"):FireClient(player, {
		zoneId = zoneId,
		splashPos = splashPos,
		isFirstCatch = isFirstCatch,
		rodId = data.equippedRod,
		rodLevel = rodLevel,
	})
	broadcastFishingFx(player, {
		phase = "Cast",
		splashPos = splashPos,
		rodId = data.equippedRod,
	})

	-- Wait for bite on server, then pre-roll the hooked fish so rarity drives multi-tap struggle & Rod Power!
	-- CaptainRod+ players can filter out unwanted rarities: skipped tiers ripple gently and re-bite quickly without canceling the cast!
	local function scheduleBite(delaySec: number)
		task.delay(delaySec, function()
			local current = states[player]
			if not current or current.generation ~= gen or not player.Parent then
				return
			end
			local liveData = DataService.get(player)
			if not liveData then
				clearState(player)
				return
			end

			local liveLvl = DataService.getRodLevel(liveData, liveData.equippedRod)
			local liveStats = RodsConfig.getRodStats(liveData.equippedRod, liveLvl)
			local weatherSpec = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear"))
			local potLuck, potMutMult, potGiantMult = DataService.getActivePotionModifiers(liveData)
			local activeBait = DataService.getActiveBait(liveData)
			local baitLuck = if activeBait then activeBait.luckBonus else 0
			local baitMutMult = if activeBait then math.max(1.0, activeBait.mutationMultiplier) else 1.0
			local baitPearlBonus = if activeBait then math.max(0, activeBait.pearlChanceBonus) else 0
			local baitHoldBonus = if activeBait then math.max(0, activeBait.holdChanceBonus) else 0
			local baitGiantMult = if activeBait then math.max(1.0, activeBait.giantChanceMult) else 1.0

			local effectiveLuck = liveStats.luck + potLuck + baitLuck + weatherSpec.luckBonus
			local mutMult = math.min(BaitConfig.MaxMutationMultiplier or 4.5, liveStats.mutationMultiplier * potMutMult * baitMutMult)
			local extraPearlChance = liveStats.pearlChanceBonus + baitPearlBonus
			local giantChanceMult = potGiantMult * baitGiantMult
			local valueMult = 1.0
			local legendaryBoost = 1.0

			if current.zoneId == "CoralBay" and coralBonusProvider then
				local char = player.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local pos = if hrp then hrp.Position else current.waterPoint
				local extraLuck, extraValMult = coralBonusProvider(player, pos)
				effectiveLuck += extraLuck
				valueMult = extraValMult
			elseif current.zoneId == "DeepOcean" and deepOceanBonusProvider then
				local extraLuck, extraLegMult, extraValMult = deepOceanBonusProvider(current.waterPoint)
				effectiveLuck += extraLuck
				legendaryBoost = extraLegMult
				valueMult = extraValMult
			elseif current.zoneId == "MessinaStraits" and messinaBonusProvider then
				local extraLuck, extraValMult = messinaBonusProvider(current.waterPoint)
				effectiveLuck += extraLuck
				valueMult = extraValMult
			elseif islandBonusProvider and IslandRegistry.ById[current.zoneId] then
				local extraLuck, extraValMult = islandBonusProvider(current.zoneId, current.waterPoint, current.waterPart)
				effectiveLuck += extraLuck
				valueMult = extraValMult
			end

			local isNight = workspace:GetAttribute("IsNightTide") == true
			local rareBoost = Progression.getBadLuckMultiplier(dryStreakByPlayer[player] or 0)
			local roll = RollService.rollCatch(current.zoneId, effectiveLuck, rng, {
				guaranteedFirstCatch = current.isFirstCatch,
				eventActive = false,
				isNight = isNight,
				mutationChanceMultiplier = mutMult,
				rareBoost = rareBoost,
				legendaryBoost = legendaryBoost,
				allowGiants = true, -- Epic+ Giant size roll applies to Rod catches only
				giantChanceMultiplier = giantChanceMult,
			})
			if valueMult > 1.0 then
				roll.value = math.max(1, math.floor(roll.value * valueMult + 0.5))
			end

			-- Unified Rarity Tier + Min Weight Catch Filter:
			-- Applies STRICTLY while Player Auto-Fishing is ON (manual casts always catch everything; Auto-Rods are NEVER filtered!)
			local playerAutoFish = type(liveData.settings) == "table" and liveData.settings.autoFish == true
			local normFilter = CatchFilter.normalize(liveData.catchFilter)
			local filterActive = CatchFilter.isActive(normFilter)
			if playerAutoFish and filterActive and RodsConfig.canUseCatchFilter(liveData.equippedRod) then
				local idxEntry = if type(liveData.index) == "table" then liveData.index[roll.fishId] else nil
				local isNewIdx = (idxEntry == nil) or ((tonumber(idxEntry.caught) or 0) <= 0)
				local activeBountyId = if type(liveData.bounty) == "table" then liveData.bounty.fishId else nil
				local shouldSkip, skipReason = CatchFilter.evaluateSkip(normFilter, roll, {
					isNewIndex = isNewIdx,
					activeBountyFishId = activeBountyId,
				})
				if shouldSkip then
					lastCastEnd[player] = os.clock()
					Net.get("FilterSkipped"):FireClient(player, {
						rarity = roll.rarity,
						weight = roll.weight,
						minWeight = normFilter.minWeight,
						reason = skipReason or "Rarity",
						splashPos = current.waterPoint,
					})
					local fastBounce = RodsConfig.hasFastSkipBounce(liveData.equippedRod)
					local bounceMin = if fastBounce then 0.55 else 0.85
					local bounceMax = if fastBounce then 1.05 else 1.45
					local skipDelay = math.max(
						if fastBounce then 1.0 else Progression.Wait.CastCooldownSeconds,
						rng:NextNumber(bounceMin, bounceMax) * Progression.Wait.BiteDelayScale
					)
					scheduleBite(skipDelay)
					return
				end
			end

			-- Fair Bait Consumption: consume 1 Bait strictly after the fish bites & passes the Catch Filter!
			if activeBait and not current.isFirstCatch then
				local remQty = math.max(0, math.floor(tonumber(liveData.bait and liveData.bait[activeBait.id]) or 0) - 1)
				if type(liveData.bait) ~= "table" then
					liveData.bait = {}
				end
				if remQty > 0 then
					liveData.bait[activeBait.id] = remQty
				else
					liveData.bait[activeBait.id] = nil
					liveData.equippedBait = nil
					Net.get("UpgradeFeedback"):FireClient(player, {
						category = "BaitEmpty",
						itemId = activeBait.id,
						displayName = string.format("Out of %s! Restock at %s.", activeBait.displayName, activeBait.restockHint),
						silent = true,
					})
				end
				DataService.syncClient(player)
			end

			local giantTier = if roll.sizeTier then SizeTiers.ById[roll.sizeTier] else nil
			local challenge = RodsConfig.getCatchChallenge(roll.rarity, liveData.equippedRod, liveLvl, current.isFirstCatch, giantTier)
			local effectiveHold = math.clamp(challenge.holdChance + baitHoldBonus, 0.15, 0.98)
			local effectiveAutoInterval = RodsConfig.getAutoFishReelInterval(liveData.equippedRod, liveLvl)
			current.phase = "Biting"
			local biteNow = os.clock()
			current.biteStartTime = biteNow
			current.biteWindow = challenge.maxFightSeconds
			current.hookedRoll = roll
			current.tapsRequired = challenge.tapsRequired
			current.tapPower = challenge.tapPower
			current.progress = challenge.startProgress
			current.pullBackPerSec = challenge.pullBackPerSec
			current.tapGainPct = challenge.tapGainPct
			current.lastProgressTick = biteNow
			current.manualStreak = 0
			current.lastManualTapAt = 0
			current.holdChance = effectiveHold
			current.thrashPeriod = challenge.thrashPeriod
			current.thrashDuration = challenge.thrashDuration
			current.thrashMult = challenge.thrashMult
			current.canAutoTap = playerAutoFish
			current.autoTapInterval = effectiveAutoInterval
			current.extraPearlChance = extraPearlChance
			current.effectiveLuck = effectiveLuck
			current.isNight = isNight

			-- Send only rarity + Tug-of-War, Thrash & Hold Chance parameters to client (never leaks exact fish species!)
			Net.get("Bite"):FireClient(player, {
				token = current.token,
				window = current.biteWindow,
				splashPos = current.waterPoint,
				isFirstCatch = current.isFirstCatch,
				rarity = roll.rarity,
				isGiant = roll.sizeTier ~= nil,
				rodLevel = liveLvl,
				tapsRequired = challenge.tapsRequired,
				tapPower = challenge.tapPower,
				effectiveTaps = challenge.effectiveTaps,
				holdChancePct = challenge.holdChancePct,
				streakHoldBonus = challenge.streakHoldBonus,
				startProgress = challenge.startProgress,
				pullBackPerSec = challenge.pullBackPerSec,
				tapGainPct = challenge.tapGainPct,
				maxFightSeconds = challenge.maxFightSeconds,
				thrashPeriod = challenge.thrashPeriod,
				thrashDuration = challenge.thrashDuration,
				thrashMult = challenge.thrashMult,
				canAutoTap = current.canAutoTap,
				autoTapInterval = current.autoTapInterval,
			})
			broadcastFishingFx(player, {
				phase = "Bite",
				splashPos = current.waterPoint,
				rarity = roll.rarity,
				isGiant = roll.sizeTier ~= nil,
				rodId = liveData.equippedRod,
			})

			-- Safety ceiling timeout if a Tug-of-War fight stalls past maxFightSeconds
			task.delay(current.biteWindow + LATENCY_TOLERANCE, function()
				local stillBiting = states[player]
				if stillBiting and stillBiting.generation == gen and stillBiting.phase == "Biting" then
					local wp = stillBiting.waterPoint
					clearState(player)
					broadcastFishingFx(player, { phase = "Escape", reason = "LostTension", splashPos = wp })
					Net.get("FishEscaped"):FireClient(player, { reason = "LostTension", splashPos = wp, rarity = roll.rarity, isGiant = roll.sizeTier ~= nil })
				end
			end)
		end)
	end

	scheduleBite(biteDelay)
end

function FishingService.handleReel(player: Player, token: any, isAutoArg: any?)
	local current = states[player]
	if not current then
		return
	end

	-- Pulling early before a bite cancels cast (only for manual pulls; ignore stray late auto ticks)
	local isAuto = (isAutoArg == true)
	if current.phase ~= "Biting" then
		if not isAuto then
			local wp = current.waterPoint
			clearState(player)
			broadcastFishingFx(player, { phase = "Escape", reason = "TooEarly", splashPos = wp })
			Net.get("FishEscaped"):FireClient(player, { reason = "TooEarly", splashPos = wp })
		end
		return
	end

	if type(token) ~= "string" or token ~= current.token then
		return -- invalid / forged token rejected silently
	end

	-- Separate rate-limit buckets for Manual vs Auto-Fish so simultaneous taps never collide!
	-- Auto-Tap button is retired: server strictly requires Auto-Fish (settings.autoFish == true) for auto-reel ticks.
	if isAuto then
		local liveData = DataService.get(player)
		local liveAutoFish = liveData ~= nil and type(liveData.settings) == "table" and liveData.settings.autoFish == true
		if not liveAutoFish then
			return -- server-authoritative guard: cannot spoof auto-reel when Auto-Fish is OFF
		end
		local liveLvl = DataService.getRodLevel(liveData :: any, (liveData :: any).equippedRod)
		local autoInterval = RodsConfig.getAutoFishReelInterval((liveData :: any).equippedRod, liveLvl)
		if not RateLimiter.allow(player, "ReelAuto", FishingService.getAutoReelMinInterval(autoInterval)) then
			return
		end
	else
		if not RateLimiter.allow(player, "ReelManual", 0.045) then
			return
		end
	end

	local nowT = os.clock()
	local elapsed = nowT - current.biteStartTime
	if elapsed > (current.biteWindow + LATENCY_TOLERANCE) then
		local r = if current.hookedRoll then current.hookedRoll.rarity else "Common"
		local g = if current.hookedRoll then (current.hookedRoll.sizeTier ~= nil) else false
		clearState(player)
		Net.get("FishEscaped"):FireClient(player, { reason = "LostTension", rarity = r, isGiant = g })
		return
	end

	-- Apply exact server-authoritative continuous fish pullback (including Rare+ Thrash Surges!) since last tick!
	local dtTick = math.max(0, nowT - (current.lastProgressTick or nowT))
	current.lastProgressTick = nowT
	local basePullRate = current.pullBackPerSec or 0.14
	local thrashMultNow = RodsConfig.getThrashState(elapsed, current.thrashPeriod, current.thrashDuration, current.thrashMult)
	local effectivePullRate = basePullRate * thrashMultNow
	current.progress = math.max(0, current.progress - dtTick * effectivePullRate)
	if current.progress <= 0.0005 then
		local r = if current.hookedRoll then current.hookedRoll.rarity else "Common"
		local g = if current.hookedRoll then (current.hookedRoll.sizeTier ~= nil) else false
		clearState(player)
		Net.get("FishEscaped"):FireClient(player, { reason = "LostTension", rarity = r, isGiant = g })
		return
	end

	-- Manual steady tapping builds a +20% HOT STREAK surge bonus AND up to +12% Catch Hold Chance!
	local streakActive = false
	if not isAuto then
		if current.lastManualTapAt > 0 and (nowT - current.lastManualTapAt) <= 0.45 then
			current.manualStreak = math.min(20, (current.manualStreak or 0) + 1)
		else
			current.manualStreak = 1
		end
		current.lastManualTapAt = nowT
		streakActive = current.manualStreak >= 4
	end

	-- Auto-reel ticks do not gain manual streak surge (keeps active manual tapping meaningfully stronger!)
	local gain = (current.tapGainPct or 0.20) * (if streakActive then 1.20 elseif isAuto then 0.88 else 1.0)
	current.progress = math.min(1.0, current.progress + gain)

	if current.progress < 0.985 then
		-- Sync authoritative Tug-of-War progress back to client!
		Net.get("ReelProgress"):FireClient(player, {
			token = current.token,
			progress = current.progress,
			pullBackPerSec = basePullRate,
			tapGainPct = current.tapGainPct,
			streakActive = streakActive,
			manualStreak = current.manualStreak,
		})
		if (nowT - current.lastTapBroadcast) >= 0.14 then
			current.lastTapBroadcast = nowT
			broadcastFishingFx(player, {
				phase = "ReelTap",
				progressFrac = math.clamp(current.progress, 0, 1),
			})
		end
		return
	end

	-- Server-authoritative Catch Hold Chance Roll (Lv.5 MAX rods guarantee 100% Hold — zero RNG line snaps!)
	local roll = current.hookedRoll
	local splashPos = current.waterPoint
	local isFirstCatch = current.isFirstCatch
	local extraPearlChance = current.extraPearlChance
	local streakBonus = if not isAuto then RodsConfig.getStreakHoldBonus(current.manualStreak) else 0
	local liveProfile = DataService.get(player)
	local liveRodLevel = if liveProfile then DataService.getRodLevel(liveProfile, liveProfile.equippedRod) else 1
	local isMaxedRod = (liveRodLevel >= RodsConfig.MaxUpgradeLevel)
	local effectiveHold = if (isFirstCatch or isMaxedRod)
		then 1.0
		else math.clamp((current.holdChance or 0.92) + streakBonus, 0.15, 1.0)
	local wp = current.waterPoint
	clearState(player, true)

	if not isFirstCatch and effectiveHold < 0.999 and rng:NextNumber() > effectiveHold then
		broadcastFishingFx(player, { phase = "Escape", reason = "LineSnapped", splashPos = wp })
		Net.get("FishEscaped"):FireClient(player, {
			reason = "LineSnapped",
			splashPos = wp,
			rarity = if roll then roll.rarity else "Rare",
			isGiant = if roll then (roll.sizeTier ~= nil) else false,
			holdChancePct = math.floor(effectiveHold * 100 + 0.5),
		})
		return
	end

	local data = DataService.get(player)
	if not data or not roll then
		return
	end

	-- Post-hook safety gate: ONLY applies when Auto-Fishing is strictly ON (manual catches are NEVER filter-skipped!)
	local autoFishNow = type(data.settings) == "table" and data.settings.autoFish == true
	if autoFishNow and RodsConfig.canUseCatchFilter(data.equippedRod) then
		local normFilter = CatchFilter.normalize(data.catchFilter)
		if CatchFilter.isActive(normFilter) then
			local idxEntry = if type(data.index) == "table" then data.index[roll.fishId] else nil
			local isNewIdx = (idxEntry == nil) or ((tonumber(idxEntry.caught) or 0) <= 0)
			local activeBountyId = if type(data.bounty) == "table" then data.bounty.fishId else nil
			local shouldSkip, skipReason = CatchFilter.evaluateSkip(normFilter, roll, {
				isNewIndex = isNewIdx,
				activeBountyFishId = activeBountyId,
			})
			if shouldSkip then
				broadcastFishingFx(player, { phase = "End" })
				Net.get("FilterSkipped"):FireClient(player, {
					rarity = roll.rarity,
					weight = roll.weight,
					minWeight = normFilter.minWeight,
					reason = skipReason or "Rarity",
					splashPos = splashPos,
					endedBite = true,
				})
				return
			end
		end
	end

	local added, _, isNewIndex, leveledUp = InventoryService.addCatch(player, roll, "Rod")
	if not added then
		broadcastFishingFx(player, { phase = "End" })
		Net.get("FishEscaped"):FireClient(player, { reason = "BagFull" })
		return
	end

	-- Bad-luck protection streak: reset on Rare+, otherwise increment
	if RarityConfig.RareOrBetter[roll.rarity] then
		dryStreakByPlayer[player] = 0
	else
		dryStreakByPlayer[player] = (dryStreakByPlayer[player] or 0) + 1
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

	local catchProb = CatchRates.getCombinedCatchChance(
		roll.fishId,
		current.zoneId,
		current.effectiveLuck or 1.0,
		current.isNight == true,
		roll.mutation,
		roll.sizeTier
	)
	local catchOdds = CatchRates.formatOdds(catchProb, false)

	Net.get("CatchResult"):FireClient(player, {
		fishId = roll.fishId,
		displayName = roll.displayName,
		rarity = roll.rarity,
		mutation = roll.mutation,
		mutations = roll.mutations,
		weight = roll.weight,
		value = roll.value,
		sizeTier = roll.sizeTier,
		catchProb = catchProb,
		catchOdds = catchOdds,
		isFirstCatch = isFirstCatch,
		isNewIndex = isNewIndex,
		leveledUp = leveledUp,
		splashPos = splashPos,
		rodId = data.equippedRod,
		source = "Rod",
	})
	broadcastFishingFx(player, {
		phase = "Catch",
		splashPos = splashPos,
		fishId = roll.fishId,
		displayName = roll.displayName,
		rarity = roll.rarity,
		mutation = roll.mutation,
		weight = roll.weight,
		sizeTier = roll.sizeTier,
		rodId = data.equippedRod,
	})

	-- Server-wide announcement for Legendary/Mythic, Giants, AND rare wild sea-only Mutations (Rainbow, Glitched, or Mutated Epic+)!
	local tier = RarityConfig.Tiers[roll.rarity]
	local isRareWildMutation = (roll.mutation == "Rainbow" or roll.mutation == "Glitched")
		or (roll.mutation ~= nil and (roll.rarity == "Epic" or roll.rarity == "Legendary" or roll.rarity == "Mythic"))
	if (tier and tier.announceServer) or roll.sizeTier or isRareWildMutation then
		Net.get("RareAnnouncement"):FireAllClients({
			playerName = player.DisplayName,
			fishName = roll.displayName,
			rarity = roll.rarity,
			mutation = roll.mutation,
			weight = roll.weight,
			value = roll.value,
			sizeTier = roll.sizeTier,
			catchOdds = catchOdds,
		})
	end
end

function FishingService.Init()
	WaterCheck.registerInlandWaterParts()

	Net.get("Cast").OnServerEvent:Connect(function(player, aimedPos)
		FishingService.handleCast(player, aimedPos)
	end)

	Net.get("Reel").OnServerEvent:Connect(function(player, token, isAuto)
		FishingService.handleReel(player, token, isAuto)
	end)

	RodToolService.onUnequipRod(function(player)
		FishingService.cancelCast(player, "UnequippedRod")
	end)

	PlotService.onTeleportHome(function(player)
		if states[player] ~= nil then
			clearState(player)
			Net.get("FishEscaped"):FireClient(player, { reason = "Teleported" })
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		if states[player] ~= nil then
			broadcastFishingFx(player, { phase = "End" })
		end
		states[player] = nil
		generationByPlayer[player] = nil
		lastCastEnd[player] = nil
		dryStreakByPlayer[player] = nil
	end)
end

function FishingService.Start()
	-- Lightweight server Tug-of-War tension monitor: escapes hooked fish cleanly if progress drains to 0%!
	task.spawn(function()
		while true do
			task.wait(0.15)
			local nowT = os.clock()
			for player, st in pairs(states) do
				local char = player.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if char and hum and hrp then
					if char:GetAttribute("DrivingBoat") == true or hum.SeatPart ~= nil then
						clearState(player)
						Net.get("FishEscaped"):FireClient(player, { reason = "DrivingBoat" })
						continue
					elseif WaterCheck.isStandingAboveBoatDeck(hrp.Position) then
						clearState(player)
						Net.get("FishEscaped"):FireClient(player, { reason = "BoatRoofBlocked" })
						continue
					elseif char:GetAttribute("OnBoat") == true and WaterCheck.hasBoatOverheadShelter(hrp.Position, char) then
						clearState(player)
						Net.get("FishEscaped"):FireClient(player, { reason = "CastBlocked" })
						continue
					end
				end
				if st.phase == "Biting" and st.lastProgressTick then
					local dt = math.max(0, nowT - st.lastProgressTick)
					local elapsedNow = math.max(0, nowT - (st.biteStartTime or nowT))
					local tMult = RodsConfig.getThrashState(elapsedNow, st.thrashPeriod, st.thrashDuration, st.thrashMult)
					local proj = st.progress - dt * (st.pullBackPerSec or 0.14) * tMult
					if proj <= 0.0005 then
						local r = if st.hookedRoll then st.hookedRoll.rarity else "Common"
						local g = if st.hookedRoll then (st.hookedRoll.sizeTier ~= nil) else false
						local wp = st.waterPoint
						clearState(player)
						broadcastFishingFx(player, { phase = "Escape", reason = "LostTension", splashPos = wp })
						Net.get("FishEscaped"):FireClient(player, { reason = "LostTension", splashPos = wp, rarity = r, isGiant = g })
					end
				end
			end
		end
	end)
end

return FishingService
