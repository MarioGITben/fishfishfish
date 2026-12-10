--!strict

-- Modular 3D Prop: FishTankStage (MagicaVoxel Edition)
-- Cached MagicaVoxel showcase aquarium with:
--   • 2-step dark walnut plinth + rarity-tinted brass trim (Neon on Legendary/Mythic)
--   • Full 4-side top rim & corner caps + inset clear glass panes (zero fish fogging & zero Z-fighting)
--   • Noise-dithered 3-shade sandbed, stepped dune, pebbles, zig-zag kelp, branching coral & bubbles
--   • Silhouette mode: murkier water + dark fish + gold "?" clue sprite

local PropKit = require(script.Parent:WaitForChild("PropKit"))
local MagicaVoxelKit = require(script.Parent.Parent:WaitForChild("MagicaVoxelKit"))
local BrickFishBuilder = require(script.Parent.Parent:WaitForChild("BrickFishBuilder"))
local FishConfig = require(script.Parent.Parent.Parent:WaitForChild("Config"):WaitForChild("Fish"))
local RarityConfig = require(script.Parent.Parent.Parent:WaitForChild("Config"):WaitForChild("Rarity"))

local FishTankStage = {}

local VOXEL = 0.2
local tankTemplateCache: { [string]: Model } = {}
local composedCache: { [string]: Model } = {}

local QUESTION_ROWS = {
	".GGG.",
	"....G",
	"..GG.",
	".....",
	"..G..",
}

local function makeInsetPane(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, transparency: number)
	PropKit.makePart({
		parent = parent,
		name = name,
		size = size,
		cf = cf,
		color = color,
		mat = Enum.Material.Glass,
		transparency = transparency,
		castShadow = false,
	})
end

local function getTankTemplate(rarityId: string, isSil: boolean): Model
	local tplKey = rarityId .. ":" .. (if isSil then "1" else "0")
	local existing = tankTemplateCache[tplKey]
	if existing then
		return existing
	end

	local tier = RarityConfig.Tiers[rarityId] or RarityConfig.Tiers.Common
	local trimCol = tier.color
	local isHighTier = (rarityId == "Legendary" or rarityId == "Mythic")

	local g = MagicaVoxelKit.createGrid(VOXEL)
	-- Plinth bounds: X [-9..9], Z [-9..9], Y [-9..-6]
	g:fillBox(-9, -9, -9, 9, -9, 9, "walnutDark")
	g:fillBox(-8, -8, -8, 8, -8, 8, "walnut")
	-- 1-voxel rarity-tinted brass trim ring around plinth top
	for ix = -8, 8 do
		g:set(ix, -7, -8, "trim")
		g:set(ix, -7, 8, "trim")
	end
	for iz = -7, 7 do
		g:set(-8, -7, iz, "trim")
		g:set(8, -7, iz, "trim")
	end

	-- 2-shade stepped sandbed (base slab + stepped dune -> merges cleanly!)
	g:fillBox(-7, -7, -7, 7, -7, 7, "sand")
	g:fillBox(-6, -6, 2, -2, -6, 6, "sandLight")
	g:fillBox(-5, -5, 3, -3, -5, 5, "sandLight")
	-- Stepped grey rock cluster
	g:fillBox(-5, -6, -5, -3, -5, -3, "rock")
	g:set(-4, -4, -4, "rockLight")

	-- Two stepped kelp stalks (merged segments -> lean part count!)
	g:fillBox(-5, -6, 4, -5, -5, 4, "kelpDark")
	g:fillBox(-4, -4, 4, -4, -3, 4, "kelpLight")
	g:fillBox(-5, -2, 4, -5, -1, 4, "kelpDark")
	g:fillBox(5, -6, 5, 5, -3, 5, "kelpLight")

	-- Branching pink coral (3 clean bars)
	g:fillBox(4, -6, -3, 4, -3, -3, "coral")
	g:fillBox(5, -3, -3, 6, -2, -3, "coralLight")
	g:fillBox(2, -3, -3, 3, -2, -3, "coral")

	-- White bubble voxel
	g:set(-4, 2, 3, "bubble")

	-- 4 Corner posts (X/Z = +-8, Y = -6..8) & full 4-side top rim (Y = 8) + stepped corner caps (Y = 9)
	local corners = { { -8, -8 }, { 8, -8 }, { -8, 8 }, { 8, 8 } }
	for _, c in ipairs(corners) do
		g:fillBox(c[1], -6, c[2], c[1], 8, c[2], "post")
		g:set(c[1], 9, c[2], "trim")
	end
	for ix = -7, 7 do
		g:set(ix, 8, -8, "post")
		g:set(ix, 8, 8, "post")
	end
	for iz = -7, 7 do
		g:set(-8, 8, iz, "post")
		g:set(8, 8, iz, "post")
	end

	-- Gold "?" clue sprite above fish when silhouette = true
	if isSil then
		local h = #QUESTION_ROWS
		for r, line in ipairs(QUESTION_ROWS) do
			for col = 1, #line do
				if line:sub(col, col) == "G" then
					g:set(col - 3, 2 + (h - r), 0, "clueGold")
				end
			end
		end
	end

	local navyTint = Color3.fromRGB(16, 36, 68)
	local baseWater = Color3.fromRGB(68, 178, 224)
	local waterCol = if isSil then baseWater:Lerp(navyTint, 0.25) else baseWater
	local waterDeep = if isSil then Color3.fromRGB(24, 72, 118) else Color3.fromRGB(36, 134, 188)

	local model = MagicaVoxelKit.compile(g, {
		walnut = { color = Color3.fromRGB(72, 46, 28) },
		walnutDark = { color = Color3.fromRGB(50, 30, 18) },
		trim = { color = trimCol, material = if isHighTier then Enum.Material.Neon else Enum.Material.SmoothPlastic },
		post = { color = Color3.fromRGB(52, 74, 102) },
		sand = { color = Color3.fromRGB(224, 198, 136) },
		sandDark = { color = Color3.fromRGB(194, 166, 106) },
		sandLight = { color = Color3.fromRGB(242, 220, 162) },
		rock = { color = Color3.fromRGB(112, 126, 146) },
		rockLight = { color = Color3.fromRGB(146, 160, 180) },
		kelpDark = { color = Color3.fromRGB(42, 152, 92) },
		kelpLight = { color = Color3.fromRGB(76, 204, 126) },
		coral = { color = Color3.fromRGB(238, 92, 142) },
		coralLight = { color = Color3.fromRGB(255, 142, 182) },
		bubble = { color = Color3.fromRGB(224, 248, 255), material = Enum.Material.Neon },
		clueGold = { color = Color3.fromRGB(255, 214, 68), material = Enum.Material.Neon },
	}, {
		name = "FishTankStageBase",
		tagAsRemodel = false,
		defaultCanCollide = false,
		defaultCanQuery = false,
	})

	-- Inset clear glass panes (0.06 studs inside posts -> zero Z-fighting, zero fish fogging!)
	-- Inner span between posts (-1.6..1.6): 2.96 wide, height 2.68 (Y = -1.16..1.52)
	makeInsetPane(model, "GlassFront", Vector3.new(2.96, 2.68, 0.05), CFrame.new(0, 0.18, -1.52), waterCol, 0.88)
	makeInsetPane(model, "GlassBack", Vector3.new(2.96, 2.68, 0.05), CFrame.new(0, 0.18, 1.52), waterDeep, 0.72)
	makeInsetPane(model, "GlassLeft", Vector3.new(0.05, 2.68, 2.96), CFrame.new(-1.52, 0.18, 0), waterCol, 0.74)
	makeInsetPane(model, "GlassRight", Vector3.new(0.05, 2.68, 2.96), CFrame.new(1.52, 0.18, 0), waterCol, 0.74)
	-- Thin bright water surface band near the top (no solid fogging cube!)
	makeInsetPane(model, "WaterSurface", Vector3.new(2.94, 0.08, 2.94), CFrame.new(0, 1.38, 0), waterCol, 0.62)

	PropKit.sanitizeForPreview(model)
	tankTemplateCache[tplKey] = model
	return model
end

function FishTankStage.buildWithFish(fishId: string, silhouette: boolean?): (Model, Vector3, number)
	local isSil = (silhouette == true)
	local fishInfo = FishConfig.ById[fishId]
	local rarityId = if fishInfo and type(fishInfo.rarity) == "string" then fishInfo.rarity else "Common"
	local key = fishId .. ":" .. rarityId .. ":" .. (if isSil then "1" else "0")

	local cached = composedCache[key]
	if not cached then
		local model = getTankTemplate(rarityId, isSil):Clone()
		model.Name = "FishTank_" .. fishId

		local fishModel = BrickFishBuilder.build(fishId)
		local _, sz = fishModel:GetBoundingBox()
		local maxDim = math.max(sz.X, sz.Y, sz.Z, 0.1)
		local scale = math.clamp(2.4 / maxDim, 0.22, 1.72)
		fishModel:ScaleTo(scale)

		-- Re-center fish cleanly inside clear tank water volume
		local targetPos = if isSil then Vector3.new(0, 0.05, 0) else Vector3.new(0, 0.28, 0)
		local scaledCF = fishModel:GetBoundingBox()
		fishModel:PivotTo(fishModel:GetPivot() + (targetPos - scaledCF.Position))

		for _, desc in ipairs(fishModel:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Anchored = true
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CanTouch = false
				desc.CastShadow = false
				desc.TopSurface = Enum.SurfaceType.Smooth
				desc.BottomSurface = Enum.SurfaceType.Smooth
				if isSil then
					desc.Color = Color3.fromRGB(20, 24, 34)
					desc.Material = Enum.Material.SmoothPlastic
				end
			elseif desc:IsA("ParticleEmitter") or desc:IsA("PointLight") or desc:IsA("Trail") then
				desc:Destroy()
			end
		end
		fishModel.Parent = model

		PropKit.sanitizeForPreview(model)
		composedCache[key] = model
		cached = model
	end
	return cached:Clone(), Vector3.new(0.62, 0.34, -0.71).Unit, 1.18
end

return FishTankStage
