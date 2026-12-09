--!strict

-- Modular 3D Icon: AutoFishBobber (Red-and-White Fishing Bobber & Rod Hook for Settings)

local AutoFishBobber = {}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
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

function AutoFishBobber.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_AutoFishBobber"
	local red = Color3.fromRGB(238, 66, 66)
	local white = Color3.fromRGB(246, 248, 252)
	local wood = Color3.fromRGB(168, 112, 58)
	local gold = Color3.fromRGB(248, 202, 68)

	local tilt = CFrame.Angles(0, 0, math.rad(-24))
	part(m, "Rod", Vector3.new(0.18, 2.55, 0.18), tilt * CFrame.new(-0.34, 0.18, 0), wood)
	part(m, "Line", Vector3.new(0.08, 1.25, 0.08), CFrame.new(0.32, 0.42, 0), white)
	part(m, "BobTop", Vector3.new(0.86, 0.56, 0.86), CFrame.new(0.32, -0.34, 0), red, nil, Enum.PartType.Ball)
	part(m, "BobBot", Vector3.new(0.86, 0.56, 0.86), CFrame.new(0.32, -0.68, 0), white, nil, Enum.PartType.Ball)
	part(m, "Pin", Vector3.new(0.22, 0.44, 0.22), CFrame.new(0.32, 0.06, 0), gold, Enum.Material.Neon)

	return m, Vector3.new(0.28, 0.22, -0.93).Unit, 1.18
end

return AutoFishBobber
