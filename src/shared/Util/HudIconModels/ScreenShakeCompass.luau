--!strict

-- Modular 3D Icon: ScreenShakeCompass (Impact Compass with Crimson Shake Arrows for Settings)

local ScreenShakeCompass = {}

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

function ScreenShakeCompass.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_ScreenShakeCompass"
	local steel = Color3.fromRGB(184, 198, 218)
	local face = Color3.fromRGB(28, 44, 68)
	local red = Color3.fromRGB(236, 72, 72)

	part(m, "Ring", Vector3.new(0.46, 2.04, 2.04), CFrame.Angles(0, math.rad(90), 0), steel, nil, Enum.PartType.Cylinder)
	part(m, "Dial", Vector3.new(0.54, 1.56, 1.56), CFrame.Angles(0, math.rad(90), 0), face, nil, Enum.PartType.Cylinder)
	part(m, "NeedleN", Vector3.new(0.28, 0.86, 0.24), CFrame.Angles(0, 0, math.rad(-26)) * CFrame.new(0, 0.34, -0.28), red, Enum.Material.Neon)
	part(m, "NeedleS", Vector3.new(0.28, 0.82, 0.24), CFrame.Angles(0, 0, math.rad(-26)) * CFrame.new(0, -0.34, -0.28), steel)
	part(m, "ShakeL", Vector3.new(0.22, 0.96, 0.24), CFrame.new(-1.32, 0, 0) * CFrame.Angles(0, 0, math.rad(14)), steel)
	part(m, "ShakeR", Vector3.new(0.22, 0.96, 0.24), CFrame.new(1.32, 0, 0) * CFrame.Angles(0, 0, math.rad(-14)), steel)

	return m, Vector3.new(0.22, 0.18, -0.96).Unit, 1.18
end

return ScreenShakeCompass
