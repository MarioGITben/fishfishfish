--!strict

-- Modular 3D HUD Icon: AutoRobot (Cute Harbor Automaton Bot Head for Auto Dock Tile)
-- 0-Stud Matte SmoothPlastic + Neon Accent | Anchored | Non-Collidable | Cached by HudIconBuilder

local AutoRobot = {}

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

function AutoRobot.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_AutoRobot"

	local shellWhite = Color3.fromRGB(236, 242, 250)
	local shellShade = Color3.fromRGB(168, 184, 204)
	local visorDark = Color3.fromRGB(22, 34, 52)
	local eyeCyan = Color3.fromRGB(78, 236, 255)
	local goldAccent = Color3.fromRGB(255, 206, 66)

	-- Rounded chunky automaton head
	part(m, "Head", Vector3.new(2.04, 1.66, 1.62), CFrame.new(0, -0.06, 0), shellWhite)
	part(m, "EarL", Vector3.new(0.32, 0.78, 0.72), CFrame.new(-1.14, -0.04, 0), shellShade)
	part(m, "EarR", Vector3.new(0.32, 0.78, 0.72), CFrame.new(1.14, -0.04, 0), shellShade)
	part(m, "Visor", Vector3.new(1.66, 0.94, 0.24), CFrame.new(0, 0.04, -0.78), visorDark)
	-- Glowing cyan robot eyes & happy smile bar
	part(m, "EyeL", Vector3.new(0.36, 0.36, 0.22), CFrame.new(-0.42, 0.14, -0.86), eyeCyan, Enum.Material.Neon, Enum.PartType.Ball)
	part(m, "EyeR", Vector3.new(0.36, 0.36, 0.22), CFrame.new(0.42, 0.14, -0.86), eyeCyan, Enum.Material.Neon, Enum.PartType.Ball)
	part(m, "Mouth", Vector3.new(0.68, 0.16, 0.18), CFrame.new(0, -0.24, -0.86), eyeCyan, Enum.Material.Neon)
	-- Antenna mast & glowing beacon tip
	part(m, "Antenna", Vector3.new(0.22, 0.64, 0.22), CFrame.new(0, 1.04, 0), shellShade)
	part(m, "AntennaBulb", Vector3.new(0.46, 0.46, 0.46), CFrame.new(0, 1.44, 0), goldAccent, Enum.Material.Neon, Enum.PartType.Ball)
	-- Small neck collar
	part(m, "Collar", Vector3.new(1.16, 0.34, 1.02), CFrame.new(0, -1.02, 0), shellShade)

	return m, Vector3.new(0.36, 0.24, -0.90).Unit, 1.18
end

return AutoRobot
