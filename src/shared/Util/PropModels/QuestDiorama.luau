--!strict

-- Modular 3D Prop: QuestDiorama
-- Cached lightweight MagicaVoxel dioramas for Missions & Quests Overview, Chapter Drill-Down,
-- Daily Missions, and Bounty Habitat showcases.

local PropKit = require(script.Parent:WaitForChild("PropKit"))

local QuestDiorama = {}
local cache: { [string]: Model } = {}

local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, transparency: number?): Part
	return PropKit.makePart({
		parent = parent,
		name = name,
		size = size,
		cf = cf,
		color = color,
		mat = mat,
		transparency = transparency,
		castShadow = false,
	})
end

local function buildRaw(dioramaId: string): Model
	local m = Instance.new("Model")
	m.Name = "QuestDiorama_" .. dioramaId

	local plinthDark = Color3.fromRGB(36, 48, 68)
	local plinthTrim = Color3.fromRGB(64, 80, 108)
	local waterDeep = Color3.fromRGB(34, 144, 198)
	local waterTop = Color3.fromRGB(68, 208, 236)
	local rock = Color3.fromRGB(118, 128, 144)
	local wood = Color3.fromRGB(168, 112, 62)
	local woodDark = Color3.fromRGB(108, 66, 32)
	local sand = Color3.fromRGB(238, 212, 144)
	local gold = Color3.fromRGB(250, 202, 68)
	local amber = Color3.fromRGB(255, 220, 118)

	-- Shared beveled MagicaVoxel ocean plinth
	makePart(m, "Base", Vector3.new(5.1, 0.36, 5.1), CFrame.new(0, -1.24, 0), plinthDark)
	makePart(m, "BaseTrim", Vector3.new(4.82, 0.18, 4.82), CFrame.new(0, -0.97, 0), plinthTrim)
	makePart(m, "SeaDeep", Vector3.new(4.60, 0.28, 4.60), CFrame.new(0, -0.74, 0), waterDeep)
	makePart(m, "SeaSurface", Vector3.new(4.56, 0.16, 4.56), CFrame.new(0, -0.52, 0), waterTop, Enum.Material.SmoothPlastic, 0.22)

	if dioramaId == "MessinaCompany" then
		-- Mediterranean Trading HQ facade with colonnade, tiled terracotta roof, clock emblem & brass quay cargo
		local stucco = Color3.fromRGB(244, 232, 206)
		local terracotta = Color3.fromRGB(198, 92, 58)
		local cobalt = Color3.fromRGB(48, 122, 198)
		makePart(m, "QuayStone", Vector3.new(4.48, 0.42, 2.55), CFrame.new(0, -0.32, 0.96), Color3.fromRGB(186, 178, 162))
		makePart(m, "HQBody", Vector3.new(2.75, 1.56, 1.48), CFrame.new(-0.32, 0.64, 1.38), stucco)
		makePart(m, "HQRoof", Vector3.new(2.96, 0.28, 1.68), CFrame.new(-0.32, 1.54, 1.38), terracotta)
		makePart(m, "HQPediment", Vector3.new(1.24, 0.38, 0.20), CFrame.new(-0.32, 1.82, 0.66), gold, Enum.Material.Metal)
		makePart(m, "HQClock", Vector3.new(0.42, 0.42, 0.10), CFrame.new(-0.32, 1.18, 0.60), amber, Enum.Material.Neon)
		for idx, cx in ipairs({ -1.32, -0.66, 0.02, 0.68 }) do
			makePart(m, "Column_" .. tostring(idx), Vector3.new(0.22, 0.92, 0.22), CFrame.new(cx, 0.32, 0.56), stucco)
		end
		-- Brass-rimmed cargo crates & Messina palm
		makePart(m, "CargoA", Vector3.new(0.76, 0.62, 0.66), CFrame.new(1.52, 0.18, 1.24), wood)
		makePart(m, "CargoB", Vector3.new(0.56, 0.48, 0.54), CFrame.new(1.56, 0.72, 1.24), gold, Enum.Material.Metal)
		makePart(m, "PalmTrunk", Vector3.new(0.20, 1.15, 0.20), CFrame.new(1.76, 0.44, 0.12) * CFrame.Angles(0, 0, math.rad(-10)), woodDark)
		makePart(m, "PalmCrown", Vector3.new(1.06, 0.26, 1.06), CFrame.new(1.86, 1.06, 0.12), Color3.fromRGB(68, 192, 92))
		-- Moored Messina Brigantine hull
		makePart(m, "ShipHull", Vector3.new(1.92, 0.46, 0.96), CFrame.new(-0.48, -0.28, -1.14), Color3.fromRGB(98, 62, 34))
		makePart(m, "ShipTrim", Vector3.new(1.96, 0.10, 1.00), CFrame.new(-0.48, -0.02, -1.14), cobalt)
		makePart(m, "ShipMast", Vector3.new(0.14, 1.22, 0.14), CFrame.new(-0.48, 0.54, -1.14), wood)
		makePart(m, "ShipSail", Vector3.new(0.12, 0.86, 0.78), CFrame.new(-0.34, 0.68, -1.14), Color3.fromRGB(246, 244, 236))
	elseif dioramaId == "CoralBayChapter" then
		-- Turquoise reef shelf + vibrant voxel coral clusters + sandy cove & fishing skiff
		makePart(m, "IslandSand", Vector3.new(2.75, 0.46, 2.65), CFrame.new(-0.88, -0.26, 0.78), sand)
		makePart(m, "Trunk1", Vector3.new(0.24, 1.38, 0.24), CFrame.new(-1.32, 0.64, 0.98) * CFrame.Angles(0, 0, math.rad(10)), wood)
		makePart(m, "Fronds1", Vector3.new(1.26, 0.26, 1.26), CFrame.new(-1.42, 1.38, 0.98), Color3.fromRGB(68, 192, 92))
		makePart(m, "Trunk2", Vector3.new(0.20, 1.08, 0.20), CFrame.new(-0.42, 0.52, 1.34) * CFrame.Angles(0, 0, math.rad(-12)), wood)
		makePart(m, "Fronds2", Vector3.new(1.02, 0.22, 1.02), CFrame.new(-0.32, 1.12, 1.34), Color3.fromRGB(84, 210, 102))
		makePart(m, "CoralPink", Vector3.new(0.56, 0.48, 0.52), CFrame.new(1.24, -0.24, 1.08), Color3.fromRGB(248, 106, 158))
		makePart(m, "CoralOrange", Vector3.new(0.46, 0.58, 0.44), CFrame.new(1.56, -0.18, 0.62), Color3.fromRGB(255, 148, 66))
		makePart(m, "CoralViolet", Vector3.new(0.44, 0.42, 0.44), CFrame.new(-1.38, -0.26, -1.24), Color3.fromRGB(168, 102, 238))
		makePart(m, "Pier", Vector3.new(0.92, 0.20, 1.78), CFrame.new(0.68, -0.14, 0.14), wood)
		makePart(m, "SkiffHull", Vector3.new(0.88, 0.36, 1.46), CFrame.new(1.28, -0.28, -1.08), Color3.fromRGB(242, 244, 248))
		makePart(m, "SkiffCabin", Vector3.new(0.56, 0.38, 0.60), CFrame.new(1.28, 0.06, -1.08), Color3.fromRGB(224, 114, 62))
	elseif dioramaId == "DailyPier" then
		-- Timber pier + notice board with parchment notes + brass lantern + propped fishing rod + swimming fish
		makePart(m, "Shore", Vector3.new(1.85, 0.46, 4.42), CFrame.new(-1.32, -0.26, 0), sand)
		makePart(m, "PierDeck", Vector3.new(2.42, 0.22, 1.56), CFrame.new(0.18, -0.06, 0), wood)
		makePart(m, "PostL", Vector3.new(0.22, 0.96, 0.22), CFrame.new(1.20, -0.26, -0.62), woodDark)
		makePart(m, "PostR", Vector3.new(0.22, 0.96, 0.22), CFrame.new(1.20, -0.26, 0.62), woodDark)
		-- Notice Board on shore with pinned parchment notes
		makePart(m, "BoardPostL", Vector3.new(0.14, 1.15, 0.14), CFrame.new(-1.58, 0.48, -0.44), woodDark)
		makePart(m, "BoardPostR", Vector3.new(0.14, 1.15, 0.14), CFrame.new(-1.58, 0.48, 0.44), woodDark)
		makePart(m, "BoardPanel", Vector3.new(0.16, 0.78, 1.06), CFrame.new(-1.58, 0.78, 0), wood)
		makePart(m, "NoteA", Vector3.new(0.08, 0.36, 0.32), CFrame.new(-1.46, 0.84, -0.22), Color3.fromRGB(248, 238, 198))
		makePart(m, "NoteB", Vector3.new(0.08, 0.34, 0.30), CFrame.new(-1.46, 0.74, 0.22), Color3.fromRGB(252, 224, 138))
		-- Brass Pier Lantern & Propped Bamboo Rod
		makePart(m, "PierLantern", Vector3.new(0.24, 0.26, 0.24), CFrame.new(1.20, 0.34, -0.62), amber, Enum.Material.Neon)
		makePart(m, "Rod", Vector3.new(0.12, 1.72, 0.12), CFrame.new(1.38, 0.70, 0.28) * CFrame.Angles(0, 0, math.rad(-36)), Color3.fromRGB(196, 138, 72))
		makePart(m, "Fish1", Vector3.new(0.54, 0.24, 0.22), CFrame.new(1.48, -0.34, -1.04), gold)
		makePart(m, "Fish2", Vector3.new(0.46, 0.22, 0.20), CFrame.new(0.86, -0.36, 1.32), Color3.fromRGB(255, 112, 148))
	elseif dioramaId == "BountyHabitat" then
		-- Deep basalt trench spires + glowing emerald/violet abyssal vents + trophy boat & brass compass marker
		local basalt = Color3.fromRGB(58, 66, 82)
		makePart(m, "TrenchSpireL", Vector3.new(0.88, 1.32, 0.88), CFrame.new(-1.28, 0.18, 1.06), basalt)
		makePart(m, "TrenchSpireR", Vector3.new(0.76, 1.08, 0.76), CFrame.new(1.34, 0.08, -0.96), basalt)
		makePart(m, "VentEmerald", Vector3.new(0.48, 0.42, 0.48), CFrame.new(-1.18, -0.26, -1.08), Color3.fromRGB(72, 242, 186), Enum.Material.Neon)
		makePart(m, "VentViolet", Vector3.new(0.44, 0.52, 0.44), CFrame.new(1.18, -0.22, 1.02), Color3.fromRGB(178, 92, 255), Enum.Material.Neon)
		makePart(m, "BoatHull", Vector3.new(1.18, 0.42, 1.88), CFrame.new(0, -0.18, 0) * CFrame.Angles(0, math.rad(24), 0), Color3.fromRGB(156, 98, 54))
		makePart(m, "BoatCabin", Vector3.new(0.76, 0.52, 0.76), CFrame.new(0.08, 0.26, 0.18) * CFrame.Angles(0, math.rad(24), 0), Color3.fromRGB(242, 244, 248))
		makePart(m, "Beacon", Vector3.new(0.28, 0.28, 0.28), CFrame.new(0.08, 0.66, 0.18), gold, Enum.Material.Neon)
	else
		-- HarborStory: Striped Harbor Lighthouse + rocky point + mini trawler
		makePart(m, "Headland", Vector3.new(2.25, 0.56, 2.25), CFrame.new(-0.95, -0.20, 0.85), rock)
		makePart(m, "Tower1", Vector3.new(0.96, 0.74, 0.96), CFrame.new(-1.05, 0.42, 0.95), Color3.fromRGB(238, 242, 248))
		makePart(m, "Tower2", Vector3.new(0.86, 0.64, 0.86), CFrame.new(-1.05, 1.12, 0.95), Color3.fromRGB(214, 62, 62))
		makePart(m, "Tower3", Vector3.new(0.78, 0.60, 0.78), CFrame.new(-1.05, 1.74, 0.95), Color3.fromRGB(238, 242, 248))
		makePart(m, "Lantern", Vector3.new(0.62, 0.44, 0.62), CFrame.new(-1.05, 2.26, 0.95), amber, Enum.Material.Neon)
		makePart(m, "Roof", Vector3.new(0.74, 0.34, 0.74), CFrame.new(-1.05, 2.64, 0.95), Color3.fromRGB(214, 62, 62))
		makePart(m, "Trawler", Vector3.new(0.94, 0.42, 1.58), CFrame.new(1.05, -0.24, -0.85) * CFrame.Angles(0, math.rad(-22), 0), Color3.fromRGB(238, 242, 248))
		makePart(m, "TrawlerTop", Vector3.new(0.62, 0.42, 0.68), CFrame.new(1.05, 0.14, -0.85) * CFrame.Angles(0, math.rad(-22), 0), Color3.fromRGB(48, 128, 204))
	end

	PropKit.sanitizeForPreview(m)
	return m
end

function QuestDiorama.build(dioramaId: string): (Model, Vector3, number)
	local key = dioramaId
	local cached = cache[key]
	if not cached then
		cached = buildRaw(key)
		cache[key] = cached
	end
	return cached:Clone(), Vector3.new(0.68, 0.52, -0.68).Unit, 1.22
end

return QuestDiorama
