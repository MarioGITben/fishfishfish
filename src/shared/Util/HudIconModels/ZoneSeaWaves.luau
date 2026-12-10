--!strict
-- Modular 3D Icon: ZoneSeaWaves (Cresting ocean waves for Deep Ocean tab)
local ZoneSeaWaves = {}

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

function ZoneSeaWaves.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_ZoneSeaWaves"
	local deep = Color3.fromRGB(28, 112, 204)
	local mid = Color3.fromRGB(52, 168, 238)
	local foam = Color3.fromRGB(224, 248, 255)

	part(m, "Base", Vector3.new(2.1, 0.48, 1.1), CFrame.new(0, -0.48, 0), deep)
	part(m, "WaveBack", Vector3.new(1.5, 0.72, 0.46), CFrame.new(-0.24, -0.06, 0.22), mid)
	part(m, "WaveCrest", Vector3.new(1.1, 0.88, 0.48), CFrame.new(0.28, 0.14, -0.14), mid)
	part(m, "Foam1", Vector3.new(0.92, 0.24, 0.52), CFrame.new(0.32, 0.58, -0.16), foam)
	part(m, "Foam2", Vector3.new(0.68, 0.20, 0.50), CFrame.new(-0.36, 0.28, 0.22), foam)

	return m, Vector3.new(0.38, 0.28, -0.88).Unit, 1.18
end

return ZoneSeaWaves
