--!strict

-- Modular 3D Icon: RodTab (Diagonal Oak & Brass Fishing Rod for Inventory Rods Tab)

local RodTab = {}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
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

function RodTab.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_RodTab"
	local wood = Color3.fromRGB(178, 114, 58)
	local gold = Color3.fromRGB(246, 198, 66)
	local steel = Color3.fromRGB(184, 198, 218)
	local bobber = Color3.fromRGB(238, 72, 72)

	local tilt = CFrame.Angles(0, 0, math.rad(-38))
	part(m, "Grip", Vector3.new(0.32, 0.92, 0.32), tilt * CFrame.new(0, -0.96, 0), wood)
	part(m, "Shaft", Vector3.new(0.20, 2.25, 0.20), tilt * CFrame.new(0, 0.42, 0), gold)
	part(m, "Reel", Vector3.new(0.46, 0.46, 0.46), tilt * CFrame.new(-0.34, -0.52, 0), steel)
	part(m, "Line", Vector3.new(0.08, 1.15, 0.08), CFrame.new(0.92, 0.36, 0), Color3.fromRGB(240, 246, 255))
	part(m, "HookBob", Vector3.new(0.36, 0.36, 0.36), CFrame.new(0.92, -0.26, 0), bobber, Enum.Material.Neon)

	return m, Vector3.new(0.24, 0.20, -0.95).Unit, 1.18
end

return RodTab
