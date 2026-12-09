--!strict

-- Modular 3D HUD Icon: CourierParcel (Harbor Cargo Crate / Parcel Box for Courier HUD Pill)
-- 0-Stud Matte SmoothPlastic + Neon Accent | Anchored | Non-Collidable | Cached by HudIconBuilder

local CourierParcel = {}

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

function CourierParcel.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_CourierParcel"

	local kraft = Color3.fromRGB(198, 146, 86)
	local kraftDark = Color3.fromRGB(148, 102, 54)
	local tape = Color3.fromRGB(234, 202, 138)
	local labelWhite = Color3.fromRGB(246, 248, 252)
	local sealCyan = Color3.fromRGB(88, 232, 255)

	part(m, "BoxBody", Vector3.new(2.08, 1.88, 2.08), CFrame.new(0, -0.06, 0), kraft)
	part(m, "BoxLid", Vector3.new(2.16, 0.28, 2.16), CFrame.new(0, 0.88, 0), kraftDark)
	-- Packing tape strips across top & front
	part(m, "TapeX", Vector3.new(2.22, 0.34, 0.44), CFrame.new(0, 0.90, 0), tape)
	part(m, "TapeFront", Vector3.new(0.44, 1.06, 0.14), CFrame.new(0, 0.44, -1.06), tape)
	-- Crisp shipping label & cyan ghost-courier stamp
	part(m, "Label", Vector3.new(0.84, 0.56, 0.12), CFrame.new(-0.46, -0.32, -1.06), labelWhite)
	part(m, "GhostSeal", Vector3.new(0.32, 0.32, 0.16), CFrame.new(0.56, -0.34, -1.06) * CFrame.Angles(0, 0, math.rad(45)), sealCyan, Enum.Material.Neon)

	return m, Vector3.new(0.62, 0.44, -0.65).Unit, 1.18
end

return CourierParcel
