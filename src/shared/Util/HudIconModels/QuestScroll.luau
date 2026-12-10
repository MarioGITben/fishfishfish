--!strict
-- Modular 3D Icon: QuestScroll (Rolled parchment scroll with gold seal for Questlines tab)
local QuestScroll = {}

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

function QuestScroll.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_QuestScroll"
	local paper = Color3.fromRGB(244, 232, 198)
	local roll = Color3.fromRGB(214, 194, 146)
	local seal = Color3.fromRGB(58, 174, 232)

	part(m, "Sheet", Vector3.new(1.38, 1.56, 0.22), CFrame.new(0, 0, 0), paper)
	part(m, "TopRoll", Vector3.new(1.66, 0.36, 0.38), CFrame.new(0, 0.78, 0), roll)
	part(m, "BotRoll", Vector3.new(1.66, 0.36, 0.38), CFrame.new(0, -0.78, 0), roll)
	part(m, "Ink1", Vector3.new(0.88, 0.14, 0.26), CFrame.new(0, 0.28, -0.02), Color3.fromRGB(112, 92, 68))
	part(m, "Seal", Vector3.new(0.46, 0.46, 0.28), CFrame.new(0, -0.18, -0.06), seal, Enum.Material.Neon)

	return m, Vector3.new(0.28, 0.22, -0.93).Unit, 1.18
end

return QuestScroll
