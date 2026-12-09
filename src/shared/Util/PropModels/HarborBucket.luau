--!strict

-- Reusable Modular Prop: HarborBucket (Lv.1..3 MagicaVoxel Bait Tubs)
-- Used by both HarborPropBuilder (live Plot world stations) and ShopPreviewBuilder (3D UI previews).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local MagicaVoxelKit = require(Shared.Util.MagicaVoxelKit)
local PropKit = require(script.Parent.PropKit)

local makePart = PropKit.makePart

local HarborBucket = {}

function HarborBucket.build(padCFrame: CFrame, level: number?): {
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

function HarborBucket.buildPreview(level: number?): Model
	local lvl = math.clamp(math.floor(tonumber(level) or 1), 1, 3)
	local built = HarborBucket.build(CFrame.new(), lvl)
	local model = built.model
	model.Name = "PreviewBucket_Lv" .. tostring(lvl)
	return PropKit.sanitizeForPreview(model)
end

return HarborBucket
