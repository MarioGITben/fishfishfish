--!strict

-- Procedurally builds chunky Lego/brick-style Harbor Plot props:
-- 1. Spring Auto Rod planted in sand (matching reference photo).
-- 2. Harbor Fish Bucket with visible 3D growth (Level 1 Small Bucket -> Level 2 Striped Bait Tub -> Level 3 Golden Mega Tub).
-- 3. Market Stall visible 3D upgrades (Level 2 crates + neon trim -> Level 3 gold trim + hanging lanterns).
-- 4. Market Register Cash Pile with tiered brick stacks and $ billboard.
-- 5. Color-coded glowing radius upgrade ring (Green = affordable, Soft Yellow/Grey = saving up).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local HarborConfig = require(Shared.Config.Harbor)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local MagicaVoxelKit = require(Shared.Util.MagicaVoxelKit)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)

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
	makePart({
		name = "UpperShaftA",
		size = Vector3.new(0.20, 0.20, 2.15),
		cf = upperBaseCF * CFrame.new(0, 0, 1.02),
		color = theme.blankUpperA,
		mat = if isPrismatic then Enum.Material.Neon else Enum.Material.SmoothPlastic,
		parent = tipPivot,
	})
	makePart({
		name = "UpperShaftB",
		size = Vector3.new(0.14, 0.14, 2.15),
		cf = upperBaseCF * CFrame.new(0, 0, -1.06),
		color = theme.blankUpperB,
		mat = if isPrismatic then Enum.Material.Neon else Enum.Material.SmoothPlastic,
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
	-- Stepped line guides along upper blank (glowing inner core at Lv.4+!)
	local guideDir = if theme.guidesOnTop then 1 else -1
	for gIdx, gz in ipairs({ 0.8, -1.1 }) do
		makePart({ name = "GuideBind_" .. gIdx, size = Vector3.new(0.24, 0.24, 0.16), cf = upperBaseCF * CFrame.new(0, 0, gz), color = theme.guideBind, parent = tipPivot })
		makePart({
			name = "GuideRing_" .. gIdx,
			size = Vector3.new(0.22, 0.22, 0.08),
			cf = upperBaseCF * CFrame.new(0, guideDir * 0.24, gz),
			color = if lvl >= 4 then theme.glowColor else theme.guideFrame,
			mat = if lvl >= 4 then Enum.Material.Neon else (theme.ferruleMat or Enum.Material.Metal),
			parent = tipPivot,
		})
	end

	local tipGlow = (lvl >= 3) or (tierIdx >= 5)
	local tipPart = makePart({
		name = "RodTip",
		size = Vector3.new(0.28, 0.28, 0.28),
		cf = pivotCF * CFrame.new(0, 1.18, -4.85),
		color = if tipGlow then theme.glowColor else theme.tipColor,
		mat = if tipGlow then Enum.Material.Neon else Enum.Material.Metal,
		parent = tipPivot,
	})

	if tierIdx >= 5 or lvl >= 5 then
		local sp = Instance.new("ParticleEmitter")
		sp.Color = ColorSequence.new(theme.glowColor, theme.sparkleColorB or Color3.fromRGB(255, 250, 224))
		sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.24), NumberSequenceKeypoint.new(1, 0) })
		sp.Lifetime = NumberRange.new(0.45, 0.85)
		sp.Rate = if tierIdx >= 6 then 14 elseif lvl >= 5 then 10 else 7
		sp.Speed = NumberRange.new(1.0, 2.2)
		sp.SpreadAngle = Vector2.new(180, 180)
		sp.LightEmission = 0.85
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

-- 3. Market Stall Distinct 3D Architectural Designs per Upgrade Tier (Levels 2, 3, 4!)
-- Lv 1: Default Rustic Wood Stand (5 fish)
-- Lv 2: Coastal Ice Market (10 fish) -> chilled ice display bed, cyan neon marquee, stacked fish crates, coastal trim
-- Lv 3: Harbor Bistro Pavilion (15 fish) -> marble counter trim, double-tier teal & gold pavilion roof, glass rail, barrels & hanging lanterns
-- Lv 4: Golden Admiral Emporium (25 fish) -> royal navy & gleaming gold marble counter, golden fish trophy statue, fluted pillars, string lights & sparkles!
function HarborPropBuilder.buildMarketUpgrades(counterCFrame: CFrame, customerLevel: number): Model?
	if customerLevel <= 1 then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = "MarketUpgradeProps_Lv" .. tostring(customerLevel)

	local C_GOLD = Color3.fromRGB(255, 204, 42)
	local C_CYAN = Color3.fromRGB(68, 232, 255)
	local C_TEAL = Color3.fromRGB(28, 168, 162)
	local C_NAVY = Color3.fromRGB(26, 48, 108)
	local C_MARBLE = Color3.fromRGB(246, 248, 254)
	local C_ICE = Color3.fromRGB(186, 242, 255)
	local C_WARM = Color3.fromRGB(255, 228, 114)
	local C_CRATE = Color3.fromRGB(204, 126, 62)

	-- Chilled Ice Display Tray on top of counter (Lv 2+)
	local anchor = makePart({
		name = "IceDisplayTray",
		size = Vector3.new(13.8, 0.24, 3.8),
		cf = counterCFrame * CFrame.new(0, 1.72, 0),
		color = if customerLevel >= 4 then C_MARBLE else C_ICE,
		mat = Enum.Material.Glass,
		transparency = 0.22,
		parent = model,
	})
	model.PrimaryPart = anchor

	if customerLevel == 2 then
		-- LEVEL 2: COASTAL ICE MARKET (Cyan Neon + Stacked Crates + Coastal Trim!)
		makePart({
			name = "CyanNeonMarquee",
			size = Vector3.new(14.2, 0.55, 0.55),
			cf = counterCFrame * CFrame.new(0, 4.95, 3.3),
			color = C_CYAN,
			mat = Enum.Material.Neon,
			parent = model,
		})
		makePart({
			name = "CoastalCounterBase",
			size = Vector3.new(15.3, 0.55, 5.1),
			cf = counterCFrame * CFrame.new(0, -1.45, 0),
			color = Color3.fromRGB(42, 134, 214),
			parent = model,
		})
		makePart({
			name = "IceBoxLeft",
			size = Vector3.new(2.6, 2.0, 2.4),
			cf = counterCFrame * CFrame.new(-8.6, -0.7, 0.2),
			color = C_CRATE,
			studs = true,
			parent = model,
		})
		makePart({
			name = "IceBoxTop",
			size = Vector3.new(2.0, 1.6, 2.0),
			cf = counterCFrame * CFrame.new(-8.6, 1.1, 0.2) * CFrame.Angles(0, math.rad(16), 0),
			color = Color3.fromRGB(46, 198, 226),
			studs = true,
			parent = model,
		})
		makePart({
			name = "IceCoolerRight",
			size = Vector3.new(2.4, 2.2, 2.4),
			cf = counterCFrame * CFrame.new(8.6, -0.6, 0.3),
			color = C_MARBLE,
			parent = model,
		})
		makePart({
			name = "IceCoolerLid",
			size = Vector3.new(2.55, 0.35, 2.55),
			cf = counterCFrame * CFrame.new(8.6, 0.65, 0.3),
			color = Color3.fromRGB(42, 134, 214),
			parent = model,
		})
	elseif customerLevel == 3 then
		-- LEVEL 3: HARBOR BISTRO PAVILION (Double-Tier Teal & Gold Roof + Glass Guard + Barrels + Hanging Lanterns!)
		makePart({
			name = "MarbleCounterRim",
			size = Vector3.new(15.6, 0.42, 5.2),
			cf = counterCFrame * CFrame.new(0, 1.56, 0),
			color = C_MARBLE,
			mat = Enum.Material.Marble,
			parent = model,
		})
		makePart({
			name = "GlassSneezeGuard",
			size = Vector3.new(14.2, 1.05, 0.14),
			cf = counterCFrame * CFrame.new(0, 2.28, 2.15),
			color = C_ICE,
			mat = Enum.Material.Glass,
			transparency = 0.55,
			parent = model,
		})
		-- Upper double-tier pavilion cupola roof
		makePart({
			name = "PavilionUpperBase",
			size = Vector3.new(11.4, 1.1, 4.2),
			cf = counterCFrame * CFrame.new(0, 6.45, 0),
			color = C_TEAL,
			parent = model,
		})
		makePart({
			name = "PavilionUpperCap",
			size = Vector3.new(12.2, 0.55, 4.8),
			cf = counterCFrame * CFrame.new(0, 7.15, 0),
			color = C_GOLD,
			mat = Enum.Material.Metal,
			parent = model,
		})
		-- Side oak barrels
		for _, xOff in ipairs({ -8.7, 8.7 }) do
			makePart({
				name = "HarborBarrel_" .. tostring(xOff),
				size = Vector3.new(2.4, 2.5, 2.4),
				cf = counterCFrame * CFrame.new(xOff, -0.45, 0.2) * CFrame.Angles(0, 0, math.rad(90)),
				color = Color3.fromRGB(134, 74, 38),
				shape = Enum.PartType.Cylinder,
				parent = model,
			})
			makePart({
				name = "BarrelBand_" .. tostring(xOff),
				size = Vector3.new(0.35, 2.6, 2.6),
				cf = counterCFrame * CFrame.new(xOff, -0.45, 0.2) * CFrame.Angles(0, 0, math.rad(90)),
				color = C_GOLD,
				mat = Enum.Material.Metal,
				shape = Enum.PartType.Cylinder,
				parent = model,
			})
		end
		-- Warm hanging Bistro lanterns
		for _, xOff in ipairs({ -5.4, 0, 5.4 }) do
			makePart({
				name = "LanternCord",
				size = Vector3.new(0.16, 1.0, 0.16),
				cf = counterCFrame * CFrame.new(xOff, 4.35, 2.8),
				color = Color3.fromRGB(36, 40, 52),
				parent = model,
			})
			local lantern = makePart({
				name = "LanternGlow",
				size = Vector3.new(0.95, 1.15, 0.95),
				cf = counterCFrame * CFrame.new(xOff, 3.55, 2.8),
				color = C_WARM,
				mat = Enum.Material.Neon,
				parent = model,
			})
			if xOff == 0 then
				local light = Instance.new("PointLight")
				light.Color = C_WARM
				light.Brightness = 1.6
				light.Range = 18
				light.Parent = lantern
			end
		end
	else
		-- LEVEL 4: GOLDEN ADMIRAL EMPORIUM (Royal Marble + Gold Columns + 3D Golden Fish Trophy Statue + Festive String Lights + Sparkles!)
		makePart({
			name = "AdmiralMarbleTop",
			size = Vector3.new(16.0, 0.48, 5.4),
			cf = counterCFrame * CFrame.new(0, 1.56, 0),
			color = C_MARBLE,
			mat = Enum.Material.Marble,
			parent = model,
		})
		makePart({
			name = "AdmiralGoldTrim",
			size = Vector3.new(16.2, 0.36, 5.55),
			cf = counterCFrame * CFrame.new(0, -1.48, 0),
			color = C_GOLD,
			mat = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "AdmiralGlassRail",
			size = Vector3.new(14.6, 1.1, 0.16),
			cf = counterCFrame * CFrame.new(0, 2.3, 2.25),
			color = Color3.fromRGB(218, 248, 255),
			mat = Enum.Material.Glass,
			transparency = 0.5,
			parent = model,
		})
		-- Grand Royal Pediment & 3D Golden Fish Trophy Statue atop roof!
		makePart({
			name = "AdmiralCrownBase",
			size = Vector3.new(14.4, 0.85, 5.4),
			cf = counterCFrame * CFrame.new(0, 6.4, 0),
			color = C_NAVY,
			parent = model,
		})
		local statuePedestal = makePart({
			name = "TrophyPedestal",
			size = Vector3.new(5.2, 0.7, 2.6),
			cf = counterCFrame * CFrame.new(0, 7.15, 0),
			color = C_GOLD,
			mat = Enum.Material.Metal,
			parent = model,
		})
		-- Chunky 3D Golden Fish Statue (body + dorsal fin + tail!)
		makePart({
			name = "GoldenFishBody",
			size = Vector3.new(4.4, 1.85, 1.35),
			cf = counterCFrame * CFrame.new(-0.3, 8.55, 0),
			color = C_GOLD,
			mat = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "GoldenFishTail",
			size = Vector3.new(1.5, 2.2, 0.65),
			cf = counterCFrame * CFrame.new(2.45, 8.55, 0) * CFrame.Angles(0, 0, math.rad(14)),
			color = C_WARM,
			mat = Enum.Material.Neon,
			parent = model,
		})
		makePart({
			name = "GoldenFishFin",
			size = Vector3.new(1.8, 0.9, 0.55),
			cf = counterCFrame * CFrame.new(-0.3, 9.75, 0),
			color = C_WARM,
			mat = Enum.Material.Neon,
			parent = model,
		})
		-- Golden side display urns / trophy pedestals
		for _, xOff in ipairs({ -8.8, 8.8 }) do
			makePart({
				name = "RoyalColumnBase",
				size = Vector3.new(2.2, 3.2, 2.2),
				cf = counterCFrame * CFrame.new(xOff, -0.1, 0.2),
				color = C_NAVY,
				parent = model,
			})
			makePart({
				name = "RoyalColumnCap",
				size = Vector3.new(2.5, 0.45, 2.5),
				cf = counterCFrame * CFrame.new(xOff, 1.7, 0.2),
				color = C_GOLD,
				mat = Enum.Material.Metal,
				parent = model,
			})
			local orb = makePart({
				name = "RoyalBeaconOrb",
				size = Vector3.new(1.25, 1.25, 1.25),
				cf = counterCFrame * CFrame.new(xOff, 2.55, 0.2),
				color = C_WARM,
				mat = Enum.Material.Neon,
				shape = Enum.PartType.Ball,
				parent = model,
			})
			if xOff < 0 then
				local pl = Instance.new("PointLight")
				pl.Color = C_WARM
				pl.Brightness = 1.8
				pl.Range = 22
				pl.Parent = orb
			end
		end
		-- Festive string bulbs across front eaves
		for bx = -6, 6, 2 do
			makePart({
				name = "StringBulb_" .. tostring(bx),
				size = Vector3.new(0.45, 0.45, 0.45),
				cf = counterCFrame * CFrame.new(bx, 4.75, 3.35),
				color = if (bx % 4 == 0) then C_GOLD else C_CYAN,
				mat = Enum.Material.Neon,
				shape = Enum.PartType.Ball,
				parent = model,
			})
		end
		-- Golden Emporium Sparkle Aura
		local sp = Instance.new("ParticleEmitter")
		sp.Color = ColorSequence.new(C_GOLD, Color3.fromRGB(255, 255, 255))
		sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		sp.Lifetime = NumberRange.new(0.8, 1.5)
		sp.Rate = 10
		sp.Speed = NumberRange.new(1.5, 3.5)
		sp.SpreadAngle = Vector2.new(180, 180)
		sp.Parent = statuePedestal
	end

	return model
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

	-- Sample colorful fish bags stacked neatly on the merchant's crate
	makePart({
		name = "SampleBag1",
		size = Vector3.new(1.1, 1.3, 0.8),
		cf = anchorCF * CFrame.new(1.6, 2.6, 0.2) * CFrame.Angles(0, math.rad(15), 0),
		color = Color3.fromRGB(46, 198, 226),
		parent = model,
	})
	makePart({
		name = "SampleBag2",
		size = Vector3.new(1.0, 1.15, 0.75),
		cf = anchorCF * CFrame.new(2.8, 2.55, 0.1) * CFrame.Angles(0, math.rad(-18), 0),
		color = Color3.fromRGB(255, 196, 48),
		parent = model,
	})

	-- Small wooden "🎒 BAGS" corner signboard standing neatly on the crate!
	makePart({
		name = "BagSignPost",
		size = Vector3.new(0.28, 1.9, 0.28),
		cf = anchorCF * CFrame.new(3.2, 2.75, 0.2),
		color = Color3.fromRGB(128, 76, 36),
		parent = model,
	})
	local signBoard = makePart({
		name = "BagSignBoard",
		size = Vector3.new(2.2, 0.95, 0.22),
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
		sl.Text = "🎒 BAGS"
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
	bb.Size = UDim2.fromOffset(148, 34)
	bb.StudsOffset = Vector3.new(0, 4.4, 0)
	bb.MaxDistance = 22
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
	lbl.Text = "🎒 Need a bigger bag?"
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextSize = 12
	lbl.Parent = bg

	return {
		model = model,
		promptPart = crate,
	}
end

-- Upgradable 4-Tier 3D Glass Fish Aquarium / Water Tank for every plot's left-side showcase lawn!
-- Returns { model, level, promptPart, waterCenterCF, swimBounds, signLabel } for animated 3D swimming fish!
function HarborPropBuilder.buildAquariumTank(anchorCF: CFrame, level: number)
	local lvl = math.clamp(math.floor(level or 1), 1, 4)
	local model = Instance.new("Model")
	model.Name = "AquariumTank_Lv" .. tostring(lvl)

	-- Big, show-stopping Aquarium dimensions evolving cleanly across all 4 tiers so swimming fish look huge!
	local dims = {
		[1] = { w = 13.0, h = 6.8,  d = 7.6,  baseH = 2.2, baseCol = Color3.fromRGB(168, 110, 56),  trimCol = Color3.fromRGB(116, 72, 34),  trimMat = Enum.Material.SmoothPlastic, waterCol = Color3.fromRGB(42, 184, 218) },
		[2] = { w = 15.6, h = 8.0,  d = 8.6,  baseH = 2.4, baseCol = Color3.fromRGB(148, 160, 176), trimCol = Color3.fromRGB(42, 178, 206), trimMat = Enum.Material.SmoothPlastic, waterCol = Color3.fromRGB(32, 192, 224) },
		[3] = { w = 18.4, h = 9.4,  d = 9.6,  baseH = 2.6, baseCol = Color3.fromRGB(54, 48, 56),    trimCol = Color3.fromRGB(38, 168, 160), trimMat = Enum.Material.Marble,        waterCol = Color3.fromRGB(28, 178, 220) },
		[4] = { w = 21.4, h = 10.8, d = 10.6, baseH = 2.8, baseCol = Color3.fromRGB(26, 46, 98),    trimCol = Color3.fromRGB(238, 184, 42), trimMat = Enum.Material.Metal,         waterCol = Color3.fromRGB(32, 196, 232) },
	}
	local cfg = dims[lvl]

	-- 1. Solid Pedestal Cabinet Base
	local base = makePart({
		name = "TankBase",
		size = Vector3.new(cfg.w + 0.8, cfg.baseH, cfg.d + 0.8),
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

	-- 2. Sandy Aquarium Floor Bed + Sculpted MagicaVoxel Coral & Kelp Decor inside tank!
	local tankBottomY = cfg.baseH + 0.25
	makePart({
		name = "AquariumSand",
		size = Vector3.new(cfg.w - 0.35, 0.45, cfg.d - 0.35),
		cf = anchorCF * CFrame.new(0, tankBottomY + 0.22, 0),
		color = Color3.fromRGB(238, 214, 146),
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

	-- 3. Glowing Translucent Water Core (interior where 3D fish visibly swim!)
	local waterCenterY = tankBottomY + 0.35 + (cfg.h - 0.5) * 0.5
	local waterCenterCF = anchorCF * CFrame.new(0, waterCenterY, 0)
	local waterCore = makePart({
		name = "AquariumWater",
		size = Vector3.new(cfg.w - 0.45, cfg.h - 0.55, cfg.d - 0.45),
		cf = waterCenterCF,
		color = cfg.waterCol,
		mat = Enum.Material.Glass,
		transparency = 0.84,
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
		makePart({
			name = side[1],
			size = side[2],
			cf = anchorCF * CFrame.new(side[3]),
			color = Color3.fromRGB(196, 236, 248),
			mat = Enum.Material.Glass,
			transparency = 0.86,
			canCollide = true,
			parent = model,
		})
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
	end

	-- Sunken Treasure Chest (Lv 3+)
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
	end

	-- 6. Overhead Crisp Live Aquarium Sign
	local bb = Instance.new("BillboardGui")
	bb.Name = "AquariumSign"
	bb.Size = UDim2.fromOffset(220, 42)
	bb.StudsOffset = Vector3.new(0, topY + 2.0, 0)
	bb.MaxDistance = 44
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

	return {
		model = model,
		level = lvl,
		promptPart = base,
		waterCenterCF = waterCenterCF,
		swimBounds = Vector3.new((cfg.w - 3.2) * 0.5, (cfg.h - 2.6) * 0.5, (cfg.d - 2.8) * 0.5),
		signLabel = signLabel,
	}
end

-- Chunky 3D glowing Luck Potion bottle model for the Player Trade Stall counter pads
function HarborPropBuilder.buildPotionDisplayModel(potionId: string): Model
	local pInfo = DailyRewardsConfig.PotionById[potionId]
	local liquidColor = if pInfo then pInfo.color else Color3.fromRGB(62, 224, 134)
	local isMega = (potionId == "MegaLuckPotion")

	local model = Instance.new("Model")
	model.Name = "TradePotion_" .. tostring(potionId)

	local core = makePart({
		name = "BottleCore",
		size = Vector3.new(0.95, 1.05, 0.95),
		cf = CFrame.new(0, 0.55, 0),
		color = Color3.fromRGB(218, 242, 255),
		mat = Enum.Material.Glass,
		transparency = 0.48,
		parent = model,
	})
	model.PrimaryPart = core

	-- Glowing potion liquid inside
	local liquid = makePart({
		name = "Liquid",
		size = Vector3.new(0.76, 0.72, 0.76),
		cf = CFrame.new(0, 0.44, 0),
		color = liquidColor,
		mat = Enum.Material.Neon,
		parent = model,
	})
	-- Bottle neck + wooden cork stopper
	makePart({
		name = "BottleNeck",
		size = Vector3.new(0.42, 0.34, 0.42),
		cf = CFrame.new(0, 1.22, 0),
		color = Color3.fromRGB(218, 242, 255),
		mat = Enum.Material.Glass,
		transparency = 0.42,
		parent = model,
	})
	makePart({
		name = "BottleRim",
		size = Vector3.new(0.54, 0.12, 0.54),
		cf = CFrame.new(0, 1.38, 0),
		color = if isMega then Color3.fromRGB(255, 206, 52) else Color3.fromRGB(204, 218, 232),
		mat = if isMega then Enum.Material.Metal else Enum.Material.SmoothPlastic,
		parent = model,
	})
	makePart({
		name = "Cork",
		size = Vector3.new(0.32, 0.24, 0.32),
		cf = CFrame.new(0, 1.54, 0),
		color = Color3.fromRGB(168, 112, 62),
		parent = model,
	})

	if isMega then
		local sp = Instance.new("ParticleEmitter")
		sp.Color = ColorSequence.new(liquidColor, Color3.fromRGB(255, 250, 198))
		sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
		sp.Lifetime = NumberRange.new(0.45, 0.85)
		sp.Rate = 6
		sp.Speed = NumberRange.new(0.5, 1.2)
		sp.SpreadAngle = Vector2.new(180, 180)
		sp.LightEmission = 0.85
		sp.Parent = liquid
	end

	return model
end

-- Dedicated Royal Purple & Gold Player-to-Player Trade Stall (sits right near every plot's Fish Aquarium!)
-- Returns { model, promptPart, signLabel, signStroke, beaconParts, beaconLight, beaconParticles, displayPads }
function HarborPropBuilder.buildTradeStall(anchorCF: CFrame): {
	model: Model,
	promptPart: BasePart,
	signLabel: TextLabel,
	signStroke: UIStroke,
	beaconParts: { BasePart },
	beaconLight: PointLight,
	beaconParticles: ParticleEmitter,
	displayPads: { CFrame },
}
	local model = Instance.new("Model")
	model.Name = "PlayerTradeStall"

	local C_ROYAL_PURPLE = Color3.fromRGB(98, 52, 168)
	local C_DARK_PURPLE = Color3.fromRGB(48, 28, 86)
	local C_GOLD = Color3.fromRGB(246, 194, 48)
	local C_CREAM = Color3.fromRGB(244, 238, 224)
	local C_WOOD = Color3.fromRGB(134, 82, 44)

	-- 1. Main Counter Body + Trim Plinth (9.0 x 3.0 x 3.4 studs)
	local counter = makePart({
		name = "TradeCounter",
		size = Vector3.new(9.0, 2.8, 3.2),
		cf = anchorCF * CFrame.new(0, 1.4, 0),
		color = C_DARK_PURPLE,
		canCollide = true,
		parent = model,
	})
	counter.CanQuery = true
	model.PrimaryPart = counter

	-- Plinth skirt & tabletop slab
	makePart({
		name = "CounterBase",
		size = Vector3.new(9.4, 0.36, 3.6),
		cf = anchorCF * CFrame.new(0, 0.18, 0),
		color = C_WOOD,
		parent = model,
	})
	makePart({
		name = "CounterTop",
		size = Vector3.new(9.4, 0.34, 3.6),
		cf = anchorCF * CFrame.new(0, 2.95, 0),
		color = C_GOLD,
		mat = Enum.Material.Metal,
		canCollide = true,
		parent = model,
	})
	-- Front decorative purple inset panel + crisp physical "🤝 TRADE STALL" faceplate
	local frontSign = makePart({
		name = "FrontSignPlate",
		size = Vector3.new(6.8, 1.45, 0.18),
		cf = anchorCF * CFrame.new(0, 1.45, 1.65),
		color = Color3.fromRGB(24, 20, 42),
		parent = model,
	})
	local frontGui = Instance.new("SurfaceGui")
	frontGui.Face = Enum.NormalId.Front
	frontGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	frontGui.PixelsPerStud = 42
	frontGui.Parent = frontSign
	local frontLbl = Instance.new("TextLabel")
	frontLbl.Size = UDim2.fromScale(1, 1)
	frontLbl.BackgroundTransparency = 1
	frontLbl.FontFace = Palette.Fonts.Banner
	frontLbl.Text = "🤝 PLAYER TRADE STALL"
	frontLbl.TextColor3 = Color3.fromRGB(255, 218, 78)
	frontLbl.TextScaled = true
	frontLbl.Parent = frontGui

	-- 2. 4 Corner Support Posts + Royal Purple & Gold Striped Canopy Awning
	for _, px in ipairs({ -4.3, 4.3 }) do
		for _, pz in ipairs({ -1.4, 1.4 }) do
			makePart({
				name = "TradePost",
				size = Vector3.new(0.45, 4.6, 0.45),
				cf = anchorCF * CFrame.new(px, 5.2, pz),
				color = C_GOLD,
				mat = Enum.Material.Metal,
				parent = model,
			})
		end
	end

	-- 7 alternating purple & cream/gold awning slats tilted slightly forward toward the boulevard (+Z)
	local stripeCount = 7
	local stripeW = 9.8 / stripeCount
	for i = 0, stripeCount - 1 do
		local xOff = -4.9 + stripeW * (i + 0.5)
		local col = if (i % 2 == 0) then C_ROYAL_PURPLE else C_CREAM
		makePart({
			name = "TradeAwning_" .. tostring(i),
			size = Vector3.new(stripeW - 0.04, 0.36, 4.6),
			cf = anchorCF * CFrame.new(xOff, 7.65, 0.15) * CFrame.Angles(math.rad(10), 0, 0),
			color = col,
			parent = model,
		})
	end
	-- Gold roof fascia trim bar
	local roofTrim = makePart({
		name = "RoofTrim",
		size = Vector3.new(9.9, 0.34, 0.28),
		cf = anchorCF * CFrame.new(0, 7.22, 2.38),
		color = C_GOLD,
		mat = Enum.Material.Metal,
		parent = model,
	})

	-- 3. Twin Hanging Rarity Beacon Lanterns (glow dynamically when Rare/Legendary/Mythic/Mutated items are listed!)
	local beaconParts: { BasePart } = {}
	for _, lx in ipairs({ -3.85, 3.85 }) do
		makePart({
			name = "LanternChain",
			size = Vector3.new(0.12, 0.65, 0.12),
			cf = anchorCF * CFrame.new(lx, 6.75, 1.95),
			color = C_GOLD,
			mat = Enum.Material.Metal,
			parent = model,
		})
		local bulb = makePart({
			name = "BeaconLantern",
			size = Vector3.new(0.68, 0.78, 0.68),
			cf = anchorCF * CFrame.new(lx, 6.18, 1.95),
			color = Color3.fromRGB(168, 126, 238),
			mat = Enum.Material.Neon,
			parent = model,
		})
		table.insert(beaconParts, bulb)
	end

	local beaconLight = Instance.new("PointLight")
	beaconLight.Color = Color3.fromRGB(196, 146, 255)
	beaconLight.Brightness = 0.5
	beaconLight.Range = 14
	beaconLight.Parent = roofTrim

	local beaconParticles = Instance.new("ParticleEmitter")
	beaconParticles.Name = "RarityBeaconSparkles"
	beaconParticles.Color = ColorSequence.new(Color3.fromRGB(255, 224, 72), Color3.fromRGB(186, 124, 255))
	beaconParticles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(1, 0) })
	beaconParticles.Lifetime = NumberRange.new(0.9, 1.6)
	beaconParticles.Rate = 0 -- enabled dynamically when Legendary/Mythic/Mutated items are listed!
	beaconParticles.Speed = NumberRange.new(1.2, 2.6)
	beaconParticles.EmissionDirection = Enum.NormalId.Top
	beaconParticles.SpreadAngle = Vector2.new(35, 35)
	beaconParticles.LightEmission = 0.85
	beaconParticles.Parent = roofTrim

	-- 4. 6 Illuminated Display Pads (2 rows x 3 cols) on the CounterTop
	local displayPads: { CFrame } = {}
	for i = 1, 6 do
		local col = (i - 1) % 3
		local row = math.floor((i - 1) / 3)
		local px = -2.8 + col * 2.8
		local pz = -0.75 + row * 1.5
		local padCF = anchorCF * CFrame.new(px, 3.16, pz)
		makePart({
			name = "TradePad_" .. tostring(i),
			size = Vector3.new(1.8, 0.12, 1.15),
			cf = padCF,
			color = Color3.fromRGB(40, 32, 68),
			parent = model,
		})
		makePart({
			name = "TradePadRim_" .. tostring(i),
			size = Vector3.new(1.92, 0.06, 1.27),
			cf = padCF * CFrame.new(0, -0.02, 0),
			color = Color3.fromRGB(168, 126, 255),
			mat = Enum.Material.Neon,
			parent = model,
		})
		table.insert(displayPads, padCF * CFrame.new(0, 0.72, 0))
	end

	-- 5. Overhead Live Trade Stall Billboard (visible to ALL players walking down the Harbor Boulevard!)
	local bb = Instance.new("BillboardGui")
	bb.Name = "TradeStallSign"
	bb.Size = UDim2.fromOffset(238, 54)
	bb.StudsOffset = Vector3.new(0, 8.6, 0)
	bb.MaxDistance = 44
	bb.AlwaysOnTop = false
	bb.Parent = counter

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(24, 20, 40)
	bg.BackgroundTransparency = 0.08
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = bg
	local signStroke = Instance.new("UIStroke")
	signStroke.Thickness = 2.4
	signStroke.Color = Color3.fromRGB(168, 118, 255)
	signStroke.Parent = bg

	local signLabel = Instance.new("TextLabel")
	signLabel.Name = "TradeSignLabel"
	signLabel.Size = UDim2.new(1, -12, 1, -4)
	signLabel.Position = UDim2.new(0, 6, 0, 2)
	signLabel.BackgroundTransparency = 1
	signLabel.FontFace = Palette.Fonts.Heading
	signLabel.Text = "🤝 TRADE STALL"
	signLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	signLabel.TextSize = 12
	signLabel.TextWrapped = true
	signLabel.Parent = bg

	return {
		model = model,
		promptPart = counter,
		signLabel = signLabel,
		signStroke = signStroke,
		beaconParts = beaconParts,
		beaconLight = beaconLight,
		beaconParticles = beaconParticles,
		displayPads = displayPads,
	}
end

return HarborPropBuilder
