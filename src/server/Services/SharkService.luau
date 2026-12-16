--!strict

-- Server-authoritative Shark Water & Anti-Exploit Island Gate (Coral Bay Expansion Plan §5, §6, §11.1, §12):
-- 1. First swim into SharkZone -> playful warning bump back onto plot dock (NO death).
-- 2. Later swims -> 1.5s warning fin + cartoon chomp + safe respawn on own plot (NO money/fish loss) + "FISH FOOD!" badge.
-- 3. Disables jumping while wading in SharkZone and bounces players who teleport to Coral Bay without sailing.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local ZonesConfig = require(Shared.Config.Zones)
local SharkNavigation = require(Shared.Util.SharkNavigation)

local SharkService = {}

local sharkZones: { BasePart } = {}
local coralBounds: { BasePart } = {}
local mythicBounds: { BasePart } = {}
local islandZoneBounds: { BasePart } = {}
local eating: { [Player]: boolean } = {}
local whirlpooling: { [Player]: boolean } = {}
local slowedInWater: { [Player]: boolean } = {}
local lastTeleportWarn: { [Player]: number } = {}

local function refreshTagged(tag: string, targetList: { BasePart })
	table.clear(targetList)
	for _, inst in ipairs(CollectionService:GetTagged(tag)) do
		if inst:IsA("BasePart") then
			table.insert(targetList, inst)
		end
	end
end

function SharkService.isPointInBox(cf: CFrame, size: Vector3, pos: Vector3): boolean
	local localPos = cf:PointToObjectSpace(pos)
	local half = size * 0.5
	return math.abs(localPos.X) <= half.X
		and math.abs(localPos.Y) <= half.Y
		and math.abs(localPos.Z) <= half.Z
end

-- Safe Harbor shallow water basin surrounding the 8 player plots & Harbor Boulevard
function SharkService.isInSafeHarborBasin(position: Vector3): boolean
	return position.X >= -442 and position.X <= 175 and position.Z >= -93 and position.Z <= 93
end

-- Pure, unit-testable Messina Straits water hazard check:
-- True ONLY when wading/swimming in open Messina trench/channel water (NEVER on a Boat, NEVER on land/beaches/piers/inland lakes!).
function SharkService.isInMessinaWater(position: Vector3, onBoat: boolean, onSolidLand: boolean): boolean
	if onBoat or onSolidLand then
		return false
	end
	if position.Y >= 2.4 then
		return false
	end
	if SharkNavigation.isInSafeIslandWater(position) or SharkNavigation.isPointInInlandWater(position) then
		return false
	end
	return SharkService.isInMessinaZoneBounds(position)
end

-- Zero-gap open-water SharkZone check: covers all open ocean waters OUTSIDE Safe Harbor, Coral Bay, Mythic Zone,
-- Messina Straits, AND every modular island's landmasses, beaches, harbors, calm lagoons, and inland pools/springs!
function SharkService.isInSharkZone(position: Vector3): boolean
	if SharkService.isInCoralBayBounds(position)
		or SharkService.isInMythicZoneBounds(position)
		or SharkService.isInMessinaZoneBounds(position)
		or SharkNavigation.isInSafeIslandWater(position)
		or SharkNavigation.isPointInInlandWater(position)
	then
		return false
	end
	for _, zone in ipairs(sharkZones) do
		if zone.Parent and SharkService.isPointInBox(zone.CFrame, zone.Size, position) then
			return true
		end
	end
	if position.Y >= -10 and position.Y <= 22 and not SharkService.isInSafeHarborBasin(position) then
		return true
	end
	return false
end

function SharkService.isInCoralBayBounds(position: Vector3): boolean
	for _, box in ipairs(coralBounds) do
		if box.Parent and SharkService.isPointInBox(box.CFrame, box.Size, position) then
			return true
		end
	end
	return false
end

function SharkService.isInMythicZoneBounds(position: Vector3): boolean
	if #mythicBounds == 0 then
		refreshTagged("MythicZoneBounds", mythicBounds)
	end
	for _, box in ipairs(mythicBounds) do
		if box.Parent and SharkService.isPointInBox(box.CFrame, box.Size, position) then
			return true
		end
	end
	return false
end

function SharkService.isInMessinaZoneBounds(position: Vector3): boolean
	for _, box in ipairs(islandZoneBounds) do
		if box.Parent and box:GetAttribute("ZoneId") == "MessinaStraits" and SharkService.isPointInBox(box.CFrame, box.Size, position) then
			return true
		end
	end
	local c = ZonesConfig.MessinaStraits.Center
	return math.abs(position.X - c.X) <= (ZonesConfig.MessinaStraits.BasinHalfX or 950)
		and math.abs(position.Z - c.Z) <= (ZonesConfig.MessinaStraits.BasinHalfZ or 950)
end

-- Pure, unit-testable Poseidon Zone (MythicZone) water hazard check:
-- True ONLY when dropped into Sanctuary water (NOT on a Boat, NOT standing on solid Temple Decks/Pier!)
function SharkService.isInMythicZoneWater(position: Vector3, onBoat: boolean, onSolidLand: boolean): boolean
	if onBoat or onSolidLand then
		return false
	end
	if position.Y >= 2.6 then
		return false
	end
	return SharkService.isInMythicZoneBounds(position)
end

local function isOnBoat(character: Model): boolean
	if character:GetAttribute("OnBoat") == true then
		return true
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then
		local boatsFolder = workspace:FindFirstChild("PlayerBoats")
		if boatsFolder and hum.SeatPart:IsDescendantOf(boatsFolder) then
			return true
		end
	end
	return false
end

-- Reusable RaycastParams for server ground/shallow-seabed check (zero GC churn)
local landRayParams = RaycastParams.new()
landRayParams.FilterType = Enum.RaycastFilterType.Exclude
landRayParams.IgnoreWater = true

-- Bulletproof solid-land & shallow-shore guard:
-- Sharks can NEVER bite a player standing on solid land, plazas, piers, Terrain beaches, sloped rocks, or wading in shallow island shoals,
-- while airborne jumps/falls over deep open water can NEVER falsely count as solid land or cancel a shark bite!
local function isStandingOnSolidLand(character: Model, root: BasePart, hum: Humanoid?): boolean
	-- High grounded elevation (plazas/docks/beaches/hills)
	if root.Position.Y >= 3.2 and (not hum or hum.FloorMaterial ~= Enum.Material.Air) then
		return true
	end
	-- Standing directly on any non-water FloorMaterial above sea surface
	if hum and hum.FloorMaterial ~= Enum.Material.Air and hum.FloorMaterial ~= Enum.Material.Water and root.Position.Y >= 1.8 then
		return true
	end
	landRayParams.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -5.2, 0), landRayParams)
	if hit then
		local inst = hit.Instance
		if inst:IsA("Terrain") then
			if hit.Material ~= Enum.Material.Water and hit.Material ~= Enum.Material.Air and hit.Position.Y >= -2.2 then
				return true
			end
		elseif inst:IsA("BasePart") and inst.CanCollide and inst.Transparency < 0.95 then
			-- Ignore deep WaterSafetyFloor (Y = -5.5) while catching every real pier, beach ramp, sandbank, and shallow island shelf!
			if not string.find(inst.Name, "WaterSafetyFloor", 1, true) and hit.Position.Y >= -2.0 then
				return true
			end
		end
	end
	return false
end

local function setWaterImpairment(player: Player, hum: Humanoid, impaired: boolean)
	local char = player.Character
	if impaired then
		if not slowedInWater[player] then
			slowedInWater[player] = true
			if char then
				char:SetAttribute("InSharkWater", true)
			end
			hum.WalkSpeed = 9
			hum.JumpPower = 0
			hum.JumpHeight = 0
		end
	else
		if slowedInWater[player] then
			slowedInWater[player] = nil
			if char then
				char:SetAttribute("InSharkWater", false)
			end
			hum.WalkSpeed = 16
			hum.JumpPower = 50
			hum.JumpHeight = 7.2
		end
	end
end

local function triggerMythicWhirlpool(player: Player, character: Model, root: BasePart, hum: Humanoid)
	if whirlpooling[player] then
		return
	end
	whirlpooling[player] = true

	-- Cancel any active cast / auto-fishing cleanly before the whirlpool pulls the player under
	Net.get("FishEscaped"):FireClient(player, { reason = "Teleported" })

	local vortexCenter = Vector3.new(root.Position.X, 0.55, root.Position.Z)
	local duration = 1.55

	hum.WalkSpeed = 0
	hum.JumpPower = 0
	hum.JumpHeight = 0
	hum.AutoRotate = false
	hum:ChangeState(Enum.HumanoidStateType.Physics)
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero

	-- Broadcast dramatic Poseidon's Abyss Whirlpool VFX to everyone nearby!
	Net.get("MythicWhirlpool"):FireAllClients({
		userId = player.UserId,
		pos = vortexCenter,
		duration = duration,
	})

	local startAt = os.clock()
	local spinAngle = 0
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(dt)
		local elapsed = os.clock() - startAt
		if not player.Parent or not character.Parent or not root.Parent or hum.Health <= 0 then
			if conn then
				conn:Disconnect()
				conn = nil
			end
			if root.Parent then
				root.Anchored = false
			end
			task.delay(1.0, function()
				whirlpooling[player] = nil
			end)
			return
		end

		local alpha = math.clamp(elapsed / duration, 0, 1)
		-- Exponential tightening spiral + accelerating spin + sinking pull into Poseidon's abyss!
		local radius = 3.1 * ((1 - alpha) ^ 1.35)
		local angSpeed = math.rad(240 + alpha * 760)
		spinAngle += angSpeed * dt
		local sinkY = 0.65 - (alpha ^ 1.6) * 7.2
		local orbitPos = Vector3.new(
			vortexCenter.X + math.cos(spinAngle) * radius,
			sinkY,
			vortexCenter.Z + math.sin(spinAngle) * radius
		)
		local tilt = math.rad(16 + alpha * 44)
		root.CFrame = CFrame.new(orbitPos) * CFrame.Angles(tilt * math.cos(spinAngle), -spinAngle * 1.4, tilt * math.sin(spinAngle))

		if elapsed >= duration then
			if conn then
				conn:Disconnect()
				conn = nil
			end
			root.Anchored = false
			-- Clear MythicZone flag so respawn returns cleanly to Harbor Plot without anti-teleport bounce!
			DataService.setOnMythicZone(player, false)
			hum.Health = 0
			task.delay(1.2, function()
				whirlpooling[player] = nil
			end)
		end
	end)
end

local function triggerSharkEncounter(player: Player, character: Model, root: BasePart, species: string?)
	local data = DataService.get(player)
	if not data then
		return
	end

	local sharkSpecies = species or "GreatWhite"
	eating[player] = true
	local isFirstBump = (data.sharkWarned ~= true)

	-- 1. Warning: circling fin + "Shark nearby!" cue
	Net.get("SharkWarning"):FireClient(player, {
		pos = root.Position,
		isFirstBump = isFirstBump,
		species = sharkSpecies,
	})

	task.delay(if isFirstBump then 1.0 else 1.5, function()
		if not player.Parent then
			eating[player] = nil
			return
		end

		local latestChar = player.Character
		local latestRoot = if latestChar then latestChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local latestHum = if latestChar then latestChar:FindFirstChildOfClass("Humanoid") else nil

		-- If player managed to climb back onto safe land/boat/shore or slipped behind an island during warning, cancel cleanly!
		local stillInHazard = false
		if latestChar and latestRoot then
			local onBoatNow = isOnBoat(latestChar)
			local onLandNow = isStandingOnSolidLand(latestChar, latestRoot, latestHum)
			local inZoneNow = if sharkSpecies == "MessinaHammerhead"
				then SharkService.isInMessinaWater(latestRoot.Position, onBoatNow, onLandNow)
				else (not onBoatNow and not onLandNow and SharkService.isInSharkZone(latestRoot.Position))
			if inZoneNow and SharkNavigation.findClearAttackOrigin(latestRoot.Position, nil, 24, { latestChar }) ~= nil then
				stillInHazard = true
			end
		end
		if not latestChar or not latestRoot or not stillInHazard then
			if latestHum then
				setWaterImpairment(player, latestHum, false)
			end
			eating[player] = nil
			return
		end

		if isFirstBump then
			-- Teach first, then threaten: playful bump back onto dock with NO death
			data.sharkWarned = true
			DataService.syncClient(player)
			Net.get("SharkBump"):FireClient(player, { pos = latestRoot.Position, species = sharkSpecies })
			if latestHum then
				setWaterImpairment(player, latestHum, false)
			end
			PlotService.teleportToPlot(player)
		else
			-- Cartoon chomp + safe respawn on player's own plot (zero coin/item loss!)
			data.sharkDeaths += 1
			Net.get("SharkChomp"):FireClient(player, {
				pos = latestRoot.Position,
				deathCount = data.sharkDeaths,
				species = sharkSpecies,
			})
			task.wait(0.55)
			if player.Parent then
				if latestHum then
					setWaterImpairment(player, latestHum, false)
				end
				PlotService.teleportToPlot(player)
				DataService.awardBadge(player, "FishFood")
			end
		end

		task.delay(0.8, function()
			eating[player] = nil
		end)
	end)
end

function SharkService.Init()
	refreshTagged("SharkZone", sharkZones)
	refreshTagged("CoralBayBounds", coralBounds)

	CollectionService:GetInstanceAddedSignal("SharkZone"):Connect(function()
		refreshTagged("SharkZone", sharkZones)
	end)
	CollectionService:GetInstanceRemovedSignal("SharkZone"):Connect(function()
		refreshTagged("SharkZone", sharkZones)
	end)
	CollectionService:GetInstanceAddedSignal("CoralBayBounds"):Connect(function()
		refreshTagged("CoralBayBounds", coralBounds)
	end)
	CollectionService:GetInstanceRemovedSignal("CoralBayBounds"):Connect(function()
		refreshTagged("CoralBayBounds", coralBounds)
	end)
	refreshTagged("MythicZoneBounds", mythicBounds)
	CollectionService:GetInstanceAddedSignal("MythicZoneBounds"):Connect(function()
		refreshTagged("MythicZoneBounds", mythicBounds)
	end)
	CollectionService:GetInstanceRemovedSignal("MythicZoneBounds"):Connect(function()
		refreshTagged("MythicZoneBounds", mythicBounds)
	end)
	refreshTagged("IslandZoneBounds", islandZoneBounds)
	CollectionService:GetInstanceAddedSignal("IslandZoneBounds"):Connect(function()
		refreshTagged("IslandZoneBounds", islandZoneBounds)
	end)
	CollectionService:GetInstanceRemovedSignal("IslandZoneBounds"):Connect(function()
		refreshTagged("IslandZoneBounds", islandZoneBounds)
	end)

	Players.PlayerRemoving:Connect(function(player)
		eating[player] = nil
		whirlpooling[player] = nil
		slowedInWater[player] = nil
		lastTeleportWarn[player] = nil
	end)
end

function SharkService.Start()
	local accum = 0
	RunService.Heartbeat:Connect(function(dt)
		accum += dt
		if accum < 0.15 then
			return
		end
		accum = 0

		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			if not character then
				continue
			end
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = character:FindFirstChildOfClass("Humanoid")
			if not root or not hum or hum.Health <= 0 then
				continue
			end

			local onBoat = isOnBoat(character)

			-- Anti-exploit check: players on Coral Bay or Mythic Zone must have arrived validly by boat
			if not onBoat and not DataService.isOnCoralBay(player) and SharkService.isInCoralBayBounds(root.Position) then
				local now = os.clock()
				if (now - (lastTeleportWarn[player] or 0)) > 2 then
					lastTeleportWarn[player] = now
					warn("[SharkService] Bounced unauthorized Coral Bay entry for " .. player.Name)
					Net.get("FishEscaped"):FireClient(player, { reason = "NeedBoat" })
				end
				PlotService.teleportToPlot(player)
				continue
			end
			-- Poseidon Zone (MythicZone) Whirlpool Auto-Kill Hazard (runs BEFORE dry-land bounce so ANY drop into Poseidon water triggers whirlpool!)
			if not whirlpooling[player] and not hum.Sit then
				local onLand = isStandingOnSolidLand(character, root, hum)
				local nearBoatBoard = (Vector3.new(root.Position.X - 190, 0, root.Position.Z - 688)).Magnitude <= 9.0
				if not nearBoatBoard and SharkService.isInMythicZoneWater(root.Position, onBoat, onLand) then
					triggerMythicWhirlpool(player, character, root, hum)
					continue
				end
			end

			if not onBoat and not DataService.isOnMythicZone(player) and SharkService.isInMythicZoneBounds(root.Position) then
				local now = os.clock()
				if (now - (lastTeleportWarn[player] or 0)) > 2 then
					lastTeleportWarn[player] = now
					warn("[SharkService] Bounced unauthorized Mythic Zone entry for " .. player.Name)
					Net.get("FishEscaped"):FireClient(player, { reason = "NeedBoat" })
				end
				PlotService.teleportToPlot(player)
				continue
			end

			-- Shark Zone check (Regional predator: GreatWhite / MessinaHammerhead / TigerShark / BullShark / AbyssalMako)
			-- Strictly ONLY in open deep water with an unobstructed approach path (NEVER through islands, beaches, or lagoons!)
			local onSolidLand = isStandingOnSolidLand(character, root, hum)
			local inMessinaHazard = not onBoat and not onSolidLand and SharkService.isInMessinaWater(root.Position, onBoat, onSolidLand)
			local inOpenHazard = not onBoat and not onSolidLand and SharkService.isInSharkZone(root.Position)
			if inMessinaHazard or inOpenHazard then
				-- Require an unobstructed open-water approach so sharks NEVER bite through islands, coves, or cliffs!
				if SharkNavigation.findClearAttackOrigin(root.Position, nil, 24, { character }) ~= nil then
					setWaterImpairment(player, hum, true)
					if not eating[player] then
						local regionalSpecies = if inMessinaHazard
							then "MessinaHammerhead"
							else SharkNavigation.resolveSharkSpecies(root.Position)
						triggerSharkEncounter(player, character, root, regionalSpecies)
					end
				else
					setWaterImpairment(player, hum, false)
				end
			else
				setWaterImpairment(player, hum, false)
			end
		end
	end)
end

return SharkService
