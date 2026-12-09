--!strict

-- Modular 3D HUD Icon: CashStack (Emerald Banknote Bundle with Gold Band)
-- 0-Stud Matte SmoothPlastic + Neon Accent | Anchored | Non-Collidable | Cached by HudIconBuilder

local CashStack = {}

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

function CashStack.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_CashStack"

	local billDark = Color3.fromRGB(36, 152, 74)
	local billMid = Color3.fromRGB(58, 198, 102)
	local billLight = Color3.fromRGB(114, 236, 146)
	local cream = Color3.fromRGB(246, 240, 212)
	local gold = Color3.fromRGB(255, 208, 62)

	local tilt = CFrame.Angles(math.rad(-14), math.rad(16), math.rad(-10))
	-- Lower stacked bills
	part(m, "BillBottom", Vector3.new(2.50, 0.34, 1.46), tilt * CFrame.new(0, -0.44, 0.06), billDark)
	part(m, "BillEdge1", Vector3.new(2.44, 0.22, 1.42), tilt * CFrame.new(0, -0.18, 0.03), cream)
	part(m, "BillMid", Vector3.new(2.50, 0.34, 1.46), tilt * CFrame.new(0, 0.08, 0), billMid)
	part(m, "BillTop", Vector3.new(2.54, 0.30, 1.48), tilt * CFrame.new(0, 0.38, -0.02), billLight)
	-- Inner currency frame & center medallion
	part(m, "TopTrim", Vector3.new(2.14, 0.08, 1.12), tilt * CFrame.new(0, 0.56, -0.02), billDark)
	part(m, "CenterSeal", Vector3.new(0.68, 0.12, 0.68), tilt * CFrame.new(0, 0.58, -0.02) * CFrame.Angles(0, math.rad(45), 0), gold, Enum.Material.Neon)
	-- Crisp gold currency strap wrapping around the stack
	part(m, "Strap", Vector3.new(0.56, 1.24, 1.56), tilt * CFrame.new(0, -0.02, 0.02), gold)
	part(m, "StrapCrest", Vector3.new(0.62, 0.24, 0.18), tilt * CFrame.new(0, 0.04, -0.78), cream)

	return m, Vector3.new(0.46, 0.52, -0.72).Unit, 1.15
end

return CashStack
