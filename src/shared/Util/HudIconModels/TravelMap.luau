--!strict

-- Modular 3D HUD Icon: TravelMap (Folded Nautical Chart with Island & Red Pin for Travel Dock Tile)
-- 0-Stud Matte SmoothPlastic + Neon Accent | Anchored | Non-Collidable | Cached by HudIconBuilder

local TravelMap = {}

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

function TravelMap.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_TravelMap"

	local seaBlue = Color3.fromRGB(56, 174, 224)
	local parchment = Color3.fromRGB(242, 224, 178)
	local islandGreen = Color3.fromRGB(78, 198, 96)
	local pinRed = Color3.fromRGB(242, 68, 68)
	local pinGlow = Color3.fromRGB(255, 224, 108)

	-- Tri-fold accordion map panels
	part(m, "PanelL", Vector3.new(0.86, 1.96, 0.22), CFrame.new(-0.78, -0.04, 0.14) * CFrame.Angles(0, math.rad(22), 0), parchment)
	part(m, "PanelC", Vector3.new(0.88, 1.96, 0.22), CFrame.new(0, -0.04, -0.06) * CFrame.Angles(0, math.rad(-18), 0), seaBlue)
	part(m, "PanelR", Vector3.new(0.86, 1.96, 0.22), CFrame.new(0.78, -0.04, 0.12) * CFrame.Angles(0, math.rad(20), 0), parchment)
	-- Island silhouettes on map face
	part(m, "IslandL", Vector3.new(0.56, 0.72, 0.16), CFrame.new(-0.74, 0.22, -0.04) * CFrame.Angles(0, math.rad(22), 0), islandGreen)
	part(m, "IslandR", Vector3.new(0.58, 0.84, 0.16), CFrame.new(0.74, -0.22, -0.04) * CFrame.Angles(0, math.rad(20), 0), islandGreen)
	-- Red GPS waypoint marker popping forward
	part(m, "PinHead", Vector3.new(0.62, 0.62, 0.34), CFrame.new(0.06, 0.44, -0.34), pinRed, Enum.Material.Neon, Enum.PartType.Ball)
	part(m, "PinTip", Vector3.new(0.24, 0.56, 0.24), CFrame.new(0.06, 0.02, -0.32), pinRed)
	part(m, "PinCore", Vector3.new(0.26, 0.26, 0.26), CFrame.new(0.06, 0.44, -0.48), pinGlow, Enum.Material.Neon, Enum.PartType.Ball)

	return m, Vector3.new(0.32, 0.28, -0.90).Unit, 1.18
end

return TravelMap
