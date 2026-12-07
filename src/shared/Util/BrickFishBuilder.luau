--!strict

-- Procedurally builds chunky Lego/brick-style fish models (5-15 parts, big eyes, bright colors, rarity glow)
-- Used both in Studio asset generation and client catch-jump VFX pooling.

local Config = script.Parent.Parent.Config
local FishConfig = require(Config.Fish)
local RarityConfig = require(Config.Rarity)
local MutationsConfig = require(Config.Mutations)

local FishModelsFolder = script.Parent:FindFirstChild("FishModels")

local BrickFishBuilder = {}

-- In-memory template cache per (fishId, mutationId) so MagicaVoxel spawns take <0.1ms via :Clone()!
local voxelTemplateCache: { [string]: Model } = {}

type CustomBuilderFn = (scale: number, mutationId: string?) -> Model

local CUSTOM_BUILDERS: { [string]: CustomBuilderFn } = {}

-- Auto-discover every MagicaVoxel model ModuleScript under FishModels/ (zero manual wiring for new blueprints!)
if FishModelsFolder then
	for _, child in ipairs(FishModelsFolder:GetChildren()) do
		if child:IsA("ModuleScript") then
			local ok, mod = pcall(require, child)
			if ok and type(mod) == "table" then
				if type(mod.build) == "function" then
					CUSTOM_BUILDERS[child.Name] = function(scale: number, mutationId: string?): Model
						return mod.build(scale, mutationId, true)
					end
				end
				if child.Name == "GreatWhiteShark" and type(mod.buildGoldenReefShark) == "function" then
					CUSTOM_BUILDERS.GoldenReefShark = function(scale: number, mutationId: string?): Model
						return mod.buildGoldenReefShark(scale, mutationId, true)
					end
				end
			end
		end
	end
end

function BrickFishBuilder.hasCustomModel(fishId: string): boolean
	return CUSTOM_BUILDERS[fishId] ~= nil
end

function BrickFishBuilder.clearCache()
	for k, mdl in pairs(voxelTemplateCache) do
		mdl:Destroy()
		voxelTemplateCache[k] = nil
	end
end

local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Shape = shape or Enum.PartType.Block
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

function BrickFishBuilder.build(fishId: string, mutationId: string?): Model
	local info = FishConfig.ById[fishId] or FishConfig.List[1]
	local rarity = RarityConfig.Tiers[info.rarity] or RarityConfig.Tiers.Common
	local mutation = if mutationId then MutationsConfig.ById[mutationId] else nil

	local customFn = CUSTOM_BUILDERS[info.id]
	if customFn then
		local mutKey = if mutation then mutation.id else "Base"
		local cacheKey = info.id .. "::" .. mutKey
		local cached = voxelTemplateCache[cacheKey]
		if not cached then
			local scale = if mutation and mutation.id == "Giant" then (mutation.scale or 2.0) else 1.0
			cached = customFn(scale, if mutation then mutation.id else nil)
			voxelTemplateCache[cacheKey] = cached
		end
		return cached:Clone()
	end

	local bodyColor = info.bodyColor
	local accentColor = info.accentColor
	local bodyMat = if (info :: any).nightOnly then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local scale = 1.0

	if mutation then
		if mutation.id == "Golden" then
			bodyColor = Color3.fromRGB(255, 206, 42)
			accentColor = Color3.fromRGB(255, 242, 148)
			bodyMat = Enum.Material.Metal
		elseif mutation.id == "Shiny" then
			bodyMat = Enum.Material.Neon
		elseif mutation.id == "Giant" then
			scale = mutation.scale or 2.0
		elseif mutation.id == "Rainbow" then
			bodyColor = Color3.fromRGB(255, 108, 224)
			accentColor = Color3.fromRGB(72, 236, 255)
			bodyMat = Enum.Material.Neon
		elseif mutation.id == "Glitched" then
			bodyColor = Color3.fromRGB(0, 255, 220)
			accentColor = Color3.fromRGB(255, 42, 180)
			bodyMat = Enum.Material.Neon
		end
	end

	local model = Instance.new("Model")
	model.Name = info.id

	-- Shape proportions (chunky toy silhouettes)
	local bodySize = Vector3.new(1.2, 1.3, 2.2)
	if info.shape == "Long" then
		bodySize = Vector3.new(0.9, 1.0, 3.0)
	elseif info.shape == "Flat" then
		bodySize = Vector3.new(0.55, 1.7, 2.2)
	elseif info.shape == "Shark" then
		bodySize = Vector3.new(1.4, 1.4, 3.6)
	elseif info.shape == "Puffer" then
		bodySize = Vector3.new(1.8, 1.8, 1.9)
	elseif info.shape == "Eel" then
		bodySize = Vector3.new(0.85, 0.9, 3.8)
	end
	bodySize *= scale

	-- 1. Main body
	local body = makePart("Body", bodySize, bodyColor, bodyMat)
	body.CFrame = CFrame.new(0, 0, 0)
	body.Parent = model
	model.PrimaryPart = body

	-- 2. Chunky stripe / belly accent
	local stripe = makePart("Stripe", Vector3.new(bodySize.X + 0.08, bodySize.Y * 0.45, bodySize.Z * 0.42), accentColor, bodyMat)
	stripe.CFrame = CFrame.new(0, -bodySize.Y * 0.12, 0)
	stripe.Parent = model

	-- 3. Tail block (wedge-like chunky V tail made of 2 parts)
	local tailTop = makePart("TailTop", Vector3.new(bodySize.X * 0.35, bodySize.Y * 0.55, bodySize.Z * 0.45), accentColor, bodyMat)
	tailTop.CFrame = CFrame.new(0, bodySize.Y * 0.22, bodySize.Z * 0.62) * CFrame.Angles(math.rad(28), 0, 0)
	tailTop.Parent = model

	local tailBot = makePart("TailBot", Vector3.new(bodySize.X * 0.35, bodySize.Y * 0.55, bodySize.Z * 0.45), accentColor, bodyMat)
	tailBot.CFrame = CFrame.new(0, -bodySize.Y * 0.22, bodySize.Z * 0.62) * CFrame.Angles(math.rad(-28), 0, 0)
	tailBot.Parent = model

	-- 4. Top dorsal fin
	local dorsal = makePart("DorsalFin", Vector3.new(bodySize.X * 0.28, bodySize.Y * 0.55, bodySize.Z * 0.48), accentColor, bodyMat)
	dorsal.CFrame = CFrame.new(0, bodySize.Y * 0.65, 0.1 * scale) * CFrame.Angles(math.rad(-18), 0, 0)
	dorsal.Parent = model

	-- 5 & 6. Side fins
	for _, side in ipairs({ -1, 1 }) do
		local fin = makePart(
			if side < 0 then "LeftFin" else "RightFin",
			Vector3.new(bodySize.X * 0.55, bodySize.Y * 0.22, bodySize.Z * 0.35),
			accentColor,
			bodyMat
		)
		fin.CFrame = CFrame.new(side * (bodySize.X * 0.62), -bodySize.Y * 0.1, -bodySize.Z * 0.05)
			* CFrame.Angles(0, side * math.rad(-25), side * math.rad(-20))
		fin.Parent = model
	end

	-- 7-10. Big cartoonish eyes (white sclera + dark pupils on both sides)
	local eyeRadius = math.max(0.32, bodySize.Y * 0.28)
	local pupilRadius = eyeRadius * 0.56
	for _, side in ipairs({ -1, 1 }) do
		local eye = makePart(
			if side < 0 then "LeftEye" else "RightEye",
			Vector3.new(eyeRadius * 0.55, eyeRadius, eyeRadius),
			Color3.fromRGB(255, 255, 255),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
		eye.CFrame = CFrame.new(side * (bodySize.X * 0.48), bodySize.Y * 0.18, -bodySize.Z * 0.3)
		eye.Parent = model

		local pupil = makePart(
			if side < 0 then "LeftPupil" else "RightPupil",
			Vector3.new(pupilRadius * 0.55, pupilRadius, pupilRadius),
			Color3.fromRGB(20, 24, 34),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
		pupil.CFrame = CFrame.new(side * (bodySize.X * 0.54), bodySize.Y * 0.18, -bodySize.Z * 0.34)
		pupil.Parent = model
	end

	-- 11. Cute mouth block
	local mouth = makePart("Mouth", Vector3.new(bodySize.X * 0.42, bodySize.Y * 0.18, 0.2 * scale), Color3.fromRGB(255, 118, 128))
	mouth.CFrame = CFrame.new(0, -bodySize.Y * 0.18, -bodySize.Z * 0.52)
	mouth.Parent = model

	-- Rare+, Night Glow, or Mutated fish get glow and sparkles
	if rarity.hasGlow or mutation ~= nil or (info :: any).nightOnly then
		local glowColor = if mutation then mutation.color elseif (info :: any).nightOnly then info.bodyColor else rarity.color

		local light = Instance.new("PointLight")
		light.Color = glowColor
		light.Brightness = if info.rarity == "Mythic" or info.rarity == "Legendary" then 2.5 else 1.4
		light.Range = 9 * scale
		light.Shadows = false
		light.Parent = body

		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "RaritySparkles"
		sparkles.Color = ColorSequence.new(glowColor, Color3.fromRGB(255, 255, 255))
		sparkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35 * scale),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkles.Lifetime = NumberRange.new(0.45, 0.9)
		sparkles.Rate = if info.rarity == "Mythic" then 28 elseif info.rarity == "Legendary" then 18 else 10
		sparkles.Speed = NumberRange.new(1.5, 4)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.LightEmission = 0.8
		sparkles.Parent = body
	end

	return model
end

return BrickFishBuilder
