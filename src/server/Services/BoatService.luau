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
	driverSeat: Seat,
	allSeats: { Seat },
	location: "Home" | "CoralBay" | "Sailing",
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
	local basePos = if dock and dock:IsA("BasePart") then dock.Position else Vector3.new(-140, WATER_Y, 152)
	-- Spread up to 8 boats neatly along the landing dock front edge without stacking
	local slotOffsetX = ((plotId - 4.5) * 11.5)
	return CFrame.new(basePos.X + slotOffsetX, WATER_Y, basePos.Z)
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

	local driverSeat = model:FindFirstChild("DriverSeat") :: Seat
	local allSeats: { Seat } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Seat") then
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
		-- Row 2 (South side): direct straight channel across Shark Water to Coral Bay!
		local mid = Vector3.new((berthPos.X + islandPos.X) * 0.5, WATER_Y, (berthPos.Z + islandPos.Z) * 0.5)
		pts = { berthPos, mid, islandPos }
	else
		-- Row 1 (North side): sail smoothly East around expanded plots & Harbor Shop Plaza -> South to Coral Bay!
		pts = {
			berthPos,
			Vector3.new(berthPos.X, WATER_Y, -98),
			Vector3.new(76, WATER_Y, -98),
			Vector3.new(76, WATER_Y, 130),
			Vector3.new(islandPos.X, WATER_Y, 130),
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
	if destination ~= "CoralBay" and destination ~= "Home" then
		return
	end

	local rec = boatByOwner[player]
	if not rec or not rec.model.Parent then
		return
	end
	if rec.location == "Sailing" or rec.location == destination then
		return
	end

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
	local waypoints = buildRoute(rec.plotId, destination)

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
			else getBerthCFrame(rec.plotId)
		rec.model:PivotTo(finalCF)
		rec.location = destination

		local riders = getSeatedPlayers(rec)
		for _, rider in ipairs(riders) do
			if destination == "CoralBay" then
				CoralBayService.onArriveCoralBay(rider)
			else
				CoralBayService.onReturnHome(rider)
			end
			syncRiderUI(rider, rec, true)
		end

		-- Gently unseat onto the Landing Dock when arriving at Coral Bay so players can fish right away
		if destination == "CoralBay" then
			local island = workspace:FindFirstChild("CoralBayIsland")
			local landSpawn = if island then island:FindFirstChild("IslandLandingSpawn", true) else nil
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

function BoatService.Start() end

return BoatService
