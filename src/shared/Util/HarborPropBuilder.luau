--!strict

-- Procedurally builds chunky Lego/brick-style Harbor Plot props:
-- 1. Spring Auto Rod planted in sand (matching user reference photo: black grip, spinning reel w/ red handle,
--    lime-yellow shaft, curved grey spring neck, angled lime-yellow tip + tension wire + bobber/line).
-- 2. Harbor Fish Bucket with dynamic fish pile levels and capacity billboard.
-- 3. Market Register Cash Pile with tiered brick stacks and $ billboard.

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
}): Part
	local p = Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.CFrame = props.cf or CFrame.new()
	p.Color = props.color
	p.Material = if props.studs then Enum.Material.Plastic else (props.mat or Enum.Material.SmoothPlastic)
	p.Shape = props.shape or Enum.PartType.Block
	p.TopSurface = if props.studs then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = if props.canCollide ~= nil then props.canCollide else false
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = props.parent
	return p
end

-- Builds the planted Spring Auto Rod facing -Z (toward water) with local origin at ground contact.
-- Returns the Model along with references to the springable upper arm pivot and bobber.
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
	local C_LIME = Color3.fromRGB(204, 242, 34) -- iconic neon lime-yellow from photo
	local C_REEL_RED = Color3.fromRGB(196, 52, 42)
	local C_SPRING = Color3.fromRGB(148, 156, 168)

	-- Base planted slightly in the sand, angled subtly back like the reference photo
	local baseCF = spotCFrame * CFrame.Angles(math.rad(6), 0, 0)

	-- 1. Sand spike & black EVA grip
	local spike = makePart({
		name = "Spike",
		size = Vector3.new(0.42, 1.4, 0.42),
		cf = baseCF * CFrame.new(0, 0.3, 0),
		color = C_GRIP,
		shape = Enum.PartType.Cylinder,
		parent = model,
	})
	spike.CFrame = baseCF * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90))
	model.PrimaryPart = spike

	-- Silver reel-seat rings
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

	-- 2. Spinning reel mounted on front (-Z) with dark spool and signature red crank handle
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

	-- 3. Lower neon lime-yellow shaft rising straight up
	makePart({
		name = "LowerShaft",
		size = Vector3.new(0.26, 2.5, 0.26),
		cf = baseCF * CFrame.new(0, 3.15, 0),
		color = C_LIME,
		parent = model,
	})

	-- Trigger latch bar connecting lower shaft to upper spring section (iconic auto-trigger)
	makePart({
		name = "TriggerBrace",
		size = Vector3.new(0.12, 0.12, 2.1),
		cf = baseCF * CFrame.new(0, 4.45, -0.75) * CFrame.Angles(math.rad(42), 0, 0),
		color = C_GRIP,
		parent = model,
	})

	-- 4. Pivoting Spring Top (grey coiled spring elbow + forward lime-yellow rod arm)
	-- Animated by PlotController to snap upright when a fish bites!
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

	-- Curved grey spring coil segments bending forward toward water (-Z)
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

	-- Forward horizontal-ish lime-yellow upper rod arm extending out over the water
	makePart({
		name = "UpperShaft",
		size = Vector3.new(0.22, 0.22, 4.2),
		cf = pivotCF * CFrame.new(0, 0.88, -2.75) * CFrame.Angles(math.rad(8), 0, 0),
		color = C_LIME,
		parent = tipPivot,
	})

	-- Glowing tip eye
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

	-- 5. Floating bobber out in the water + white fishing line Beam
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

-- Builds the chunky brick Harbor Bucket mounted on a plot's BucketPad.
function HarborPropBuilder.buildBucket(padCFrame: CFrame): {
	model: Model,
	fishLayers: { BasePart },
	billboardBg: Frame,
	billboardLabel: TextLabel,
}
	local model = Instance.new("Model")
	model.Name = "HarborBucket"

	local C_BUCKET = Color3.fromRGB(54, 152, 246)
	local C_RIM = Color3.fromRGB(255, 212, 48)
	local C_WATER = Color3.fromRGB(72, 216, 242)

	local base = makePart({
		name = "BucketBody",
		size = Vector3.new(3.4, 3.2, 3.4),
		cf = padCFrame * CFrame.new(0, 1.6, 0),
		color = C_BUCKET,
		studs = true,
		canCollide = true,
		parent = model,
	})
	model.PrimaryPart = base

	makePart({
		name = "BucketRim",
		size = Vector3.new(3.9, 0.55, 3.9),
		cf = padCFrame * CFrame.new(0, 3.25, 0),
		color = C_RIM,
		parent = model,
	})

	makePart({
		name = "BucketWater",
		size = Vector3.new(3.0, 0.25, 3.0),
		cf = padCFrame * CFrame.new(0, 3.1, 0),
		color = C_WATER,
		parent = model,
	})

	-- Chunky brick fish tails sticking out as the bucket fills (3 visual fill tiers)
	local fishLayers: { BasePart } = {}
	local layerDefs = {
		{ offset = Vector3.new(-0.7, 3.55, -0.4), rot = Vector3.new(18, 25, -14), color = Color3.fromRGB(255, 166, 52) },
		{ offset = Vector3.new(0.75, 3.65, 0.35), rot = Vector3.new(-22, -30, 18), color = Color3.fromRGB(82, 212, 118) },
		{ offset = Vector3.new(0.0, 3.9, 0.0), rot = Vector3.new(12, 70, 24), color = Color3.fromRGB(255, 108, 178) },
	}
	for i, def in ipairs(layerDefs) do
		local fishProp = makePart({
			name = "BucketFish_" .. i,
			size = Vector3.new(1.1, 1.35, 0.6),
			cf = padCFrame
				* CFrame.new(def.offset)
				* CFrame.Angles(math.rad(def.rot.X), math.rad(def.rot.Y), math.rad(def.rot.Z)),
			color = def.color,
			parent = model,
		})
		fishProp.Transparency = 1
		table.insert(fishLayers, fishProp)
	end

	-- Capacity Billboard
	local bb = Instance.new("BillboardGui")
	bb.Name = "BucketStatus"
	bb.Size = UDim2.fromScale(6.2, 2.5)
	bb.StudsOffset = Vector3.new(0, 4.4, 0)
	bb.MaxDistance = 85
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
		fishLayers = fishLayers,
		billboardBg = bg,
		billboardLabel = lbl,
	}
end

-- Builds the chunky Market Cash Pile beside the stall register.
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
	bb.MaxDistance = 85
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

return HarborPropBuilder
