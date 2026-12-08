--!strict

-- Procedurally builds chunky Lego/brick-style Harbor Plot props:
-- 1. Spring Auto Rod planted in sand (matching reference photo).
-- 2. Harbor Fish Bucket with visible 3D growth (Level 1 Small Bucket -> Level 2 Striped Bait Tub -> Level 3 Golden Mega Tub).
-- 3. Market Stall visible 3D upgrades (Level 2 crates + neon trim -> Level 3 gold trim + hanging lanterns).
-- 4. Market Register Cash Pile with tiered brick stacks and $ billboard.
-- 5. Color-coded glowing radius upgrade ring (Green = affordable, Soft Yellow/Grey = saving up).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local HarborConfig = require(Shared.Config.Harbor)
local RodsConfig = require(Shared.Config.Rods)
local MagicaVoxelKit = require(Shared.Util.MagicaVoxelKit)
local MarketStallBuilder = require(Shared.Util.MarketStallBuilder)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)

local HarborPropBuilder = {}

local function makePart(props: {
	name: string,
	size: Vector3,
	cf: CFrame?,
	color: Color3,
	mat: Enum.Material?,
	shape: Enum.PartType?,
	parent: Instance?,
	canCollide: boolean?,
	studs: boolean?,
	transparency: number?,
	castShadow: boolean?,
}): Part
	local p = Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.CFrame = props.cf or CFrame.new()
	p.Color = props.color
	p.Material = if props.studs then Enum.Material.Plastic else (props.mat or Enum.Material.SmoothPlastic)
	p.Shape = props.shape or Enum.PartType.Block
	p.Transparency = props.transparency or 0
	p.TopSurface = if props.studs then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = if props.canCollide ~= nil then props.canCollide else false
	p.CanQuery = false
	p.CanTouch = false
	local sz = props.size
	local maxAx = math.max(sz.X, sz.Y, sz.Z)
	local minAx = math.min(sz.X, sz.Y, sz.Z)
	local autoShadow = (p.Transparency < 0.5)
		and (maxAx >= 1.8)
		and (minAx >= 0.20)
		and not (maxAx < 3.6 and minAx < 0.26)
	p.CastShadow = if props.castShadow ~= nil then props.castShadow else autoShadow
	p.Parent = props.parent
	return p
end

-- 1. Planted MagicaVoxel Spring Auto Rod facing spotCFrame.LookVector (matches all 6 blueprint themes + Lv.3/4/5 mastery perks!)
function HarborPropBuilder.buildSpringAutoRod(spotCFrame: CFrame, waterSurfaceY: number, rodIdOrTier: (string | number)?, rodLevel: number?): {
	model: Model,
	tipPivot: Model,
	tipPivotRestCF: CFrame,
	tipPart: BasePart,
	bobber: Part,
	waterPos: Vector3,
}
	local model = Instance.new("Model")
	model.Name = "PlantedAutoRod"

	local tierInfo: any = HarborConfig.AutoRod.byRodId.StarterRod
	if type(rodIdOrTier) == "string" and HarborConfig.AutoRod.byRodId[rodIdOrTier] then
		tierInfo = HarborConfig.AutoRod.byRodId[rodIdOrTier]
	elseif type(rodIdOrTier) == "number" then
		local idx = math.clamp(math.floor(rodIdOrTier), 1, #HarborConfig.AutoRod.tiers)
		tierInfo = HarborConfig.AutoRod.tiers[idx] or tierInfo
	end
	local tierIdx = tierInfo.tier or 1
	local lvl = math.clamp(math.floor(tonumber(rodLevel) or 1), 1, 5)
	local theme = RodModelBuilder.getTheme(tierInfo.rodId or "StarterRod")
	local isPrismatic = theme.prismaticBlank == true

	local C_SPRING = Color3.fromRGB(164, 174, 188)
	local baseCF = spotCFrame * CFrame.Angles(math.rad(6), 0, 0)

	-- MagicaVoxel ground spike + sculpted butt pommel & lower cork/themed grip!
	local spike = makePart({
		name = "Spike",
		size = Vector3.new(0.42, 1.35, 0.42),
		cf = baseCF * CFrame.new(0, 0.35, 0),
		color = theme.buttColor,
		mat = theme.buttMat or Enum.Material.SmoothPlastic,
		parent = model,
	})
	model.PrimaryPart = spike

	-- Alternating sculpted voxel grip bands + decorative wrap collar
	makePart({ name = "GripBandA", size = Vector3.new(0.44, 0.36, 0.44), cf = baseCF * CFrame.new(0, 0.85, 0), color = theme.gripColorA, parent = model })
	makePart({ name = "GripBandB", size = Vector3.new(0.42, 0.32, 0.42), cf = baseCF * CFrame.new(0, 1.18, 0), color = theme.gripColorB, parent = model })
	makePart({ name = "DecorWrap", size = Vector3.new(0.44, 0.22, 0.44), cf = baseCF * CFrame.new(0, 1.44, 0), color = theme.wrapColor, mat = if isPrismatic then Enum.Material.Neon else Enum.Material.SmoothPlastic, parent = model })

	-- Brass / themed alloy reel seat locking collars
	for _, y in ipairs({ 1.62, 2.22 }) do
		makePart({
			name = "SeatRing",
			size = Vector3.new(0.50, 0.16, 0.50),
			cf = baseCF * CFrame.new(0, y, 0),
			color = theme.seatColor,
			mat = theme.seatMat or Enum.Material.Metal,
			parent = model,
		})
	end
	makePart({
		name = "SeatBarrel",
		size = Vector3.new(0.38, 0.48, 0.38),
		cf = baseCF * CFrame.new(0, 1.92, 0),
		color = theme.seatColor,
		mat = theme.seatMat or Enum.Material.Metal,
		parent = model,
	})

	-- Handcrafted MagicaVoxel reel mounted cleanly to the seat (flanged spool + line wrap + crank handle!)
	local reelZ = -0.78
	makePart({ name = "ReelStem", size = Vector3.new(0.16, 0.22, 0.68), cf = baseCF * CFrame.new(0, 1.92, -0.38), color = theme.reelBody, parent = model })
	makePart({ name = "ReelBody", size = Vector3.new(0.44, 0.52, 0.52), cf = baseCF * CFrame.new(0, 1.90, reelZ), color = theme.reelBody, parent = model })
	makePart({ name = "ReelSpoolA", size = Vector3.new(0.52, 0.52, 0.12), cf = baseCF * CFrame.new(0, 2.12, reelZ - 0.16), color = theme.reelMetal, mat = Enum.Material.Metal, parent = model })
	makePart({ name = "ReelLineWrap", size = Vector3.new(0.42, 0.42, 0.26), cf = baseCF * CFrame.new(0, 2.12, reelZ - 0.34), color = theme.reelLine, mat = if theme.reelLineNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic, parent = model })
	makePart({ name = "ReelSpoolB", size = Vector3.new(0.50, 0.50, 0.12), cf = baseCF * CFrame.new(0, 2.12, reelZ - 0.50), color = theme.reelMetal, mat = Enum.Material.Metal, parent = model })
	makePart({ name = "ReelCrankArm", size = Vector3.new(0.10, 0.48, 0.12), cf = baseCF * CFrame.new(0.34, 1.78, reelZ + 0.04) * CFrame.Angles(0, 0, math.rad(-18)), color = theme.reelMetal, mat = Enum.Material.Metal, parent = model })
	makePart({ name = "ReelCrankKnob", size = Vector3.new(0.24, 0.18, 0.20), cf = baseCF * CFrame.new(0.46, 1.56, reelZ + 0.04), color = theme.buttColor, parent = model })

	-- Lower tapered blank section + brass ferrule collar
	makePart({ name = "LowerShaftA", size = Vector3.new(0.28, 1.15, 0.28), cf = baseCF * CFrame.new(0, 2.86, 0), color = theme.blankLowerA, parent = model })
	makePart({ name = "LowerShaftB", size = Vector3.new(0.24, 1.15, 0.24), cf = baseCF * CFrame.new(0, 3.92, 0), color = theme.blankLowerB, parent = model })
	makePart({ name = "LowerFerrule", size = Vector3.new(0.30, 0.14, 0.30), cf = baseCF * CFrame.new(0, 3.40, 0), color = theme.ferruleColor, mat = theme.ferruleMat, parent = model })
	makePart({ name = "TriggerBrace", size = Vector3.new(0.12, 0.12, 2.1), cf = baseCF * CFrame.new(0, 4.45, -0.75) * CFrame.Angles(math.rad(42), 0, 0), color = theme.reelBody, parent = model })

	local pivotCF = baseCF * CFrame.new(0, 4.45, 0)
	local tipPivot = Instance.new("Model")
	tipPivot.Name = "SpringTipPivot"
	tipPivot.Parent = model

	local pivotHub = makePart({
		name = "SpringHub",
		size = Vector3.new(0.38, 0.38, 0.38),
		cf = pivotCF,
		color = theme.ferruleColor,
		mat = Enum.Material.Metal,
		parent = tipPivot,
	})
	tipPivot.PrimaryPart = pivotHub

	for i = 1, 3 do
		local frac = i / 3
		local angle = math.rad(-frac * 78)
		local segCF = pivotCF * CFrame.new(0, math.sin(frac * math.pi * 0.5) * 0.72, -frac * 0.65) * CFrame.Angles(angle, 0, 0)
		makePart({
			name = "SpringCoil_" .. i,
			size = Vector3.new(0.28, 0.38, 0.28),
			cf = segCF,
			color = C_SPRING,
			mat = Enum.Material.Metal,
			parent = tipPivot,
		})
	end

	-- 2-stage tapered MagicaVoxel upper blank + 2 stepped line guides!
	local upperBaseCF = pivotCF * CFrame.new(0, 0.88, -2.75) * CFrame.Angles(math.rad(8), 0, 0)
	if isPrismatic then
		-- Blueprint Rainbow Crystal Upper Shaft + Gold Collars + Winged Guard Accents on planted Prismatic Auto-Rod!
		local C_GOLD = Color3.fromRGB(248, 198, 62)
		local pCols = {
			Color3.fromRGB(122, 64, 248),
			Color3.fromRGB(52, 238, 255),
			Color3.fromRGB(255, 212, 62),
			Color3.fromRGB(255, 78, 198),
		}
		for s = 1, 4 do
			local zOff = 1.62 - (s - 1) * 1.08
			local w = 0.21 - (s - 1) * 0.02
			makePart({
				name = "PrismUpperSeg_" .. s,
				size = Vector3.new(w, w, 1.04),
				cf = upperBaseCF * CFrame.new(0, 0, zOff),
				color = pCols[s],
				mat = if (s % 2 == 1) then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				parent = tipPivot,
			})
			if s < 4 then
				makePart({
					name = "PrismUpperCollar_" .. s,
					size = Vector3.new(w + 0.08, w + 0.08, 0.14),
					cf = upperBaseCF * CFrame.new(0, 0, zOff - 0.54),
					color = C_GOLD,
					mat = Enum.Material.Metal,
					parent = tipPivot,
				})
			end
		end
		-- Twin crystalline wings flanking the lower reel seat
		for _, side in ipairs({ -1, 1 }) do
			makePart({
				name = "AutoPrismWing_" .. (if side < 0 then "L" else "R"),
				size = Vector3.new(0.16, 0.28, 0.72),
				cf = baseCF * CFrame.new(side * 0.56, 2.02, -0.10) * CFrame.Angles(math.rad(20), side * math.rad(28), side * math.rad(-18)),
				color = if side < 0 then Color3.fromRGB(255, 92, 214) else Color3.fromRGB(82, 242, 255),
				mat = Enum.Material.Neon,
				parent = model,
			})
		end
	else
		makePart({
			name = "UpperShaftA",
			size = Vector3.new(0.20, 0.20, 2.15),
			cf = upperBaseCF * CFrame.new(0, 0, 1.02),
			color = theme.blankUpperA,
			mat = Enum.Material.SmoothPlastic,
			parent = tipPivot,
		})
		makePart({
			name = "UpperShaftB",
			size = Vector3.new(0.14, 0.14, 2.15),
			cf = upperBaseCF * CFrame.new(0, 0, -1.06),
			color = theme.blankUpperB,
			mat = Enum.Material.SmoothPlastic,
			parent = tipPivot,
		})
		makePart({
			name = "UpperFerrule",
			size = Vector3.new(0.24, 0.24, 0.14),
			cf = upperBaseCF,
			color = theme.ferruleColor,
			mat = theme.ferruleMat,
			parent = tipPivot,
		})
	end
	-- Stepped line guides along upper blank (glowing inner core at Lv.4+!)
	local guideDir = if theme.guidesOnTop then 1 else -1
	for gIdx, gz in ipairs({ 0.8, -1.1 }) do
		makePart({ name = "GuideBind_" .. gIdx, size = Vector3.new(0.24, 0.24, 0.16), cf = upperBaseCF * CFrame.new(0, 0, gz), color = theme.guideBind, parent = tipPivot })
		makePart({
			name = "GuideRing_" .. gIdx,
			size = Vector3.new(0.22, 0.22, 0.08),
			cf = upperBaseCF * CFrame.new(0, guideDir * 0.24, gz),
			color = if lvl >= 4 or isPrismatic then theme.glowColor else theme.guideFrame,
			mat = if lvl >= 4 or isPrismatic then Enum.Material.Neon else (theme.ferruleMat or Enum.Material.Metal),
			parent = tipPivot,
		})
	end

	local tipGlow = (lvl >= 3) or (tierIdx >= 5)
	local tipPart = makePart({
		name = "RodTip",
		size = Vector3.new(0.22, 0.22, 0.22),
		cf = pivotCF * CFrame.new(0, 1.18, -4.85),
		color = if isPrismatic then Color3.fromRGB(255, 232, 96) elseif tipGlow then theme.glowColor else theme.tipColor,
		mat = if tipGlow then Enum.Material.Neon else Enum.Material.Metal,
		parent = tipPivot,
	})
	if isPrismatic then
		-- 4-Point Golden Starburst Tip Finial matching Prismatic Rod blueprint (zero PointLight glare!)
		local starGold = Color3.fromRGB(255, 226, 78)
		local starCore = Color3.fromRGB(255, 255, 236)
		makePart({ name = "AutoStarFwd", size = Vector3.new(0.10, 0.10, 0.78), cf = tipPart.CFrame * CFrame.new(0, 0, -0.32), color = starGold, mat = Enum.Material.Neon, parent = tipPivot })
		makePart({ name = "AutoStarArmH", size = Vector3.new(0.84, 0.10, 0.10), cf = tipPart.CFrame * CFrame.new(0, 0, -0.06), color = starGold, mat = Enum.Material.Neon, parent = tipPivot })
		makePart({ name = "AutoStarArmV", size = Vector3.new(0.10, 0.64, 0.10), cf = tipPart.CFrame * CFrame.new(0, 0, -0.06), color = starGold, mat = Enum.Material.Neon, parent = tipPivot })
		makePart({ name = "AutoStarCore", size = Vector3.new(0.22, 0.22, 0.22), cf = tipPart.CFrame * CFrame.new(0, 0, -0.06) * CFrame.Angles(0, 0, math.rad(45)), color = starCore, mat = Enum.Material.Neon, parent = tipPivot })
	end

	if tierIdx >= 5 or lvl >= 5 then
		local sp = Instance.new("ParticleEmitter")
		sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sp.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.35, theme.glowColor),
			ColorSequenceKeypoint.new(1, theme.sparkleColorB or Color3.fromRGB(255, 250, 224)),
		})
		sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.3, 0.26), NumberSequenceKeypoint.new(1, 0) })
		sp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.25, 0.05), NumberSequenceKeypoint.new(1, 1) })
		sp.Lifetime = NumberRange.new(0.45, 0.90)
		sp.Rate = if tierIdx >= 6 then 16 elseif lvl >= 5 then 11 else 8
		sp.Speed = NumberRange.new(0.8, 2.0)
		sp.SpreadAngle = Vector2.new(180, 180)
		sp.LightEmission = 1
		sp.LightInfluence = 0
		sp.Parent = tipPart
	end

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "LineStart"
	tipAtt.Parent = tipPart

	local forwardVec = spotCFrame.LookVector
	local flatFwd = Vector3.new(forwardVec.X, 0, forwardVec.Z)
	if flatFwd.Magnitude > 0.01 then
		flatFwd = flatFwd.Unit
	else
		flatFwd = Vector3.new(0, 0, -1)
	end
	local waterPos = Vector3.new(
		spotCFrame.Position.X + flatFwd.X * 11.5,
		waterSurfaceY + 0.2,
		spotCFrame.Position.Z + flatFwd.Z * 11.5
	)

	local bobber = makePart({
		name = "AutoBobber",
		size = Vector3.new(0.9, 0.9, 0.9),
		cf = CFrame.new(waterPos),
		color = Palette.Colors.DangerAlert,
		shape = Enum.PartType.Ball,
		parent = model,
	})
	local bobAtt = Instance.new("Attachment")
	bobAtt.Name = "LineEnd"
	bobAtt.Parent = bobber

	local line = Instance.new("Beam")
	line.Name = "AutoFishingLine"
	line.Attachment0 = tipAtt
	line.Attachment1 = bobAtt
	line.Color = ColorSequence.new(Color3.fromRGB(245, 250, 255))
	line.Width0 = 0.06
	line.Width1 = 0.06
	line.FaceCamera = true
	line.CurveSize0 = -0.8
	line.CurveSize1 = 0.8
	line.Parent = bobber

	return {
		model = model,
		tipPivot = tipPivot,
		tipPivotRestCF = pivotCF,
		tipPart = tipPart,
		bobber = bobber,
		waterPos = waterPos,
	}
end

-- 2. Harbor Bucket with visible 3D tycoon growth across Levels 1, 2, 3
function HarborPropBuilder.buildBucket(padCFrame: CFrame, level: number?): {
	model: Model,
	level: number,
	fishLayers: { BasePart },
	billboardBg: Frame,
	billboardLabel: TextLabel,
}
	local lvl = math.clamp(level or 1, 1, 3)
	local model = Instance.new("Model")
	model.Name = "HarborBucket"

	local bodySize: Vector3
	local bodyColor: Color3
	local rimColor: Color3
	local rimMat: Enum.Material = Enum.Material.SmoothPlastic

	if lvl == 1 then
		bodySize = Vector3.new(3.4, 3.2, 3.4)
		bodyColor = Color3.fromRGB(54, 152, 246)
		rimColor = Color3.fromRGB(255, 212, 48)
	elseif lvl == 2 then
		bodySize = Vector3.new(4.6, 3.4, 4.0)
		bodyColor = Color3.fromRGB(38, 198, 206)
		rimColor = Color3.fromRGB(255, 134, 52)
	else
		bodySize = Vector3.new(5.4, 3.8, 4.6)
		bodyColor = Color3.fromRGB(52, 86, 174)
		rimColor = Color3.fromRGB(255, 206, 42)
		rimMat = Enum.Material.Metal
	end

	local base = makePart({
		name = "BucketBody",
		size = bodySize,
		cf = padCFrame * CFrame.new(0, bodySize.Y * 0.5, 0),
		color = bodyColor,
		canCollide = true,
		transparency = 1,
		parent = model,
	})
	model.PrimaryPart = base

	-- MagicaVoxel Sculpted Octagonal Bait Tub / Harbor Bucket (Lv 1 Cedar -> Lv 2 Iron-Banded -> Lv 3 Royal Gold Tub!)
	local vg = MagicaVoxelKit.createGrid(0.34)
	local rad = if lvl == 1 then 4.8 elseif lvl == 2 then 6.2 else 7.4
	local hVox = if lvl == 1 then 9 elseif lvl == 2 then 10 else 11
	local staveA = if lvl == 1 then Color3.fromRGB(168, 110, 56) elseif lvl == 2 then Color3.fromRGB(40, 168, 192) else Color3.fromRGB(36, 68, 152)
	local staveB = if lvl == 1 then Color3.fromRGB(142, 88, 42) elseif lvl == 2 then Color3.fromRGB(28, 136, 164) else Color3.fromRGB(24, 48, 118)
	local hoopCol = if lvl == 1 then Color3.fromRGB(72, 82, 98) elseif lvl == 2 then Color3.fromRGB(238, 128, 48) else Color3.fromRGB(246, 194, 42)

	vg:fillCylinder(0, 0, 0, 1, rad - 0.5, "baseWood")
	for y = 1, hVox do
		local rAtY = rad - 0.4 + (y / hVox) * 0.85
		local isHoop = (y == 2 or y == hVox - 2 or y == hVox)
		local rCeil = math.ceil(rAtY)
		for ix = -rCeil, rCeil do
			for iz = -rCeil, rCeil do
				local d = math.sqrt(ix * ix + iz * iz)
				if d <= rAtY and d >= rAtY - 1.35 then
					local role = if isHoop then "hoop" elseif ((ix + iz) % 2 == 0) then "staveA" else "staveB"
					vg:set(ix, y, iz, role)
				end
			end
		end
	end
	-- Chunky side rope/metal handles
	local hX = math.ceil(rad + 0.5)
	vg:fillBox(hX, hVox - 3, -2, hX, hVox - 1, 2, "hoop", true)
	vg:fillBox(hX + 1, hVox - 2, -1, hX + 1, hVox - 2, 1, "hoop", true)

	local bucketPal: MagicaVoxelKit.VoxelPalette = {
		baseWood = { color = staveB },
		staveA = { color = staveA },
		staveB = { color = staveB },
		hoop = { color = hoopCol, material = if lvl == 3 then Enum.Material.Metal else Enum.Material.SmoothPlastic },
	}
	MagicaVoxelKit.compile(vg, bucketPal, {
		name = "MagicaVoxelBucket",
		originCF = padCFrame * CFrame.new(0, 0.16, 0),
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		tagAsRemodel = false,
	})

	local rim = makePart({
		name = "BucketRim",
		size = Vector3.new(bodySize.X + 0.2, 0.3, bodySize.Z + 0.2),
		cf = padCFrame * CFrame.new(0, bodySize.Y + 0.05, 0),
		color = rimColor,
		transparency = 1,
		parent = model,
	})

	if lvl == 3 then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 224, 72), Color3.fromRGB(255, 255, 255))
		sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		sparkles.Lifetime = NumberRange.new(0.5, 1.0)
		sparkles.Rate = 8
		sparkles.Speed = NumberRange.new(1.5, 3)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Parent = rim
	end

	makePart({
		name = "BucketWater",
		size = Vector3.new(bodySize.X - 0.4, 0.25, bodySize.Z - 0.4),
		cf = padCFrame * CFrame.new(0, bodySize.Y - 0.08, 0),
		color = Color3.fromRGB(72, 216, 242),
		parent = model,
	})

	local fishLayers: { BasePart } = {}
	local topY = bodySize.Y + 0.4
	local layerDefs = {
		{ offset = Vector3.new(-0.85, topY, -0.4), rot = Vector3.new(18, 25, -14), color = Color3.fromRGB(255, 166, 52) },
		{ offset = Vector3.new(0.85, topY + 0.1, 0.35), rot = Vector3.new(-22, -30, 18), color = Color3.fromRGB(82, 212, 118) },
		{ offset = Vector3.new(0.0, topY + 0.35, 0.0), rot = Vector3.new(12, 70, 24), color = Color3.fromRGB(255, 108, 178) },
	}
	for i, def in ipairs(layerDefs) do
		local fishProp = makePart({
			name = "BucketFish_" .. i,
			size = Vector3.new(1.15, 1.4, 0.65),
			cf = padCFrame
				* CFrame.new(def.offset)
				* CFrame.Angles(math.rad(def.rot.X), math.rad(def.rot.Y), math.rad(def.rot.Z)),
			color = def.color,
			parent = model,
		})
		fishProp.Transparency = 1
		table.insert(fishLayers, fishProp)
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "BucketStatus"
	bb.Size = UDim2.fromScale(6.2, 2.5)
	bb.StudsOffset = Vector3.new(0, bodySize.Y + 1.4, 0)
	bb.MaxDistance = 30
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.Parent = base

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Palette.Colors.Water
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Palette.Colors.OutlineDark
	stroke.Parent = bg

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = Palette.Fonts.Heading
	lbl.Text = "BUCKET\n0 / 10"
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextScaled = true
	lbl.Parent = bg

	local tStroke = Instance.new("UIStroke")
	tStroke.Thickness = 2
	tStroke.Color = Palette.Colors.OutlineDark
	tStroke.Parent = lbl

	return {
		model = model,
		level = lvl,
		fishLayers = fishLayers,
		billboardBg = bg,
		billboardLabel = lbl,
	}
end

-- 3. Market Stall Full Standalone MagicaVoxel Models per Upgrade Tier (10-Tier Progressive Scale!)
-- Delegates to MarketStallBuilder (cached per-tier templates, 0 Studs, Night-Tide reactive lanterns).
function HarborPropBuilder.buildMarketUpgrades(counterCFrame: CFrame, customerLevel: number): Model?
	local maxLvl = #HarborConfig.Market.customerLevels
	local safeLvl = math.clamp(math.floor(customerLevel or 1), 1, maxLvl)
	return MarketStallBuilder.build(counterCFrame, safeLvl)
end

-- 4. Market Cash Pile
function HarborPropBuilder.buildCashPile(registerCFrame: CFrame): {
	model: Model,
	stacks: { BasePart },
	billboard: BillboardGui,
	billboardLabel: TextLabel,
}
	local model = Instance.new("Model")
	model.Name = "RegisterCashPile"

	local C_BILL = Color3.fromRGB(76, 206, 94)
	local C_GOLD = Color3.fromRGB(255, 212, 48)

	local anchor = makePart({
		name = "CashAnchor",
		size = Vector3.new(3.2, 0.35, 2.4),
		cf = registerCFrame * CFrame.new(0, 0.2, 0),
		color = Color3.fromRGB(54, 62, 78),
		parent = model,
	})
	model.PrimaryPart = anchor

	local stacks: { BasePart } = {}
	local offsets = {
		{ pos = Vector3.new(-0.85, 0.65, -0.35), color = C_BILL, yaw = 8 },
		{ pos = Vector3.new(0.75, 0.65, -0.2), color = C_BILL, yaw = -12 },
		{ pos = Vector3.new(-0.1, 0.65, 0.45), color = C_BILL, yaw = 4 },
		{ pos = Vector3.new(-0.45, 1.2, 0.0), color = C_BILL, yaw = -18 },
		{ pos = Vector3.new(0.55, 1.2, 0.25), color = C_GOLD, yaw = 16 },
		{ pos = Vector3.new(0.0, 1.75, 0.05), color = C_GOLD, yaw = 5 },
	}
	for i, def in ipairs(offsets) do
		local stack = makePart({
			name = "CashStack_" .. i,
			size = Vector3.new(1.25, 0.52, 0.72),
			cf = registerCFrame * CFrame.new(def.pos) * CFrame.Angles(0, math.rad(def.yaw), 0),
			color = def.color,
			studs = true,
			parent = model,
		})
		stack.Transparency = 1
		table.insert(stacks, stack)
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "CashStatus"
	bb.Size = UDim2.fromScale(6.0, 2.4)
	bb.StudsOffset = Vector3.new(0, 3.8, 0)
	bb.MaxDistance = 30
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.Enabled = false
	bb.Parent = anchor

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Palette.Colors.Success
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Palette.Colors.OutlineDark
	stroke.Parent = bg

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = Palette.Fonts.Banner
	lbl.Text = "CASHOUT\n$0"
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextScaled = true
	lbl.Parent = bg

	local tStroke = Instance.new("UIStroke")
	tStroke.Thickness = 2
	tStroke.Color = Palette.Colors.OutlineDark
	tStroke.Parent = lbl

	return {
		model = model,
		stacks = stacks,
		billboard = bb,
		billboardLabel = lbl,
	}
end

-- 5. Glowing On-Plot Upgrade Radius Ring (color changes dynamically: Green = affordable, Soft Yellow/Grey = saving up)
function HarborPropBuilder.buildRadiusRing(centerCF: CFrame, radius: number, showBillboard: boolean?): {
	model: Model,
	ringPart: Part,
	billboard: BillboardGui?,
	billboardBg: Frame?,
	billboardLabel: TextLabel?,
}
	local model = Instance.new("Model")
	model.Name = "UpgradeRadiusRing"

	local diameter = radius * 2
	local ringPart = makePart({
		name = "RingDisc",
		size = Vector3.new(0.18, diameter, diameter),
		cf = CFrame.new(centerCF.Position + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color = Palette.Colors.Highlight,
		mat = Enum.Material.Neon,
		shape = Enum.PartType.Cylinder,
		transparency = 0.65,
		parent = model,
	})
	ringPart.CastShadow = false
	model.PrimaryPart = ringPart

	local bb: BillboardGui? = nil
	local bg: Frame? = nil
	local lbl: TextLabel? = nil

	if showBillboard then
		local gui = Instance.new("BillboardGui")
		gui.Name = "UpgradeTag"
		gui.Size = UDim2.fromScale(6.6, 2.5)
		gui.StudsOffset = Vector3.new(0, 3.2, 0)
		gui.MaxDistance = 32
		gui.AlwaysOnTop = false
		gui.LightInfluence = 0
		gui.Parent = ringPart

		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = Palette.Colors.Highlight
		frame.BorderSizePixel = 0
		frame.Parent = gui

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 10)
		c.Parent = frame

		local s = Instance.new("UIStroke")
		s.Thickness = 3
		s.Color = Palette.Colors.OutlineDark
		s.Parent = frame

		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.FontFace = Palette.Fonts.Heading
		text.Text = "AUTO ROD\n$75"
		text.TextColor3 = Color3.fromRGB(255, 255, 255)
		text.TextScaled = true
		text.Parent = frame

		local ts = Instance.new("UIStroke")
		ts.Thickness = 2
		ts.Color = Palette.Colors.OutlineDark
		ts.Parent = text

		bb = gui
		bg = frame
		lbl = text
	end

	return {
		model = model,
		ringPart = ringPart,
		billboard = bb,
		billboardBg = bg,
		billboardLabel = lbl,
	}
end

-- 6. Bag Merchant NPC Stand (wooden bag crate + colorful sample bags + greeting bubble beside every Market Stall!)
function HarborPropBuilder.buildBagMerchantStand(anchorCF: CFrame): { model: Model, promptPart: BasePart }
	local model = Instance.new("Model")
	model.Name = "BagMerchantStand"

	local crate = makePart({
		name = "BagCrate",
		size = Vector3.new(2.8, 2.0, 2.2),
		cf = anchorCF * CFrame.new(2.2, 1.0, 0.2),
		color = Color3.fromRGB(204, 128, 62),
		studs = true,
		canCollide = true,
		parent = model,
	})
	crate.CanQuery = true
	model.PrimaryPart = crate

	-- Sample colorful fish bags + golden Auto-Collect hourglass prop on the Quartermaster's crate!
	makePart({
		name = "SampleBag1",
		size = Vector3.new(1.1, 1.3, 0.8),
		cf = anchorCF * CFrame.new(1.5, 2.6, 0.2) * CFrame.Angles(0, math.rad(15), 0),
		color = Color3.fromRGB(46, 198, 226),
		parent = model,
	})
	makePart({
		name = "SampleBag2",
		size = Vector3.new(0.95, 1.1, 0.72),
		cf = anchorCF * CFrame.new(2.45, 2.52, -0.35) * CFrame.Angles(0, math.rad(-18), 0),
		color = Color3.fromRGB(255, 196, 48),
		parent = model,
	})
	-- Golden Hourglass & Emerald Timer Crystal showing Timed Auto-Collect Passes!
	makePart({
		name = "TimerBase",
		size = Vector3.new(0.68, 0.16, 0.68),
		cf = anchorCF * CFrame.new(2.35, 2.08, 0.65),
		color = Color3.fromRGB(246, 196, 52),
		mat = Enum.Material.Metal,
		parent = model,
	})
	makePart({
		name = "TimerCrystal",
		size = Vector3.new(0.44, 0.72, 0.44),
		cf = anchorCF * CFrame.new(2.35, 2.52, 0.65),
		color = Color3.fromRGB(68, 232, 138),
		mat = Enum.Material.Neon,
		parent = model,
	})
	makePart({
		name = "TimerCap",
		size = Vector3.new(0.68, 0.16, 0.68),
		cf = anchorCF * CFrame.new(2.35, 2.94, 0.65),
		color = Color3.fromRGB(246, 196, 52),
		mat = Enum.Material.Metal,
		parent = model,
	})

	-- Wooden "⚓ QUARTERMASTER" signboard standing neatly on the crate!
	makePart({
		name = "BagSignPost",
		size = Vector3.new(0.28, 1.9, 0.28),
		cf = anchorCF * CFrame.new(3.2, 2.75, 0.2),
		color = Color3.fromRGB(128, 76, 36),
		parent = model,
	})
	local signBoard = makePart({
		name = "BagSignBoard",
		size = Vector3.new(3.1, 0.95, 0.22),
		cf = anchorCF * CFrame.new(3.2, 3.65, 0.2),
		color = Color3.fromRGB(28, 34, 48),
		parent = model,
	})
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 42
		sg.Parent = signBoard
		local sl = Instance.new("TextLabel")
		sl.Size = UDim2.fromScale(1, 1)
		sl.BackgroundTransparency = 1
		sl.FontFace = Palette.Fonts.Banner
		sl.Text = "⚓ QUARTERMASTER"
		sl.TextColor3 = Color3.fromRGB(255, 214, 72)
		sl.TextScaled = true
		sl.Parent = sg
	end

	-- Small ground mat where the Bag Merchant stands
	makePart({
		name = "MerchantMat",
		size = Vector3.new(3.6, 0.16, 3.2),
		cf = anchorCF * CFrame.new(0, 0.08, 0),
		color = Color3.fromRGB(68, 178, 112),
		parent = model,
	})

	-- Compact close-range friendly greeting tag
	local bb = Instance.new("BillboardGui")
	bb.Name = "BagMerchantGreeting"
	bb.Size = UDim2.fromOffset(186, 42)
	bb.StudsOffset = Vector3.new(0, 4.6, 0)
	bb.MaxDistance = 24
	bb.AlwaysOnTop = false
	bb.Parent = crate

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(26, 29, 38)
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = bg
	local s = Instance.new("UIStroke")
	s.Thickness = 2.2
	s.Color = Color3.fromRGB(255, 204, 48)
	s.Parent = bg

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = Palette.Fonts.Heading
	lbl.Text = "⚓ Harbor Quartermaster\nBags & Auto-Collect!"
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextSize = 11
	lbl.Parent = bg

	return {
		model = model,
		promptPart = crate,
	}
end

-- Upgradable 4-Tier 3D Glass Fish Aquarium / Water Tank along each plot's eastern sand strip!
-- Stretched horizontally (22..36 studs) facing west into the plot so Giant fish swim in full panoramic view on 100% solid sand!
-- Returns { model, level, promptPart, waterCenterCF, swimBounds, interior, signLabel } for animated 3D swimming fish!
function HarborPropBuilder.buildAquariumTank(anchorCF: CFrame, level: number)
	local lvl = math.clamp(math.floor(level or 1), 1, 4)
	local model = Instance.new("Model")
	model.Name = "AquariumTank_Lv" .. tostring(lvl)

	local aqCfg = HarborConfig.Aquarium
	local basePad = aqCfg.basePad or 0.8
	-- Panoramic eastern-strip Aquarium dimensions (east base edge pinned at mcX = +43.2 via Harbor.Aquarium.getTankCFrame)
	local dims = {
		[1] = { w = aqCfg.tankWidths[1], h = 8.4,  d = aqCfg.tankDepths[1], baseH = 2.4, baseCol = Color3.fromRGB(168, 110, 56),  trimCol = Color3.fromRGB(116, 72, 34),  trimMat = Enum.Material.SmoothPlastic, waterCol = Color3.fromRGB(42, 184, 218) },
		[2] = { w = aqCfg.tankWidths[2], h = 9.8,  d = aqCfg.tankDepths[2], baseH = 2.6, baseCol = Color3.fromRGB(148, 160, 176), trimCol = Color3.fromRGB(42, 178, 206), trimMat = Enum.Material.SmoothPlastic, waterCol = Color3.fromRGB(32, 192, 224) },
		[3] = { w = aqCfg.tankWidths[3], h = 11.4, d = aqCfg.tankDepths[3], baseH = 2.8, baseCol = Color3.fromRGB(54, 48, 56),    trimCol = Color3.fromRGB(38, 168, 160), trimMat = Enum.Material.Marble,        waterCol = Color3.fromRGB(28, 178, 220) },
		[4] = { w = aqCfg.tankWidths[4], h = 13.2, d = aqCfg.tankDepths[4], baseH = 3.0, baseCol = Color3.fromRGB(26, 46, 98),    trimCol = Color3.fromRGB(238, 184, 42), trimMat = Enum.Material.Metal,         waterCol = Color3.fromRGB(32, 196, 232) },
	}
	local cfg = dims[lvl]

	-- 1. Solid Pedestal Cabinet Base
	local base = makePart({
		name = "TankBase",
		size = Vector3.new(cfg.w + basePad, cfg.baseH, cfg.d + basePad),
		cf = anchorCF * CFrame.new(0, cfg.baseH * 0.5, 0),
		color = cfg.baseCol,
		canCollide = true,
		parent = model,
	})
	model.PrimaryPart = base

	-- Base trim band
	makePart({
		name = "BaseTrim",
		size = Vector3.new(cfg.w + 1.05, 0.36, cfg.d + 1.05),
		cf = anchorCF * CFrame.new(0, cfg.baseH + 0.08, 0),
		color = cfg.trimCol,
		mat = cfg.trimMat,
		parent = model,
	})

	local glassWalls: { BasePart } = {}
	local tankEmitters: { ParticleEmitter } = {}

	-- 2. Sandy Aquarium Floor Bed + Sculpted MagicaVoxel Coral & Kelp Decor inside tank!
	local tankBottomY = cfg.baseH + 0.25
	makePart({
		name = "AquariumSand",
		size = Vector3.new(cfg.w - 0.35, 0.45, cfg.d - 0.35),
		cf = anchorCF * CFrame.new(0, tankBottomY + 0.22, 0),
		color = Color3.fromRGB(238, 214, 146),
		castShadow = false,
		parent = model,
	})

	-- MagicaVoxel plinth step moulding & interior underwater reef clusters!
	local aqG = MagicaVoxelKit.createGrid(0.42)
	local halfWX = math.floor((cfg.w * 0.46) / 0.42)
	local halfDZ = math.floor((cfg.d * 0.42) / 0.42)
	-- Left & right interior voxel coral branches + swaying kelp stalks
	aqG:drawLine(-halfWX + 2, 1, -halfDZ + 2, -halfWX + 2, 5, -halfDZ + 2, "kelp", false)
	aqG:drawLine(-halfWX + 3, 1, -halfDZ + 2, -halfWX + 4, 4, -halfDZ + 2, "kelpLight", false)
	aqG:drawLine(halfWX - 2, 1, halfDZ - 2, halfWX - 2, 4, halfDZ - 2, "coralPink", false)
	aqG:set(halfWX - 3, 3, halfDZ - 2, "coralPink")
	aqG:set(halfWX - 2, 5, halfDZ - 2, "coralGlow")
	aqG:fillBox(-1, 1, 0, 1, 2, 1, "reefStone", false)
	aqG:set(0, 3, 0, "coralTeal")

	MagicaVoxelKit.compile(aqG, {
		kelp = { color = Color3.fromRGB(36, 152, 82) },
		kelpLight = { color = Color3.fromRGB(72, 206, 114) },
		coralPink = { color = Color3.fromRGB(238, 86, 152) },
		coralTeal = { color = Color3.fromRGB(48, 218, 214) },
		coralGlow = { color = Color3.fromRGB(92, 240, 255), material = Enum.Material.Neon },
		reefStone = { color = Color3.fromRGB(112, 124, 146) },
	}, {
		name = "AquariumVoxelReef",
		originCF = anchorCF * CFrame.new(0, tankBottomY + 0.2, 0),
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		tagAsRemodel = false,
	})

	-- 3. Glowing Translucent Water Core (SmoothPlastic eliminates double-Glass refraction over swimming voxels!)
	local waterCenterY = tankBottomY + 0.35 + (cfg.h - 0.5) * 0.5
	local waterCenterCF = anchorCF * CFrame.new(0, waterCenterY, 0)
	local waterCore = makePart({
		name = "AquariumWater",
		size = Vector3.new(cfg.w - 0.45, cfg.h - 0.55, cfg.d - 0.45),
		cf = waterCenterCF,
		color = cfg.waterCol,
		mat = Enum.Material.SmoothPlastic,
		transparency = 0.88,
		castShadow = false,
		parent = model,
	})

	local tankLight = Instance.new("PointLight")
	tankLight.Color = if lvl >= 4 then Color3.fromRGB(140, 232, 248) else Color3.fromRGB(82, 204, 236)
	tankLight.Brightness = 0.60 + lvl * 0.12
	tankLight.Range = 16 + lvl * 4
	tankLight.Parent = waterCore

	-- 4. Clear Glass Walls (inset cleanly between corner posts so zero glass-vs-post Z-fighting!)
	local glassH = cfg.h
	local glassY = tankBottomY + glassH * 0.5
	local wallT = 0.16
	for _, side in ipairs({
		{ "GlassFront", Vector3.new(cfg.w - 0.48, glassH - 0.08, wallT), Vector3.new(0, glassY, cfg.d * 0.5) },
		{ "GlassBack",  Vector3.new(cfg.w - 0.48, glassH - 0.08, wallT), Vector3.new(0, glassY, -cfg.d * 0.5) },
		{ "GlassLeft",  Vector3.new(wallT, glassH - 0.08, cfg.d - 0.48), Vector3.new(-cfg.w * 0.5, glassY, 0) },
		{ "GlassRight", Vector3.new(wallT, glassH - 0.08, cfg.d - 0.48), Vector3.new(cfg.w * 0.5, glassY, 0) },
	}) do
		local gw = makePart({
			name = side[1],
			size = side[2],
			cf = anchorCF * CFrame.new(side[3]),
			color = Color3.fromRGB(196, 236, 248),
			mat = Enum.Material.Glass,
			transparency = 0.90,
			canCollide = true,
			castShadow = false,
			parent = model,
		})
		table.insert(glassWalls, gw)
	end

	-- 4 Corner Posts
	for _, cx in ipairs({ -cfg.w * 0.5, cfg.w * 0.5 }) do
		for _, cz in ipairs({ -cfg.d * 0.5, cfg.d * 0.5 }) do
			makePart({
				name = "TankPost",
				size = Vector3.new(0.45, glassH + 0.35, 0.45),
				cf = anchorCF * CFrame.new(cx, glassY, cz),
				color = cfg.trimCol,
				mat = cfg.trimMat,
				parent = model,
			})
		end
	end

	-- Top Canopy Frame + Glowing Light Strip
	local topY = tankBottomY + glassH + 0.25
	makePart({
		name = "TankTopRim",
		size = Vector3.new(cfg.w + 0.6, 0.55, cfg.d + 0.6),
		cf = anchorCF * CFrame.new(0, topY, 0),
		color = cfg.trimCol,
		mat = cfg.trimMat,
		parent = model,
	})
	makePart({
		name = "TopGlowBar",
		size = Vector3.new(cfg.w - 1.2, 0.22, 0.5),
		cf = anchorCF * CFrame.new(0, topY - 0.32, 0),
		color = if lvl >= 4 then Color3.fromRGB(236, 206, 118) else Color3.fromRGB(132, 214, 232),
		mat = Enum.Material.SmoothPlastic,
		parent = model,
	})

	-- 5. Tiered Underwater Decor (Coral, Kelp, Sunken Treasure Chest, Neon Arch, Rising Bubbles!)
	-- Coral cluster (Lv 1+)
	makePart({
		name = "CoralRockL",
		size = Vector3.new(1.4, 1.1, 1.2),
		cf = anchorCF * CFrame.new(-cfg.w * 0.28, tankBottomY + 0.85, -cfg.d * 0.14),
		color = Color3.fromRGB(255, 112, 146),
		parent = model,
	})
	makePart({
		name = "CoralBranch",
		size = Vector3.new(0.65, 1.4, 0.65),
		cf = anchorCF * CFrame.new(-cfg.w * 0.22, tankBottomY + 1.35, -cfg.d * 0.1) * CFrame.Angles(0, 0, math.rad(-14)),
		color = Color3.fromRGB(255, 152, 92),
		parent = model,
	})

	-- Kelp & Bubbles (Lv 2+)
	if lvl >= 2 then
		for k = 1, 3 do
			makePart({
				name = "Kelp_" .. tostring(k),
				size = Vector3.new(0.42, 1.8 + k * 0.55, 0.42),
				cf = anchorCF * CFrame.new(cfg.w * 0.28 - k * 0.55, tankBottomY + 1.1 + k * 0.25, -cfg.d * 0.22),
				color = Color3.fromRGB(52, 206, 128),
				parent = model,
			})
		end
		local bubbleSrc = makePart({
			name = "BubbleVent1",
			size = Vector3.new(0.6, 0.3, 0.6),
			cf = anchorCF * CFrame.new(-cfg.w * 0.3, tankBottomY + 0.4, 0),
			color = Color3.fromRGB(124, 134, 148),
			parent = model,
		})
		local bubbles = Instance.new("ParticleEmitter")
		bubbles.Color = ColorSequence.new(Color3.fromRGB(224, 250, 255))
		bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.32) })
		bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.85) })
		bubbles.Lifetime = NumberRange.new(1.2, 2.2)
		bubbles.Rate = 4 + lvl * 2
		bubbles.Speed = NumberRange.new(1.4, 2.4)
		bubbles.EmissionDirection = Enum.NormalId.Top
		bubbles.Parent = bubbleSrc
		table.insert(tankEmitters, bubbles)
	end

	-- Sunken Treasure Chest & Outer Panoramic Reef Clusters (Lv 3+)
	if lvl >= 3 then
		makePart({
			name = "SunkenChestBase",
			size = Vector3.new(2.0, 1.1, 1.3),
			cf = anchorCF * CFrame.new(0.6, tankBottomY + 0.85, -0.5) * CFrame.Angles(0, math.rad(-22), 0),
			color = Color3.fromRGB(134, 78, 38),
			parent = model,
		})
		makePart({
			name = "SunkenChestGold",
			size = Vector3.new(1.6, 0.42, 0.9),
			cf = anchorCF * CFrame.new(0.6, tankBottomY + 1.42, -0.5) * CFrame.Angles(0, math.rad(-22), 0),
			color = Color3.fromRGB(255, 214, 58),
			mat = Enum.Material.Neon,
			parent = model,
		})
		-- Outer left & right panoramic reef formations so the 31-36 stud sandy floor feels rich end-to-end
		for _, sideSign in ipairs({ -1, 1 }) do
			local rx = sideSign * cfg.w * 0.38
			makePart({
				name = if sideSign < 0 then "OuterReefL" else "OuterReefR",
				size = Vector3.new(2.0, 1.3, 1.6),
				cf = anchorCF * CFrame.new(rx, tankBottomY + 0.9, -cfg.d * 0.24) * CFrame.Angles(0, math.rad(sideSign * 16), 0),
				color = if sideSign < 0 then Color3.fromRGB(116, 134, 162) else Color3.fromRGB(255, 118, 166),
				parent = model,
			})
			makePart({
				name = if sideSign < 0 then "OuterCoralL" else "OuterCoralR",
				size = Vector3.new(0.75, 2.2, 0.75),
				cf = anchorCF * CFrame.new(rx - sideSign * 0.7, tankBottomY + 1.45, -cfg.d * 0.20) * CFrame.Angles(0, 0, math.rad(sideSign * 14)),
				color = if sideSign < 0 then Color3.fromRGB(58, 224, 214) else Color3.fromRGB(255, 196, 68),
				parent = model,
			})
			makePart({
				name = if sideSign < 0 then "OuterKelpL" else "OuterKelpR",
				size = Vector3.new(0.45, 3.0, 0.45),
				cf = anchorCF * CFrame.new(rx + sideSign * 0.65, tankBottomY + 1.8, -cfg.d * 0.28),
				color = Color3.fromRGB(48, 206, 122),
				parent = model,
			})
		end
		local bubbleSrcR = makePart({
			name = "BubbleVent2",
			size = Vector3.new(0.6, 0.3, 0.6),
			cf = anchorCF * CFrame.new(cfg.w * 0.34, tankBottomY + 0.4, -cfg.d * 0.14),
			color = Color3.fromRGB(124, 134, 148),
			parent = model,
		})
		local bubblesR = Instance.new("ParticleEmitter")
		bubblesR.Color = ColorSequence.new(Color3.fromRGB(224, 250, 255))
		bubblesR.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.32) })
		bubblesR.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.85) })
		bubblesR.Lifetime = NumberRange.new(1.2, 2.2)
		bubblesR.Rate = 4 + lvl * 2
		bubblesR.Speed = NumberRange.new(1.4, 2.4)
		bubblesR.EmissionDirection = Enum.NormalId.Top
		bubblesR.Parent = bubbleSrcR
		table.insert(tankEmitters, bubblesR)
	end

	-- Royal Neon Coral Arch & Golden Crown Crest (Lv 4)
	if lvl >= 4 then
		makePart({
			name = "RoyalArchTop",
			size = Vector3.new(4.6, 0.75, 0.85),
			cf = anchorCF * CFrame.new(0, tankBottomY + 3.4, -0.4),
			color = Color3.fromRGB(255, 118, 224),
			mat = Enum.Material.Neon,
			parent = model,
		})
		for _, ax in ipairs({ -2.0, 2.0 }) do
			makePart({
				name = "RoyalArchPillar",
				size = Vector3.new(0.85, 3.2, 0.85),
				cf = anchorCF * CFrame.new(ax, tankBottomY + 1.8, -0.4),
				color = Color3.fromRGB(142, 108, 255),
				mat = Enum.Material.Neon,
				parent = model,
			})
		end
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 224, 92), Color3.fromRGB(122, 244, 255))
		sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		sparkles.Lifetime = NumberRange.new(1.0, 1.8)
		sparkles.Rate = 8
		sparkles.Speed = NumberRange.new(0.8, 1.6)
		sparkles.EmissionDirection = Enum.NormalId.Top
		sparkles.Parent = waterCore
		table.insert(tankEmitters, sparkles)
	end

	-- 6. Overhead Crisp Live Aquarium Sign
	local bb = Instance.new("BillboardGui")
	bb.Name = "AquariumSign"
	bb.Size = UDim2.fromOffset(220, 42)
	bb.StudsOffset = Vector3.new(0, topY + 2.0, 0)
	bb.MaxDistance = 56
	bb.AlwaysOnTop = false
	bb.Parent = base

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
	bg.BackgroundTransparency = 0.08
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = bg
	local s = Instance.new("UIStroke")
	s.Thickness = 2.4
	s.Color = if lvl >= 4 then Color3.fromRGB(255, 204, 48) else Color3.fromRGB(58, 212, 246)
	s.Parent = bg

	local signLabel = Instance.new("TextLabel")
	signLabel.Name = "AquariumLabel"
	signLabel.Size = UDim2.new(1, -12, 1, 0)
	signLabel.Position = UDim2.new(0, 6, 0, 0)
	signLabel.BackgroundTransparency = 1
	signLabel.FontFace = Palette.Fonts.Heading
	signLabel.Text = "🐠 AQUARIUM Lv." .. tostring(lvl)
	signLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	signLabel.TextSize = 13
	signLabel.TextWrapped = true
	signLabel.Parent = bg

	local interior = Vector3.new(cfg.w - 0.5, cfg.h - 0.6, cfg.d - 0.5)
	return {
		model = model,
		level = lvl,
		promptPart = base,
		waterCenterCF = waterCenterCF,
		swimBounds = Vector3.new((cfg.w - 4.4) * 0.5, (cfg.h - 3.2) * 0.5, (cfg.d - 3.8) * 0.5),
		interior = interior,
		signLabel = signLabel,
		glassWalls = glassWalls,
		tankEmitters = tankEmitters,
	}
end

-- Helper: uniformly scales an anchored Model around its PrimaryPart
local function scaleAnchoredModel(model: Model, factor: number)
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not primary then
		return
	end
	local origin = primary.CFrame
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Size *= factor
			local rel = origin:ToObjectSpace(d.CFrame)
			d.CFrame = origin * CFrame.new(rel.Position * factor) * (rel - rel.Position)
		end
	end
end

-- 8. Plot Side-Space Rod Display Rack (showcases up to 3 of the owner's highest-tier owned rods!)
function HarborPropBuilder.buildPlotRodRack(anchorCF: CFrame, ownedRods: { { id: string, level: number } }): Model
	local model = Instance.new("Model")
	model.Name = "PlotRodDisplayRack"

	local g = MagicaVoxelKit.createGrid(0.45)
	local pal: MagicaVoxelKit.VoxelPalette = {
		woodDark = { color = Color3.fromRGB(98, 62, 34) },
		woodMid = { color = Color3.fromRGB(146, 94, 48) },
		woodLight = { color = Color3.fromRGB(194, 140, 82) },
		brass = { color = Color3.fromRGB(224, 178, 62), material = Enum.Material.Metal },
		velvet = { color = Color3.fromRGB(34, 58, 108) },
		rope = { color = Color3.fromRGB(218, 194, 138) },
		lantern = { color = Color3.fromRGB(255, 224, 128), material = Enum.Material.Neon, nightLantern = true },
	}
	-- Stepped deck plinth & navy velvet mat
	g:fillBox(-6, 1, -3, 6, 1, 3, "woodDark", false)
	g:fillBox(-5, 2, -2, 5, 2, 2, "woodMid", false)
	g:fillBox(-4, 2, -1, 4, 2, 1, "velvet", false)
	-- Twin upright timber posts + upper brass crossbeam + display cradle notches
	g:fillBox(-5, 3, -1, -5, 11, 0, "woodDark", false)
	g:fillBox(5, 3, -1, 5, 11, 0, "woodDark", false)
	g:fillBox(-6, 11, -1, 6, 12, 0, "woodMid", false)
	g:fillBox(-4, 12, -1, 4, 12, 0, "brass", false)
	-- Lower & upper cradle bars
	g:fillBox(-4, 4, 0, 4, 4, 0, "woodLight", false)
	g:fillBox(-4, 8, -1, 4, 8, -1, "brass", false)
	-- Warm brass lantern mounted atop right post + coiled rope on left
	g:set(5, 13, 0, "brass")
	g:set(5, 14, 0, "lantern")
	g:set(5, 15, 0, "brass")
	g:fillBox(-5, 3, 2, -4, 4, 2, "rope", false)

	local compiled = MagicaVoxelKit.compile(g, pal, {
		name = "RodRackVoxels",
		originCF = anchorCF,
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = Color3.fromRGB(255, 214, 118),
		lightOffset = Vector3.new(2.2, 6.2, 0),
		lightRange = 14,
		lightDayBrightness = 0.25,
		lightNightBrightness = 1.6,
		tagAsRemodel = false,
	})
	model.PrimaryPart = compiled.PrimaryPart

	-- Mount up to 3 scaled MagicaVoxel showcase rods standing cleanly in the rack slots!
	local list = if #ownedRods > 0 then ownedRods else { { id = "StarterRod", level = 1 } }
	local slotXs = if #list == 1 then { 0 } elseif #list == 2 then { -1.35, 1.35 } else { -1.85, 0, 1.85 }
	for i = 1, math.min(#list, 3) do
		local entry = list[i]
		local rodModel = RodModelBuilder.buildShowcaseModel(entry.id, entry.level, false)
		rodModel.Name = "DisplayRod_" .. tostring(i)
		scaleAnchoredModel(rodModel, 0.62)
		-- Tilt upward cleanly resting against the rack crossbeam!
		local rodCF = anchorCF * CFrame.new(slotXs[i], 1.75, 0.28) * CFrame.Angles(math.rad(76), 0, 0)
		rodModel:PivotTo(rodCF)
		rodModel.Parent = model
	end

	return model
end

-- 9. Plot Shoreline Evolving Figurine / Trophy Pedestal (Tier 1 Anchor -> Tier 2 Lighthouse -> Tier 3 Rotating Trophy Fish!)
function HarborPropBuilder.buildPlotTrophyFigurine(anchorCF: CFrame, tier: number, trophyFishId: string?): {
	model: Model,
	spinnerModel: Model?,
	spinnerBaseCF: CFrame?,
}
	local model = Instance.new("Model")
	model.Name = "PlotTrophyFigurine"
	local tLvl = math.clamp(math.floor(tier or 1), 1, 3)

	local g = MagicaVoxelKit.createGrid(0.45)
	local pal: MagicaVoxelKit.VoxelPalette = {
		stoneDark = { color = Color3.fromRGB(84, 92, 108) },
		stoneLight = { color = Color3.fromRGB(168, 176, 192) },
		gold = { color = Color3.fromRGB(246, 198, 56), material = Enum.Material.Metal },
		wood = { color = Color3.fromRGB(142, 92, 48) },
		navy = { color = Color3.fromRGB(32, 62, 128) },
		red = { color = Color3.fromRGB(228, 62, 56) },
		white = { color = Color3.fromRGB(246, 248, 255) },
		glow = { color = Color3.fromRGB(108, 236, 255), material = Enum.Material.Neon, nightLantern = true },
		amber = { color = Color3.fromRGB(255, 224, 118), material = Enum.Material.Neon, nightLantern = true },
	}
	-- Stepped octagonal stone-and-gold pedestal plinth
	g:fillBox(-4, 1, -4, 4, 1, 4, "stoneDark", false)
	g:fillBox(-3, 2, -3, 3, 4, 3, "stoneLight", false)
	g:fillBox(-3, 5, -3, 3, 5, 3, if tLvl >= 3 then "gold" else "stoneDark", false)
	g:fillBox(-2, 6, -2, 2, 6, 2, if tLvl >= 3 then "navy" else "gold", false)

	if tLvl == 1 then
		-- Tier 1: Sculpted Brass & Timber Nautical Anchor Figurine
		g:fillBox(0, 7, 0, 0, 14, 0, "gold", false)
		g:fillBox(-2, 12, 0, 2, 12, 0, "wood", false)
		g:fillBox(-3, 7, 0, 3, 8, 0, "gold", false)
		g:set(-3, 9, 0, "gold")
		g:set(3, 9, 0, "gold")
		g:set(0, 15, 0, "amber")
	elseif tLvl == 2 then
		-- Tier 2: Miniature Striped Harbor Lighthouse Figurine
		g:fillBox(-2, 7, -2, 2, 9, 2, "white", false)
		g:fillBox(-2, 10, -2, 2, 11, 2, "red", false)
		g:fillBox(-1, 12, -1, 1, 13, 1, "white", false)
		g:fillBox(-1, 14, -1, 1, 15, 1, "amber", false)
		g:fillBox(-2, 16, -2, 2, 16, 2, "red", false)
		g:set(0, 17, 0, "gold")
	else
		-- Tier 3: Illuminated Royal Crown Pedestal (hosts rotating 3D MagicaVoxel Trophy Fish above!)
		g:setMirrored(2, 7, -2, "gold")
		g:setMirrored(2, 7, 2, "gold")
		g:fillBox(-1, 7, -1, 1, 7, 1, "glow", false)
	end

	local compiled = MagicaVoxelKit.compile(g, pal, {
		name = "TrophyPedestalVoxels",
		originCF = anchorCF,
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = if tLvl >= 3 then Color3.fromRGB(118, 236, 255) else Color3.fromRGB(255, 214, 112),
		lightOffset = Vector3.new(0, 6.2, 0),
		lightRange = 14,
		lightDayBrightness = 0.25,
		lightNightBrightness = 1.6,
		tagAsRemodel = false,
	})
	model.PrimaryPart = compiled.PrimaryPart

	local spinnerModel: Model? = nil
	local spinnerBaseCF: CFrame? = nil
	if tLvl >= 3 then
		local fishId = if type(trophyFishId) == "string" and trophyFishId ~= "" then trophyFishId else "SunburstMarlin"
		local ok, fish = pcall(BrickFishBuilder.build, fishId, "Golden")
		if ok and fish then
			fish.Name = "TrophyFishFigurine"
			scaleAnchoredModel(fish, 0.72)
			local baseCF = anchorCF * CFrame.new(0, 4.9, 0)
			fish:PivotTo(baseCF)
			fish.Parent = model
			spinnerModel = fish
			spinnerBaseCF = baseCF
		end
	end

	return {
		model = model,
		spinnerModel = spinnerModel,
		spinnerBaseCF = spinnerBaseCF,
	}
end

-- 10. Plot Boulevard Side Nautical Crate & Mini Fish Figurine Stand
function HarborPropBuilder.buildSideNauticalStand(anchorCF: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "SideNauticalStand"

	local g = MagicaVoxelKit.createGrid(0.42)
	local pal: MagicaVoxelKit.VoxelPalette = {
		woodDark = { color = Color3.fromRGB(108, 66, 36) },
		woodLight = { color = Color3.fromRGB(186, 134, 78) },
		brass = { color = Color3.fromRGB(224, 178, 62), material = Enum.Material.Metal },
		rope = { color = Color3.fromRGB(224, 198, 142) },
		teal = { color = Color3.fromRGB(52, 198, 214) },
		lantern = { color = Color3.fromRGB(255, 224, 128), material = Enum.Material.Neon, nightLantern = true },
	}
	-- Wooden shipping crate + harbor barrel + brass miniature fish figurine + dock lantern
	g:fillBox(-3, 1, -2, 1, 5, 2, "woodLight", false)
	g:fillBox(-3, 1, -2, 1, 1, 2, "woodDark", false)
	g:fillBox(-3, 5, -2, 1, 5, 2, "woodDark", false)
	-- Side barrel with brass hoops
	g:fillBox(2, 1, -1, 4, 4, 1, "woodDark", false)
	g:fillBox(2, 2, -1, 4, 2, 1, "brass", false)
	g:fillBox(2, 4, -1, 4, 4, 1, "rope", false)
	-- Miniature brass & teal fish figurine perched atop the crate
	g:fillBox(-2, 6, 0, 0, 6, 0, "brass", false)
	g:fillBox(-2, 7, 0, 0, 8, 0, "teal", false)
	g:set(-3, 7, 0, "brass")
	g:set(1, 8, 0, "brass")
	-- Warm dock lantern beside figurine
	g:set(3, 5, 0, "brass")
	g:set(3, 6, 0, "lantern")
	g:set(3, 7, 0, "brass")

	local compiled = MagicaVoxelKit.compile(g, pal, {
		name = "NauticalStandVoxels",
		originCF = anchorCF,
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = Color3.fromRGB(255, 212, 114),
		lightOffset = Vector3.new(1.2, 3.0, 0),
		lightRange = 12,
		lightDayBrightness = 0.2,
		lightNightBrightness = 1.4,
		tagAsRemodel = false,
	})
	model.PrimaryPart = compiled.PrimaryPart
	return model
end

-- 11. Harbor Shop Plaza Rod Showcase Pedestal (displays prestige rods flanking the physical Shop!)
function HarborPropBuilder.buildPlazaRodPedestal(anchorCF: CFrame, rodId: string, labelText: string?): Model
	local model = Instance.new("Model")
	model.Name = "PlazaRodPedestal_" .. rodId
	local rodInfo = RodsConfig.ById[rodId] or RodsConfig.ById.CaptainRod

	local g = MagicaVoxelKit.createGrid(0.45)
	local pal: MagicaVoxelKit.VoxelPalette = {
		marble = { color = Color3.fromRGB(234, 238, 246) },
		navy = { color = Color3.fromRGB(28, 46, 86) },
		gold = { color = Color3.fromRGB(246, 198, 56), material = Enum.Material.Metal },
		glow = { color = rodInfo.color, material = Enum.Material.Neon, nightLantern = true },
	}
	g:fillBox(-3, 1, -3, 3, 1, 3, "navy", false)
	g:fillBox(-2, 2, -2, 2, 5, 2, "marble", false)
	g:fillBox(-3, 6, -3, 3, 6, 3, "gold", false)
	g:fillBox(-2, 7, -2, 2, 7, 2, "navy", false)
	g:fillBox(-1, 7, -1, 1, 7, 1, "glow", false)

	local compiled = MagicaVoxelKit.compile(g, pal, {
		name = "PedestalBase",
		originCF = anchorCF,
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = rodInfo.color,
		lightOffset = Vector3.new(0, 4.5, 0),
		lightRange = 12,
		lightDayBrightness = 0.25,
		lightNightBrightness = 1.5,
		tagAsRemodel = false,
	})
	model.PrimaryPart = compiled.PrimaryPart

	local rodShowcase = RodModelBuilder.buildShowcaseModel(rodId, 5, true)
	rodShowcase.Name = "ShowcaseRod_" .. rodId
	scaleAnchoredModel(rodShowcase, 0.72)
	rodShowcase:PivotTo(anchorCF * CFrame.new(0, 5.4, 0) * CFrame.Angles(math.rad(65), 0, 0))
	rodShowcase.Parent = model
	CollectionService:AddTag(rodShowcase, "FusionSpinner")

	if labelText and compiled.PrimaryPart then
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(156, 30)
		bb.StudsOffset = Vector3.new(0, 9.6, 0)
		bb.MaxDistance = 32
		bb.AlwaysOnTop = false
		bb.Parent = compiled.PrimaryPart

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
		lbl.BackgroundTransparency = 0.12
		lbl.FontFace = Palette.Fonts.Heading
		lbl.Text = labelText
		lbl.TextColor3 = rodInfo.accentColor
		lbl.TextSize = 12
		lbl.Parent = bb
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = lbl
		local s = Instance.new("UIStroke")
		s.Thickness = 2
		s.Color = rodInfo.color
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = lbl
	end

	return model
end

-- 12. Fusion Station Side-Space Crystal Fish Figurine Pedestal
function HarborPropBuilder.buildFusionCrystalPedestal(anchorCF: CFrame, fishId: string, mutationId: string?): Model
	local model = Instance.new("Model")
	model.Name = "FusionCrystalPedestal_" .. fishId

	local g = MagicaVoxelKit.createGrid(0.45)
	local pal: MagicaVoxelKit.VoxelPalette = {
		slate = { color = Color3.fromRGB(48, 54, 74) },
		violet = { color = Color3.fromRGB(168, 92, 248), material = Enum.Material.Neon, nightLantern = true },
		cyan = { color = Color3.fromRGB(92, 236, 255), material = Enum.Material.Neon, nightLantern = true },
		gold = { color = Color3.fromRGB(246, 198, 56), material = Enum.Material.Metal },
	}
	g:fillBox(-3, 1, -3, 3, 1, 3, "slate", false)
	g:fillBox(-2, 2, -2, 2, 4, 2, "slate", false)
	g:setMirrored(2, 5, -2, "violet")
	g:setMirrored(2, 5, 2, "cyan")
	g:fillBox(-1, 5, -1, 1, 5, 1, "gold", false)

	local compiled = MagicaVoxelKit.compile(g, pal, {
		name = "CrystalPlinth",
		originCF = anchorCF,
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = Color3.fromRGB(168, 112, 255),
		lightOffset = Vector3.new(0, 4.2, 0),
		lightRange = 12,
		lightDayBrightness = 0.25,
		lightNightBrightness = 1.6,
		tagAsRemodel = false,
	})
	model.PrimaryPart = compiled.PrimaryPart

	local ok, fish = pcall(BrickFishBuilder.build, fishId, mutationId)
	if ok and fish then
		fish.Name = "CrystalFigurine_" .. fishId
		scaleAnchoredModel(fish, 0.72)
		fish:PivotTo(anchorCF * CFrame.new(0, 4.4, 0))
		fish.Parent = model
		CollectionService:AddTag(fish, "FusionSpinner")
	end

	return model
end

-- 13. Grand MagicaVoxel 3D Harbor Leaderboard Pavilion (3 Live SurfaceGui Boards + Top-3 Gold/Silver/Bronze Avatar Podiums + Prompt!)
function HarborPropBuilder.buildLeaderboardPavilion(anchorCF: CFrame): {
	model: Model,
	promptPart: BasePart,
	boards: { [string]: { rows: { TextLabel }, titleLabel: TextLabel } },
	podiumAnchors: { CFrame },
	podiumLabels: { TextLabel },
}
	local model = Instance.new("Model")
	model.Name = "HarborLeaderboardPavilion"

	local g = MagicaVoxelKit.createGrid(0.6)
	local pal: MagicaVoxelKit.VoxelPalette = {
		stone = { color = Color3.fromRGB(86, 94, 112) },
		woodDark = { color = Color3.fromRGB(78, 50, 30) },
		woodMid = { color = Color3.fromRGB(128, 82, 44) },
		navy = { color = Color3.fromRGB(26, 44, 84) },
		gold = { color = Color3.fromRGB(246, 198, 54), material = Enum.Material.Metal },
		lantern = { color = Color3.fromRGB(255, 224, 122), material = Enum.Material.Neon, nightLantern = true },
	}
	-- Wide stepped stone terrace + 4 timber columns + overhanging navy-and-gold harbor roof
	g:fillBox(-22, 1, -4, 22, 1, 4, "stone", false)
	g:fillBox(-20, 2, -3, 20, 2, 3, "woodDark", false)
	for _, px in ipairs({ -19, -7, 7, 19 }) do
		g:fillBox(px, 3, -1, px, 17, 0, "woodDark", false)
		g:set(px, 16, 1, "gold")
		g:set(px, 15, 1, "lantern")
	end
	-- Backing wall & overhanging roof canopy
	g:fillBox(-19, 3, -2, 19, 16, -2, "woodMid", false)
	g:fillBox(-21, 17, -4, 21, 18, 3, "navy", false)
	g:fillBox(-22, 17, 3, 22, 17, 3, "gold", false)
	g:fillBox(-18, 19, -2, 18, 19, 1, "gold", false)

	local compiled = MagicaVoxelKit.compile(g, pal, {
		name = "PavilionVoxels",
		originCF = anchorCF,
		parent = model,
		defaultCanCollide = true,
		defaultCanQuery = true,
		lightColor = Color3.fromRGB(255, 214, 118),
		lightOffset = Vector3.new(0, 10.5, 2.5),
		lightRange = 28,
		lightDayBrightness = 0.35,
		lightNightBrightness = 2.0,
		tagAsRemodel = false,
	})

	-- Invisible collision-free center anchor for prompt & PrimaryPart
	local centerBase = makePart({
		name = "PavilionAnchor",
		size = Vector3.new(4, 1, 4),
		cf = anchorCF * CFrame.new(0, 1.2, 2.2),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		canCollide = false,
		parent = model,
	})
	model.PrimaryPart = centerBase

	local boardSpecs = {
		{ key = "TotalEarned", title = "💰 RICHEST HARBORS", accent = Color3.fromRGB(72, 224, 128), x = -7.8 },
		{ key = "TotalCatches", title = "🐟 MASTER ANGLERS", accent = Color3.fromRGB(72, 198, 255), x = 0.0 },
		{ key = "Level", title = "⭐ TOP CAPTAINS", accent = Color3.fromRGB(255, 206, 56), x = 7.8 },
	}
	local boards: { [string]: { rows: { TextLabel }, titleLabel: TextLabel } } = {}

	for _, spec in ipairs(boardSpecs) do
		local screen = makePart({
			name = "Board_" .. spec.key,
			size = Vector3.new(6.8, 7.6, 0.3),
			cf = anchorCF * CFrame.new(spec.x, 5.8, -0.85),
			color = Color3.fromRGB(18, 22, 32),
			mat = Enum.Material.SmoothPlastic,
			parent = model,
		})

		local sg = Instance.new("SurfaceGui")
		sg.Name = "LeaderboardSurface"
		sg.Face = Enum.NormalId.Back -- Faces +Z toward the Boulevard!
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 42
		sg.LightInfluence = 0.15
		sg.Parent = screen

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local header = Instance.new("Frame")
		header.Size = UDim2.new(1, 0, 0, 44)
		header.BackgroundColor3 = spec.accent
		header.BorderSizePixel = 0
		header.Parent = bg

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Name = "Title"
		titleLbl.Size = UDim2.new(1, -12, 1, 0)
		titleLbl.Position = UDim2.new(0, 6, 0, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.FontFace = Palette.Fonts.Banner
		titleLbl.Text = spec.title
		titleLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		titleLbl.TextScaled = true
		titleLbl.Parent = header
		local ts = Instance.new("UIStroke")
		ts.Thickness = 2
		ts.Color = Color3.fromRGB(12, 16, 24)
		ts.Parent = titleLbl

		local rows: { TextLabel } = {}
		for r = 1, 10 do
			local rowLbl = Instance.new("TextLabel")
			rowLbl.Name = "Row_" .. tostring(r)
			rowLbl.Size = UDim2.new(1, -14, 0, 25)
			rowLbl.Position = UDim2.new(0, 7, 0, 48 + (r - 1) * 26)
			rowLbl.BackgroundColor3 = if r == 1
				then Color3.fromRGB(72, 58, 22)
				elseif r == 2 then Color3.fromRGB(54, 58, 68)
				elseif r == 3 then Color3.fromRGB(64, 44, 30)
				elseif r % 2 == 0 then Color3.fromRGB(26, 32, 46)
				else Color3.fromRGB(22, 27, 38)
			rowLbl.BackgroundTransparency = 0.08
			rowLbl.BorderSizePixel = 0
			rowLbl.FontFace = Palette.Fonts.Heading
			rowLbl.TextXAlignment = Enum.TextXAlignment.Left
			rowLbl.TextColor3 = if r == 1
				then Color3.fromRGB(255, 224, 92)
				elseif r == 2 then Color3.fromRGB(226, 234, 248)
				elseif r == 3 then Color3.fromRGB(246, 174, 112)
				else Color3.fromRGB(220, 228, 240)
			rowLbl.TextSize = 15
			rowLbl.TextTruncate = Enum.TextTruncate.AtEnd
			rowLbl.Text = string.format(" #%d  ---", r)
			rowLbl.Parent = bg
			local rc = Instance.new("UICorner")
			rc.CornerRadius = UDim.new(0, 5)
			rc.Parent = rowLbl
			table.insert(rows, rowLbl)
		end

		boards[spec.key] = {
			rows = rows,
			titleLabel = titleLbl,
		}
	end

	-- Top-3 Gold / Silver / Bronze MagicaVoxel Avatar Podiums on a dedicated East Victory Stage (unobstructed boards!)
	local stageCF = anchorCF * CFrame.new(19.6, 0, 2.0) * CFrame.Angles(0, math.rad(-14), 0)
	local stageHeight = 0.45
	makePart({
		name = "VictoryStageBase",
		size = Vector3.new(13.0, stageHeight, 5.2),
		cf = stageCF * CFrame.new(0, stageHeight * 0.5, 0),
		color = Color3.fromRGB(78, 86, 104),
		mat = Enum.Material.SmoothPlastic,
		canCollide = true,
		parent = model,
	})
	makePart({
		name = "VictoryStageTrim",
		size = Vector3.new(13.3, 0.14, 5.5),
		cf = stageCF * CFrame.new(0, stageHeight - 0.05, 0),
		color = Color3.fromRGB(246, 198, 54),
		mat = Enum.Material.Metal,
		canCollide = false,
		parent = model,
	})
	-- Victory Stage Front Header Plaque ("🏆 RICHEST HARBORS — TOP 3")
	local stageSign = makePart({
		name = "VictoryStageHeader",
		size = Vector3.new(7.4, 0.72, 0.18),
		cf = stageCF * CFrame.new(0, 0.24, 2.74),
		color = Color3.fromRGB(20, 24, 34),
		mat = Enum.Material.SmoothPlastic,
		parent = model,
	})
	local ssg = Instance.new("SurfaceGui")
	ssg.Name = "StageHeaderGui"
	ssg.Face = Enum.NormalId.Back
	ssg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	ssg.PixelsPerStud = 64
	ssg.LightInfluence = 0.15
	ssg.Parent = stageSign
	local sBg = Instance.new("Frame")
	sBg.Size = UDim2.fromScale(1, 1)
	sBg.BackgroundColor3 = Color3.fromRGB(22, 27, 38)
	sBg.BorderSizePixel = 0
	sBg.Parent = ssg
	local sStroke = Instance.new("UIStroke")
	sStroke.Thickness = 3
	sStroke.Color = Color3.fromRGB(246, 198, 54)
	sStroke.Parent = sBg
	local sLbl = Instance.new("TextLabel")
	sLbl.Size = UDim2.new(1, -10, 1, -4)
	sLbl.Position = UDim2.new(0, 5, 0, 2)
	sLbl.BackgroundTransparency = 1
	sLbl.FontFace = Palette.Fonts.Banner
	sLbl.Text = "🏆 RICHEST HARBORS — TOP 3"
	sLbl.TextColor3 = Color3.fromRGB(255, 224, 92)
	sLbl.TextScaled = true
	sLbl.Parent = sBg

	local podiumDefs = {
		{ rank = 1, x = 0.0, z = 0.0, h = 2.25, topCol = Color3.fromRGB(246, 198, 52), baseCol = Color3.fromRGB(168, 128, 34), badge = "🥇 #1" },
		{ rank = 2, x = -4.0, z = 0.0, h = 1.65, topCol = Color3.fromRGB(204, 214, 228), baseCol = Color3.fromRGB(118, 128, 146), badge = "🥈 #2" },
		{ rank = 3, x = 4.0, z = 0.0, h = 1.25, topCol = Color3.fromRGB(214, 142, 78), baseCol = Color3.fromRGB(132, 82, 46), badge = "🥉 #3" },
	}
	local podiumAnchors: { CFrame } = {}
	local podiumLabels: { TextLabel } = {}

	for _, pd in ipairs(podiumDefs) do
		local pedBase = makePart({
			name = "PodiumBase_" .. tostring(pd.rank),
			size = Vector3.new(3.3, pd.h, 3.1),
			cf = stageCF * CFrame.new(pd.x, stageHeight + pd.h * 0.5, pd.z),
			color = pd.baseCol,
			mat = Enum.Material.SmoothPlastic,
			canCollide = true,
			parent = model,
		})
		local pedCap = makePart({
			name = "PodiumCap_" .. tostring(pd.rank),
			size = Vector3.new(3.6, 0.32, 3.4),
			cf = stageCF * CFrame.new(pd.x, stageHeight + pd.h + 0.16, pd.z),
			color = pd.topCol,
			mat = Enum.Material.Metal,
			canCollide = false,
			parent = model,
		})

		-- Crisp front Brass Stat Plaque ("🥇 Name • $125.4K") facing +Z toward Boulevard
		local plaque = makePart({
			name = "PodiumPlaque_" .. tostring(pd.rank),
			size = Vector3.new(3.0, 0.98, 0.14),
			cf = stageCF * CFrame.new(pd.x, stageHeight + math.max(0.65, pd.h * 0.50), pd.z + 1.58),
			color = Color3.fromRGB(24, 28, 40),
			mat = Enum.Material.SmoothPlastic,
			parent = model,
		})
		local psg = Instance.new("SurfaceGui")
		psg.Name = "PlaqueGui"
		psg.Face = Enum.NormalId.Back
		psg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		psg.PixelsPerStud = 60
		psg.LightInfluence = 0.15
		psg.Parent = plaque

		local pBg = Instance.new("Frame")
		pBg.Size = UDim2.fromScale(1, 1)
		pBg.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
		pBg.BorderSizePixel = 0
		pBg.Parent = psg
		local pStroke = Instance.new("UIStroke")
		pStroke.Thickness = 4
		pStroke.Color = pd.topCol
		pStroke.Parent = pBg

		local pLbl = Instance.new("TextLabel")
		pLbl.Name = "PlaqueText"
		pLbl.Size = UDim2.new(1, -10, 1, -6)
		pLbl.Position = UDim2.new(0, 5, 0, 3)
		pLbl.BackgroundTransparency = 1
		pLbl.FontFace = Palette.Fonts.Banner
		pLbl.Text = pd.badge .. "\n---"
		pLbl.TextColor3 = pd.topCol
		pLbl.TextScaled = true
		pLbl.TextWrapped = true
		pLbl.Parent = pBg

		-- Standing CFrame atop the podium facing +Z (toward Boulevard)
		podiumAnchors[pd.rank] = stageCF * CFrame.new(pd.x, stageHeight + pd.h + 0.32, pd.z) * CFrame.Angles(0, math.pi, 0)
		podiumLabels[pd.rank] = pLbl

		-- Subtle rotating Golden Crown Halo + rising golden sparkles on #1 Podium!
		if pd.rank == 1 then
			local spark = Instance.new("ParticleEmitter")
			spark.Name = "ChampionSparkles"
			spark.Color = ColorSequence.new(Color3.fromRGB(255, 228, 92), Color3.fromRGB(255, 255, 210))
			spark.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.22),
				NumberSequenceKeypoint.new(0.7, 0.16),
				NumberSequenceKeypoint.new(1, 0),
			})
			spark.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			})
			spark.Lifetime = NumberRange.new(1.2, 2.0)
			spark.Rate = 7
			spark.Speed = NumberRange.new(1.2, 2.2)
			spark.EmissionDirection = Enum.NormalId.Top
			spark.LightEmission = 0.7
			spark.Parent = pedCap

			local haloModel = Instance.new("Model")
			haloModel.Name = "PodiumCrownHalo"
			local haloCenter = makePart({
				name = "HaloCore",
				size = Vector3.new(0.3, 0.3, 0.3),
				cf = stageCF * CFrame.new(pd.x, stageHeight + pd.h + 6.5, pd.z),
				color = pd.topCol,
				transparency = 1,
				parent = haloModel,
			})
			haloModel.PrimaryPart = haloCenter
			for b = 0, 5 do
				local a = math.rad(b * 60)
				makePart({
					name = "CrownGem_" .. tostring(b + 1),
					size = Vector3.new(0.45, 0.36, 0.24),
					cf = haloCenter.CFrame * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 1.35),
					color = if b % 2 == 0 then Color3.fromRGB(255, 224, 82) else Color3.fromRGB(118, 242, 255),
					mat = Enum.Material.Neon,
					parent = haloModel,
				})
			end
			haloModel.Parent = model
			CollectionService:AddTag(haloModel, "FusionSpinner")
		end
		local _ = pedBase
	end

	return {
		model = model,
		promptPart = centerBase,
		boards = boards,
		podiumAnchors = podiumAnchors,
		podiumLabels = podiumLabels,
	}
end

-- 14. Flush Matte MagicaVoxel Harbor Station Teleport Pad (0 Studs, non-blocking walk-over ring + interactive prompt anchor!)
function HarborPropBuilder.buildTeleportPad(anchorCF: CFrame, accentColor: Color3, labelText: string): {
	model: Model,
	promptPart: BasePart,
}
	local model = Instance.new("Model")
	model.Name = "HarborTeleportPad_" .. labelText:gsub("%s+", "")

	-- Outer stone-and-brass flat ring (flush with ground so players walk effortlessly over it!)
	local outer = makePart({
		name = "PadStoneRing",
		size = Vector3.new(0.24, 6.8, 6.8),
		cf = anchorCF * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color = Color3.fromRGB(64, 72, 92),
		mat = Enum.Material.SmoothPlastic,
		shape = Enum.PartType.Cylinder,
		canCollide = false,
		parent = model,
	})
	model.PrimaryPart = outer

	makePart({
		name = "PadBrassRim",
		size = Vector3.new(0.28, 5.7, 5.7),
		cf = anchorCF * CFrame.new(0, 0.14, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color = Color3.fromRGB(232, 186, 62),
		mat = Enum.Material.Metal,
		shape = Enum.PartType.Cylinder,
		canCollide = false,
		parent = model,
	})

	local glowRing = makePart({
		name = "PadNeonCore",
		size = Vector3.new(0.30, 4.6, 4.6),
		cf = anchorCF * CFrame.new(0, 0.16, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color = accentColor,
		mat = Enum.Material.Neon,
		shape = Enum.PartType.Cylinder,
		transparency = 0.25,
		canCollide = false,
		parent = model,
	})
	CollectionService:AddTag(glowRing, "NightLantern")
	glowRing:SetAttribute("DayColor", accentColor)

	makePart({
		name = "PadInnerDeck",
		size = Vector3.new(0.32, 3.4, 3.4),
		cf = anchorCF * CFrame.new(0, 0.17, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color = Color3.fromRGB(26, 32, 46),
		mat = Enum.Material.SmoothPlastic,
		shape = Enum.PartType.Cylinder,
		canCollide = false,
		parent = model,
	})

	-- Soft upward waypoint sparkles
	local sp = Instance.new("ParticleEmitter")
	sp.Name = "TeleportPadSparkles"
	sp.Color = ColorSequence.new(accentColor, Color3.fromRGB(255, 255, 255))
	sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
	sp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	sp.Lifetime = NumberRange.new(0.8, 1.4)
	sp.Rate = 5
	sp.Speed = NumberRange.new(1.2, 2.4)
	sp.EmissionDirection = Enum.NormalId.Right -- Cylinder's +X axis points upward when rotated 90 deg on Z!
	sp.LightEmission = 0.85
	sp.Parent = glowRing

	-- Close-range floating station waypoint tag (max 24 studs per design.md!)
	local bb = Instance.new("BillboardGui")
	bb.Name = "TeleportPadSign"
	bb.Size = UDim2.fromOffset(150, 28)
	bb.StudsOffset = Vector3.new(0, 4.2, 0)
	bb.MaxDistance = 24
	bb.AlwaysOnTop = false
	bb.Parent = outer

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
	lbl.BackgroundTransparency = 0.16
	lbl.FontFace = Palette.Fonts.Heading
	lbl.Text = "🧭 " .. labelText
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextSize = 12
	lbl.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = lbl
	local s = Instance.new("UIStroke")
	s.Thickness = 2
	s.Color = accentColor
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = lbl

	return {
		model = model,
		promptPart = outer,
	}
end

-- 15. Decorative Coastal Harbor Supply Crate & Barrel Cluster (replaces retired Fusion Station spot cleanly, zero prompts!)
function HarborPropBuilder.buildPlazaCoastalPropCluster(anchorCF: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "PlazaCoastalSupplyCluster"

	local C_WOOD = Color3.fromRGB(168, 114, 62)
	local C_WOOD_DARK = Color3.fromRGB(118, 72, 36)
	local C_IRON = Color3.fromRGB(52, 60, 74)
	local C_ROPE = Color3.fromRGB(234, 218, 184)
	local C_BRASS = Color3.fromRGB(236, 188, 62)
	local C_LANTERN = Color3.fromRGB(255, 224, 120)

	-- Low wooden harbor crate
	local crate = makePart({
		name = "SupplyCrate_Base",
		size = Vector3.new(3.2, 2.4, 3.2),
		cf = anchorCF * CFrame.new(-1.6, 1.2, 0.4) * CFrame.Angles(0, math.rad(14), 0),
		color = C_WOOD,
		parent = model,
	})
	model.PrimaryPart = crate
	makePart({
		name = "SupplyCrate_TrimTop",
		size = Vector3.new(3.38, 0.24, 3.38),
		cf = crate.CFrame * CFrame.new(0, 1.12, 0),
		color = C_WOOD_DARK,
		parent = model,
	})
	makePart({
		name = "SupplyCrate_TrimBot",
		size = Vector3.new(3.38, 0.24, 3.38),
		cf = crate.CFrame * CFrame.new(0, -1.08, 0),
		color = C_WOOD_DARK,
		parent = model,
	})

	-- Stacked smaller bait box
	local smallCrate = makePart({
		name = "SupplyCrate_Top",
		size = Vector3.new(2.0, 1.5, 2.0),
		cf = crate.CFrame * CFrame.new(0.2, 1.98, -0.15) * CFrame.Angles(0, math.rad(-22), 0),
		color = Color3.fromRGB(192, 138, 82),
		parent = model,
	})
	makePart({
		name = "SupplyCrate_TopLid",
		size = Vector3.new(2.14, 0.18, 2.14),
		cf = smallCrate.CFrame * CFrame.new(0, 0.72, 0),
		color = C_WOOD_DARK,
		parent = model,
	})

	-- Two iron-banded coastal harbor barrels
	local barrelSpecs = {
		{ pos = Vector3.new(1.5, 1.35, -0.4), h = 2.7, d = 2.15 },
		{ pos = Vector3.new(0.5, 1.15, 1.7), h = 2.3, d = 1.9 },
	}
	for idx, bs in ipairs(barrelSpecs) do
		local barrel = makePart({
			name = "HarborBarrel_" .. tostring(idx),
			size = Vector3.new(bs.h, bs.d, bs.d),
			cf = anchorCF * CFrame.new(bs.pos) * CFrame.Angles(0, 0, math.rad(90)),
			color = C_WOOD_DARK,
			shape = Enum.PartType.Cylinder,
			parent = model,
		})
		for _, bandY in ipairs({ -bs.h * 0.28, bs.h * 0.28 }) do
			makePart({
				name = "BarrelBand_" .. tostring(idx),
				size = Vector3.new(0.16, bs.d + 0.08, bs.d + 0.08),
				cf = barrel.CFrame * CFrame.new(bandY, 0, 0),
				color = C_IRON,
				mat = Enum.Material.Metal,
				shape = Enum.PartType.Cylinder,
				parent = model,
			})
		end
	end

	-- Coiled harbor mooring rope next to the barrels
	for ring = 1, 3 do
		makePart({
			name = "RopeCoil_" .. tostring(ring),
			size = Vector3.new(0.22, 1.85 - ring * 0.22, 1.85 - ring * 0.22),
			cf = anchorCF * CFrame.new(1.9, 0.11 + (ring - 1) * 0.20, 1.55) * CFrame.Angles(0, 0, math.rad(90)),
			color = C_ROPE,
			shape = Enum.PartType.Cylinder,
			parent = model,
		})
	end

	-- Warm Harbor Lantern Post framing the coastal corner
	makePart({
		name = "CoastalPost",
		size = Vector3.new(0.52, 6.2, 0.52),
		cf = anchorCF * CFrame.new(-3.4, 3.1, -1.6),
		color = C_WOOD_DARK,
		parent = model,
	})
	makePart({
		name = "CoastalPostArm",
		size = Vector3.new(1.6, 0.26, 0.26),
		cf = anchorCF * CFrame.new(-2.7, 5.85, -1.6),
		color = C_IRON,
		mat = Enum.Material.Metal,
		parent = model,
	})
	makePart({
		name = "CoastalLanternCap",
		size = Vector3.new(0.74, 0.18, 0.74),
		cf = anchorCF * CFrame.new(-2.0, 5.55, -1.6),
		color = C_BRASS,
		mat = Enum.Material.Metal,
		parent = model,
	})
	makePart({
		name = "CoastalLanternGlow",
		size = Vector3.new(0.54, 0.72, 0.54),
		cf = anchorCF * CFrame.new(-2.0, 5.10, -1.6),
		color = C_LANTERN,
		mat = Enum.Material.Neon,
		parent = model,
	})

	return model
end

-- 15. Purchasable 4-Tier MagicaVoxel Harbor Storage Chest (Lv.0 Unowned Pad -> Lv.1..4 Vaults!)
-- Zero Studs, matte SmoothPlastic + Metal + Neon accents, articulated rear-hinged LidPivot for delivery pop VFX!
function HarborPropBuilder.buildStorageChest(anchorCF: CFrame, level: number?): {
	model: Model,
	lidPivot: Model?,
	lidBaseCF: CFrame?,
	promptPart: BasePart,
	billboard: BillboardGui,
	billboardLabel: TextLabel,
	fillGlow: BasePart?,
}
	local lvl = math.clamp(math.floor(tonumber(level) or 0), 0, #HarborConfig.Chest.levels)
	local model = Instance.new("Model")
	model.Name = "PlotStorageChest_Lv" .. tostring(lvl)

	local C_OAK_LIGHT = Color3.fromRGB(178, 122, 68)
	local C_OAK_MID = Color3.fromRGB(142, 90, 44)
	local C_OAK_DARK = Color3.fromRGB(96, 58, 28)
	local C_MAHOGANY = Color3.fromRGB(116, 44, 38)
	local C_SLATE_BLUE = Color3.fromRGB(36, 56, 78)
	local C_ABYSS_TEAL = Color3.fromRGB(18, 48, 66)
	local C_IRON = Color3.fromRGB(64, 72, 86)
	local C_STEEL = Color3.fromRGB(142, 156, 174)
	local C_BRASS = Color3.fromRGB(238, 194, 64)
	local C_GOLD = Color3.fromRGB(255, 212, 68)
	local C_CYAN_NEON = Color3.fromRGB(72, 238, 255)
	local C_EMERALD = Color3.fromRGB(62, 232, 138)
	local C_ROPE = Color3.fromRGB(204, 178, 124)

	-- Slatted timber foundation pallet (always grounded flush at anchorCF Y)
	local padW = if lvl >= 4 then 6.2 elseif lvl == 3 then 5.8 elseif lvl == 2 then 5.4 else 5.0
	local padD = if lvl >= 4 then 4.4 elseif lvl == 3 then 4.2 elseif lvl == 2 then 4.0 else 3.8
	local basePad = makePart({
		name = "ChestPalletBase",
		size = Vector3.new(padW, 0.24, padD),
		cf = anchorCF * CFrame.new(0, 0.12, 0),
		color = if lvl >= 4 then C_ABYSS_TEAL else C_OAK_DARK,
		canCollide = true,
		parent = model,
	})
	model.PrimaryPart = basePad

	for i = -2, 2 do
		local slatZ = i * (padD * 0.18)
		makePart({
			name = "PalletSlat_" .. tostring(i + 3),
			size = Vector3.new(padW - 0.24, 0.10, 0.44),
			cf = anchorCF * CFrame.new(0, 0.27, slatZ),
			color = if lvl >= 4 then C_SLATE_BLUE else C_OAK_MID,
			parent = model,
		})
	end

	local lidPivot: Model? = nil
	local lidBaseCF: CFrame? = nil
	local fillGlow: BasePart? = nil
	local signOffsetY = 3.2

	if lvl == 0 then
		-- Lv.0 Unowned Blueprint Storage Pad: four corner mooring pegs + subtle glowing cyan wireframe outline!
		local halfW = (padW - 0.8) * 0.5
		local halfD = (padD - 0.8) * 0.5
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				makePart({
					name = "CornerPeg",
					size = Vector3.new(0.36, 0.85, 0.36),
					cf = anchorCF * CFrame.new(sx * halfW, 0.62, sz * halfD),
					color = C_OAK_LIGHT,
					parent = model,
				})
				makePart({
					name = "PegCap",
					size = Vector3.new(0.44, 0.18, 0.44),
					cf = anchorCF * CFrame.new(sx * halfW, 1.08, sz * halfD),
					color = C_BRASS,
					mat = Enum.Material.Metal,
					parent = model,
				})
			end
		end
		-- Translucent cyan blueprint ghost silhouette hinting where the Storage Chest will appear (lifted cleanly above PalletSlat top)
		makePart({
			name = "BlueprintGhost",
			size = Vector3.new(3.6, 1.85, 2.4),
			cf = anchorCF * CFrame.new(0, 1.30, 0),
			color = C_CYAN_NEON,
			mat = Enum.Material.Neon,
			transparency = 0.78,
			parent = model,
		})
		signOffsetY = 3.0
	else
		-- Tier-scaled chest dimensions & palettes
		local bodyW = if lvl == 4 then 4.9 elseif lvl == 3 then 4.5 elseif lvl == 2 then 4.2 else 3.8
		local bodyH = if lvl == 4 then 2.25 elseif lvl == 3 then 2.05 elseif lvl == 2 then 1.85 else 1.65
		local bodyD = if lvl == 4 then 3.05 elseif lvl == 3 then 2.85 elseif lvl == 2 then 2.65 else 2.45

		local bodyCol = if lvl == 4 then C_ABYSS_TEAL elseif lvl == 3 then C_MAHOGANY elseif lvl == 2 then C_SLATE_BLUE else C_OAK_LIGHT
		local trimCol = if lvl >= 3 then C_GOLD elseif lvl == 2 then C_STEEL else C_IRON
		local trimMat = Enum.Material.Metal
		local floorY = 0.32

		-- Solid chest body collider + carved plank bands
		makePart({
			name = "ChestBody",
			size = Vector3.new(bodyW, bodyH, bodyD),
			cf = anchorCF * CFrame.new(0, floorY + bodyH * 0.5, 0),
			color = bodyCol,
			canCollide = true,
			parent = model,
		})

		-- Subtle horizontal seam molding + proud vertical metal reinforcement bands (stepped >= 0.04 studs apart to guarantee 0 Z-fighting!)
		makePart({
			name = "ChestBaseRim",
			size = Vector3.new(bodyW + 0.14, 0.22, bodyD + 0.14),
			cf = anchorCF * CFrame.new(0, floorY + 0.12, 0),
			color = trimCol,
			mat = trimMat,
			parent = model,
		})
		makePart({
			name = "ChestTopRim",
			size = Vector3.new(bodyW + 0.14, 0.18, bodyD + 0.14),
			cf = anchorCF * CFrame.new(0, floorY + bodyH - 0.09, 0),
			color = trimCol,
			mat = trimMat,
			parent = model,
		})

		local bandXs = if lvl >= 3 then { -bodyW * 0.42, -bodyW * 0.18, bodyW * 0.18, bodyW * 0.42 } else { -bodyW * 0.36, bodyW * 0.36 }
		for idx, bx in ipairs(bandXs) do
			makePart({
				name = "ChestStrap_" .. tostring(idx),
				size = Vector3.new(0.28, bodyH - 0.02, bodyD + 0.22),
				cf = anchorCF * CFrame.new(bx, floorY + bodyH * 0.5, 0),
				color = trimCol,
				mat = trimMat,
				parent = model,
			})
		end

		-- Front lock plate + clasp + optional gem core (cleanly proud of ChestStrap on +Z)
		makePart({
			name = "LockPlate",
			size = Vector3.new(0.76, 0.88, 0.16),
			cf = anchorCF * CFrame.new(0, floorY + bodyH * 0.68, bodyD * 0.5 + 0.14),
			color = if lvl >= 2 then C_GOLD else C_BRASS,
			mat = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "LockGem",
			size = Vector3.new(0.32, 0.36, 0.12),
			cf = anchorCF * CFrame.new(0, floorY + bodyH * 0.68, bodyD * 0.5 + 0.24),
			color = if lvl == 4 then C_CYAN_NEON elseif lvl == 3 then C_EMERALD else C_OAK_DARK,
			mat = if lvl >= 3 then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			parent = model,
		})

		-- Side carry handles (Lv.2+)
		if lvl >= 2 then
			for _, side in ipairs({ -1, 1 }) do
				makePart({
					name = "SideHandle",
					size = Vector3.new(0.22, 0.26, 0.92),
					cf = anchorCF * CFrame.new(side * (bodyW * 0.5 + 0.12), floorY + bodyH * 0.58, 0),
					color = trimCol,
					mat = trimMat,
					parent = model,
				})
			end
		end

		-- Internal glow seam (tucked cleanly between ChestBody top and LidBase bottom!)
		fillGlow = makePart({
			name = "ChestFillGlow",
			size = Vector3.new(bodyW - 0.34, 0.06, bodyD - 0.34),
			cf = anchorCF * CFrame.new(0, floorY + bodyH + 0.03, 0),
			color = if lvl == 4 then C_CYAN_NEON else Color3.fromRGB(255, 224, 118),
			mat = Enum.Material.Neon,
			transparency = 0.85,
			parent = model,
		})

		-- Articulated Rear-Hinged MagicaVoxel Lid (pivots cleanly above ChestTopRim with zero Z-fighting or swing clipping!)
		local lidM = Instance.new("Model")
		lidM.Name = "LidPivot"
		lidM.Parent = model
		local hingeCF = anchorCF * CFrame.new(0, floorY + bodyH + 0.06, -bodyD * 0.5 - 0.06)
		local hingePart = makePart({
			name = "HingeBar",
			size = Vector3.new(bodyW - 0.40, 0.18, 0.16),
			cf = hingeCF * CFrame.new(0, 0.02, -0.10),
			color = trimCol,
			mat = trimMat,
			parent = lidM,
		})
		lidM.PrimaryPart = hingePart

		local lidH = if lvl >= 3 then 0.62 else 0.46
		local lidCenterZ = bodyD * 0.5 + 0.06
		makePart({
			name = "LidBase",
			size = Vector3.new(bodyW + 0.12, lidH, bodyD + 0.12),
			cf = hingeCF * CFrame.new(0, lidH * 0.5, lidCenterZ),
			color = bodyCol,
			parent = lidM,
		})
		-- Arched stepped crown layers on top of the lid (stacked flush with zero overlap!)
		makePart({
			name = "LidCrown1",
			size = Vector3.new(bodyW - 0.16, 0.34, bodyD * 0.72),
			cf = hingeCF * CFrame.new(0, lidH + 0.17, lidCenterZ),
			color = if lvl == 1 then C_OAK_MID else bodyCol,
			parent = lidM,
		})
		if lvl >= 3 then
			makePart({
				name = "LidCrown2",
				size = Vector3.new(bodyW - 0.64, 0.24, bodyD * 0.42),
				cf = hingeCF * CFrame.new(0, lidH + 0.46, lidCenterZ),
				color = trimCol,
				mat = trimMat,
				parent = lidM,
			})
		end
		for idx, bx in ipairs(bandXs) do
			makePart({
				name = "LidStrapLower_" .. tostring(idx),
				size = Vector3.new(0.28, lidH + 0.04, bodyD + 0.20),
				cf = hingeCF * CFrame.new(bx, lidH * 0.5 + 0.02, lidCenterZ),
				color = trimCol,
				mat = trimMat,
				parent = lidM,
			})
			makePart({
				name = "LidStrapCrown_" .. tostring(idx),
				size = Vector3.new(0.28, 0.38, bodyD * 0.72 + 0.10),
				cf = hingeCF * CFrame.new(bx, lidH + 0.19, lidCenterZ),
				color = trimCol,
				mat = trimMat,
				parent = lidM,
			})
		end
		if lvl == 4 then
			-- Floating Atlantean cyan crystal emblem on Lv.4 lid crest
			makePart({
				name = "RelicCrest",
				size = Vector3.new(0.75, 0.75, 0.75),
				cf = hingeCF * CFrame.new(0, lidH + 1.00, lidCenterZ) * CFrame.Angles(math.rad(45), math.rad(45), 0),
				color = C_CYAN_NEON,
				mat = Enum.Material.Neon,
				parent = lidM,
			})
		end

		lidPivot = lidM
		lidBaseCF = hingePart.CFrame

		-- Tier-specific coastal accents around the pallet
		if lvl == 2 then
			for ring = 1, 3 do
				makePart({
					name = "LockerRope_" .. tostring(ring),
					size = Vector3.new(0.18, 1.2 - ring * 0.16, 1.2 - ring * 0.16),
					cf = anchorCF * CFrame.new(bodyW * 0.5 + 0.42, floorY + 0.08 + (ring - 1) * 0.16, bodyD * 0.25) * CFrame.Angles(0, 0, math.rad(90)),
					color = C_ROPE,
					shape = Enum.PartType.Cylinder,
					parent = model,
				})
			end
		elseif lvl == 3 then
			-- Short brass harbor lantern post on right flank
			local lx = bodyW * 0.5 + 0.55
			makePart({
				name = "VaultLanternPost",
				size = Vector3.new(0.26, 3.6, 0.26),
				cf = anchorCF * CFrame.new(lx, floorY + 1.8, -bodyD * 0.35),
				color = C_OAK_DARK,
				parent = model,
			})
			local lg = makePart({
				name = "VaultLanternGlow",
				size = Vector3.new(0.46, 0.54, 0.46),
				cf = anchorCF * CFrame.new(lx, floorY + 3.85, -bodyD * 0.35),
				color = Color3.fromRGB(255, 224, 118),
				mat = Enum.Material.Neon,
				parent = model,
			})
			CollectionService:AddTag(lg, "NightLantern")
		elseif lvl == 4 then
			-- Twin Atlantean glowing cyan pylons framing the Abyssal Relic Vault!
			for _, side in ipairs({ -1, 1 }) do
				local px = side * (bodyW * 0.5 + 0.52)
				makePart({
					name = "RelicPylon",
					size = Vector3.new(0.44, 3.4, 0.44),
					cf = anchorCF * CFrame.new(px, floorY + 1.7, -bodyD * 0.32),
					color = C_ABYSS_TEAL,
					parent = model,
				})
				makePart({
					name = "RelicPylonCap",
					size = Vector3.new(0.56, 0.20, 0.56),
					cf = anchorCF * CFrame.new(px, floorY + 3.48, -bodyD * 0.32),
					color = C_GOLD,
					mat = Enum.Material.Metal,
					parent = model,
				})
				local orb = makePart({
					name = "RelicPylonOrb",
					size = Vector3.new(0.48, 0.48, 0.48),
					cf = anchorCF * CFrame.new(px, floorY + 3.92, -bodyD * 0.32),
					color = C_CYAN_NEON,
					mat = Enum.Material.Neon,
					parent = model,
				})
				CollectionService:AddTag(orb, "NightLantern")
			end
		end

		signOffsetY = floorY + bodyH + lidH + (if lvl >= 4 then 1.9 else 1.4)
	end

	-- Invisible interaction anchor centered above the chest pad
	local promptPart = makePart({
		name = "ChestPromptAnchor",
		size = Vector3.new(2.2, 2.2, 2.2),
		cf = anchorCF * CFrame.new(0, 1.7, 0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		parent = model,
	})

	local bb = Instance.new("BillboardGui")
	bb.Name = "ChestBillboard"
	bb.Size = UDim2.fromOffset(172, 42)
	bb.StudsOffset = Vector3.new(0, signOffsetY, 0)
	bb.MaxDistance = 38
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.Parent = basePad

	local bg = Instance.new("Frame")
	bg.Name = "Bg"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Palette.Colors.DarkPanelBg
	bg.BackgroundTransparency = 0.14
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Color = if lvl == 4 then C_CYAN_NEON elseif lvl >= 1 then Palette.Colors.HarborBrass else Palette.Colors.HeaderSky
	st.LineJoinMode = Enum.LineJoinMode.Miter
	st.Parent = bg

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = Palette.Fonts.Heading
	lbl.TextSize = 13
	lbl.TextColor3 = Color3.fromRGB(246, 248, 255)
	lbl.Text = if lvl == 0 then "📦 BUY CHEST ($2.5K)" else "📦 CHEST 0/40"
	lbl.Parent = bg

	return {
		model = model,
		lidPivot = lidPivot,
		lidBaseCF = lidBaseCF,
		promptPart = promptPart,
		billboard = bb,
		billboardLabel = lbl,
		fillGlow = fillGlow,
	}
end

-- 16. Compact MagicaVoxel Spectral Ghost Courier Skiff (~9.6 long x 4.6 wide, nose faces -Z)
-- Used for the offshore Deliver-to-Chest animation: fades in -> glides alongside boat -> pops mini-chest lid -> drifts toward Harbor & fades out!
function HarborPropBuilder.buildGhostCourierBoat(spawnCF: CFrame): {
	model: Model,
	lidPivot: Model,
	lidBaseLocalCF: CFrame,
	lanternLight: PointLight,
	mistEmitter: ParticleEmitter,
	parts: { { part: BasePart, baseTrans: number } },
}
	local model = Instance.new("Model")
	model.Name = "GhostCourierSkiff"

	local C_GHOST_HULL = Color3.fromRGB(64, 118, 148)
	local C_GHOST_DECK = Color3.fromRGB(98, 156, 184)
	local C_GHOST_TRIM = Color3.fromRGB(112, 242, 255)
	local C_GHOST_CHEST = Color3.fromRGB(132, 198, 224)
	local C_GHOST_GOLD = Color3.fromRGB(224, 246, 255)
	local C_GHOST_MAST = Color3.fromRGB(54, 92, 120)

	local partsList: { { part: BasePart, baseTrans: number } } = {}
	local function addSkiffPart(parentInst: Instance, name: string, size: Vector3, localCF: CFrame, col: Color3, mat: Enum.Material?, baseTrans: number?): Part
		local bt = baseTrans or 0.28
		local p = makePart({
			name = name,
			size = size,
			cf = spawnCF * localCF,
			color = col,
			mat = mat or Enum.Material.SmoothPlastic,
			transparency = 1.0, -- Starts fully invisible so Ghost Fade-In animation starts smoothly from 0% opacity!
			canCollide = false,
			parent = parentInst,
		})
		p.CastShadow = false
		p:SetAttribute("BaseTransparency", bt)
		table.insert(partsList, { part = p, baseTrans = bt })
		return p
	end

	-- Primary hull anchor at waterline
	local rootHull = addSkiffPart(model, "SkiffHullCore", Vector3.new(3.8, 0.85, 6.4), CFrame.new(0, 0.20, 0.2), C_GHOST_HULL, Enum.Material.SmoothPlastic, 0.28)
	model.PrimaryPart = rootHull

	-- Stepped MagicaVoxel tapered bow (-Z) & stern (+Z)
	addSkiffPart(model, "BowStep1", Vector3.new(2.8, 0.90, 1.5), CFrame.new(0, 0.30, -3.5), C_GHOST_HULL, Enum.Material.SmoothPlastic, 0.28)
	addSkiffPart(model, "BowTip", Vector3.new(1.5, 0.95, 1.2), CFrame.new(0, 0.42, -4.6), C_GHOST_HULL, Enum.Material.SmoothPlastic, 0.28)
	addSkiffPart(model, "SternTransom", Vector3.new(3.4, 0.95, 1.0), CFrame.new(0, 0.30, 3.7), C_GHOST_HULL, Enum.Material.SmoothPlastic, 0.28)

	-- Glowing spectral waterline trim strips
	addSkiffPart(model, "TrimL", Vector3.new(0.18, 0.24, 6.8), CFrame.new(-1.95, 0.58, 0.1), C_GHOST_TRIM, Enum.Material.Neon, 0.16)
	addSkiffPart(model, "TrimR", Vector3.new(0.18, 0.24, 6.8), CFrame.new( 1.95, 0.58, 0.1), C_GHOST_TRIM, Enum.Material.Neon, 0.16)
	addSkiffPart(model, "BowTrim", Vector3.new(1.7, 0.24, 0.26), CFrame.new(0, 0.82, -5.15), C_GHOST_TRIM, Enum.Material.Neon, 0.14)

	-- Deck floor & low gunwale rails
	addSkiffPart(model, "DeckFloor", Vector3.new(3.3, 0.22, 6.0), CFrame.new(0, 0.68, 0.1), C_GHOST_DECK, Enum.Material.SmoothPlastic, 0.32)
	addSkiffPart(model, "GunwaleL", Vector3.new(0.32, 0.52, 6.4), CFrame.new(-1.76, 0.94, 0.1), C_GHOST_MAST, Enum.Material.SmoothPlastic, 0.28)
	addSkiffPart(model, "GunwaleR", Vector3.new(0.32, 0.52, 6.4), CFrame.new( 1.76, 0.94, 0.1), C_GHOST_MAST, Enum.Material.SmoothPlastic, 0.28)

	-- Miniature Cargo Chest seated mid-deck with articulated lid!
	addSkiffPart(model, "MiniChestBody", Vector3.new(2.2, 1.05, 1.55), CFrame.new(0, 1.32, 0.15), C_GHOST_CHEST, Enum.Material.SmoothPlastic, 0.24)
	addSkiffPart(model, "MiniChestStrapL", Vector3.new(0.20, 1.10, 1.64), CFrame.new(-0.72, 1.32, 0.15), C_GHOST_GOLD, Enum.Material.Neon, 0.18)
	addSkiffPart(model, "MiniChestStrapR", Vector3.new(0.20, 1.10, 1.64), CFrame.new( 0.72, 1.32, 0.15), C_GHOST_GOLD, Enum.Material.Neon, 0.18)

	local lidM = Instance.new("Model")
	lidM.Name = "MiniChestLid"
	lidM.Parent = model
	local lidBaseLocalCF = CFrame.new(0, 1.86, -0.62)
	local lidHinge = addSkiffPart(lidM, "MiniLidHinge", Vector3.new(2.1, 0.14, 0.14), lidBaseLocalCF, C_GHOST_TRIM, Enum.Material.Neon, 0.20)
	lidM.PrimaryPart = lidHinge
	addSkiffPart(lidM, "MiniLidTop", Vector3.new(2.28, 0.38, 1.62), lidBaseLocalCF * CFrame.new(0, 0.18, 0.77), C_GHOST_CHEST, Enum.Material.SmoothPlastic, 0.24)
	addSkiffPart(lidM, "MiniLidCrest", Vector3.new(1.86, 0.20, 1.06), lidBaseLocalCF * CFrame.new(0, 0.44, 0.77), C_GHOST_TRIM, Enum.Material.Neon, 0.18)

	-- Bow spectral lantern post & glowing ghost lantern
	addSkiffPart(model, "BowPost", Vector3.new(0.24, 1.85, 0.24), CFrame.new(0, 1.68, -3.55), C_GHOST_MAST, Enum.Material.SmoothPlastic, 0.28)
	addSkiffPart(model, "BowCrossArm", Vector3.new(0.22, 0.20, 0.85), CFrame.new(0, 2.52, -3.92), C_GHOST_MAST, Enum.Material.SmoothPlastic, 0.28)
	local lanternOrb = addSkiffPart(model, "GhostLanternOrb", Vector3.new(0.56, 0.64, 0.56), CFrame.new(0, 2.15, -4.25), C_GHOST_TRIM, Enum.Material.Neon, 0.10)

	local lanternLight = Instance.new("PointLight")
	lanternLight.Name = "GhostLanternLight"
	lanternLight.Color = C_GHOST_TRIM
	lanternLight.Brightness = 0 -- Driven dynamically with ghost opacity!
	lanternLight.Range = 20
	lanternLight.Parent = lanternOrb

	-- Stern pennant mast + fluttering spectral courier flag + compact outboard tiller
	addSkiffPart(model, "SternMast", Vector3.new(0.24, 3.2, 0.24), CFrame.new(-1.1, 2.35, 3.1), C_GHOST_MAST, Enum.Material.SmoothPlastic, 0.28)
	addSkiffPart(model, "CourierFlag1", Vector3.new(0.12, 0.72, 1.35), CFrame.new(-1.1, 3.55, 3.82), C_GHOST_TRIM, Enum.Material.Neon, 0.20)
	addSkiffPart(model, "CourierFlag2", Vector3.new(0.10, 0.46, 0.75), CFrame.new(-1.1, 3.55, 4.78), C_GHOST_GOLD, Enum.Material.Neon, 0.24)
	addSkiffPart(model, "SternMotor", Vector3.new(0.68, 1.15, 0.62), CFrame.new(0, 0.62, 4.35), C_GHOST_MAST, Enum.Material.SmoothPlastic, 0.28)

	-- Ethereal sea-mist particle aura around the waterline
	local mist = Instance.new("ParticleEmitter")
	mist.Name = "CourierMist"
	mist.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(168, 248, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(58, 178, 224)),
	})
	mist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.5, 2.1),
		NumberSequenceKeypoint.new(1, 3.2),
	})
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.42),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	mist.Lifetime = NumberRange.new(0.9, 1.6)
	mist.Speed = NumberRange.new(1.2, 3.4)
	mist.SpreadAngle = Vector2.new(40, 40)
	mist.LightEmission = 0.75
	mist.Rate = 24
	mist.Parent = rootHull

	return {
		model = model,
		lidPivot = lidM,
		lidBaseLocalCF = lidBaseLocalCF,
		lanternLight = lanternLight,
		mistEmitter = mist,
		parts = partsList,
	}
end

return HarborPropBuilder
