--!strict

-- Modular 3D Icon: LevelMedal (Golden Star Medal with Crimson Ribbon for Level Leaderboard Tab)

local LevelMedal = {}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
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

function LevelMedal.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_LevelMedal"
	local gold = Color3.fromRGB(255, 204, 48)
	local goldBright = Color3.fromRGB(255, 238, 128)
	local ribbon = Color3.fromRGB(218, 56, 58)

	part(m, "RibbonL", Vector3.new(0.54, 1.05, 0.20), CFrame.new(-0.34, 0.84, 0.14) * CFrame.Angles(0, 0, math.rad(-14)), ribbon)
	part(m, "RibbonR", Vector3.new(0.54, 1.05, 0.20), CFrame.new(0.34, 0.84, 0.14) * CFrame.Angles(0, 0, math.rad(14)), ribbon)
	part(m, "Disc", Vector3.new(0.42, 1.86, 1.86), CFrame.new(0, -0.32, 0) * CFrame.Angles(0, math.rad(90), 0), gold, nil, Enum.PartType.Cylinder)
	part(m, "StarA", Vector3.new(0.92, 0.92, 0.24), CFrame.new(0, -0.32, -0.18), goldBright, Enum.Material.Neon)
	part(m, "StarB", Vector3.new(0.92, 0.92, 0.24), CFrame.new(0, -0.32, -0.18) * CFrame.Angles(0, 0, math.rad(45)), goldBright, Enum.Material.Neon)

	return m, Vector3.new(0.26, 0.20, -0.94).Unit, 1.18
end

return LevelMedal
