--!strict
-- Modular 3D Icon: BountyFlameTarget (Flaming bounty target crest for Bounties tab)
local BountyFlameTarget = {}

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

function BountyFlameTarget.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_BountyFlameTarget"
	local flame = Color3.fromRGB(255, 128, 42)
	local gold = Color3.fromRGB(255, 206, 68)
	local ring = Color3.fromRGB(224, 62, 72)

	part(m, "FlameBack", Vector3.new(1.24, 1.62, 0.26), CFrame.new(0, 0.18, 0.10), flame, Enum.Material.Neon)
	part(m, "OuterRing", Vector3.new(1.56, 1.56, 0.28), CFrame.new(0, -0.08, 0), ring)
	part(m, "MidRing", Vector3.new(1.06, 1.06, 0.32), CFrame.new(0, -0.08, -0.02), Color3.fromRGB(246, 248, 255))
	part(m, "Bullseye", Vector3.new(0.48, 0.48, 0.36), CFrame.new(0, -0.08, -0.04), gold, Enum.Material.Neon)
	part(m, "FlameTip", Vector3.new(0.56, 0.56, 0.24), CFrame.new(0, 0.94, 0.04) * CFrame.Angles(0, 0, math.rad(45)), gold, Enum.Material.Neon)

	return m, Vector3.new(0.24, 0.20, -0.95).Unit, 1.18
end

return BountyFlameTarget
