--!strict

-- Modular 3D Icon: TutorialLifebuoy (Red-and-White Harbor Life Preserver Ring for Settings)

local TutorialLifebuoy = {}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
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

function TutorialLifebuoy.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_TutorialLifebuoy"
	local red = Color3.fromRGB(228, 62, 62)
	local white = Color3.fromRGB(246, 248, 252)
	local rope = Color3.fromRGB(218, 192, 134)

	for i = 0, 7 do
		local ang = math.rad(i * 45)
		local col = if i % 2 == 0 then red else white
		local cf = CFrame.Angles(0, 0, ang) * CFrame.new(0, 0.88, 0)
		part(m, "Seg_" .. tostring(i), Vector3.new(0.76, 0.56, 0.54), cf, col)
	end
	for i = 0, 3 do
		local ang = math.rad(i * 90 + 45)
		local cf = CFrame.Angles(0, 0, ang) * CFrame.new(0, 1.18, 0)
		part(m, "Rope_" .. tostring(i), Vector3.new(0.24, 0.24, 0.62), cf, rope)
	end

	return m, Vector3.new(0.24, 0.20, -0.95).Unit, 1.18
end

return TutorialLifebuoy
