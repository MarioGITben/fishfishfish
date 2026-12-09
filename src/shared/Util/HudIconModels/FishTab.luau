--!strict

-- Modular 3D Icon: FishTab (Vibrant Sky-Blue Reef Fish for Inventory Fish Tab)

local FishTab = {}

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

function FishTab.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_FishTab"
	local body = Color3.fromRGB(62, 168, 242)
	local belly = Color3.fromRGB(218, 242, 255)
	local fin = Color3.fromRGB(96, 224, 255)
	local eye = Color3.fromRGB(20, 30, 44)

	local tilt = CFrame.Angles(0, math.rad(14), math.rad(10))
	part(m, "Body", Vector3.new(1.85, 1.08, 0.68), tilt * CFrame.new(0.18, 0, 0), body)
	part(m, "Belly", Vector3.new(1.42, 0.38, 0.72), tilt * CFrame.new(0.20, -0.34, 0), belly)
	part(m, "Tail", Vector3.new(0.76, 1.02, 0.24), tilt * CFrame.new(-1.02, 0, 0), fin, Enum.Material.Neon)
	part(m, "Dorsal", Vector3.new(0.86, 0.44, 0.20), tilt * CFrame.new(0.06, 0.70, 0), fin)
	part(m, "Eye", Vector3.new(0.24, 0.24, 0.76), tilt * CFrame.new(0.76, 0.16, 0), eye)

	return m, Vector3.new(0.28, 0.22, -0.93).Unit, 1.18
end

return FishTab
