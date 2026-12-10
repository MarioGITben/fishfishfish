--!strict
-- Modular 3D Icon: ZoneMessinaAnchor (Maritime steel anchor for Messina tab)
local ZoneMessinaAnchor = {}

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

function ZoneMessinaAnchor.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_ZoneMessinaAnchor"
	local steel = Color3.fromRGB(168, 186, 210)
	local rim = Color3.fromRGB(82, 168, 238)

	part(m, "Ring", Vector3.new(0.46, 0.46, 0.24), CFrame.new(0, 0.88, 0), rim, Enum.Material.Metal)
	part(m, "Stock", Vector3.new(1.18, 0.22, 0.24), CFrame.new(0, 0.48, 0), steel, Enum.Material.Metal)
	part(m, "Shank", Vector3.new(0.26, 1.56, 0.24), CFrame.new(0, -0.06, 0), steel, Enum.Material.Metal)
	part(m, "ArmBase", Vector3.new(1.42, 0.28, 0.24), CFrame.new(0, -0.78, 0), steel, Enum.Material.Metal)
	part(m, "FlukeL", Vector3.new(0.28, 0.56, 0.24), CFrame.new(-0.62, -0.48, 0) * CFrame.Angles(0, 0, math.rad(-18)), rim, Enum.Material.Metal)
	part(m, "FlukeR", Vector3.new(0.28, 0.56, 0.24), CFrame.new(0.62, -0.48, 0) * CFrame.Angles(0, 0, math.rad(18)), rim, Enum.Material.Metal)

	return m, Vector3.new(0.26, 0.18, -0.95).Unit, 1.18
end

return ZoneMessinaAnchor
