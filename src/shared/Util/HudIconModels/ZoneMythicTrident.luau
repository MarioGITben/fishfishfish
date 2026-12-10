--!strict
-- Modular 3D Icon: ZoneMythicTrident (Violet & gold trident for Mythic Zone tab)
local ZoneMythicTrident = {}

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

function ZoneMythicTrident.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_ZoneMythicTrident"
	local gold = Color3.fromRGB(246, 198, 62)
	local violet = Color3.fromRGB(168, 82, 255)

	part(m, "Shaft", Vector3.new(0.22, 1.68, 0.22), CFrame.new(0, -0.22, 0), gold, Enum.Material.Metal)
	part(m, "Cross", Vector3.new(1.38, 0.24, 0.24), CFrame.new(0, 0.36, 0), gold, Enum.Material.Metal)
	part(m, "ProngC", Vector3.new(0.24, 0.92, 0.24), CFrame.new(0, 0.84, 0), violet, Enum.Material.Neon)
	part(m, "ProngL", Vector3.new(0.20, 0.76, 0.20), CFrame.new(-0.58, 0.76, 0), violet, Enum.Material.Neon)
	part(m, "ProngR", Vector3.new(0.20, 0.76, 0.20), CFrame.new(0.58, 0.76, 0), violet, Enum.Material.Neon)

	return m, Vector3.new(0.24, 0.18, -0.95).Unit, 1.18
end

return ZoneMythicTrident
