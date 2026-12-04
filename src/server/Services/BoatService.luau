--!strict

-- Server-authoritative Boat Spawning, Seating, Auto-Sail Waypoints, and Passenger Protection.
-- Server owns boat CFrame, OnBoat attribute, and Coral Bay arrival state (exploit-proof & mobile-friendly).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local BoatsConfig = require(Shared.Config.Boats)
local BoatBuilder = require(Shared.Util.BoatBuilder)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local ShopService = require(script.Parent.ShopService)
local CoralBayService = require(script.Parent.CoralBayService)

type BoatRecord = {
	owner: Player,
	plotId: number,
	boatId: string,
	model: Model,
	driverSeat: VehicleSeat,
	allSeats: { BasePart },
	location: "Home" | "CoralBay" | "MythicZone" | "Sailing" | "Exploring",
	anchored: boolean,
	sailToken: number,
}

local BoatService = {}

local boatsFolder: Folder
local boatByOwner: { [Player]: BoatRecord } = {}
local boatByRider: { [Player]: BoatRecord } = {}

local WATER_Y = 0.85

local function getBerthCFrame(plotId: number): CFrame
	local plot = PlotService.getPlotById(plotId)
	if plot then
		local berth = plot:FindFirstChild("BoatBerth", true)
		if berth and berth:IsA("BasePart") then
			return CFrame.new(berth.Position.X, WATER_Y, berth.Position.Z) * (berth.CFrame - berth.CFrame.Position)
		end
	end
	return CFrame.new(-48, WATER_Y, 64) * CFrame.Angles(0, math.pi, 0)
end

local function getIslandParkingCFrame(plotId: number): CFrame
	local island = workspace:FindFirstChild("CoralBayIsland")
	local dock = if island then island:FindFirstChild("IslandBoatParking", true) else nil
	local basePos = if dock and dock:IsA("BasePart") then dock.Position else Vector3.new(-150, WATER_Y, 616)
	-- Spread up to 8 boats neatly along the landing dock front edge without stacking
	local slotOffsetX = ((plotId - 4.5) * 11.5)
	return CFrame.new(basePos.X + slotOffsetX, WATER_Y, basePos.Z)
end

local function isNearCoralBayDock(pos: Vector3): boolean
	local island = workspace:FindFirstChild("CoralBayIsland")
	local dock = if island then island:FindFirstChild("IslandBoatParking", true) else nil
	if dock and dock:IsA("BasePart") then
		return math.abs(pos.X - dock.Position.X) <= 135 and math.abs(pos.Z - (dock.Position.Z + 40)) <= 95
	end
	return pos.Z >= 580 and pos.X < 30
end

local function getMythicParkingCFrame(plotId: number): CFrame
	local island = workspace:FindFirstChild("MythicZoneIsland")
	local dock = if island then island:FindFirstChild("MythicBoatParking", true) else nil
	local basePos = if dock and dock:IsA("BasePart") then dock.Position else Vector3.new(190, WATER_Y, 696)
	local slotOffsetX = ((plotId - 4.5) * 11.5)
	return CFrame.new(basePos.X + slotOffsetX, WATER_Y, basePos.Z)
end

local function isNearMythicZoneDock(pos: Vector3): boolean
	local island = workspace:FindFirstChild("MythicZoneIsland")
	local dock = if island then island:FindFirstChild("MythicBoatParking", true) else nil
	if dock and dock:IsA("BasePart") then
		return math.abs(pos.X - dock.Position.X) <= 115 and math.abs(pos.Z - (dock.Position.Z + 45)) <= 100
	end
	return pos.X >= 75 and pos.Z >= 650
end

local function syncRiderUI(player: Player, rec: BoatRecord?, isSeated: boolean)
	if not player.Parent then
		return
	end
	if not isSeated or not rec then
		Net.get("BoatStateSync"):FireClient(player, { seated = false })
		return
	end
	local boatInfo = BoatsConfig.ById[rec.boatId]
	Net.get("BoatStateSync"):FireClient(player, {
		seated = true,
		isDriver = (rec.owner == player),
		boatId = rec.boatId,
		boatName = if boatInfo then boatInfo.displayName else rec.boatId,
		location = rec.location,
		anchored = rec.anchored,
	})
end

local function getSeatedPlayers(rec: BoatRecord): { Player }
	local riders = {}
	for _, seat in ipairs(rec.allSeats) do
		local occ = seat.Occupant
		if occ and occ.Parent then
			local p = Players:GetPlayerFromCharacter(occ.Parent)
			if p then
				table.insert(riders, p)
			end
		end
	end
	return riders
end

local function unseatAll(rec: BoatRecord)
	for _, seat in ipairs(rec.allSeats) do
		local occ = seat.Occupant
		if occ then
			occ.Sit = false
			if occ.Parent then
				occ.Parent:SetAttribute("OnBoat", false)
				local p = Players:GetPlayerFromCharacter(occ.Parent)
				if p then
					boatByRider[p] = nil
					syncRiderUI(p, nil, false)
				end
			end
		end
	end
end

local function destroyBoat(owner: Player)
	local rec = boatByOwner[owner]
	if not rec then
		return
	end
	rec.sailToken += 1
	unseatAll(rec)
	if rec.model.Parent then
		rec.model:Destroy()
	end
	boatByOwner[owner] = nil
end

local function countIslandVisitors(): number
	local count = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if DataService.isOnCoralBay(p) then
			count += 1
		end
	end
	return count
end

function BoatService.spawnBoatForPlayer(owner: Player, boatId: string, isFirstPurchase: boolean?)
	local plotId = PlotService.getPlotId(owner)
	if not plotId then
		return
	end

	destroyBoat(owner)

	local berthCF = getBerthCFrame(plotId)
	local model = BoatBuilder.build(boatId, berthCF)
	model.Name = "Boat_" .. tostring(owner.UserId)
	model:SetAttribute("OwnerUserId", owner.UserId)
	model:SetAttribute("BoatId", boatId)
	model.Parent = boatsFolder

	local driverSeat = model:FindFirstChild("DriverSeat") :: VehicleSeat
	local allSeats: { BasePart } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Seat") or d:IsA("VehicleSeat") then
			table.insert(allSeats, d)
		end
	end

	local rec: BoatRecord = {
		owner = owner,
		plotId = plotId,
		boatId = boatId,
		model = model,
		driverSeat = driverSeat,
		allSeats = allSeats,
		location = "Home",
		anchored = false,
		sailToken = 0,
	}
	boatByOwner[owner] = rec

	-- Track server-only OnBoat attribute on every seat (driver + friend passengers)
	for _, seat in ipairs(allSeats) do
		local currentOccupantPlayer: Player? = nil
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local occ = seat.Occupant
			if occ and occ.Parent then
				local p = Players:GetPlayerFromCharacter(occ.Parent)
				if p then
					-- Non-owners cannot hijack the driver seat; only owner drives
					if seat == driverSeat and p ~= owner then
						occ.Sit = false
						return
					end
					currentOccupantPlayer = p
					boatByRider[p] = rec
					occ.Parent:SetAttribute("OnBoat", true)
					syncRiderUI(p, rec, true)
				end
			else
				if currentOccupantPlayer then
					local prev = currentOccupantPlayer
					currentOccupantPlayer = nil
					if boatByRider[prev] == rec then
						boatByRider[prev] = nil
					end
					if prev.Character then
						prev.Character:SetAttribute("OnBoat", false)
					end
					syncRiderUI(prev, nil, false)
				end
			end
		end)
	end

	-- Wire BoardBoatPrompt on the boat
	local prompt = model.PrimaryPart and model.PrimaryPart:FindFirstChild("BoardBoatPrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(triggerPlayer)
			BoatService.boardBoat(triggerPlayer, rec)
		end)
	end

	-- Celebratory boat drop feedback (splash + horn + arrow)
	Net.get("BoatDropped"):FireClient(owner, {
		boatId = boatId,
		berthPos = berthCF.Position,
		isFirstPurchase = isFirstPurchase == true,
	})
end

function BoatService.boardBoat(player: Player, targetRec: BoatRecord?)
	local rec = targetRec or boatByOwner[player]
	if not rec or not rec.model.Parent then
		return
	end
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hum or not hrp or hum.Health <= 0 then
		return
	end

	local primary = rec.model.PrimaryPart
	if not primary or (hrp.Position - primary.Position).Magnitude > 26 then
		Net.get("ActionError"):FireClient(player, { code = "TooFarBoat", message = "Walk closer to your Boat to board!" })
		return
	end

	if player == rec.owner then
		if rec.driverSeat.Occupant == nil then
			rec.driverSeat:Sit(hum)
		end
	else
		-- Friend / visitor takes first open passenger seat
		for _, seat in ipairs(rec.allSeats) do
			if seat ~= rec.driverSeat and seat.Occupant == nil then
				seat:Sit(hum)
				return
			end
		end
	end
end

local function buildRoute(plotId: number, destination: "CoralBay" | "Home"): { Vector3 }
	local berthPos = getBerthCFrame(plotId).Position
	local islandPos = getIslandParkingCFrame(plotId).Position

	local pts: { Vector3 } = {}
	if plotId >= 5 then
		-- Row 2 (South side): smooth scenic deep-ocean voyage across the Buoy Channel to distant Coral Bay!
		local midZ = (berthPos.Z + islandPos.Z) * 0.5
		pts = {
			berthPos,
			Vector3.new(berthPos.X, WATER_Y, 130),
			Vector3.new(-150, WATER_Y, midZ),
			Vector3.new(islandPos.X, WATER_Y, islandPos.Z - 40),
			islandPos,
		}
	else
		-- Row 1 (North side): sail smoothly East around expanded plots & Harbor Shop Plaza -> Deep Ocean -> Coral Bay!
		pts = {
			berthPos,
			Vector3.new(berthPos.X, WATER_Y, -108),
			Vector3.new(195, WATER_Y, -108),
			Vector3.new(195, WATER_Y, 145),
			Vector3.new(-150, WATER_Y, (145 + islandPos.Z) * 0.5),
			Vector3.new(islandPos.X, WATER_Y, islandPos.Z - 40),
			islandPos,
		}
	end

	if destination == "Home" then
		local reversed: { Vector3 } = {}
		for i = #pts, 1, -1 do
			table.insert(reversed, pts[i])
		end
		return reversed
	end
	return pts
end

function BoatService.sailBoat(player: Player, destination: any)
	if not RateLimiter.allow(player, "SailBoat", 1.0) then
		return
	end
	if destination ~= "CoralBay" and destination ~= "MythicZone" and destination ~= "Home" then
		return
	end

	local rec = boatByOwner[player]
	if not rec or not rec.model.Parent then
		return
	end
	if rec.location == "Sailing" or rec.location == destination then
		return
	end
	rec.anchored = false

	-- Must be seated in driver seat to launch
	local occ = rec.driverSeat.Occupant
	if not occ or not occ.Parent or Players:GetPlayerFromCharacter(occ.Parent) ~= player then
		return
	end

	if destination == "CoralBay" and countIslandVisitors() >= BoatsConfig.MaxIslandVisitors then
		Net.get("FishEscaped"):FireClient(player, { reason = "IslandFull" })
		return
	end

	local boatInfo = BoatsConfig.ById[rec.boatId] or BoatsConfig.List[1]
	local speed = boatInfo.speed
	local waypoints: { Vector3 }
	local curPos = if rec.model.PrimaryPart
		then Vector3.new(rec.model.PrimaryPart.Position.X, WATER_Y, rec.model.PrimaryPart.Position.Z)
		else getBerthCFrame(rec.plotId).Position
	local berthPos = getBerthCFrame(rec.plotId).Position
	local islandPos = getIslandParkingCFrame(rec.plotId).Position
	local mythicPos = getMythicParkingCFrame(rec.plotId).Position

	if destination == "MythicZone" then
		if curPos.Z >= 120 then
			-- Sailing directly across the Deep Ocean from Coral Bay, south plots, or mid-ocean
			waypoints = {
				curPos,
				Vector3.new((curPos.X + mythicPos.X) * 0.5, WATER_Y, math.min(mythicPos.Z - 48, math.max(curPos.Z, 260))),
				Vector3.new(mythicPos.X, WATER_Y, mythicPos.Z - 42),
				mythicPos,
			}
		else
			-- From North plots: sail East around Harbor Shop Plaza then straight South to Poseidon's Sanctuary!
			waypoints = {
				curPos,
				Vector3.new(curPos.X, WATER_Y, -108),
				Vector3.new(210, WATER_Y, -108),
				Vector3.new(210, WATER_Y, 180),
				Vector3.new(mythicPos.X, WATER_Y, mythicPos.Z - 42),
				mythicPos,
			}
		end
	elseif rec.location == "MythicZone" then
		if destination == "CoralBay" then
			waypoints = {
				curPos,
				Vector3.new(curPos.X, WATER_Y, curPos.Z - 55),
				Vector3.new(islandPos.X, WATER_Y, islandPos.Z - 55),
				islandPos,
			}
		else
			-- Returning Home from Mythic Zone
			if rec.plotId >= 5 then
				waypoints = {
					curPos,
					Vector3.new(curPos.X, WATER_Y, 160),
					Vector3.new(berthPos.X, WATER_Y, 135),
					berthPos,
				}
			else
				waypoints = {
					curPos,
					Vector3.new(210, WATER_Y, 160),
					Vector3.new(210, WATER_Y, -108),
					Vector3.new(berthPos.X, WATER_Y, -108),
					berthPos,
				}
			end
		end
	elseif rec.location == "Exploring" and rec.model.PrimaryPart then
		if destination == "CoralBay" then
			if curPos.Z >= 95 then
				waypoints = { curPos, Vector3.new(islandPos.X, WATER_Y, math.min(islandPos.Z - 35, math.max(curPos.Z, 150))), islandPos }
			else
				waypoints = {
					curPos,
					Vector3.new(curPos.X, WATER_Y, -108),
					Vector3.new(195, WATER_Y, -108),
					Vector3.new(195, WATER_Y, 145),
					Vector3.new(islandPos.X, WATER_Y, islandPos.Z - 35),
					islandPos,
				}
			end
		else
			-- Returning Home smoothly from any open-ocean exploration spot
			if rec.plotId >= 5 and curPos.Z >= 95 then
				waypoints = { curPos, Vector3.new(berthPos.X, WATER_Y, math.min(curPos.Z, 135)), berthPos }
			elseif rec.plotId <= 4 and curPos.Z < 95 then
				waypoints = {
					curPos,
					Vector3.new(curPos.X, WATER_Y, -108),
					Vector3.new(berthPos.X, WATER_Y, -108),
					berthPos,
				}
			elseif rec.plotId >= 5 then
				waypoints = {
					curPos,
					Vector3.new(curPos.X, WATER_Y, -108),
					Vector3.new(195, WATER_Y, -108),
					Vector3.new(195, WATER_Y, 145),
					berthPos,
				}
			else
				waypoints = {
					curPos,
					Vector3.new(195, WATER_Y, math.max(145, curPos.Z)),
					Vector3.new(195, WATER_Y, -108),
					Vector3.new(berthPos.X, WATER_Y, -108),
					berthPos,
				}
			end
		end
	else
		waypoints = buildRoute(rec.plotId, destination)
	end

	rec.location = "Sailing"
	rec.sailToken += 1
	local myToken = rec.sailToken

	for _, rider in ipairs(getSeatedPlayers(rec)) do
		syncRiderUI(rider, rec, true)
	end

	-- Server-driven smooth waypoint sailing
	task.spawn(function()
		for segIdx = 1, #waypoints - 1 do
			local a = waypoints[segIdx]
			local b = waypoints[segIdx + 1]
			local dist = (b - a).Magnitude
			if dist < 0.5 then
				continue
			end

			local segDuration = dist / speed
			local elapsed = 0
			local dir = (b - a).Unit

			while elapsed < segDuration do
				local dt = RunService.Heartbeat:Wait()
				if rec.sailToken ~= myToken or not rec.model.Parent then
					return
				end
				elapsed = math.min(segDuration, elapsed + dt)
				local pos = a:Lerp(b, elapsed / segDuration)
				local cf = CFrame.lookAt(pos, pos + dir)
				rec.model:PivotTo(cf)
			end
		end

		if rec.sailToken ~= myToken or not rec.model.Parent then
			return
		end

		-- Park cleanly at final berth / landing dock
		local finalCF = if destination == "CoralBay"
			then getIslandParkingCFrame(rec.plotId)
			elseif destination == "MythicZone" then getMythicParkingCFrame(rec.plotId)
			else getBerthCFrame(rec.plotId)
		rec.model:PivotTo(finalCF)
		rec.location = destination

		local riders = getSeatedPlayers(rec)
		for _, rider in ipairs(riders) do
			if destination == "CoralBay" then
				DataService.setOnMythicZone(rider, false)
				CoralBayService.onArriveCoralBay(rider)
			elseif destination == "MythicZone" then
				CoralBayService.onReturnHome(rider)
				DataService.setOnMythicZone(rider, true)
			else
				DataService.setOnMythicZone(rider, false)
				CoralBayService.onReturnHome(rider)
			end
			syncRiderUI(rider, rec, true)
		end

		-- Gently unseat onto the Landing Dock when arriving at Coral Bay or Mythic Zone so players can fish right away
		if destination == "CoralBay" or destination == "MythicZone" then
			local islandName = if destination == "MythicZone" then "MythicZoneIsland" else "CoralBayIsland"
			local spawnName = if destination == "MythicZone" then "MythicLandingSpawn" else "IslandLandingSpawn"
			local island = workspace:FindFirstChild(islandName)
			local landSpawn = if island then island:FindFirstChild(spawnName, true) else nil
			task.delay(0.35, function()
				if rec.sailToken ~= myToken then
					return
				end
				for _, rider in ipairs(getSeatedPlayers(rec)) do
					local ch = rider.Character
					local h = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
					local r = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					if h then
						h.Sit = false
					end
					if r and landSpawn and landSpawn:IsA("BasePart") then
						task.delay(0.08, function()
							if r.Parent then
								r.CFrame = landSpawn.CFrame + Vector3.new(math.random(-4, 4), 3, math.random(-2, 2))
							end
						end)
					end
				end
			end)
		end
	end)
end

function BoatService.resetBoatToHome(player: Player)
	local rec = boatByOwner[player]
	if not rec or not rec.model.Parent then
		return
	end
	rec.sailToken += 1
	unseatAll(rec)
	rec.model:PivotTo(getBerthCFrame(rec.plotId))
	rec.location = "Home"
end

function BoatService.Init()
	boatsFolder = workspace:FindFirstChild("PlayerBoats") :: Folder? or Instance.new("Folder")
	boatsFolder.Name = "PlayerBoats"
	boatsFolder.Parent = workspace

	DataService.onProfileLoaded(function(player, data)
		if data.equippedBoat and BoatsConfig.ById[data.equippedBoat] then
			task.delay(0.4, function()
				if player.Parent then
					BoatService.spawnBoatForPlayer(player, data.equippedBoat :: string, false)
				end
			end)
		end
	end)

	ShopService.onBoatEquipped(function(player, boatId, isFirstBoat)
		BoatService.spawnBoatForPlayer(player, boatId, isFirstBoat)
	end)

	PlotService.onTeleportHome(function(player)
		-- Safely unseat & return player's boat to home berth when tapping MY HARBOR
		DataService.setOnMythicZone(player, false)
		if player.Character then
			local hum = player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.Sit = false
			end
			player.Character:SetAttribute("OnBoat", false)
		end
		BoatService.resetBoatToHome(player)
	end)

	Net.get("BoardBoat").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "BoardBoat", 0.4) then
			return
		end
		BoatService.boardBoat(player, nil)
	end)

	Net.get("SailBoat").OnServerEvent:Connect(function(player, destination)
		BoatService.sailBoat(player, destination)
	end)

	Net.get("BoatAnchorToggle").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "BoatAnchorToggle", 0.35) then
			return
		end
		local rec = boatByOwner[player]
		if not rec or not rec.model.Parent then
			return
		end
		-- Cancel active Auto-Sail if anchoring mid-ocean so player can stop and fish anywhere!
		if rec.location == "Sailing" then
			rec.sailToken += 1
			rec.location = "Exploring"
		end
		rec.anchored = not rec.anchored
		for _, rider in ipairs(getSeatedPlayers(rec)) do
			syncRiderUI(rider, rec, true)
		end
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Boat",
			itemId = "Anchor",
			displayName = if rec.anchored then "⚓ Boat Anchored! Cast your rod to fish from the boat!" else "⛵ Anchor raised — WASD to explore!",
		})
	end)

	Net.get("ResetBoat").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "ResetBoat", BoatsConfig.ResetBoatCooldown) then
			return
		end
		BoatService.resetBoatToHome(player)
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Boat",
			itemId = "Reset",
			displayName = "Boat returned to your harbor berth!",
		})
	end)

	Players.PlayerRemoving:Connect(function(player)
		boatByRider[player] = nil
		destroyBoat(player)
	end)
end

-- Checks if a prospective boat position (x, z) is clear of solid land/piers/islands across the vast 3600x3600 ocean!
local function isBoatWaterClear(boatModel: Model, nextPos: Vector3): boolean
	if nextPos.X < -1680 or nextPos.X > 1440 or nextPos.Z < -1320 or nextPos.Z > 1780 then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { boatModel }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true

	-- Downward probe at prospective bow/center: solid land/pier above Y=1.8 blocks boat movement!
	local hit = workspace:Raycast(Vector3.new(nextPos.X, 12, nextPos.Z), Vector3.new(0, -11.2, 0), params)
	if hit and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide and hit.Instance.Transparency < 0.95 then
		return false
	end
	return true
end

function BoatService.Start()
	-- Free-drive open-water steering + deck-standing Shark protection loop!
	RunService.Heartbeat:Connect(function(dt)
		for owner, rec in pairs(boatByOwner) do
			if not rec.model.Parent or not rec.model.PrimaryPart then
				continue
			end
			local hull = rec.model.PrimaryPart

			-- 1. Manual WASD / Thumbstick exploration steering when driver is seated and not anchored/auto-sailing!
			local movingNow = (rec.location == "Sailing")
			if rec.location ~= "Sailing" and not rec.anchored then
				local seat = rec.driverSeat
				local occ = seat and seat.Occupant
				if occ and occ.Parent and Players:GetPlayerFromCharacter(occ.Parent) == owner then
					local throttle = seat.ThrottleFloat
					local steer = seat.SteerFloat
					if math.abs(throttle) > 0.05 or math.abs(steer) > 0.05 then
						local boatInfo = BoatsConfig.ById[rec.boatId] or BoatsConfig.List[1]
						local curCF = hull.CFrame
						local turnRate = 1.65
						local nextCF = curCF * CFrame.Angles(0, -steer * turnRate * dt, 0)
						local stepDist = throttle * (boatInfo.speed * 0.85) * dt
						local candidatePos = nextCF.Position + nextCF.LookVector * stepDist
						candidatePos = Vector3.new(candidatePos.X, WATER_Y, candidatePos.Z)

						if math.abs(stepDist) < 0.01 or isBoatWaterClear(rec.model, candidatePos) then
							local waveBob = math.sin(os.clock() * 2.4 + rec.plotId) * 0.16
							local bobPos = Vector3.new(candidatePos.X, WATER_Y + waveBob, candidatePos.Z)
							rec.model:PivotTo(CFrame.new(bobPos) * (nextCF - nextCF.Position))
							movingNow = math.abs(throttle) > 0.08
							-- Auto-update Coral Bay / Mythic Zone arrival/departure state as player explores the vast deep ocean!
							local inBay = isNearCoralBayDock(candidatePos)
							local inMythic = isNearMythicZoneDock(candidatePos)
							if inMythic and rec.location ~= "MythicZone" then
								rec.location = "MythicZone"
								for _, r in ipairs(getSeatedPlayers(rec)) do
									CoralBayService.onReturnHome(r)
									DataService.setOnMythicZone(r, true)
									syncRiderUI(r, rec, true)
								end
							elseif not inMythic and rec.location == "MythicZone" then
								rec.location = "Exploring"
								for _, r in ipairs(getSeatedPlayers(rec)) do
									DataService.setOnMythicZone(r, false)
									syncRiderUI(r, rec, true)
								end
							elseif inBay and rec.location ~= "CoralBay" then
								rec.location = "CoralBay"
								for _, r in ipairs(getSeatedPlayers(rec)) do
									DataService.setOnMythicZone(r, false)
									CoralBayService.onArriveCoralBay(r)
									syncRiderUI(r, rec, true)
								end
							elseif not inBay and rec.location == "CoralBay" then
								rec.location = "Exploring"
								for _, r in ipairs(getSeatedPlayers(rec)) do
									CoralBayService.onReturnHome(r)
									syncRiderUI(r, rec, true)
								end
							elseif rec.location == "Home" and math.abs(stepDist) > 0.05 then
								rec.location = "Exploring"
								for _, r in ipairs(getSeatedPlayers(rec)) do
									syncRiderUI(r, rec, true)
								end
							end
						end
					end
				end
			end

			-- 2. Keep OnBoat=true while standing on the boat deck (so players can stand, fish, & stay 100% Shark-safe!)
			local char = owner.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if char and hrp then
				local seatedHere = (boatByRider[owner] == rec)
				local rel = hull.CFrame:PointToObjectSpace(hrp.Position)
				local half = hull.Size * 0.5
				local onDeck = math.abs(rel.X) <= (half.X + 2.2)
					and math.abs(rel.Z) <= (half.Z + 2.5)
					and rel.Y >= -1.0
					and rel.Y <= 9.5
				local isOnBoatNow = seatedHere or onDeck
				if char:GetAttribute("OnBoat") ~= isOnBoatNow then
					char:SetAttribute("OnBoat", isOnBoatNow)
				end
				if char:GetAttribute("BoatMoving") ~= (isOnBoatNow and movingNow) then
					char:SetAttribute("BoatMoving", isOnBoatNow and movingNow)
				end
			end
		end
	end)
end

return BoatService
