--!strict

-- Modular 3D Icon: GearToolbox (Cyan & Brass Harbor Tackle Toolbox for Inventory Gear Tab)

local GearToolbox = {}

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

function GearToolbox.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_GearToolbox"
	local teal = Color3.fromRGB(48, 178, 206)
	local tealDark = Color3.fromRGB(28, 122, 152)
	local gold = Color3.fromRGB(248, 198, 58)
	local steel = Color3.fromRGB(196, 212, 228)

	part(m, "Box", Vector3.new(2.2, 1.25, 1.4), CFrame.new(0, -0.26, 0), teal)
	part(m, "Lid", Vector3.new(2.32, 0.44, 1.52), CFrame.new(0, 0.56, 0), tealDark)
	part(m, "Handle", Vector3.new(1.06, 0.34, 0.24), CFrame.new(0, 0.96, 0), steel)
	part(m, "LatchL", Vector3.new(0.28, 0.42, 0.16), CFrame.new(-0.62, 0.34, -0.78), gold, Enum.Material.Neon)
	part(m, "LatchR", Vector3.new(0.28, 0.42, 0.16), CFrame.new(0.62, 0.34, -0.78), gold, Enum.Material.Neon)

	return m, Vector3.new(0.46, 0.34, -0.82).Unit, 1.18
end

return GearToolbox
