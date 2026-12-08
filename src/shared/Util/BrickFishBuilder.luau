--!strict

-- Procedurally builds chunky Lego/brick-style fish models (5-15 parts, big eyes, bright colors, rarity glow)
-- Used both in Studio asset generation and client catch-jump VFX pooling.

local CollectionService = game:GetService("CollectionService")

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

-- Layered Bioluminescent Glow-Gradient Aura + Flowing Gradient Wisps + Bokeh Stardust for Legendary & Mythic fish!
-- Uses pure feathered additive gradients (LightEmission = 1, LightInfluence = 0) instead of harsh PointLight washout.
local function applyHighTierGlowGradient(model: Model, info: FishConfig.FishInfo)
	if info.rarity ~= "Legendary" and info.rarity ~= "Mythic" then
		return
	end
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not primary then
		return
	end

	-- Remove harsh legacy PointLight glare so voxel shading & additive glow gradients stay razor-crisp!
	for _, ch in ipairs(primary:GetChildren()) do
		if ch:IsA("PointLight") then
			ch:Destroy()
		end
	end

	local isMythic = (info.rarity == "Mythic")
	local _, bboxSize = model:GetBoundingBox()
	local maxDim = math.max(bboxSize.X, bboxSize.Y, bboxSize.Z, 2.2)
	local s = math.clamp(maxDim / 3.4, 0.78, 2.8)

	local gradColors = if isMythic
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(72, 244, 255)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(184, 96, 255)),
			ColorSequenceKeypoint.new(0.80, Color3.fromRGB(255, 210, 86)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(48, 86, 224)),
		})
		else ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 72)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 148, 42)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(218, 72, 24)),
		})

	-- 1. Soft Feathered Radial Glow-Gradient Aura (subtle bioluminescent halo, zero whiteout!)
	local aura = Instance.new("ParticleEmitter")
	aura.Name = "TierGlowGradient"
	aura.Texture = "rbxasset://textures/particles/smoke_main.dds"
	aura.Color = gradColors
	aura.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45 * s),
		NumberSequenceKeypoint.new(0.35, (if isMythic then 1.35 else 1.15) * s),
		NumberSequenceKeypoint.new(0.80, (if isMythic then 1.10 else 0.90) * s),
		NumberSequenceKeypoint.new(1, 0.35 * s),
	})
	aura.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.28, if isMythic then 0.74 else 0.80),
		NumberSequenceKeypoint.new(0.72, 0.88),
		NumberSequenceKeypoint.new(1, 1),
	})
	aura.Lifetime = NumberRange.new(0.75, 1.25)
	aura.Rate = if isMythic then 5 else 4
	aura.Speed = NumberRange.new(0.15 * s, 0.45 * s)
	aura.Drag = 2.8
	aura.Acceleration = Vector3.new(0, 0.4 * s, 0)
	aura.SpreadAngle = Vector2.new(180, 180)
	aura.LockedToPart = true
	aura.LightEmission = 0.55
	aura.LightInfluence = 0.25
	aura.Parent = primary

	-- 2. Drifting Multi-Sized Bokeh Stardust Field (crisp fine motes!)
	local bokeh = Instance.new("ParticleEmitter")
	bokeh.Name = "TierBokehStardust"
	bokeh.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	bokeh.Color = gradColors
	bokeh.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05 * s),
		NumberSequenceKeypoint.new(0.24, (if isMythic then 0.22 else 0.18) * s),
		NumberSequenceKeypoint.new(0.72, 0.10 * s),
		NumberSequenceKeypoint.new(1, 0),
	})
	bokeh.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.22, 0.22),
		NumberSequenceKeypoint.new(0.72, 0.50),
		NumberSequenceKeypoint.new(1, 1),
	})
	bokeh.Lifetime = NumberRange.new(0.75, 1.35)
	bokeh.Rate = if isMythic then 20 else 14
	bokeh.Speed = NumberRange.new(0.9 * s, 2.4 * s)
	bokeh.Drag = 2.4
	bokeh.Acceleration = Vector3.new(0, 2.0 * s, 0)
	bokeh.SpreadAngle = Vector2.new(180, 180)
	bokeh.LightEmission = 0.75
	bokeh.LightInfluence = 0.15
	bokeh.Parent = primary

	-- 3. Smooth Flowing Bioluminescent Glow-Gradient Wisp Beams (2 on Legendary, 3 on Mythic)
	local wispCount = if isMythic then 3 else 2
	for wIdx = 1, wispCount do
		local a0 = Instance.new("Attachment")
		a0.Name = "TierWispStart_" .. tostring(wIdx)
		local yOff0 = if wIdx == 1 then 0.26 elseif wIdx == 2 then -0.14 else 0.04
		a0.Position = Vector3.new(0, bboxSize.Y * yOff0, -bboxSize.Z * 0.32)
		a0.CFrame = CFrame.new(a0.Position) * CFrame.Angles(0, 0, math.rad(if wIdx == 1 then 34 elseif wIdx == 2 then -34 else 0))
		a0.Parent = primary

		local a1 = Instance.new("Attachment")
		a1.Name = "TierWispEnd_" .. tostring(wIdx)
		local yOff1 = if wIdx == 1 then 0.68 elseif wIdx == 2 then 0.36 else -0.24
		a1.Position = Vector3.new(0, bboxSize.Y * yOff1, bboxSize.Z * 0.72)
		a1.CFrame = CFrame.new(a1.Position) * CFrame.Angles(0, 0, math.rad(if wIdx == 1 then 34 elseif wIdx == 2 then -34 else 15))
		a1.Parent = primary

		local wisp = Instance.new("Beam")
		wisp.Name = if wIdx == 1 then "TierGlowWisp" else ("TierGlowWisp_" .. tostring(wIdx))
		wisp.Attachment0 = a0
		wisp.Attachment1 = a1
		wisp.Texture = "" -- Smooth continuous bioluminescent ribbon
		wisp.Color = gradColors
		wisp.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.14, 0.38),
			NumberSequenceKeypoint.new(0.48, 0.30),
			NumberSequenceKeypoint.new(0.86, 0.42),
			NumberSequenceKeypoint.new(1, 1),
		})
		wisp.Width0 = (if isMythic then 0.32 else 0.24) * s
		wisp.Width1 = (if isMythic then 0.14 else 0.10) * s
		wisp.Segments = 24
		local amp = (if isMythic then 0.95 else 0.72) * s
		wisp.CurveSize0 = amp
		wisp.CurveSize1 = -amp
		wisp.LightEmission = 0.75
		wisp.LightInfluence = 0.2
		wisp.FaceCamera = true
		wisp:SetAttribute("WispAmp", amp)
		wisp:SetAttribute("WispPhase", (wIdx - 1) * (math.pi * 2 / wispCount))
		wisp:SetAttribute("IsMythic", isMythic)
		wisp.Parent = primary
		CollectionService:AddTag(wisp, "HighTierFishWisp")
	end

	-- 4. Soft Controlled Ambient Glow Light (no harsh shadows, gentle breathing pulse in DioramaMotionController)
	local light = Instance.new("PointLight")
	light.Name = "TierAmbientLight"
	light.Color = if isMythic then Color3.fromRGB(118, 224, 255) else Color3.fromRGB(255, 206, 86)
	local baseBright = if isMythic then 0.85 else 0.60
	light.Brightness = baseBright
	light.Range = if isMythic then 9 else 7
	light.Shadows = false
	light:SetAttribute("BaseBrightness", baseBright)
	light.Parent = primary
	CollectionService:AddTag(light, "HighTierAmbientLight")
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
			applyHighTierGlowGradient(cached, info)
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
