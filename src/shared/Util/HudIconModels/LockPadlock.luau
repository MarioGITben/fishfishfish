--!strict

-- Modular 3D HUD Icon: LockPadlock (Brushed-Steel Padlock for Hotbar Slot 1 & Locked Fish)
-- 0-Stud Matte SmoothPlastic + Neon Accent | Anchored | Non-Collidable | Cached by HudIconBuilder

local LockPadlock = {}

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

function LockPadlock.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_LockPadlock"

	local steelLight = Color3.fromRGB(178, 206, 236)
	local steelMid = Color3.fromRGB(118, 152, 192)
	local steelDark = Color3.fromRGB(36, 54, 78)

	-- Padlock body
	part(m, "Body", Vector3.new(1.76, 1.38, 0.72), CFrame.new(0, -0.42, 0), steelLight)
	part(m, "BodyBand", Vector3.new(1.82, 0.28, 0.76), CFrame.new(0, -0.78, 0), steelMid)
	-- Shackle arch
	part(m, "ShackleL", Vector3.new(0.28, 0.96, 0.30), CFrame.new(-0.48, 0.66, 0), steelMid)
	part(m, "ShackleR", Vector3.new(0.28, 0.96, 0.30), CFrame.new(0.48, 0.66, 0), steelMid)
	part(m, "ShackleTop", Vector3.new(1.24, 0.28, 0.30), CFrame.new(0, 1.06, 0), steelLight)
	-- Keyhole
	part(m, "KeyholeTop", Vector3.new(0.32, 0.32, 0.16), CFrame.new(0, -0.26, -0.36), steelDark, nil, Enum.PartType.Ball)
	part(m, "KeyholeSlot", Vector3.new(0.18, 0.42, 0.14), CFrame.new(0, -0.50, -0.36), steelDark)

	return m, Vector3.new(0.24, 0.20, -0.95).Unit, 1.16
end

return LockPadlock
