--!strict
-- Modular 3D Icon: DailyMissionClock (Blue-rimmed harbor clock for Dailies tab)
local DailyMissionClock = {}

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

function DailyMissionClock.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_DailyMissionClock"
	local rim = Color3.fromRGB(78, 174, 244)
	local face = Color3.fromRGB(238, 246, 255)
	local hand = Color3.fromRGB(28, 48, 78)

	part(m, "Case", Vector3.new(1.78, 1.78, 0.34), CFrame.new(0, 0, 0.06), rim)
	part(m, "Dial", Vector3.new(1.42, 1.42, 0.38), CFrame.new(0, 0, 0), face)
	part(m, "TopKnob", Vector3.new(0.42, 0.24, 0.28), CFrame.new(0, 0.98, 0.04), Color3.fromRGB(246, 198, 68), Enum.Material.Metal)
	part(m, "HandH", Vector3.new(0.16, 0.56, 0.44), CFrame.new(0, 0.22, -0.02), hand)
	part(m, "HandM", Vector3.new(0.48, 0.16, 0.44), CFrame.new(0.18, 0, -0.02), hand)

	return m, Vector3.new(0.26, 0.20, -0.94).Unit, 1.18
end

return DailyMissionClock
