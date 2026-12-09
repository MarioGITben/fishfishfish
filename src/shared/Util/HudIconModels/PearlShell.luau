--!strict

-- Modular 3D HUD Icon: PearlShell (Golden Scallop Shell Cradling a Luminous Pearl)
-- 0-Stud Matte SmoothPlastic + Neon Accent | Anchored | Non-Collidable | Cached by HudIconBuilder

local PearlShell = {}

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

function PearlShell.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_PearlShell"

	local goldBright = Color3.fromRGB(252, 206, 78)
	local goldMid = Color3.fromRGB(224, 162, 46)
	local goldDark = Color3.fromRGB(168, 108, 28)
	local shellInner = Color3.fromRGB(252, 230, 174)
	local pearlGlow = Color3.fromRGB(255, 248, 232)

	-- Fan of ribbed golden scallop flutes
	part(m, "HingeBase", Vector3.new(1.18, 0.56, 0.92), CFrame.new(0, -0.82, 0.16), goldDark)
	part(m, "ShellInner", Vector3.new(2.26, 1.62, 0.44), CFrame.new(0, 0.04, 0.18), shellInner)
	for i = -2, 2 do
		local ang = math.rad(i * 19)
		local col = if i % 2 == 0 then goldBright else goldMid
		local ribCF = CFrame.new(0, -0.58, 0.38) * CFrame.Angles(0, 0, -ang) * CFrame.new(0, 0.88, 0)
		part(m, "Rib_" .. tostring(i), Vector3.new(0.54, 1.72, 0.42), ribCF, col)
	end
	-- Lower open lip
	part(m, "LowerLip", Vector3.new(2.14, 0.36, 1.12), CFrame.new(0, -0.54, -0.24) * CFrame.Angles(math.rad(14), 0, 0), goldMid)
	-- Luminous glowing pearl nested in the shell
	part(m, "Pearl", Vector3.new(1.02, 1.02, 1.02), CFrame.new(0, -0.08, -0.22), pearlGlow, Enum.Material.Neon, Enum.PartType.Ball)

	return m, Vector3.new(0.28, 0.34, -0.90).Unit, 1.14
end

return PearlShell
