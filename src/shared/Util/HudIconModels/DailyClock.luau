--!strict

-- Modular 3D HUD Icon: DailyClock (Brass Maritime Chronometer Dial for Daily Dock Tile)
-- 0-Stud Matte SmoothPlastic + Neon Accent | Anchored | Non-Collidable | Cached by HudIconBuilder

local DailyClock = {}

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	shape: Enum.PartType?
): Part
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

function DailyClock.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_DailyClock"

	local brass = Color3.fromRGB(246, 192, 56)
	local darkBrass = Color3.fromRGB(168, 114, 28)
	local faceCream = Color3.fromRGB(248, 242, 224)
	local handNavy = Color3.fromRGB(26, 44, 72)
	local handAccent = Color3.fromRGB(238, 72, 66)

	local tilt = CFrame.Angles(math.rad(-10), math.rad(10), 0)
	-- Brass casing & cream watch dial
	part(m, "Case", Vector3.new(0.64, 2.36, 2.36), tilt * CFrame.Angles(0, math.rad(90), 0), brass, nil, Enum.PartType.Cylinder)
	part(m, "Face", Vector3.new(0.72, 1.88, 1.88), tilt * CFrame.Angles(0, math.rad(90), 0), faceCream, nil, Enum.PartType.Cylinder)
	-- Crown & top winding ring
	part(m, "Crown", Vector3.new(0.46, 0.36, 0.42), tilt * CFrame.new(0, 1.32, 0), darkBrass)
	part(m, "TopLoop", Vector3.new(0.76, 0.24, 0.26), tilt * CFrame.new(0, 1.54, 0), brass)
	-- Crisp hour & minute hands
	part(m, "HourHand", Vector3.new(0.22, 0.72, 0.16), tilt * CFrame.new(0, 0.30, -0.40), handNavy)
	part(m, "MinuteHand", Vector3.new(0.68, 0.18, 0.16), tilt * CFrame.Angles(0, 0, math.rad(-26)) * CFrame.new(0.26, 0, -0.42), handAccent)
	part(m, "CenterPin", Vector3.new(0.32, 0.32, 0.32), tilt * CFrame.new(0, 0, -0.44), brass, Enum.Material.Neon, Enum.PartType.Ball)

	return m, Vector3.new(0.34, 0.24, -0.91).Unit, 1.18
end

return DailyClock
