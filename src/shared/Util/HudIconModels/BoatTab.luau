--!strict

-- Modular 3D Icon: BoatTab (Classic Wooden Harbor Sailboat for Inventory Boats Tab)

local BoatTab = {}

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

function BoatTab.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_BoatTab"
	local hull = Color3.fromRGB(168, 108, 56)
	local keel = Color3.fromRGB(218, 68, 62)
	local mast = Color3.fromRGB(132, 82, 42)
	local sail = Color3.fromRGB(248, 248, 252)

	part(m, "Keel", Vector3.new(2.05, 0.32, 1.05), CFrame.new(0, -0.88, 0), keel)
	part(m, "Hull", Vector3.new(2.35, 0.48, 1.18), CFrame.new(0, -0.52, 0), hull)
	part(m, "Mast", Vector3.new(0.18, 2.05, 0.18), CFrame.new(-0.18, 0.62, 0), mast)
	part(m, "MainSail", Vector3.new(1.12, 1.56, 0.16), CFrame.new(0.46, 0.72, 0), sail)
	part(m, "JibSail", Vector3.new(0.68, 1.24, 0.16), CFrame.new(-0.62, 0.56, 0), sail)

	return m, Vector3.new(0.32, 0.24, -0.92).Unit, 1.18
end

return BoatTab
