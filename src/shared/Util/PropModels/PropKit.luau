--!strict

-- Shared helper kit for reusable MagicaVoxel Harbor Prop Models (World Plots + 3D UI Previews)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local PropKit = {}

export type PartProps = {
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
}

function PropKit.makePart(props: PartProps): Part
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
	p.FrontSurface = Enum.SurfaceType.Smooth
	p.BackSurface = Enum.SurfaceType.Smooth
	p.LeftSurface = Enum.SurfaceType.Smooth
	p.RightSurface = Enum.SurfaceType.Smooth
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

function PropKit.sanitizeForPreview(model: Model): Model
	for _, d in ipairs(model:GetDescendants()) do
		if
			d:IsA("BillboardGui")
			or d:IsA("ProximityPrompt")
			or d:IsA("ParticleEmitter")
			or d:IsA("PointLight")
			or d:IsA("SurfaceGui")
		then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			if d.TopSurface == Enum.SurfaceType.Studs then
				d.TopSurface = Enum.SurfaceType.Smooth
			end
			if d.Name == "ChestPromptAnchor" or d.Name == "BucketBody" then
				d.Transparency = 1
			end
		end
	end
	return model
end

export type WorldSignboardProps = {
	name: string?,
	parent: Instance,
	size: UDim2?,
	studsOffset: Vector3?,
	maxDistance: number?,
	text: string,
	textColor: Color3?,
	textSize: number?,
	textScaled: boolean?,
	accentColor: Color3?,
	font: Font?,
	enabled: boolean?,
}

function PropKit.createWorldSignboard(props: WorldSignboardProps): {
	billboard: BillboardGui,
	bg: Frame,
	accentStroke: UIStroke,
	label: TextLabel,
}
	local bb = Instance.new("BillboardGui")
	bb.Name = props.name or "WorldSignboard"
	bb.Size = props.size or UDim2.fromOffset(180, 44)
	bb.StudsOffset = props.studsOffset or Vector3.new(0, 3.6, 0)
	bb.MaxDistance = props.maxDistance or 32
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	if props.enabled ~= nil then
		bb.Enabled = props.enabled
	end
	bb.Parent = props.parent

	local bg = Instance.new("Frame")
	bg.Name = "Bg"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(20, 32, 52)
	bg.BackgroundTransparency = 0.06
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local outerStroke = Instance.new("UIStroke")
	outerStroke.Thickness = 2.4
	outerStroke.Color = Color3.fromRGB(16, 20, 28)
	outerStroke.LineJoinMode = Enum.LineJoinMode.Miter
	outerStroke.Parent = bg

	local inner = Instance.new("Frame")
	inner.Name = "PixelInner"
	inner.Size = UDim2.new(1, -6, 1, -6)
	inner.Position = UDim2.fromOffset(3, 3)
	inner.BackgroundTransparency = 1
	inner.Parent = bg

	local accentStroke = Instance.new("UIStroke")
	accentStroke.Thickness = 1.6
	accentStroke.Color = props.accentColor or Palette.HarborModal.BrassGold
	accentStroke.LineJoinMode = Enum.LineJoinMode.Miter
	accentStroke.Parent = inner

	for _, pt in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local dot = Instance.new("Frame")
		dot.Name = "BrassRivet"
		dot.Size = UDim2.fromOffset(4, 4)
		dot.Position = UDim2.new(pt[1], if pt[1] == 0 then 2 else -2, pt[2], if pt[2] == 0 then 2 else -2)
		dot.AnchorPoint = Vector2.new(pt[1], pt[2])
		dot.BackgroundColor3 = Color3.fromRGB(242, 184, 48)
		dot.BorderSizePixel = 0
		dot.ZIndex = 3
		dot.Parent = bg
	end

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.new(1, -12, 1, -6)
	lbl.Position = UDim2.fromOffset(6, 3)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = props.font or Palette.Fonts.Heading
	lbl.Text = props.text
	lbl.TextColor3 = props.textColor or Color3.fromRGB(246, 248, 255)
	if props.textScaled then
		lbl.TextScaled = true
	else
		lbl.TextSize = props.textSize or 13
	end
	lbl.TextWrapped = true
	lbl.ZIndex = 2
	lbl.Parent = bg

	local tStroke = Instance.new("UIStroke")
	tStroke.Thickness = 1.6
	tStroke.Color = Color3.fromRGB(16, 20, 28)
	tStroke.Parent = lbl

	return {
		billboard = bb,
		bg = bg,
		accentStroke = accentStroke,
		label = lbl,
	}
end

return PropKit
