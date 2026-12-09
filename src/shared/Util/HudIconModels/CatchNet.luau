--!strict

-- Modular 3D Icon: CatchNet (Wooden Dip Net + Silver Fish for Catches Leaderboard Tab)

local CatchNet = {}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.FrontSurface = Enum.SurfaceType.Smooth
	p.BackSurface = Enum.SurfaceType.Smooth
	p.LeftSurface = Enum.SurfaceType.Smooth
	p.RightSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

function CatchNet.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_CatchNet"
	local wood = Color3.fromRGB(168, 108, 54)
	local mesh = Color3.fromRGB(218, 232, 246)
	local rim = Color3.fromRGB(134, 152, 174)
	local fish = Color3.fromRGB(78, 198, 246)

	local tilt = CFrame.Angles(0, 0, math.rad(-26))
	part(m, "Handle", Vector3.new(0.24, 1.65, 0.24), tilt * CFrame.new(0, -0.68, 0), wood)
	part(m, "Rim", Vector3.new(1.52, 0.24, 1.32), tilt * CFrame.new(0, 0.24, 0), rim)
	part(m, "Basket", Vector3.new(1.24, 0.78, 1.06), tilt * CFrame.new(0, 0.72, 0.08), mesh)
	part(m, "FishBody", Vector3.new(0.84, 0.42, 0.34), CFrame.new(0.08, 0.42, -0.34) * CFrame.Angles(0, 0, math.rad(14)), fish)
	part(m, "FishTail", Vector3.new(0.32, 0.48, 0.20), CFrame.new(-0.42, 0.32, -0.34) * CFrame.Angles(0, 0, math.rad(14)), fish)

	return m, Vector3.new(0.32, 0.24, -0.92).Unit, 1.18
end

return CatchNet
