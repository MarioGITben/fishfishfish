--!strict

-- Modular 3D HUD Icon: GuideBook (Captain's Field Manual with Gold Bookmark for Guide Dock Tile)
-- 0-Stud Matte SmoothPlastic + Neon Accent | Anchored | Non-Collidable | Cached by HudIconBuilder

local GuideBook = {}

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

function GuideBook.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_GuideBook"

	local coverBlue = Color3.fromRGB(48, 128, 198)
	local spineDark = Color3.fromRGB(28, 82, 142)
	local pages = Color3.fromRGB(246, 238, 214)
	local gold = Color3.fromRGB(255, 208, 62)
	local ribbonRed = Color3.fromRGB(238, 72, 72)

	local tilt = CFrame.Angles(math.rad(-10), math.rad(14), math.rad(6))
	part(m, "BackCover", Vector3.new(2.04, 2.48, 0.24), tilt * CFrame.new(0, 0, 0.36), coverBlue)
	part(m, "Pages", Vector3.new(1.88, 2.28, 0.50), tilt * CFrame.new(0.08, 0, 0.04), pages)
	part(m, "FrontCover", Vector3.new(2.04, 2.48, 0.24), tilt * CFrame.new(0, 0, -0.32), coverBlue)
	part(m, "Spine", Vector3.new(0.36, 2.52, 0.94), tilt * CFrame.new(-0.96, 0, 0.02), spineDark)
	-- Compass rose / anchor emblem on front cover
	part(m, "Emblem", Vector3.new(0.96, 0.96, 0.16), tilt * CFrame.new(0.04, 0.12, -0.46) * CFrame.Angles(0, 0, math.rad(45)), gold, Enum.Material.Neon)
	part(m, "EmblemBar", Vector3.new(1.16, 0.22, 0.14), tilt * CFrame.new(0.04, -0.66, -0.46), gold)
	-- Hanging crimson ribbon bookmark
	part(m, "Bookmark", Vector3.new(0.34, 0.72, 0.16), tilt * CFrame.new(0.46, -1.32, 0.02), ribbonRed)

	return m, Vector3.new(0.44, 0.28, -0.85).Unit, 1.18
end

return GuideBook
