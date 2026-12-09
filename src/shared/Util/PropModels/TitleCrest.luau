--!strict

-- Modular 3D Prestige Title Crest Builder (single source of truth for ShopPreviewBuilder & Inventory Titles)
-- Zero Studs surfaces, SmoothPlastic / Metal / Neon accents, non-collidable, CastShadow = false.

local PropKit = require(script.Parent:WaitForChild("PropKit"))
local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	return PropKit.makePart({
		parent = parent,
		name = name,
		size = size,
		cf = cf,
		color = color,
		mat = mat,
	})
end

local TitleCrest = {}
local templateCache: { [string]: Model } = {}

local function buildRaw(titleId: string): Model
	local m = Instance.new("Model")
	m.Name = "PreviewTitle_" .. titleId
	local gold = Color3.fromRGB(248, 198, 62)

	if titleId == "HarborArchivist" then
		-- Gilded Open Archivist Tome w/ emerald ribbon
		makePart(m, "CoverL", Vector3.new(1.35, 0.22, 1.95), CFrame.new(-0.62, -0.15, 0) * CFrame.Angles(0, 0, math.rad(-18)), Color3.fromRGB(128, 72, 34))
		makePart(m, "CoverR", Vector3.new(1.35, 0.22, 1.95), CFrame.new(0.62, -0.15, 0) * CFrame.Angles(0, 0, math.rad(18)), Color3.fromRGB(128, 72, 34))
		makePart(m, "PagesL", Vector3.new(1.18, 0.24, 1.72), CFrame.new(-0.56, 0.04, 0) * CFrame.Angles(0, 0, math.rad(-18)), Color3.fromRGB(248, 242, 224))
		makePart(m, "PagesR", Vector3.new(1.18, 0.24, 1.72), CFrame.new(0.56, 0.04, 0) * CFrame.Angles(0, 0, math.rad(18)), Color3.fromRGB(248, 242, 224))
		makePart(m, "Spine", Vector3.new(0.32, 0.34, 2.02), CFrame.new(0, -0.32, 0), gold, Enum.Material.Metal)
		makePart(m, "Ribbon", Vector3.new(0.24, 0.12, 1.85), CFrame.new(0.24, 0.18, 0.15), Color3.fromRGB(78, 236, 182), Enum.Material.Neon)
	elseif titleId == "SovereignOfTheTides" then
		-- Golden Sovereign Crown w/ crimson velvet & solar gems
		makePart(m, "Band", Vector3.new(2.25, 0.62, 2.25), CFrame.new(0, -0.45, 0), gold, Enum.Material.Metal)
		makePart(m, "Velvet", Vector3.new(1.72, 0.78, 1.72), CFrame.new(0, 0.05, 0), Color3.fromRGB(168, 36, 48))
		for idx, pos in ipairs({
			Vector3.new(-0.95, 0.25, -0.95),
			Vector3.new(0.95, 0.25, -0.95),
			Vector3.new(-0.95, 0.25, 0.95),
			Vector3.new(0.95, 0.25, 0.95),
			Vector3.new(0, 0.42, -1.02),
		}) do
			makePart(m, "CrownSpike_" .. tostring(idx), Vector3.new(0.34, 0.92, 0.34), CFrame.new(pos), Color3.fromRGB(255, 224, 78), Enum.Material.Neon)
		end
		makePart(m, "SolarGem", Vector3.new(0.46, 0.46, 0.22), CFrame.new(0, -0.42, -1.16) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 148, 44), Enum.Material.Neon)
	elseif titleId == "OceanLegend" then
		-- Cresting Aqua Wave & Sapphire Compass Medallion
		makePart(m, "Disc", Vector3.new(2.2, 2.2, 0.34), CFrame.new(0, 0, 0), Color3.fromRGB(26, 78, 178))
		makePart(m, "RimH", Vector3.new(2.45, 0.26, 0.42), CFrame.new(0, 0, 0), Color3.fromRGB(78, 236, 255), Enum.Material.Neon)
		makePart(m, "RimV", Vector3.new(0.26, 2.45, 0.42), CFrame.new(0, 0, 0), Color3.fromRGB(78, 236, 255), Enum.Material.Neon)
		makePart(m, "WaveA", Vector3.new(1.55, 0.52, 0.54), CFrame.new(0, -0.35, -0.12) * CFrame.Angles(0, 0, math.rad(14)), Color3.fromRGB(64, 218, 255), Enum.Material.Neon)
		makePart(m, "WaveB", Vector3.new(1.15, 0.42, 0.56), CFrame.new(0.18, 0.28, -0.14) * CFrame.Angles(0, 0, math.rad(-22)), Color3.fromRGB(214, 252, 255), Enum.Material.Neon)
	elseif titleId == "MythicChampion" then
		-- Golden Poseidon Trident w/ glowing cyan & magenta mythic gems
		makePart(m, "Shaft", Vector3.new(0.26, 2.65, 0.26), CFrame.new(0, -0.35, 0), gold, Enum.Material.Metal)
		makePart(m, "Cross", Vector3.new(1.85, 0.28, 0.30), CFrame.new(0, 0.55, 0), gold, Enum.Material.Metal)
		makePart(m, "ProngC", Vector3.new(0.28, 1.35, 0.28), CFrame.new(0, 1.15, 0), Color3.fromRGB(255, 226, 86), Enum.Material.Neon)
		makePart(m, "ProngL", Vector3.new(0.22, 1.05, 0.22), CFrame.new(-0.82, 1.02, 0), Color3.fromRGB(84, 244, 255), Enum.Material.Neon)
		makePart(m, "ProngR", Vector3.new(0.22, 1.05, 0.22), CFrame.new(0.82, 1.02, 0), Color3.fromRGB(255, 108, 226), Enum.Material.Neon)
		makePart(m, "CenterGem", Vector3.new(0.42, 0.42, 0.42), CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 255, 255), Enum.Material.Neon)
	elseif titleId == "PrismOfTheFirstSea" then
		-- Faceted Rainbow Prism Crystal w/ floating golden star shards
		makePart(m, "PrismCore", Vector3.new(1.18, 2.25, 1.18), CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(12), math.rad(45), math.rad(10)), Color3.fromRGB(92, 244, 255), Enum.Material.Neon)
		makePart(m, "BandA", Vector3.new(1.62, 0.22, 1.62), CFrame.new(0, 0.28, 0) * CFrame.Angles(math.rad(18), 0, math.rad(-14)), Color3.fromRGB(255, 98, 214), Enum.Material.Neon)
		makePart(m, "BandB", Vector3.new(1.62, 0.22, 1.62), CFrame.new(0, -0.28, 0) * CFrame.Angles(math.rad(-18), 0, math.rad(14)), Color3.fromRGB(255, 224, 78), Enum.Material.Neon)
		makePart(m, "ShardL", Vector3.new(0.32, 0.62, 0.32), CFrame.new(-1.12, 0.42, 0) * CFrame.Angles(0, 0, math.rad(25)), Color3.fromRGB(182, 114, 255), Enum.Material.Neon)
		makePart(m, "ShardR", Vector3.new(0.32, 0.62, 0.32), CFrame.new(1.12, -0.32, 0) * CFrame.Angles(0, 0, math.rad(-25)), Color3.fromRGB(255, 224, 78), Enum.Material.Neon)
	else
		-- AbyssalLaureate: Cosmic Star-Laurel Halo & Abyssal Nebula Orb
		makePart(m, "Core", Vector3.new(1.32, 1.32, 1.32), CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(35), math.rad(45), 0), Color3.fromRGB(132, 92, 255), Enum.Material.Neon)
		makePart(m, "RingA", Vector3.new(2.35, 0.18, 2.35), CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(28), 0, math.rad(22)), Color3.fromRGB(78, 242, 255), Enum.Material.Neon)
		makePart(m, "RingB", Vector3.new(2.35, 0.18, 2.35), CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(-28), 0, math.rad(-22)), Color3.fromRGB(218, 248, 255), Enum.Material.Neon)
		makePart(m, "CrownStar", Vector3.new(0.46, 0.46, 0.46), CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, math.rad(45)), gold, Enum.Material.Neon)
	end

	PropKit.sanitizeForPreview(m)
	return m
end

function TitleCrest.buildPreview(titleId: string): Model
	local cached = templateCache[titleId]
	if not cached then
		cached = buildRaw(titleId)
		templateCache[titleId] = cached
	end
	return cached:Clone()
end

return TitleCrest
