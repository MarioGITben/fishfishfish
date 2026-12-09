--!strict

-- Modular 3D Icon: SoundSpeaker (Audio Speaker + Sound Wave Arcs for Settings)

local SoundSpeaker = {}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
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

function SoundSpeaker.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_SoundSpeaker"
	local body = Color3.fromRGB(162, 178, 198)
	local dark = Color3.fromRGB(78, 92, 114)
	local wave = Color3.fromRGB(224, 242, 255)

	part(m, "Box", Vector3.new(0.86, 1.06, 0.96), CFrame.new(-0.62, 0, 0), dark)
	part(m, "Cone", Vector3.new(0.88, 1.62, 1.24), CFrame.new(-0.04, 0, 0), body)
	part(m, "ConeLip", Vector3.new(0.24, 1.84, 1.38), CFrame.new(0.38, 0, 0), dark)
	part(m, "Wave1", Vector3.new(0.18, 0.96, 0.24), CFrame.new(0.84, 0, 0), wave, Enum.Material.Neon)
	part(m, "Wave2", Vector3.new(0.18, 1.54, 0.24), CFrame.new(1.22, 0, 0), wave, Enum.Material.Neon)

	return m, Vector3.new(0.26, 0.22, -0.94).Unit, 1.18
end

return SoundSpeaker
