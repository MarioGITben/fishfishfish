--!strict

-- Modular 3D Icon: GraphicIsland (Sunny Palm Island & Water Tile for Graphic Settings)

local GraphicIsland = {}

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

function GraphicIsland.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_GraphicIsland"
	local sea = Color3.fromRGB(48, 184, 224)
	local sand = Color3.fromRGB(242, 212, 132)
	local trunk = Color3.fromRGB(154, 96, 48)
	local leaf = Color3.fromRGB(72, 198, 86)
	local sun = Color3.fromRGB(255, 218, 66)

	part(m, "Sea", Vector3.new(2.4, 0.36, 2.0), CFrame.new(0, -0.88, 0), sea)
	part(m, "Sand", Vector3.new(1.56, 0.44, 1.42), CFrame.new(-0.18, -0.54, 0.08), sand)
	part(m, "Trunk", Vector3.new(0.28, 1.18, 0.28), CFrame.new(-0.24, 0.22, 0.08) * CFrame.Angles(0, 0, math.rad(12)), trunk)
	part(m, "LeafL", Vector3.new(0.96, 0.24, 0.44), CFrame.new(-0.72, 0.82, 0.08) * CFrame.Angles(0, 0, math.rad(22)), leaf)
	part(m, "LeafR", Vector3.new(0.96, 0.24, 0.44), CFrame.new(0.12, 0.84, 0.08) * CFrame.Angles(0, 0, math.rad(-18)), leaf)
	part(m, "Sun", Vector3.new(0.76, 0.76, 0.76), CFrame.new(0.84, 0.88, 0.24), sun, Enum.Material.Neon, Enum.PartType.Ball)

	return m, Vector3.new(0.32, 0.28, -0.90).Unit, 1.18
end

return GraphicIsland
