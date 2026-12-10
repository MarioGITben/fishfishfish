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
	})
end

local function buildRaw(dioramaId: string): Model
	local m = Instance.new("Model")
	m.Name = "QuestDiorama_" .. dioramaId
	local water = Color3.fromRGB(54, 174, 224)
	local rock = Color3.fromRGB(118, 128, 144)
	local wood = Color3.fromRGB(168, 112, 62)
	local sand = Color3.fromRGB(236, 208, 142)

	-- Shared ocean base slab
	makePart(m, "Base", Vector3.new(4.8, 0.42, 4.8), CFrame.new(0, -1.1, 0), Color3.fromRGB(28, 52, 82))
	makePart(m, "Sea", Vector3.new(4.5, 0.48, 4.5), CFrame.new(0, -0.68, 0), water, Enum.Material.SmoothPlastic, 0.18)

	if dioramaId == "MessinaCompany" then
		-- Cargo pier + yellow crane + colorful shipping containers
		makePart(m, "Pier", Vector3.new(4.2, 0.45, 2.2), CFrame.new(0, -0.24, 0.9), rock)
		makePart(m, "CrateRed", Vector3.new(1.1, 0.72, 0.82), CFrame.new(-1.1, 0.34, 1.1), Color3.fromRGB(214, 72, 68))
		makePart(m, "CrateBlue", Vector3.new(1.1, 0.72, 0.82), CFrame.new(0.1, 0.34, 1.1), Color3.fromRGB(52, 138, 214))
		makePart(m, "CrateGold", Vector3.new(1.0, 0.68, 0.78), CFrame.new(-0.5, 1.04, 1.1), Color3.fromRGB(238, 182, 52))
		makePart(m, "CraneMast", Vector3.new(0.32, 2.4, 0.32), CFrame.new(1.35, 1.18, 1.25), Color3.fromRGB(242, 188, 46))
		makePart(m, "CraneBoom", Vector3.new(2.2, 0.26, 0.28), CFrame.new(0.45, 2.28, 0.55) * CFrame.Angles(0, math.rad(28), 0), Color3.fromRGB(242, 188, 46))
		makePart(m, "Hull", Vector3.new(1.8, 0.55, 1.05), CFrame.new(-0.4, -0.25, -1.05), Color3.fromRGB(48, 72, 108))
		makePart(m, "Cabin", Vector3.new(0.65, 0.58, 0.75), CFrame.new(0.15, 0.28, -1.05), Color3.fromRGB(238, 242, 248))
	elseif dioramaId == "CoralBayChapter" then
		-- Tropical sandy island + twin palm trees + pier & boat
		makePart(m, "Island", Vector3.new(2.6, 0.55, 2.6), CFrame.new(-0.85, -0.22, 0.75), sand)
		makePart(m, "Trunk1", Vector3.new(0.28, 1.35, 0.28), CFrame.new(-1.25, 0.68, 0.95) * CFrame.Angles(0, 0, math.rad(10)), wood)
		makePart(m, "Fronds1", Vector3.new(1.25, 0.28, 1.25), CFrame.new(-1.35, 1.42, 0.95), Color3.fromRGB(68, 192, 92))
		makePart(m, "Trunk2", Vector3.new(0.24, 1.10, 0.24), CFrame.new(-0.45, 0.55, 1.25) * CFrame.Angles(0, 0, math.rad(-12)), wood)
		makePart(m, "Fronds2", Vector3.new(1.05, 0.24, 1.05), CFrame.new(-0.35, 1.18, 1.25), Color3.fromRGB(82, 208, 102))
		makePart(m, "Pier", Vector3.new(0.88, 0.22, 1.85), CFrame.new(0.72, -0.18, 0.15), wood)
		makePart(m, "Boat", Vector3.new(0.85, 0.38, 1.42), CFrame.new(1.25, -0.28, -1.05), Color3.fromRGB(238, 242, 248))
		makePart(m, "BoatCabin", Vector3.new(0.55, 0.42, 0.62), CFrame.new(1.25, 0.08, -1.05), Color3.fromRGB(224, 114, 62))
	elseif dioramaId == "DailyPier" then
		-- Wooden pier + leaning fishing rod + colorful fish below
		makePart(m, "Shore", Vector3.new(1.8, 0.52, 4.3), CFrame.new(-1.35, -0.24, 0), sand)
		makePart(m, "PierDeck", Vector3.new(2.35, 0.24, 1.45), CFrame.new(0.15, -0.08, 0), wood)
		makePart(m, "PostL", Vector3.new(0.24, 0.95, 0.24), CFrame.new(1.15, -0.25, -0.58), Color3.fromRGB(116, 74, 38))
		makePart(m, "PostR", Vector3.new(0.24, 0.95, 0.24), CFrame.new(1.15, -0.25, 0.58), Color3.fromRGB(116, 74, 38))
		makePart(m, "Rod", Vector3.new(0.12, 1.65, 0.12), CFrame.new(1.35, 0.68, 0) * CFrame.Angles(0, 0, math.rad(-38)), Color3.fromRGB(186, 128, 68))
		makePart(m, "Fish1", Vector3.new(0.52, 0.26, 0.24), CFrame.new(1.45, -0.35, -0.95), Color3.fromRGB(255, 198, 62))
		makePart(m, "Fish2", Vector3.new(0.46, 0.24, 0.22), CFrame.new(0.85, -0.38, 1.25), Color3.fromRGB(255, 112, 148))
	elseif dioramaId == "BountyHabitat" then
		-- Open-water reef + floating fishing boat
		makePart(m, "ReefL", Vector3.new(0.75, 0.55, 0.75), CFrame.new(-1.15, -0.22, 0.95), Color3.fromRGB(246, 108, 152))
		makePart(m, "ReefR", Vector3.new(0.65, 0.68, 0.65), CFrame.new(1.25, -0.18, -0.85), Color3.fromRGB(68, 214, 192))
		makePart(m, "BoatHull", Vector3.new(1.15, 0.42, 1.85), CFrame.new(0, -0.18, 0) * CFrame.Angles(0, math.rad(24), 0), Color3.fromRGB(156, 98, 54))
		makePart(m, "BoatCabin", Vector3.new(0.75, 0.52, 0.75), CFrame.new(0.08, 0.26, 0.18) * CFrame.Angles(0, math.rad(24), 0), Color3.fromRGB(242, 244, 248))
		makePart(m, "Beacon", Vector3.new(0.24, 0.24, 0.24), CFrame.new(0.08, 0.66, 0.18), Color3.fromRGB(255, 224, 92), Enum.Material.Neon)
	else
		-- HarborStory: Striped Harbor Lighthouse + rocky point + mini trawler
		makePart(m, "Headland", Vector3.new(2.2, 0.58, 2.2), CFrame.new(-0.95, -0.22, 0.85), rock)
		makePart(m, "Tower1", Vector3.new(0.95, 0.75, 0.95), CFrame.new(-1.05, 0.42, 0.95), Color3.fromRGB(238, 242, 248))
		makePart(m, "Tower2", Vector3.new(0.86, 0.65, 0.86), CFrame.new(-1.05, 1.12, 0.95), Color3.fromRGB(214, 62, 62))
		makePart(m, "Tower3", Vector3.new(0.78, 0.62, 0.78), CFrame.new(-1.05, 1.75, 0.95), Color3.fromRGB(238, 242, 248))
		makePart(m, "Lantern", Vector3.new(0.62, 0.44, 0.62), CFrame.new(-1.05, 2.26, 0.95), Color3.fromRGB(255, 226, 102), Enum.Material.Neon)
		makePart(m, "Roof", Vector3.new(0.74, 0.34, 0.74), CFrame.new(-1.05, 2.64, 0.95), Color3.fromRGB(214, 62, 62))
		makePart(m, "Trawler", Vector3.new(0.92, 0.42, 1.55), CFrame.new(1.05, -0.26, -0.85) * CFrame.Angles(0, math.rad(-22), 0), Color3.fromRGB(238, 242, 248))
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
