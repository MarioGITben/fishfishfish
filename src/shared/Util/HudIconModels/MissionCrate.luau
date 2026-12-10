--!strict
-- Modular 3D Icon: MissionCrate (Wooden harbor supply crate for Daily/Delivery missions)
local MissionCrate = {}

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

function MissionCrate.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_MissionCrate"
	local wood = Color3.fromRGB(178, 126, 72)
	local frame = Color3.fromRGB(124, 82, 42)

	part(m, "Core", Vector3.new(1.48, 1.48, 1.48), CFrame.new(0, 0, 0), wood)
	part(m, "TopRim", Vector3.new(1.62, 0.22, 1.62), CFrame.new(0, 0.68, 0), frame)
	part(m, "BotRim", Vector3.new(1.62, 0.22, 1.62), CFrame.new(0, -0.68, 0), frame)
	part(m, "BraceF", Vector3.new(1.56, 0.22, 0.16), CFrame.new(0, 0, -0.72) * CFrame.Angles(0, 0, math.rad(40)), frame)
	part(m, "BraceR", Vector3.new(0.16, 0.22, 1.56), CFrame.new(0.72, 0, 0) * CFrame.Angles(math.rad(40), 0, 0), frame)

	return m, Vector3.new(0.64, 0.44, -0.63).Unit, 1.18
end

return MissionCrate
