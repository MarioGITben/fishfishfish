--!strict

-- Modular 3D HUD Icon: ShipWheel (Nautical Brass & Mahogany Helm Wheel for Boat Anchor Pill)
-- 0-Stud Matte SmoothPlastic + Neon Accent | Anchored | Non-Collidable | Cached by HudIconBuilder

local ShipWheel = {}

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

function ShipWheel.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_ShipWheel"

	local wood = Color3.fromRGB(168, 114, 58)
	local brass = Color3.fromRGB(246, 198, 66)
	local hubDark = Color3.fromRGB(48, 64, 86)

	-- Center brass hub
	part(m, "Hub", Vector3.new(0.46, 0.78, 0.78), CFrame.Angles(0, math.rad(90), 0), brass, nil, Enum.PartType.Cylinder)
	part(m, "HubCap", Vector3.new(0.54, 0.36, 0.36), CFrame.Angles(0, math.rad(90), 0), hubDark, nil, Enum.PartType.Cylinder)
	-- 8 octagonal rim segments + 8 handles radiating out
	for i = 0, 7 do
		local ang = math.rad(i * 45)
		local spokeCF = CFrame.Angles(0, 0, ang) * CFrame.new(0, 0.66, 0)
		part(m, "Spoke_" .. tostring(i), Vector3.new(0.18, 1.32, 0.20), spokeCF, wood)
		local rimCF = CFrame.Angles(0, 0, ang + math.rad(22.5)) * CFrame.new(0, 0.88, 0)
		part(m, "Rim_" .. tostring(i), Vector3.new(0.76, 0.24, 0.26), rimCF, if i % 2 == 0 then wood else brass)
		local gripCF = CFrame.Angles(0, 0, ang) * CFrame.new(0, 1.32, 0)
		part(m, "Grip_" .. tostring(i), Vector3.new(0.24, 0.26, 0.24), gripCF, brass)
	end

	return m, Vector3.new(0.22, 0.22, -0.95).Unit, 1.15
end

return ShipWheel
