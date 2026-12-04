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

-- 1. Planted Spring Auto Rod facing spotCFrame.LookVector (works for both Row 1 & 180°-rotated Row 2!)
function HarborPropBuilder.buildSpringAutoRod(spotCFrame: CFrame, waterSurfaceY: number): {
	model: Model,
	tipPivot: Model,
	tipPivotRestCF: CFrame,
	tipPart: BasePart,
	bobber: Part,
	waterPos: Vector3,
}
	local model = Instance.new("Model")
	model.Name = "PlantedAutoRod"

	local C_GRIP = Color3.fromRGB(34, 38, 46)
	local C_METAL = Color3.fromRGB(168, 176, 188)
	local C_LIME = Color3.fromRGB(204, 242, 34)
	local C_REEL_RED = Color3.fromRGB(196, 52, 42)
	local C_SPRING = Color3.fromRGB(148, 156, 168)

	local baseCF = spotCFrame * CFrame.Angles(math.rad(6), 0, 0)

	local spike = makePart({
		name = "Spike",
		size = Vector3.new(0.42, 1.4, 0.42),
		cf = baseCF * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color = C_GRIP,
		shape = Enum.PartType.Cylinder,
		parent = model,
	})
	model.PrimaryPart = spike

	for _, y in ipairs({ 1.15, 1.85 }) do
		makePart({
			name = "SeatRing",
			size = Vector3.new(0.22, 0.52, 0.52),
			cf = baseCF * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)),
			color = C_METAL,
			mat = Enum.Material.Metal,
			shape = Enum.PartType.Cylinder,
			parent = model,
		})
	end

	makePart({
		name = "ReelStem",
		size = Vector3.new(0.24, 0.3, 0.9),
		cf = baseCF * CFrame.new(0, 1.5, -0.45),
		color = C_GRIP,
		parent = model,
	})
	makePart({
		name = "ReelSpool",
		size = Vector3.new(0.85, 0.85, 0.95),
		cf = baseCF * CFrame.new(0, 1.75, -0.95) * CFrame.Angles(math.rad(90), 0, 0),
		color = Color3.fromRGB(48, 52, 62),
		shape = Enum.PartType.Cylinder,
		parent = model,
	})
	makePart({
		name = "ReelLineWrap",
		size = Vector3.new(0.62, 0.62, 0.45),
		cf = baseCF * CFrame.new(0, 1.75, -1.05) * CFrame.Angles(math.rad(90), 0, 0),
		color = C_REEL_RED,
		shape = Enum.PartType.Cylinder,
		parent = model,
	})
	makePart({
		name = "ReelHandle",
		size = Vector3.new(0.32, 0.68, 0.32),
		cf = baseCF * CFrame.new(0.65, 1.45, -0.9) * CFrame.Angles(0, 0, math.rad(-20)),
		color = C_REEL_RED,
		parent = model,
	})

	makePart({
		name = "LowerShaft",
		size = Vector3.new(0.26, 2.5, 0.26),
		cf = baseCF * CFrame.new(0, 3.15, 0),
		color = C_LIME,
		parent = model,
	})
	makePart({
		name = "TriggerBrace",
		size = Vector3.new(0.12, 0.12, 2.1),
		cf = baseCF * CFrame.new(0, 4.45, -0.75) * CFrame.Angles(math.rad(42), 0, 0),
		color = C_GRIP,
		parent = model,
	})

	local pivotCF = baseCF * CFrame.new(0, 4.45, 0)
	local tipPivot = Instance.new("Model")
	tipPivot.Name = "SpringTipPivot"
	tipPivot.Parent = model

	local pivotHub = makePart({
		name = "SpringHub",
		size = Vector3.new(0.4, 0.4, 0.4),
		cf = pivotCF,
		color = C_SPRING,
		mat = Enum.Material.Metal,
		shape = Enum.PartType.Ball,
		parent = tipPivot,
	})
	tipPivot.PrimaryPart = pivotHub

	for i = 1, 3 do
		local frac = i / 3
		local angle = math.rad(-frac * 78)
		local segCF = pivotCF * CFrame.new(0, math.sin(frac * math.pi * 0.5) * 0.72, -frac * 0.65) * CFrame.Angles(angle, 0, 0)
		makePart({
			name = "SpringCoil_" .. i,
			size = Vector3.new(0.32, 0.42, 0.32),
			cf = segCF,
			color = C_SPRING,
			mat = Enum.Material.Metal,
			parent = tipPivot,
		})
	end

	makePart({
		name = "UpperShaft",
		size = Vector3.new(0.22, 0.22, 4.2),
		cf = pivotCF * CFrame.new(0, 0.88, -2.75) * CFrame.Angles(math.rad(8), 0, 0),
		color = C_LIME,
		parent = tipPivot,
	})

	local tipPart = makePart({
		name = "RodTip",
		size = Vector3.new(0.36, 0.36, 0.36),
		cf = pivotCF * CFrame.new(0, 1.18, -4.85),
		color = Palette.Colors.Highlight,
		mat = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		parent = tipPivot,
	})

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
		studs = true,
		canCollide = true,
		parent = model,
	})
	model.PrimaryPart = base

	-- Level 2+ bright stripe band & side handles
	if lvl >= 2 then
		makePart({
			name = "BucketStripe",
			size = Vector3.new(bodySize.X + 0.12, 0.85, bodySize.Z + 0.12),
			cf = padCFrame * CFrame.new(0, bodySize.Y * 0.5, 0),
			color = if lvl == 3 then Color3.fromRGB(255, 212, 48) else Color3.fromRGB(248, 250, 255),
			mat = rimMat,
			parent = model,
		})
		for _, side in ipairs({ -1, 1 }) do
			makePart({
				name = "Handle_" .. tostring(side),
				size = Vector3.new(0.45, 0.9, 1.4),
				cf = padCFrame * CFrame.new(side * (bodySize.X * 0.5 + 0.2), bodySize.Y * 0.72, 0),
				color = rimColor,
				mat = rimMat,
				parent = model,
			})
		end
	end

	local rim = makePart({
		name = "BucketRim",
		size = Vector3.new(bodySize.X + 0.5, 0.58, bodySize.Z + 0.5),
		cf = padCFrame * CFrame.new(0, bodySize.Y + 0.05, 0),
		color = rimColor,
		mat = rimMat,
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

-- 3. Market Stall Visible 3D Upgrades (Level 2 = crates + neon trim; Level 3 = gold trim + lanterns)
function HarborPropBuilder.buildMarketUpgrades(counterCFrame: CFrame, customerLevel: number): Model?
	if customerLevel <= 1 then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = "MarketUpgradeProps"

	local C_GOLD = Color3.fromRGB(255, 206, 42)
	local C_NEON = Color3.fromRGB(255, 232, 92)
	local C_CRATE = Color3.fromRGB(214, 128, 62)

	-- Level 2+: Decorative fish crates beside stall + glowing neon awning marquee bar
	local anchor = makePart({
		name = "NeonMarquee",
		size = Vector3.new(13.2, 0.55, 0.55),
		cf = counterCFrame * CFrame.new(0, 4.9, 3.1),
		color = C_NEON,
		mat = Enum.Material.Neon,
		parent = model,
	})
	model.PrimaryPart = anchor

	makePart({
		name = "DecorCrateA",
		size = Vector3.new(2.4, 2.0, 2.4),
		cf = counterCFrame * CFrame.new(-8.0, -0.7, 0.4),
		color = C_CRATE,
		studs = true,
		parent = model,
	})
	makePart({
		name = "DecorCrateB",
		size = Vector3.new(1.8, 1.6, 1.8),
		cf = counterCFrame * CFrame.new(-8.0, 1.1, 0.4) * CFrame.Angles(0, math.rad(18), 0),
		color = Palette.Colors.Water,
		studs = true,
		parent = model,
	})

	-- Level 3: Golden roof trim + warm hanging brick lanterns
	if customerLevel >= 3 then
		makePart({
			name = "GoldRoofCrown",
			size = Vector3.new(13.8, 0.7, 1.1),
			cf = counterCFrame * CFrame.new(0, 6.45, 0),
			color = C_GOLD,
			mat = Enum.Material.Metal,
			parent = model,
		})
		for _, xOff in ipairs({ -5.2, 5.2 }) do
			makePart({
				name = "LanternCord",
				size = Vector3.new(0.18, 1.1, 0.18),
				cf = counterCFrame * CFrame.new(xOff, 4.35, 2.6),
				color = Color3.fromRGB(42, 48, 62),
				parent = model,
			})
			local lantern = makePart({
				name = "LanternGlow",
				size = Vector3.new(1.0, 1.2, 1.0),
				cf = counterCFrame * CFrame.new(xOff, 3.55, 2.6),
				color = C_NEON,
				mat = Enum.Material.Neon,
				parent = model,
			})
			local light = Instance.new("PointLight")
			light.Color = C_NEON
			light.Brightness = 1.4
			light.Range = 14
			light.Parent = lantern
		end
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

return HarborPropBuilder
