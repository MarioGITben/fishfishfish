--!strict

-- Modular 3D Icon: AutoIdleBolt (Glowing Golden Lightning Bolt for Auto-Idle Settings Row)

local AutoIdleBolt = {}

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

function AutoIdleBolt.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_AutoIdleBolt"
	local gold = Color3.fromRGB(255, 214, 54)
	local amber = Color3.fromRGB(242, 158, 38)

	part(m, "Top", Vector3.new(0.68, 1.24, 0.42), CFrame.new(0.20, 0.62, 0) * CFrame.Angles(0, 0, math.rad(-22)), gold, Enum.Material.Neon)
	part(m, "Mid", Vector3.new(1.18, 0.42, 0.44), CFrame.new(0, 0.04, 0), amber)
	part(m, "Bot", Vector3.new(0.62, 1.24, 0.42), CFrame.new(-0.20, -0.58, 0) * CFrame.Angles(0, 0, math.rad(-22)), gold, Enum.Material.Neon)
	part(m, "Core", Vector3.new(0.46, 0.46, 0.48), CFrame.new(0, 0.04, -0.06) * CFrame.Angles(0, 0, math.rad(45)), gold, Enum.Material.Neon)
	part(m, "Tip", Vector3.new(0.32, 0.56, 0.36), CFrame.new(-0.36, -1.04, 0) * CFrame.Angles(0, 0, math.rad(-28)), amber)

	return m, Vector3.new(0.28, 0.22, -0.93).Unit, 1.18
end

return AutoIdleBolt
