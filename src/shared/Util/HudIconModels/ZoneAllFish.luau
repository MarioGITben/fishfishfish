--!strict
-- Modular 3D Icon: ZoneAllFish (Trio of colorful fish for Fish Index ALL tab)
local ZoneAllFish = {}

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

function ZoneAllFish.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_ZoneAllFish"

	-- Top Gold Fish
	part(m, "Fish1Body", Vector3.new(1.15, 0.56, 0.42), CFrame.new(-0.18, 0.64, 0.12), Color3.fromRGB(255, 206, 62))
	part(m, "Fish1Tail", Vector3.new(0.38, 0.46, 0.24), CFrame.new(-0.88, 0.64, 0.12), Color3.fromRGB(246, 152, 42))
	-- Mid Cyan Fish
	part(m, "Fish2Body", Vector3.new(1.24, 0.62, 0.44), CFrame.new(0.24, 0.0, -0.18), Color3.fromRGB(64, 214, 255))
	part(m, "Fish2Tail", Vector3.new(0.42, 0.50, 0.24), CFrame.new(0.96, 0.0, -0.18), Color3.fromRGB(36, 158, 224))
	-- Bottom Coral Fish
	part(m, "Fish3Body", Vector3.new(1.10, 0.54, 0.40), CFrame.new(-0.22, -0.64, 0.08), Color3.fromRGB(255, 118, 132))
	part(m, "Fish3Tail", Vector3.new(0.36, 0.44, 0.24), CFrame.new(-0.88, -0.64, 0.08), Color3.fromRGB(224, 72, 92))

	return m, Vector3.new(0.24, 0.20, -0.95).Unit, 1.16
end

return ZoneAllFish
