--!strict
-- Modular 3D Icon: ZoneCoralReef (Pink & turquoise coral branches for Coral Bay tab)
local ZoneCoralReef = {}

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

function ZoneCoralReef.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_ZoneCoralReef"
	local sand = Color3.fromRGB(238, 210, 146)
	local pink = Color3.fromRGB(255, 108, 166)
	local aqua = Color3.fromRGB(58, 224, 206)

	part(m, "Sand", Vector3.new(2.0, 0.34, 1.4), CFrame.new(0, -0.64, 0), sand)
	part(m, "CoralPinkA", Vector3.new(0.38, 1.15, 0.38), CFrame.new(-0.42, 0.04, 0), pink)
	part(m, "CoralPinkB", Vector3.new(0.32, 0.72, 0.32), CFrame.new(-0.78, 0.22, -0.06) * CFrame.Angles(0, 0, math.rad(22)), pink)
	part(m, "CoralAquaA", Vector3.new(0.36, 0.96, 0.36), CFrame.new(0.42, -0.04, 0.12), aqua)
	part(m, "CoralAquaB", Vector3.new(0.28, 0.62, 0.28), CFrame.new(0.76, 0.14, -0.08) * CFrame.Angles(0, 0, math.rad(-20)), aqua)

	return m, Vector3.new(0.38, 0.28, -0.88).Unit, 1.18
end

return ZoneCoralReef
