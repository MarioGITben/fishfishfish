--!strict
-- Modular 3D Icon: ZoneDockPier (Wooden pier deck & posts for Shallow Dock tab)
local ZoneDockPier = {}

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

function ZoneDockPier.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_ZoneDockPier"
	local wood = Color3.fromRGB(178, 118, 62)
	local darkWood = Color3.fromRGB(118, 74, 38)
	local water = Color3.fromRGB(54, 186, 232)

	part(m, "Water", Vector3.new(2.2, 0.24, 1.8), CFrame.new(0, -0.62, 0), water)
	part(m, "Deck1", Vector3.new(1.86, 0.24, 0.46), CFrame.new(0, -0.04, -0.48), wood)
	part(m, "Deck2", Vector3.new(1.86, 0.24, 0.46), CFrame.new(0, -0.04, 0.04), wood)
	part(m, "Deck3", Vector3.new(1.86, 0.24, 0.46), CFrame.new(0, -0.04, 0.56), wood)
	part(m, "PostL", Vector3.new(0.28, 1.18, 0.28), CFrame.new(-0.74, 0.06, -0.58), darkWood)
	part(m, "PostR", Vector3.new(0.28, 1.18, 0.28), CFrame.new(0.74, 0.06, -0.58), darkWood)

	return m, Vector3.new(0.56, 0.42, -0.71).Unit, 1.18
end

return ZoneDockPier
