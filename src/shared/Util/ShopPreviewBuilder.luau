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

-- Cached stripped display-only boat templates so opening the Boats Shop tab or 360° Showroom is instant!
local boatTemplateCache: { [string]: Model } = {}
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

export type PreviewSpec = {
	kind: "Rod" | "Bag" | "Boat" | "Net" | "OfflineCap" | "VIP" | "AutoCollect" | "DoubleCash",
	id: string,
}

function ShopPreviewBuilder.build(spec: PreviewSpec): (Model, Vector3, number)
	if spec.kind == "Rod" then
		local m = RodModelBuilder.buildShowcaseModel(spec.id, 3, false)
		return m, Vector3.new(0.86, 0.34, -0.38).Unit, 1.18
	elseif spec.kind == "Boat" then
		local m = getOrBuildBoatTemplate(spec.id):Clone()
		return m, Vector3.new(0.76, 0.46, -0.62).Unit, 1.22
	elseif spec.kind == "Bag" then
		return buildBagModel(spec.id), Vector3.new(0.68, 0.44, -0.72).Unit, 1.20
	elseif spec.kind == "Net" then
		return buildNetModel(spec.id), Vector3.new(0.46, 0.28, -0.84).Unit, 1.18
	elseif spec.kind == "OfflineCap" then
		return buildOfflineClockModel(), Vector3.new(0.58, 0.34, -0.74).Unit, 1.18
	elseif spec.kind == "AutoCollect" then
		return buildAutoCollectPassModel(spec.id), Vector3.new(0.62, 0.38, -0.74).Unit, 1.18
	elseif spec.kind == "DoubleCash" then
		return buildDoubleCashModel(spec.id), Vector3.new(0.60, 0.38, -0.72).Unit, 1.20
	else
		return buildVipCrownModel(), Vector3.new(0.58, 0.42, -0.72).Unit, 1.18
	end
end

return ShopPreviewBuilder
