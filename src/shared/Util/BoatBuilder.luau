--!strict

-- Procedurally builds chunky Lego/brick-style Boats (Rowboat, Motorboat, Trawler)
-- with anchored PrimaryPart HullBase (moved smoothly by server Auto-Sail) and real Seats for driver + passengers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoatsConfig = require(Shared.Config.Boats)

local BoatBuilder = {}

local function makePart(props: {
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	shape: Enum.PartType?,
	parent: Instance,
	canCollide: boolean?,
	studs: boolean?,
}): Part
	local p = Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.CFrame = props.cf
	p.Color = props.color
	p.Material = if props.studs then Enum.Material.Plastic else (props.mat or Enum.Material.SmoothPlastic)
	p.Shape = props.shape or Enum.PartType.Block
	p.TopSurface = if props.studs then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = if props.canCollide ~= nil then props.canCollide else true
	p.Parent = props.parent
	return p
end

local function makeSeat(name: string, cf: CFrame, color: Color3, parent: Instance, isDriver: boolean?): Seat | VehicleSeat
	local seat: any = Instance.new(if isDriver then "VehicleSeat" else "Seat")
	seat.Name = name
	seat.Size = Vector3.new(2.2, 0.7, 2.2)
	seat.CFrame = cf
	seat.Color = color
	seat.Material = Enum.Material.SmoothPlastic
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.BottomSurface = Enum.SurfaceType.Smooth
	seat.Anchored = true
	seat.CanCollide = true
	seat.Disabled = false
	if isDriver then
		seat.HeadsUpDisplay = false
		seat.MaxSpeed = 0
		seat.Torque = 0
	end
	seat.Parent = parent
	return seat
end

-- Builds a chunky brick boat whose bow faces -Z (standard Roblox LookVector).
function BoatBuilder.build(boatId: string, originCF: CFrame): Model
	local info = BoatsConfig.ById[boatId] or BoatsConfig.List[1]
	local model = Instance.new("Model")
	model.Name = info.id

	local C_DARK = Color3.fromRGB(48, 54, 68)
	local C_WOOD_DARK = Color3.fromRGB(138, 76, 34)
	local C_WHITE = Color3.fromRGB(248, 250, 255)
	local C_GLASS = Color3.fromRGB(160, 232, 255)
	local C_YELLOW = Color3.fromRGB(255, 212, 48)

	if info.id == "Rowboat" then
		-- Chunky Wooden Brick Rowboat (1 seat + oars)
		local hull = makePart({
			name = "HullBase",
			size = Vector3.new(6.2, 1.4, 11.0),
			cf = originCF,
			color = info.color,
			studs = true,
			parent = model,
		})
		model.PrimaryPart = hull

		makePart({ name = "Bow", size = Vector3.new(4.4, 1.4, 2.4), cf = originCF * CFrame.new(0, 0.15, -6.5), color = info.color, studs = true, parent = model })
		makePart({ name = "SideL", size = Vector3.new(0.8, 1.6, 11.0), cf = originCF * CFrame.new(-2.8, 1.1, 0), color = info.accentColor, parent = model })
		makePart({ name = "SideR", size = Vector3.new(0.8, 1.6, 11.0), cf = originCF * CFrame.new(2.8, 1.1, 0), color = info.accentColor, parent = model })
		makePart({ name = "Stern", size = Vector3.new(6.2, 1.6, 0.8), cf = originCF * CFrame.new(0, 1.1, 5.1), color = C_WOOD_DARK, parent = model })
		makePart({ name = "BowTip", size = Vector3.new(2.8, 1.6, 0.9), cf = originCF * CFrame.new(0, 1.15, -7.5), color = info.accentColor, parent = model })

		-- Chunky Oars mounted on both sides
		for _, side in ipairs({ -1, 1 }) do
			makePart({
				name = if side < 0 then "OarL" else "OarR",
				size = Vector3.new(4.2, 0.35, 0.65),
				cf = originCF * CFrame.new(side * 4.4, 1.5, 0.5) * CFrame.Angles(0, side * math.rad(14), side * math.rad(-14)),
				color = C_WOOD_DARK,
				canCollide = false,
				parent = model,
			})
		end

		makeSeat("DriverSeat", originCF * CFrame.new(0, 1.25, 0.4), C_WOOD_DARK, model, true)
	elseif info.id == "Motorboat" then
		-- Sleek Bright Cyan/White Motorboat (2 seats + windshield + outboard motor)
		local hull = makePart({
			name = "HullBase",
			size = Vector3.new(7.6, 1.6, 13.5),
			cf = originCF,
			color = info.color,
			studs = true,
			parent = model,
		})
		model.PrimaryPart = hull

		makePart({ name = "Bow", size = Vector3.new(5.4, 1.6, 3.2), cf = originCF * CFrame.new(0, 0.2, -8.1), color = info.color, studs = true, parent = model })
		makePart({ name = "SideL", size = Vector3.new(0.9, 1.8, 13.5), cf = originCF * CFrame.new(-3.4, 1.3, 0), color = C_WHITE, parent = model })
		makePart({ name = "SideR", size = Vector3.new(0.9, 1.8, 13.5), cf = originCF * CFrame.new(3.4, 1.3, 0), color = C_WHITE, parent = model })
		makePart({ name = "DeckFront", size = Vector3.new(6.8, 1.2, 4.4), cf = originCF * CFrame.new(0, 1.4, -5.2), color = C_WHITE, studs = true, parent = model })
		makePart({ name = "Windshield", size = Vector3.new(6.2, 2.0, 0.5), cf = originCF * CFrame.new(0, 2.7, -3.1) * CFrame.Angles(math.rad(-22), 0, 0), color = C_GLASS, parent = model })
		makePart({ name = "MotorBody", size = Vector3.new(2.0, 2.8, 2.2), cf = originCF * CFrame.new(0, 1.4, 7.2), color = C_DARK, parent = model })
		makePart({ name = "MotorCap", size = Vector3.new(2.2, 0.7, 2.4), cf = originCF * CFrame.new(0, 2.9, 7.2), color = C_YELLOW, parent = model })

		makeSeat("DriverSeat", originCF * CFrame.new(-1.5, 1.35, -0.2), C_DARK, model, true)
		makeSeat("PassengerSeat1", originCF * CFrame.new(1.5, 1.35, -0.2), C_DARK, model)
	else
		-- Captain's Trawler (4 seats + chunky wheelhouse + red trim + smokestack)
		local hull = makePart({
			name = "HullBase",
			size = Vector3.new(9.6, 2.0, 17.5),
			cf = originCF,
			color = info.color,
			studs = true,
			parent = model,
		})
		model.PrimaryPart = hull

		makePart({ name = "Bow", size = Vector3.new(6.8, 2.0, 3.8), cf = originCF * CFrame.new(0, 0.25, -10.3), color = info.color, studs = true, parent = model })
		makePart({ name = "HullTrimL", size = Vector3.new(1.0, 2.1, 17.5), cf = originCF * CFrame.new(-4.4, 1.6, 0), color = info.accentColor, parent = model })
		makePart({ name = "HullTrimR", size = Vector3.new(1.0, 2.1, 17.5), cf = originCF * CFrame.new(4.4, 1.6, 0), color = info.accentColor, parent = model })
		makePart({ name = "SternWall", size = Vector3.new(9.6, 2.1, 1.0), cf = originCF * CFrame.new(0, 1.6, 8.3), color = info.accentColor, parent = model })

		-- Wheelhouse behind the seats
		makePart({ name = "Cabin", size = Vector3.new(6.6, 5.2, 5.2), cf = originCF * CFrame.new(0, 3.6, -3.5), color = C_WHITE, parent = model })
		makePart({ name = "CabinGlass", size = Vector3.new(5.6, 2.2, 5.5), cf = originCF * CFrame.new(0, 4.3, -3.5), color = C_GLASS, parent = model })
		makePart({ name = "CabinRoof", size = Vector3.new(7.4, 1.0, 6.0), cf = originCF * CFrame.new(0, 6.6, -3.5), color = C_YELLOW, studs = true, parent = model })
		makePart({ name = "Smokestack", size = Vector3.new(1.6, 3.2, 1.6), cf = originCF * CFrame.new(0, 8.4, -2.5), color = info.accentColor, parent = model })

		-- 4 Seats on the open rear deck
		makeSeat("DriverSeat", originCF * CFrame.new(-2.0, 1.55, 1.8), C_YELLOW, model, true)
		makeSeat("PassengerSeat1", originCF * CFrame.new(2.0, 1.55, 1.8), C_DARK, model)
		makeSeat("PassengerSeat2", originCF * CFrame.new(-2.0, 1.55, 5.0), C_DARK, model)
		makeSeat("PassengerSeat3", originCF * CFrame.new(2.0, 1.55, 5.0), C_DARK, model)
	end

	-- Add Board Boat ProximityPrompt on PrimaryPart (styled by CustomPromptController!)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BoardBoatPrompt"
	prompt.ActionText = "Board " .. info.displayName
	prompt.ObjectText = "Your Boat"
	prompt.MaxActivationDistance = 18
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = model.PrimaryPart

	return model
end

return BoatBuilder
