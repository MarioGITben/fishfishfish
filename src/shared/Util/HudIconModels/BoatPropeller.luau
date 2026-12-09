--!strict

-- Modular 3D HUD Icon: BoatPropeller (3-Blade Marine Steel Propeller for Speedometer Badge)
-- 0-Stud Matte SmoothPlastic + Neon Accent | Anchored | Non-Collidable | Cached by HudIconBuilder

local BoatPropeller = {}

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

function BoatPropeller.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_BoatPropeller"

	local steel = Color3.fromRGB(204, 220, 238)
	local steelDark = Color3.fromRGB(122, 148, 178)
	local cyanCore = Color3.fromRGB(96, 224, 255)

	part(m, "Hub", Vector3.new(0.56, 0.72, 0.72), CFrame.Angles(0, math.rad(90), 0), steelDark, nil, Enum.PartType.Cylinder)
	part(m, "Cap", Vector3.new(0.46, 0.46, 0.46), CFrame.new(0, 0, -0.26), cyanCore, Enum.Material.Neon, Enum.PartType.Ball)
	for i = 0, 2 do
		local ang = math.rad(i * 120 + 20)
		local rootCF = CFrame.Angles(0, 0, ang) * CFrame.new(0, 0.52, 0) * CFrame.Angles(0, math.rad(22), 0)
		part(m, "BladeRoot_" .. tostring(i), Vector3.new(0.44, 0.62, 0.16), rootCF, steelDark)
		local tipCF = CFrame.Angles(0, 0, ang) * CFrame.new(0.14, 0.96, -0.04) * CFrame.Angles(0, math.rad(26), math.rad(-14))
		part(m, "BladeTip_" .. tostring(i), Vector3.new(0.76, 0.66, 0.14), tipCF, steel)
	end

	return m, Vector3.new(0.18, 0.18, -0.96).Unit, 1.16
end

return BoatPropeller
