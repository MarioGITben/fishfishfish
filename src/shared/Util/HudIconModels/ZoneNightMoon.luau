--!strict
-- Modular 3D Icon: ZoneNightMoon (Glowing crescent moon & star for Night Tide tab)
local ZoneNightMoon = {}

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

function ZoneNightMoon.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_ZoneNightMoon"
	local moon = Color3.fromRGB(238, 242, 255)
	local glow = Color3.fromRGB(168, 198, 255)

	part(m, "MoonTop", Vector3.new(0.86, 0.36, 0.36), CFrame.new(-0.08, 0.72, 0), moon, Enum.Material.Neon)
	part(m, "MoonMid", Vector3.new(0.44, 1.24, 0.36), CFrame.new(-0.46, 0.0, 0), moon, Enum.Material.Neon)
	part(m, "MoonBot", Vector3.new(0.86, 0.36, 0.36), CFrame.new(-0.08, -0.72, 0), moon, Enum.Material.Neon)
	part(m, "StarA", Vector3.new(0.32, 0.32, 0.32), CFrame.new(0.62, 0.34, 0) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 224, 102), Enum.Material.Neon)
	part(m, "StarB", Vector3.new(0.22, 0.22, 0.22), CFrame.new(0.48, -0.34, 0), glow, Enum.Material.Neon)

	return m, Vector3.new(0.24, 0.18, -0.95).Unit, 1.18
end

return ZoneNightMoon
