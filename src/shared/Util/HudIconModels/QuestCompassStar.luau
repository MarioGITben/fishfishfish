--!strict
-- Modular 3D Icon: QuestCompassStar (Brass 8-point nautical compass rose for Missions header)
local QuestCompassStar = {}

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

function QuestCompassStar.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_QuestCompassStar"
	local brass = Color3.fromRGB(246, 198, 68)
	local brassDark = Color3.fromRGB(164, 112, 32)
	local core = Color3.fromRGB(255, 240, 174)

	part(m, "BackRing", Vector3.new(1.62, 1.62, 0.22), CFrame.new(0, 0, 0.08), brassDark, Enum.Material.Metal)
	part(m, "StarV", Vector3.new(0.42, 2.08, 0.28), CFrame.new(0, 0, 0), brass, Enum.Material.Metal)
	part(m, "StarH", Vector3.new(2.08, 0.42, 0.28), CFrame.new(0, 0, 0), brass, Enum.Material.Metal)
	part(m, "StarD1", Vector3.new(0.32, 1.48, 0.24), CFrame.Angles(0, 0, math.rad(45)), brassDark, Enum.Material.Metal)
	part(m, "StarD2", Vector3.new(0.32, 1.48, 0.24), CFrame.Angles(0, 0, math.rad(-45)), brassDark, Enum.Material.Metal)
	part(m, "CoreGem", Vector3.new(0.46, 0.46, 0.34), CFrame.new(0, 0, -0.04), core, Enum.Material.Neon)

	return m, Vector3.new(0.24, 0.20, -0.95).Unit, 1.16
end

return QuestCompassStar
