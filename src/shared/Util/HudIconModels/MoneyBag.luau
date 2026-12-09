--!strict

-- Modular 3D Icon: MoneyBag (Tied Golden Coin Sack for Richest Leaderboard Tab)

local MoneyBag = {}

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

function MoneyBag.build(): (Model, Vector3, number)
	local m = Instance.new("Model")
	m.Name = "HudIcon_MoneyBag"
	local sack = Color3.fromRGB(224, 184, 102)
	local sackShade = Color3.fromRGB(168, 128, 58)
	local gold = Color3.fromRGB(255, 212, 58)

	part(m, "Body", Vector3.new(1.75, 1.48, 1.52), CFrame.new(0, -0.34, 0), sack, nil, Enum.PartType.Ball)
	part(m, "Neck", Vector3.new(0.86, 0.28, 0.86), CFrame.new(0, 0.52, 0), sackShade)
	part(m, "Flare", Vector3.new(1.18, 0.44, 1.06), CFrame.new(0, 0.86, 0), sack)
	part(m, "CoinA", Vector3.new(0.68, 0.22, 0.68), CFrame.new(-0.74, -0.78, -0.58), gold, Enum.Material.Neon, Enum.PartType.Cylinder)
	part(m, "CoinB", Vector3.new(0.68, 0.22, 0.68), CFrame.new(-0.74, -0.54, -0.58), gold, nil, Enum.PartType.Cylinder)

	return m, Vector3.new(0.32, 0.24, -0.92).Unit, 1.18
end

return MoneyBag
