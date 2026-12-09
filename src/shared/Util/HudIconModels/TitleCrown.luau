--!strict

-- Modular 3D Icon: TitleCrown (Golden Sovereign Crown for Inventory Titles Tab)

local TitleCrown = {}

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

function TitleCrown.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_TitleCrown"
	local gold = Color3.fromRGB(255, 206, 52)
	local goldDark = Color3.fromRGB(204, 146, 28)
	local gemCyan = Color3.fromRGB(78, 236, 255)
	local gemRed = Color3.fromRGB(238, 66, 76)

	part(m, "Band", Vector3.new(2.2, 0.62, 1.65), CFrame.new(0, -0.52, 0), goldDark)
	part(m, "PeakL", Vector3.new(0.56, 0.96, 0.44), CFrame.new(-0.82, 0.24, -0.56), gold)
	part(m, "PeakC", Vector3.new(0.64, 1.24, 0.48), CFrame.new(0, 0.38, -0.56), gold)
	part(m, "PeakR", Vector3.new(0.56, 0.96, 0.44), CFrame.new(0.82, 0.24, -0.56), gold)
	part(m, "GemC", Vector3.new(0.36, 0.36, 0.16), CFrame.new(0, -0.48, -0.88) * CFrame.Angles(0, 0, math.rad(45)), gemCyan, Enum.Material.Neon)
	part(m, "GemTop", Vector3.new(0.30, 0.30, 0.24), CFrame.new(0, 1.10, -0.56) * CFrame.Angles(0, 0, math.rad(45)), gemRed, Enum.Material.Neon)

	return m, Vector3.new(0.36, 0.28, -0.89).Unit, 1.18
end

return TitleCrown
