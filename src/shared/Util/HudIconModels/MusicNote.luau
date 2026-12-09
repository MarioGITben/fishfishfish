--!strict

-- Modular 3D Icon: MusicNote (Emerald Eighth-Note Pair for Settings)

local MusicNote = {}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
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

function MusicNote.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_MusicNote"
	local green = Color3.fromRGB(72, 224, 128)
	local bright = Color3.fromRGB(132, 255, 174)

	part(m, "HeadL", Vector3.new(0.82, 0.64, 0.56), CFrame.new(-0.56, -0.82, 0), green, nil, Enum.PartType.Ball)
	part(m, "HeadR", Vector3.new(0.82, 0.64, 0.56), CFrame.new(0.62, -0.58, 0), green, nil, Enum.PartType.Ball)
	part(m, "StemL", Vector3.new(0.26, 1.84, 0.28), CFrame.new(-0.28, 0.08, 0), green)
	part(m, "StemR", Vector3.new(0.26, 1.84, 0.28), CFrame.new(0.90, 0.32, 0), green)
	part(m, "Beam", Vector3.new(1.52, 0.36, 0.34), CFrame.new(0.32, 1.06, 0) * CFrame.Angles(0, 0, math.rad(12)), bright, Enum.Material.Neon)

	return m, Vector3.new(0.24, 0.20, -0.95).Unit, 1.18
end

return MusicNote
