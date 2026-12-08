--!strict

-- Handcrafted 3D Voxel Model Preview Builder for Harbor Shop UI Icons:
-- Builds crisp 3D models for every Shop category (Rods, Bags, Boats, Nets, OfflineCap, VIP)
-- so players visually preview exactly what they are about to buy in a ViewportFrame!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BagsConfig = require(Shared.Config.Bags)
local BoatsConfig = require(Shared.Config.Boats)
local NetsConfig = require(Shared.Config.Nets)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)
local BoatBuilder = require(Shared.Util.BoatBuilder)

local ShopPreviewBuilder = {}

-- Cached stripped display-only templates so opening Shop or Inventory tabs is instant!
local boatTemplateCache: { [string]: Model } = {}
local genericTemplateCache: { [string]: Model } = {}
local prewarmingBoats = false

local function stripNonVisualsForPreview(model: Model)
	for _, d in ipairs(model:GetDescendants()) do
		if
			d:IsA("WeldConstraint")
			or d:IsA("Motor6D")
			or d:IsA("LinearVelocity")
			or d:IsA("AlignOrientation")
			or d:IsA("ParticleEmitter")
			or d:IsA("Trail")
			or d:IsA("ProximityPrompt")
			or d:IsA("Beam")
			or d:IsA("Light")
			or d:IsA("VehicleSeat")
			or d:IsA("Seat")
			or d:IsA("Attachment")
		then
			d:Destroy()
		elseif d:IsA("BasePart") then
			if
				d.Transparency >= 0.98
				or d.Name == "HullBase"
				or d.Name == "DeckCollider"
				or string.sub(d.Name, 1, 13) == "DeckGuardrail"
			then
				d:Destroy()
			else
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.CastShadow = false
			end
		end
	end
end

local function getOrBuildBoatTemplate(boatId: string): Model
	local cached = boatTemplateCache[boatId]
	if cached then
		return cached
	end
	local raw = BoatBuilder.build(boatId, CFrame.new(0, 0, 0))
	stripNonVisualsForPreview(raw)
	boatTemplateCache[boatId] = raw
	return raw
end

function ShopPreviewBuilder.prewarmBoatsAsync()
	if prewarmingBoats then
		return
	end
	prewarmingBoats = true
	task.spawn(function()
		for _, boat in ipairs(BoatsConfig.List) do
			if not boatTemplateCache[boat.id] then
				pcall(getOrBuildBoatTemplate, boat.id)
				task.wait(0.08)
			end
		end
		prewarmingBoats = false
	end)
end

function ShopPreviewBuilder.isBoatCached(boatId: string): boolean
	return boatTemplateCache[boatId] ~= nil
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function buildBagModel(bagId: string): Model
	local info = BagsConfig.ById[bagId] or BagsConfig.List[1]
	local col = info.color or Color3.fromRGB(196, 134, 72)
	local dark = Color3.new(col.R * 0.65, col.G * 0.65, col.B * 0.65)
	local light = Color3.new(math.min(1, col.R + 0.18), math.min(1, col.G + 0.18), math.min(1, col.B + 0.18))

	local m = Instance.new("Model")
	m.Name = "PreviewBag_" .. bagId

	if bagId == "PocketBucket" then
		-- Wooden Harbor Bucket with metal bands & curved top handle
		part(m, "Body", Vector3.new(2.0, 2.2, 2.0), CFrame.new(0, 0, 0), col)
		part(m, "BandLow", Vector3.new(2.12, 0.24, 2.12), CFrame.new(0, -0.62, 0), Color3.fromRGB(168, 176, 188), Enum.Material.Metal)
		part(m, "BandHigh", Vector3.new(2.14, 0.24, 2.14), CFrame.new(0, 0.62, 0), Color3.fromRGB(168, 176, 188), Enum.Material.Metal)
		part(m, "Water", Vector3.new(1.76, 0.14, 1.76), CFrame.new(0, 0.96, 0), Color3.fromRGB(62, 206, 238))
		part(m, "HandleL", Vector3.new(0.18, 1.15, 0.18), CFrame.new(-1.05, 1.45, 0), Color3.fromRGB(178, 186, 198), Enum.Material.Metal)
		part(m, "HandleR", Vector3.new(0.18, 1.15, 0.18), CFrame.new(1.05, 1.45, 0), Color3.fromRGB(178, 186, 198), Enum.Material.Metal)
		part(m, "HandleTop", Vector3.new(2.28, 0.22, 0.26), CFrame.new(0, 2.02, 0), dark)
	elseif bagId == "CanvasSack" then
		-- Plump tied harbor canvas sack with brass rope knot
		part(m, "Base", Vector3.new(2.4, 1.9, 2.0), CFrame.new(0, -0.15, 0), col)
		part(m, "Mid", Vector3.new(2.0, 0.85, 1.7), CFrame.new(0, 0.95, 0), light)
		part(m, "Rope", Vector3.new(1.55, 0.30, 1.35), CFrame.new(0, 1.42, 0), Color3.fromRGB(224, 168, 52))
		part(m, "TopFlare", Vector3.new(1.9, 0.52, 1.5), CFrame.new(0, 1.80, 0), col)
		part(m, "Patch", Vector3.new(0.85, 0.72, 0.12), CFrame.new(0.25, -0.05, -1.04), dark)
	elseif bagId == "WoodenCrate" then
		-- Slatted coastal wooden fish crate with diagonal brace
		part(m, "Core", Vector3.new(2.5, 2.0, 2.1), CFrame.new(0, 0, 0), dark)
		for _, y in ipairs({ -0.68, 0, 0.68 }) do
			part(m, "SlatF", Vector3.new(2.62, 0.44, 0.16), CFrame.new(0, y, -1.04), col)
			part(m, "SlatB", Vector3.new(2.62, 0.44, 0.16), CFrame.new(0, y, 1.04), col)
		end
		for _, x in ipairs({ -1.24, 1.24 }) do
			part(m, "Post", Vector3.new(0.28, 2.16, 2.24), CFrame.new(x, 0, 0), light)
		end
		part(m, "RimTop", Vector3.new(2.68, 0.22, 2.28), CFrame.new(0, 1.04, 0), Color3.fromRGB(232, 178, 62))
	elseif bagId == "CoolerBox" then
		-- Crisp insulated harbor ice cooler with white lid & chrome latches
		part(m, "Body", Vector3.new(2.8, 1.75, 1.9), CFrame.new(0, -0.1, 0), col)
		part(m, "Lid", Vector3.new(2.94, 0.46, 2.04), CFrame.new(0, 0.96, 0), Color3.fromRGB(242, 248, 255))
		part(m, "Stripe", Vector3.new(2.86, 0.24, 1.94), CFrame.new(0, -0.2, 0), light)
		part(m, "LatchL", Vector3.new(0.28, 0.42, 0.16), CFrame.new(-0.82, 0.68, -0.98), Color3.fromRGB(224, 232, 242), Enum.Material.Metal)
		part(m, "LatchR", Vector3.new(0.28, 0.42, 0.16), CFrame.new(0.82, 0.68, -0.98), Color3.fromRGB(224, 232, 242), Enum.Material.Metal)
		part(m, "GripL", Vector3.new(0.24, 0.46, 0.85), CFrame.new(-1.46, 0.35, 0), Color3.fromRGB(242, 248, 255))
		part(m, "GripR", Vector3.new(0.24, 0.46, 0.85), CFrame.new(1.46, 0.35, 0), Color3.fromRGB(242, 248, 255))
	else
		-- CargoContainer: heavy ribbed maritime steel shipping container
		part(m, "Hull", Vector3.new(3.2, 2.0, 2.0), CFrame.new(0, 0, 0), col, Enum.Material.Metal)
		for i = -2, 2 do
			part(m, "Rib_" .. tostring(i), Vector3.new(0.22, 1.72, 2.12), CFrame.new(i * 0.56, 0, 0), dark, Enum.Material.Metal)
		end
		part(m, "FrameTop", Vector3.new(3.32, 0.24, 2.14), CFrame.new(0, 1.0, 0), Color3.fromRGB(245, 200, 66), Enum.Material.Metal)
		part(m, "FrameBot", Vector3.new(3.32, 0.24, 2.14), CFrame.new(0, -1.0, 0), Color3.fromRGB(245, 200, 66), Enum.Material.Metal)
		part(m, "Badge", Vector3.new(0.95, 0.55, 0.14), CFrame.new(0, 0.1, -1.06), Color3.fromRGB(255, 232, 108), Enum.Material.Neon)
	end

	return m
end

local function buildNetModel(netId: string): Model
	local info = NetsConfig.ById[netId] or NetsConfig.List[1]
	local col = info.color or Color3.fromRGB(236, 148, 62)
	local accent = info.accentColor or Color3.fromRGB(255, 224, 96)

	local m = Instance.new("Model")
	m.Name = "PreviewNet_" .. netId

	-- Wooden trawl beam + woven rope lattice + bright floating buoys
	part(m, "TopBeam", Vector3.new(3.0, 0.28, 0.28), CFrame.new(0, 1.1, 0), Color3.fromRGB(168, 104, 48))
	part(m, "BotBeam", Vector3.new(2.4, 0.24, 0.24), CFrame.new(0, -1.0, 0.35), Color3.fromRGB(142, 86, 38))
	for i = -3, 3 do
		part(m, "StrandV_" .. tostring(i), Vector3.new(0.10, 2.15, 0.10), CFrame.new(i * 0.38, 0.05, 0.16) * CFrame.Angles(math.rad(-10), 0, 0), col)
	end
	for _, y in ipairs({ -0.55, 0.05, 0.62 }) do
		part(m, "StrandH", Vector3.new(2.65, 0.10, 0.10), CFrame.new(0, y, 0.18), col)
	end
	for _, x in ipairs({ -1.15, 0, 1.15 }) do
		part(m, "Float", Vector3.new(0.46, 0.46, 0.46), CFrame.new(x, 1.32, 0), accent, Enum.Material.Neon)
	end
	if netId == "HarborTrawlNet" then
		part(m, "SideWingL", Vector3.new(0.24, 1.9, 0.72), CFrame.new(-1.42, 0.05, 0.24), Color3.fromRGB(48, 196, 214))
		part(m, "SideWingR", Vector3.new(0.24, 1.9, 0.72), CFrame.new(1.42, 0.05, 0.24), Color3.fromRGB(48, 196, 214))
	end
	return m
end

local function buildOfflineClockModel(): Model
	local m = Instance.new("Model")
	m.Name = "PreviewOfflineCap"
	part(m, "Base", Vector3.new(1.9, 0.32, 1.9), CFrame.new(0, -1.25, 0), Color3.fromRGB(232, 174, 48), Enum.Material.Metal)
	part(m, "Top", Vector3.new(1.9, 0.32, 1.9), CFrame.new(0, 1.25, 0), Color3.fromRGB(232, 174, 48), Enum.Material.Metal)
	for _, x in ipairs({ -0.76, 0.76 }) do
		part(m, "Pillar", Vector3.new(0.18, 2.3, 0.18), CFrame.new(x, 0, 0), Color3.fromRGB(186, 128, 36), Enum.Material.Metal)
	end
	part(m, "GlassTop", Vector3.new(1.3, 0.95, 1.3), CFrame.new(0, 0.58, 0), Color3.fromRGB(118, 232, 255), Enum.Material.Neon, 0.32)
	part(m, "GlassMid", Vector3.new(0.46, 0.42, 0.46), CFrame.new(0, 0, 0), Color3.fromRGB(255, 224, 96), Enum.Material.Neon)
	part(m, "GlassBot", Vector3.new(1.3, 0.95, 1.3), CFrame.new(0, -0.58, 0), Color3.fromRGB(255, 212, 72), Enum.Material.Neon, 0.20)
	return m
end

local function buildVipCrownModel(): Model
	local m = Instance.new("Model")
	m.Name = "PreviewVipCrown"
	local gold = Color3.fromRGB(255, 204, 46)
	part(m, "Band", Vector3.new(2.4, 0.65, 2.4), CFrame.new(0, -0.55, 0), gold, Enum.Material.Metal)
	part(m, "Velvet", Vector3.new(1.9, 0.82, 1.9), CFrame.new(0, 0.05, 0), Color3.fromRGB(168, 48, 224))
	local spikes = {
		Vector3.new(-1.05, 0.25, -1.05),
		Vector3.new(1.05, 0.25, -1.05),
		Vector3.new(-1.05, 0.25, 1.05),
		Vector3.new(1.05, 0.25, 1.05),
		Vector3.new(0, 0.42, -1.1),
		Vector3.new(0, 0.42, 1.1),
	}
	for i, pos in ipairs(spikes) do
		part(m, "Spike_" .. tostring(i), Vector3.new(0.38, 0.95, 0.38), CFrame.new(pos), gold, Enum.Material.Neon)
	end
	part(m, "GemFront", Vector3.new(0.46, 0.46, 0.22), CFrame.new(0, -0.52, -1.24), Color3.fromRGB(78, 242, 255), Enum.Material.Neon)
	return m
end

local function buildAutoCollectPassModel(packId: string): Model
	local m = Instance.new("Model")
	m.Name = "PreviewAutoCollect_" .. packId
	local gold = Color3.fromRGB(255, 206, 54)
	local goldDark = Color3.fromRGB(204, 146, 32)
	local emerald = Color3.fromRGB(68, 232, 134)
	local pearlCol = Color3.fromRGB(224, 154, 255)
	-- Bright matte SmoothPlastic golden register + glowing timer hourglass so it pops vividly in ViewportFrame!
	part(m, "Base", Vector3.new(2.3, 0.78, 1.9), CFrame.new(0, -0.92, 0), gold)
	part(m, "Drawer", Vector3.new(1.85, 0.38, 0.28), CFrame.new(0, -1.00, -0.96), goldDark)
	part(m, "CoinSlot", Vector3.new(1.05, 0.18, 0.32), CFrame.new(0, -0.52, -0.55), emerald, Enum.Material.Neon)
	-- Hourglass timer frame + bright glowing emerald/pearl crystals
	part(m, "CapBot", Vector3.new(1.48, 0.24, 1.48), CFrame.new(0, -0.42, 0.12), gold)
	part(m, "CapTop", Vector3.new(1.48, 0.24, 1.48), CFrame.new(0, 1.24, 0.12), gold)
	for _, x in ipairs({ -0.58, 0.58 }) do
		part(m, "Rod_" .. tostring(x), Vector3.new(0.18, 1.62, 0.18), CFrame.new(x, 0.41, 0.12), goldDark)
	end
	part(m, "SandBot", Vector3.new(0.96, 0.62, 0.96), CFrame.new(0, -0.02, 0.12), emerald, Enum.Material.Neon)
	part(m, "SandMid", Vector3.new(0.36, 0.30, 0.36), CFrame.new(0, 0.40, 0.12), Color3.fromRGB(255, 244, 152), Enum.Material.Neon)
	part(m, "SandTop", Vector3.new(0.96, 0.62, 0.96), CFrame.new(0, 0.82, 0.12), pearlCol, Enum.Material.Neon)
	if packId == "AutoCollect8h" then
		part(m, "HaloRing", Vector3.new(1.95, 0.16, 1.95), CFrame.new(0, 1.44, 0.12), Color3.fromRGB(255, 224, 92), Enum.Material.Neon)
	end
	return m
end

local function buildDoubleCashModel(packId: string): Model
	local m = Instance.new("Model")
	m.Name = "PreviewDoubleCash_" .. packId
	local gold = Color3.fromRGB(255, 210, 52)
	local goldRim = Color3.fromRGB(224, 158, 28)
	local emerald = Color3.fromRGB(58, 232, 128)
	local shine = Color3.fromRGB(255, 246, 172)

	-- Stepped golden coin stacks
	local stacks = {
		{ x = -0.82, z = 0.25, h = 1.05 },
		{ x = 0.0, z = -0.18, h = 1.65 },
		{ x = 0.84, z = 0.18, h = 1.28 },
	}
	for idx, s in ipairs(stacks) do
		local coins = math.max(3, math.floor(s.h / 0.24))
		for c = 0, coins - 1 do
			local y = -1.05 + c * 0.24
			part(m, string.format("Coin_%d_%d", idx, c), Vector3.new(0.86, 0.18, 0.86), CFrame.new(s.x, y, s.z), if c % 2 == 0 then gold else goldRim)
		end
	end
	-- Emerald & gold floating 2× boost crystal prism on top
	part(m, "PrismCore", Vector3.new(0.84, 0.84, 0.84), CFrame.new(0, 1.08, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), emerald, Enum.Material.Neon)
	part(m, "PrismBand", Vector3.new(1.16, 0.22, 1.16), CFrame.new(0, 1.08, 0) * CFrame.Angles(0, math.rad(25), 0), shine, Enum.Material.Neon)
	if packId == "DoubleCash2h" then
		part(m, "CrownRing", Vector3.new(1.92, 0.16, 1.92), CFrame.new(0, 1.64, 0), gold, Enum.Material.Neon)
	end
	return m
end

local function buildStallModel(tierId: string): Model
	local lvl = math.clamp(math.floor(tonumber(tierId) or 1), 1, 10)
	local m = Instance.new("Model")
	m.Name = "PreviewStall_Lv" .. tostring(lvl)
	local wood = if lvl >= 9 then Color3.fromRGB(224, 232, 246) elseif lvl >= 6 then Color3.fromRGB(168, 124, 74) else Color3.fromRGB(154, 102, 54)
	local dark = if lvl >= 9 then Color3.fromRGB(64, 96, 178) elseif lvl >= 6 then Color3.fromRGB(48, 86, 134) else Color3.fromRGB(96, 62, 34)
	local roofA = if lvl >= 9 then Color3.fromRGB(72, 224, 248) elseif lvl >= 7 then Color3.fromRGB(142, 92, 232) elseif lvl >= 5 then Color3.fromRGB(46, 142, 212) elseif lvl >= 3 then Color3.fromRGB(224, 74, 74) else Color3.fromRGB(234, 92, 68)
	local roofB = Color3.fromRGB(246, 244, 236)
	local gold = Color3.fromRGB(248, 198, 62)

	-- Base counter & crushed ice fish tray
	part(m, "Base", Vector3.new(3.0, 0.28, 2.0), CFrame.new(0, -1.08, 0), dark)
	part(m, "Counter", Vector3.new(2.7, 0.96, 1.45), CFrame.new(0, -0.46, 0.12), wood)
	part(m, "IceTray", Vector3.new(2.35, 0.18, 1.05), CFrame.new(0, 0.08, 0.14), Color3.fromRGB(186, 238, 255))
	part(m, "DisplayFishA", Vector3.new(0.68, 0.24, 0.30), CFrame.new(-0.55, 0.24, 0.14) * CFrame.Angles(0, math.rad(16), 0), Color3.fromRGB(255, 162, 48))
	part(m, "DisplayFishB", Vector3.new(0.68, 0.24, 0.30), CFrame.new(0.52, 0.24, 0.14) * CFrame.Angles(0, math.rad(-14), 0), Color3.fromRGB(62, 214, 255))
	-- Corner posts
	for _, x in ipairs({ -1.25, 1.25 }) do
		part(m, "PostF", Vector3.new(0.18, 2.15, 0.18), CFrame.new(x, 0.10, -0.58), dark)
		part(m, "PostB", Vector3.new(0.18, 2.15, 0.18), CFrame.new(x, 0.10, 0.68), dark)
	end
	-- Striped awning / tiered canopy
	for i = -2, 2 do
		part(m, "Awning_" .. tostring(i), Vector3.new(0.58, 0.18, 1.95), CFrame.new(i * 0.58, 1.18, 0.04) * CFrame.Angles(math.rad(10), 0, 0), if i % 2 == 0 then roofA else roofB)
	end
	if lvl >= 5 then
		part(m, "RoofCrest", Vector3.new(0.95, 0.72, 0.24), CFrame.new(0, 1.62, -0.35), gold, Enum.Material.Metal)
	end
	if lvl >= 7 then
		part(m, "CelestialDome", Vector3.new(1.15, 0.95, 1.15), CFrame.new(0, 1.72, 0.10), Color3.fromRGB(82, 238, 255), Enum.Material.Neon, 0.30)
		part(m, "DomeRing", Vector3.new(1.55, 0.12, 1.55), CFrame.new(0, 1.72, 0.10) * CFrame.Angles(math.rad(18), 0, math.rad(14)), gold, Enum.Material.Metal)
	end
	return m
end

local function buildHarborBucketModel(levelId: string): Model
	local lvl = math.clamp(math.floor(tonumber(levelId) or 1), 1, 3)
	local m = Instance.new("Model")
	m.Name = "PreviewBucket_Lv" .. tostring(lvl)
	local bodyCol = if lvl == 3 then Color3.fromRGB(238, 184, 58) elseif lvl == 2 then Color3.fromRGB(68, 148, 214) else Color3.fromRGB(168, 108, 56)
	local bandCol = if lvl == 3 then Color3.fromRGB(255, 238, 142) elseif lvl == 2 then Color3.fromRGB(214, 224, 236) else Color3.fromRGB(118, 126, 138)
	local rimMat = Enum.Material.Metal
	part(m, "Body", Vector3.new(2.1, 2.2, 2.1), CFrame.new(0, -0.1, 0), bodyCol)
	part(m, "BandBot", Vector3.new(2.24, 0.26, 2.24), CFrame.new(0, -0.72, 0), bandCol, rimMat)
	part(m, "BandTop", Vector3.new(2.28, 0.26, 2.28), CFrame.new(0, 0.56, 0), bandCol, rimMat)
	part(m, "Water", Vector3.new(1.86, 0.16, 1.86), CFrame.new(0, 0.96, 0), Color3.fromRGB(64, 218, 248), Enum.Material.Neon)
	part(m, "HandleL", Vector3.new(0.18, 1.05, 0.18), CFrame.new(-1.12, 1.38, 0), bandCol, rimMat)
	part(m, "HandleR", Vector3.new(0.18, 1.05, 0.18), CFrame.new(1.12, 1.38, 0), bandCol, rimMat)
	part(m, "HandleTop", Vector3.new(2.42, 0.22, 0.24), CFrame.new(0, 1.90, 0), bandCol, rimMat)
	return m
end

local function buildStorageChestModel(levelId: string): Model
	local lvl = math.clamp(math.floor(tonumber(levelId) or 1), 0, 4)
	local m = Instance.new("Model")
	m.Name = "PreviewChest_Lv" .. tostring(lvl)
	local wood = if lvl >= 4 then Color3.fromRGB(32, 74, 142) elseif lvl == 3 then Color3.fromRGB(116, 54, 34) elseif lvl == 2 then Color3.fromRGB(132, 84, 46) else Color3.fromRGB(158, 104, 58)
	local trim = if lvl >= 3 then Color3.fromRGB(246, 198, 62) elseif lvl == 2 then Color3.fromRGB(186, 196, 210) else Color3.fromRGB(98, 68, 42)
	local trimMat = if lvl >= 2 then Enum.Material.Metal else Enum.Material.SmoothPlastic
	part(m, "Base", Vector3.new(2.8, 1.45, 1.95), CFrame.new(0, -0.38, 0), wood)
	part(m, "Lid", Vector3.new(2.92, 0.62, 2.05), CFrame.new(0, 0.62, 0), wood)
	part(m, "LidCrown", Vector3.new(2.55, 0.32, 1.55), CFrame.new(0, 1.04, 0), wood)
	for _, x in ipairs({ -1.05, 1.05 }) do
		part(m, "Strap_" .. tostring(x), Vector3.new(0.28, 2.15, 2.14), CFrame.new(x, 0.08, 0), trim, trimMat)
	end
	part(m, "LockPlate", Vector3.new(0.56, 0.64, 0.22), CFrame.new(0, 0.22, -1.06), trim, trimMat)
	if lvl >= 4 then
		part(m, "VaultGem", Vector3.new(0.32, 0.34, 0.28), CFrame.new(0, 0.22, -1.12), Color3.fromRGB(72, 244, 255), Enum.Material.Neon)
	end
	return m
end

local function buildAquariumModel(levelId: string): Model
	local lvl = math.clamp(math.floor(tonumber(levelId) or 1), 1, 4)
	local m = Instance.new("Model")
	m.Name = "PreviewAquarium_Lv" .. tostring(lvl)
	local frameCol = if lvl >= 4 then Color3.fromRGB(246, 198, 62) elseif lvl == 3 then Color3.fromRGB(58, 124, 198) else Color3.fromRGB(132, 92, 54)
	local frameMat = if lvl >= 4 then Enum.Material.Metal else Enum.Material.SmoothPlastic
	part(m, "Pedestal", Vector3.new(3.1, 0.65, 1.85), CFrame.new(0, -1.02, 0), frameCol, frameMat)
	part(m, "TopRim", Vector3.new(3.1, 0.26, 1.85), CFrame.new(0, 1.08, 0), frameCol, frameMat)
	part(m, "Water", Vector3.new(2.75, 1.72, 1.48), CFrame.new(0, 0.06, 0), Color3.fromRGB(54, 214, 248), Enum.Material.Neon, 0.56)
	part(m, "CoralL", Vector3.new(0.45, 0.72, 0.42), CFrame.new(-0.82, -0.38, 0.12), Color3.fromRGB(255, 108, 166))
	part(m, "CoralR", Vector3.new(0.42, 0.58, 0.42), CFrame.new(0.86, -0.44, -0.10), Color3.fromRGB(255, 198, 68))
	part(m, "MiniFishBody", Vector3.new(0.76, 0.36, 0.26), CFrame.new(0.05, 0.22, -0.10), Color3.fromRGB(255, 152, 48))
	part(m, "MiniFishTail", Vector3.new(0.28, 0.44, 0.14), CFrame.new(-0.46, 0.22, -0.10), Color3.fromRGB(255, 218, 72))
	return m
end

local function buildPotionModel(potionId: string): Model
	local isMega = (potionId == "MegaLuckPotion")
	local m = Instance.new("Model")
	m.Name = "PreviewPotion_" .. potionId
	local liqCol = if isMega then Color3.fromRGB(218, 86, 255) else Color3.fromRGB(64, 236, 134)
	local glowCol = if isMega then Color3.fromRGB(98, 242, 255) else Color3.fromRGB(168, 255, 198)
	local gold = Color3.fromRGB(246, 198, 62)

	-- Faceted potion flask + glowing liquid core + gold collar + cork stopper
	part(m, "FlaskBody", Vector3.new(1.85, 1.65, 1.85), CFrame.new(0, -0.45, 0), Color3.fromRGB(224, 244, 255), Enum.Material.SmoothPlastic, 0.52)
	part(m, "LiquidCore", Vector3.new(1.48, 1.24, 1.48), CFrame.new(0, -0.54, 0), liqCol, Enum.Material.Neon)
	part(m, "FlaskNeck", Vector3.new(0.78, 0.68, 0.78), CFrame.new(0, 0.68, 0), Color3.fromRGB(224, 244, 255), Enum.Material.SmoothPlastic, 0.45)
	part(m, "GoldCollar", Vector3.new(0.96, 0.22, 0.96), CFrame.new(0, 0.46, 0), gold, Enum.Material.Metal)
	part(m, "Cork", Vector3.new(0.64, 0.48, 0.64), CFrame.new(0, 1.16, 0), Color3.fromRGB(178, 126, 72))
	part(m, "StarAccent", Vector3.new(0.46, 0.46, 0.24), CFrame.new(0, -0.42, -0.94) * CFrame.Angles(0, 0, math.rad(45)), glowCol, Enum.Material.Neon)
	if isMega then
		part(m, "MegaRing", Vector3.new(2.25, 0.16, 2.25), CFrame.new(0, -0.42, 0) * CFrame.Angles(math.rad(18), 0, math.rad(-14)), gold, Enum.Material.Metal)
	end
	return m
end

local function buildTitleCrestModel(titleId: string): Model
	local m = Instance.new("Model")
	m.Name = "PreviewTitle_" .. titleId
	local gold = Color3.fromRGB(248, 198, 62)

	if titleId == "HarborArchivist" then
		-- Gilded Open Archivist Tome w/ emerald ribbon
		part(m, "CoverL", Vector3.new(1.35, 0.22, 1.95), CFrame.new(-0.62, -0.15, 0) * CFrame.Angles(0, 0, math.rad(-18)), Color3.fromRGB(128, 72, 34))
		part(m, "CoverR", Vector3.new(1.35, 0.22, 1.95), CFrame.new(0.62, -0.15, 0) * CFrame.Angles(0, 0, math.rad(18)), Color3.fromRGB(128, 72, 34))
		part(m, "PagesL", Vector3.new(1.18, 0.24, 1.72), CFrame.new(-0.56, 0.04, 0) * CFrame.Angles(0, 0, math.rad(-18)), Color3.fromRGB(248, 242, 224))
		part(m, "PagesR", Vector3.new(1.18, 0.24, 1.72), CFrame.new(0.56, 0.04, 0) * CFrame.Angles(0, 0, math.rad(18)), Color3.fromRGB(248, 242, 224))
		part(m, "Spine", Vector3.new(0.32, 0.34, 2.02), CFrame.new(0, -0.32, 0), gold, Enum.Material.Metal)
		part(m, "Ribbon", Vector3.new(0.24, 0.12, 1.85), CFrame.new(0.24, 0.18, 0.15), Color3.fromRGB(78, 236, 182), Enum.Material.Neon)
	elseif titleId == "SovereignOfTheTides" then
		-- Golden Sovereign Crown w/ crimson velvet & solar gems
		part(m, "Band", Vector3.new(2.25, 0.62, 2.25), CFrame.new(0, -0.45, 0), gold, Enum.Material.Metal)
		part(m, "Velvet", Vector3.new(1.72, 0.78, 1.72), CFrame.new(0, 0.05, 0), Color3.fromRGB(168, 36, 48))
		for idx, pos in ipairs({ Vector3.new(-0.95, 0.25, -0.95), Vector3.new(0.95, 0.25, -0.95), Vector3.new(-0.95, 0.25, 0.95), Vector3.new(0.95, 0.25, 0.95), Vector3.new(0, 0.42, -1.02) }) do
			part(m, "CrownSpike_" .. tostring(idx), Vector3.new(0.34, 0.92, 0.34), CFrame.new(pos), Color3.fromRGB(255, 224, 78), Enum.Material.Neon)
		end
		part(m, "SolarGem", Vector3.new(0.46, 0.46, 0.22), CFrame.new(0, -0.42, -1.16) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 148, 44), Enum.Material.Neon)
	elseif titleId == "OceanLegend" then
		-- Cresting Aqua Wave & Sapphire Compass Medallion
		part(m, "Disc", Vector3.new(2.2, 2.2, 0.34), CFrame.new(0, 0, 0), Color3.fromRGB(26, 78, 178))
		part(m, "RimH", Vector3.new(2.45, 0.26, 0.42), CFrame.new(0, 0, 0), Color3.fromRGB(78, 236, 255), Enum.Material.Neon)
		part(m, "RimV", Vector3.new(0.26, 2.45, 0.42), CFrame.new(0, 0, 0), Color3.fromRGB(78, 236, 255), Enum.Material.Neon)
		part(m, "WaveA", Vector3.new(1.55, 0.52, 0.54), CFrame.new(0, -0.35, -0.12) * CFrame.Angles(0, 0, math.rad(14)), Color3.fromRGB(64, 218, 255), Enum.Material.Neon)
		part(m, "WaveB", Vector3.new(1.15, 0.42, 0.56), CFrame.new(0.18, 0.28, -0.14) * CFrame.Angles(0, 0, math.rad(-22)), Color3.fromRGB(214, 252, 255), Enum.Material.Neon)
	elseif titleId == "MythicChampion" then
		-- Golden Poseidon Trident w/ glowing cyan & magenta mythic gems
		part(m, "Shaft", Vector3.new(0.26, 2.65, 0.26), CFrame.new(0, -0.35, 0), gold, Enum.Material.Metal)
		part(m, "Cross", Vector3.new(1.85, 0.28, 0.30), CFrame.new(0, 0.55, 0), gold, Enum.Material.Metal)
		part(m, "ProngC", Vector3.new(0.28, 1.35, 0.28), CFrame.new(0, 1.15, 0), Color3.fromRGB(255, 226, 86), Enum.Material.Neon)
		part(m, "ProngL", Vector3.new(0.22, 1.05, 0.22), CFrame.new(-0.82, 1.02, 0), Color3.fromRGB(84, 244, 255), Enum.Material.Neon)
		part(m, "ProngR", Vector3.new(0.22, 1.05, 0.22), CFrame.new(0.82, 1.02, 0), Color3.fromRGB(255, 108, 226), Enum.Material.Neon)
		part(m, "CenterGem", Vector3.new(0.42, 0.42, 0.42), CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 255, 255), Enum.Material.Neon)
	elseif titleId == "PrismOfTheFirstSea" then
		-- Faceted Rainbow Prism Crystal w/ floating golden star shards
		part(m, "PrismCore", Vector3.new(1.18, 2.25, 1.18), CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(12), math.rad(45), math.rad(10)), Color3.fromRGB(92, 244, 255), Enum.Material.Neon)
		part(m, "BandA", Vector3.new(1.62, 0.22, 1.62), CFrame.new(0, 0.28, 0) * CFrame.Angles(math.rad(18), 0, math.rad(-14)), Color3.fromRGB(255, 98, 214), Enum.Material.Neon)
		part(m, "BandB", Vector3.new(1.62, 0.22, 1.62), CFrame.new(0, -0.28, 0) * CFrame.Angles(math.rad(-18), 0, math.rad(14)), Color3.fromRGB(255, 224, 78), Enum.Material.Neon)
		part(m, "ShardL", Vector3.new(0.32, 0.62, 0.32), CFrame.new(-1.12, 0.42, 0) * CFrame.Angles(0, 0, math.rad(25)), Color3.fromRGB(182, 114, 255), Enum.Material.Neon)
		part(m, "ShardR", Vector3.new(0.32, 0.62, 0.32), CFrame.new(1.12, -0.32, 0) * CFrame.Angles(0, 0, math.rad(-25)), Color3.fromRGB(255, 224, 78), Enum.Material.Neon)
	else
		-- AbyssalLaureate: Cosmic Star-Laurel Halo & Abyssal Nebula Orb
		part(m, "Core", Vector3.new(1.32, 1.32, 1.32), CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(35), math.rad(45), 0), Color3.fromRGB(132, 92, 255), Enum.Material.Neon)
		part(m, "RingA", Vector3.new(2.35, 0.18, 2.35), CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(28), 0, math.rad(22)), Color3.fromRGB(78, 242, 255), Enum.Material.Neon)
		part(m, "RingB", Vector3.new(2.35, 0.18, 2.35), CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(-28), 0, math.rad(-22)), Color3.fromRGB(218, 248, 255), Enum.Material.Neon)
		part(m, "CrownStar", Vector3.new(0.46, 0.46, 0.46), CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, math.rad(45)), gold, Enum.Material.Neon)
	end
	return m
end

export type PreviewSpec = {
	kind: "Rod" | "Bag" | "Boat" | "Net" | "OfflineCap" | "VIP" | "AutoCollect" | "DoubleCash" | "Stall" | "Bucket" | "Chest" | "Aquarium" | "Potion" | "Title",
	id: string,
	level: number?,
}

local function getOrBuildCached(cacheKey: string, buildFn: () -> Model): Model
	local cached = genericTemplateCache[cacheKey]
	if not cached then
		cached = buildFn()
		stripNonVisualsForPreview(cached)
		genericTemplateCache[cacheKey] = cached
	end
	return cached:Clone()
end

function ShopPreviewBuilder.build(spec: PreviewSpec): (Model, Vector3, number)
	if spec.kind == "Rod" then
		local lvl = math.clamp(math.floor(tonumber(spec.level) or 3), 1, 5)
		local m = getOrBuildCached("Rod::" .. spec.id .. "@" .. tostring(lvl), function()
			return RodModelBuilder.buildShowcaseModel(spec.id, lvl, false)
		end)
		return m, Vector3.new(0.86, 0.34, -0.38).Unit, 1.18
	elseif spec.kind == "Boat" then
		local m = getOrBuildBoatTemplate(spec.id):Clone()
		return m, Vector3.new(0.76, 0.46, -0.62).Unit, 1.22
	elseif spec.kind == "Bag" then
		return getOrBuildCached("Bag::" .. spec.id, function() return buildBagModel(spec.id) end), Vector3.new(0.68, 0.44, -0.72).Unit, 1.20
	elseif spec.kind == "Net" then
		return getOrBuildCached("Net::" .. spec.id, function() return buildNetModel(spec.id) end), Vector3.new(0.46, 0.28, -0.84).Unit, 1.18
	elseif spec.kind == "Stall" then
		return getOrBuildCached("Stall::" .. spec.id, function() return buildStallModel(spec.id) end), Vector3.new(0.56, 0.38, -0.74).Unit, 1.22
	elseif spec.kind == "Bucket" then
		return getOrBuildCached("Bucket::" .. spec.id, function() return buildHarborBucketModel(spec.id) end), Vector3.new(0.64, 0.44, -0.70).Unit, 1.20
	elseif spec.kind == "Chest" then
		return getOrBuildCached("Chest::" .. spec.id, function() return buildStorageChestModel(spec.id) end), Vector3.new(0.62, 0.42, -0.72).Unit, 1.20
	elseif spec.kind == "Aquarium" then
		return getOrBuildCached("Aquarium::" .. spec.id, function() return buildAquariumModel(spec.id) end), Vector3.new(0.48, 0.34, -0.82).Unit, 1.20
	elseif spec.kind == "Potion" then
		return getOrBuildCached("Potion::" .. spec.id, function() return buildPotionModel(spec.id) end), Vector3.new(0.58, 0.36, -0.74).Unit, 1.20
	elseif spec.kind == "Title" then
		return getOrBuildCached("Title::" .. spec.id, function() return buildTitleCrestModel(spec.id) end), Vector3.new(0.46, 0.32, -0.84).Unit, 1.22
	elseif spec.kind == "OfflineCap" then
		return getOrBuildCached("OfflineCap", buildOfflineClockModel), Vector3.new(0.58, 0.34, -0.74).Unit, 1.18
	elseif spec.kind == "AutoCollect" then
		return getOrBuildCached("AutoCollect::" .. spec.id, function() return buildAutoCollectPassModel(spec.id) end), Vector3.new(0.62, 0.38, -0.74).Unit, 1.18
	elseif spec.kind == "DoubleCash" then
		return getOrBuildCached("DoubleCash::" .. spec.id, function() return buildDoubleCashModel(spec.id) end), Vector3.new(0.60, 0.38, -0.72).Unit, 1.20
	else
		return getOrBuildCached("VIP", buildVipCrownModel), Vector3.new(0.58, 0.42, -0.72).Unit, 1.18
	end
end

return ShopPreviewBuilder
