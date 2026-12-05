--!strict

-- Vibrant Dark-Slate Simulator UI Helpers (matching reference screenshots):
-- • Dark charcoal frames with crisp thick black borders
-- • Diagonal glossy striped headers with bright red [X] close buttons
-- • Rich gradient glossy buttons with bounce animation
-- • Chunky square HUD icon tiles with keycap tags & floating badges
-- • 3D ViewportFrame fish thumbnails & dark silhouettes from ReplicatedStorage.Assets.FishModels

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)

local ChunkyUI = {}

local function playUiClick()
	if SoundService:GetAttribute("_HarborSfxMuted") == true then
		return
	end
	pcall(function()
		local s = Instance.new("Sound")
		s.SoundId = "rbxasset://sounds/button.wav"
		s.Volume = 0.20
		s.PlaybackSpeed = 1.18 + (math.random() - 0.5) * 0.08
		s.Parent = SoundService
		s:Play()
		task.delay(0.8, function()
			if s.Parent then
				s:Destroy()
			end
		end)
	end)
end

local function lighten(c: Color3, amt: number): Color3
	return Color3.new(
		math.min(1, c.R + (1 - c.R) * amt),
		math.min(1, c.G + (1 - c.G) * amt),
		math.min(1, c.B + (1 - c.B) * amt)
	)
end

local function darken(c: Color3, amt: number): Color3
	return Color3.new(
		math.max(0, c.R * (1 - amt)),
		math.max(0, c.G * (1 - amt)),
		math.max(0, c.B * (1 - amt))
	)
end

function ChunkyUI.addCorner(inst: GuiObject, radius: UDim?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or Palette.UI.CornerRadius
	corner.Parent = inst
	return corner
end

function ChunkyUI.addStroke(inst: GuiObject, thickness: number?, color: Color3?)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness or Palette.UI.StrokeThickness
	stroke.Color = color or Palette.Colors.OutlineDark
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = inst
	return stroke
end

function ChunkyUI.addTextStroke(inst: TextLabel | TextButton, thickness: number?, color: Color3?)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness or 2.2
	stroke.Color = color or Palette.Colors.OutlineDark
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = inst
	return stroke
end

function ChunkyUI.addVerticalGradient(inst: GuiObject, baseColor: Color3): UIGradient
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, lighten(baseColor, 0.22)),
		ColorSequenceKeypoint.new(0.55, baseColor),
		ColorSequenceKeypoint.new(1, darken(baseColor, 0.24)),
	})
	grad.Parent = inst
	return grad
end

function ChunkyUI.createPanel(props: {
	name: string,
	size: UDim2,
	position: UDim2,
	anchorPoint: Vector2?,
	bgColor: Color3?,
	parent: Instance,
	zIndex: number?,
}): Frame
	local frame = Instance.new("Frame")
	frame.Name = props.name
	frame.Size = props.size
	frame.Position = props.position
	frame.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	frame.BackgroundColor3 = props.bgColor or Palette.Colors.DarkPanelBg
	frame.BorderSizePixel = 0
	frame.ZIndex = props.zIndex or 2
	frame.Parent = props.parent

	ChunkyUI.addCorner(frame, Palette.UI.CornerRadius)
	ChunkyUI.addStroke(frame, Palette.UI.ThickStroke, Palette.Colors.OutlineDark)

	-- Subtle modern top inner highlight rim for dimensional polish
	local topRim = Instance.new("Frame")
	topRim.Name = "TopRim"
	topRim.Size = UDim2.new(1, -14, 0, 2)
	topRim.Position = UDim2.new(0, 7, 0, 1)
	topRim.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	topRim.BackgroundTransparency = 0.88
	topRim.BorderSizePixel = 0
	topRim.ZIndex = frame.ZIndex + 1
	topRim.Parent = frame

	return frame
end

function ChunkyUI.createGlossyButton(props: {
	name: string,
	text: string,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	color: Color3,
	textColor: Color3?,
	textSize: number?,
	parent: Instance,
	zIndex: number?,
	onClick: (() -> ())?,
}): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = props.name
	btn.Size = props.size
	btn.Position = props.position or UDim2.new(0, 0, 0, 0)
	btn.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	btn.BackgroundColor3 = props.color
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.FontFace = Palette.Fonts.Heading
	btn.Text = props.text
	btn.TextColor3 = props.textColor or Color3.fromRGB(255, 255, 255)
	btn.TextScaled = false
	btn.TextSize = props.textSize or 18
	btn.ZIndex = props.zIndex or 4
	btn.Parent = props.parent

	ChunkyUI.addCorner(btn, Palette.UI.SmallCornerRadius)
	ChunkyUI.addStroke(btn, 2.5, Palette.Colors.OutlineDark)
	ChunkyUI.addTextStroke(btn, 2, Palette.Colors.OutlineDark)

	-- Soft vertical lighting gradient (white-tinted so dynamically changing BackgroundColor3 keeps working!)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(242, 242, 246)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(192, 196, 208)),
	})
	grad.Parent = btn

	-- Subtle top glossy highlight strip
	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.Size = UDim2.new(1, -10, 0.34, 0)
	gloss.Position = UDim2.new(0, 5, 0, 3)
	gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	gloss.BackgroundTransparency = 0.78
	gloss.BorderSizePixel = 0
	gloss.ZIndex = btn.ZIndex + 1
	gloss.Parent = btn
	ChunkyUI.addCorner(gloss, UDim.new(0, 6))

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = btn

	local bounceDown = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local bounceUp = TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local hoverTween = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	btn.MouseEnter:Connect(function()
		TweenService:Create(uiScale, hoverTween, { Scale = 1.03 }):Play()
		TweenService:Create(gloss, hoverTween, { BackgroundTransparency = 0.66 }):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(uiScale, bounceDown, { Scale = 0.93 }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(uiScale, bounceUp, { Scale = 1.02 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, bounceUp, { Scale = 1.0 }):Play()
		TweenService:Create(gloss, hoverTween, { BackgroundTransparency = 0.78 }):Play()
	end)

	if props.onClick then
		local cb = props.onClick
		btn.Activated:Connect(function()
			playUiClick()
			cb()
		end)
	end

	return btn
end

-- Vibrant glossy diagonal-striped modal header + red [X] close button (Reference Images 2 & 3!)
function ChunkyUI.createStripedHeader(props: {
	parent: Instance,
	title: string,
	headerColor: Color3,
	height: number?,
	zIndex: number?,
	onClose: () -> (),
}): (Frame, TextLabel)
	local h = props.height or 50
	local z = props.zIndex or 26

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, h)
	header.BackgroundColor3 = props.headerColor
	header.BorderSizePixel = 0
	header.ClipsDescendants = true
	header.ZIndex = z
	header.Parent = props.parent
	ChunkyUI.addCorner(header, Palette.UI.CornerRadius)
	ChunkyUI.addStroke(header, 3, Palette.Colors.OutlineDark)

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(238, 242, 248)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 198, 214)),
	})
	grad.Parent = header

	-- Subtle diagonal glossy light sheen bars (signature Pet Index / Simulator header look!)
	for i, xScale in ipairs({ 0.14, 0.44, 0.72 }) do
		local stripe = Instance.new("Frame")
		stripe.Name = "Sheen_" .. tostring(i)
		stripe.Size = UDim2.new(0, 44, 1.8, 0)
		stripe.Position = UDim2.fromScale(xScale, 0.5)
		stripe.AnchorPoint = Vector2.new(0.5, 0.5)
		stripe.Rotation = 22
		stripe.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		stripe.BackgroundTransparency = 0.84
		stripe.BorderSizePixel = 0
		stripe.ZIndex = z
		stripe.Parent = header
	end

	local titleLabel = ChunkyUI.createLabel({
		name = "Title",
		text = props.title,
		size = UDim2.new(1, -68, 1, 0),
		position = UDim2.new(0, 16, 0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 22,
		xAlign = Enum.TextXAlignment.Left,
		parent = header,
		zIndex = z + 1,
		stroke = true,
	})
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd

	ChunkyUI.createGlossyButton({
		name = "CloseBtn",
		text = "X",
		size = UDim2.fromOffset(38, 36),
		position = UDim2.new(1, -8, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.CloseRed,
		textSize = 20,
		parent = header,
		zIndex = z + 2,
		onClick = props.onClose,
	})

	return header, titleLabel
end

-- Chunky square icon tile for left HUD & Mobile drawer (Reference Image 2 left-side style!)
function ChunkyUI.createIconTile(props: {
	name: string,
	icon: string,
	label: string,
	keyHint: string?,
	color: Color3,
	size: UDim2?,
	parent: Instance,
	zIndex: number?,
	onClick: () -> (),
}): (TextButton, TextLabel, TextLabel)
	local z = props.zIndex or 12
	local btn = Instance.new("TextButton")
	btn.Name = props.name
	btn.Size = props.size or UDim2.fromOffset(58, 58)
	btn.BackgroundColor3 = props.color
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = z
	btn.Parent = props.parent
	ChunkyUI.addCorner(btn, UDim.new(0, 12))
	ChunkyUI.addStroke(btn, 2.8, Palette.Colors.OutlineDark)

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(238, 240, 246)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(184, 190, 204)),
	})
	grad.Parent = btn

	local gloss = Instance.new("Frame")
	gloss.Size = UDim2.new(1, -10, 0.36, 0)
	gloss.Position = UDim2.new(0, 5, 0, 3)
	gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	gloss.BackgroundTransparency = 0.78
	gloss.BorderSizePixel = 0
	gloss.ZIndex = z + 1
	gloss.Parent = btn
	ChunkyUI.addCorner(gloss, UDim.new(0, 6))

	local iconLbl = ChunkyUI.createLabel({
		name = "Icon",
		text = props.icon,
		size = UDim2.new(1, 0, 0, 32),
		position = UDim2.new(0, 0, 0, 4),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 24,
		parent = btn,
		zIndex = z + 2,
		stroke = true,
	})

	local titleLbl = ChunkyUI.createLabel({
		name = "Label",
		text = props.label,
		size = UDim2.new(1, -4, 0, 18),
		position = UDim2.new(0, 2, 1, -20),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 11,
		parent = btn,
		zIndex = z + 2,
		stroke = true,
	})
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	if props.keyHint and props.keyHint ~= "" then
		local kTag = ChunkyUI.createLabel({
			name = "KeyTag",
			text = props.keyHint,
			size = UDim2.fromOffset(18, 16),
			position = UDim2.new(0, 3, 0, 3),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 10,
			parent = btn,
			zIndex = z + 3,
			stroke = true,
		})
		kTag.BackgroundTransparency = 0.25
		kTag.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
		ChunkyUI.addCorner(kTag, UDim.new(0, 5))
	end

	-- Optional floating notification pill badge (hidden by default!)
	local badge = ChunkyUI.createLabel({
		name = "Badge",
		text = "!",
		size = UDim2.fromOffset(26, 18),
		position = UDim2.new(1, 3, 0, -5),
		anchorPoint = Vector2.new(1, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 11,
		parent = btn,
		zIndex = z + 4,
		stroke = true,
	})
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = Palette.Colors.CloseRed
	badge.Visible = false
	ChunkyUI.addCorner(badge, UDim.new(1, 0))
	ChunkyUI.addStroke(badge, 2, Palette.Colors.OutlineDark)

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = btn
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.91 }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	end)
	btn.Activated:Connect(function()
		playUiClick()
		props.onClick()
	end)

	return btn, titleLbl, badge
end

-- 3D Fish ViewportFrame helper (supports full color OR crisp dark silhouette for locked ??? Index cards!)
function ChunkyUI.createFishViewport(props: {
	parent: Instance,
	fishId: string,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	silhouette: boolean?,
	zIndex: number?,
}): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "FishViewport"
	vp.Size = props.size
	vp.Position = props.position or UDim2.fromScale(0.5, 0.5)
	vp.AnchorPoint = props.anchorPoint or Vector2.new(0.5, 0.5)
	vp.BackgroundTransparency = 1
	vp.ZIndex = props.zIndex or 29
	vp.Parent = props.parent

	ChunkyUI.setViewportFish(vp, props.fishId, props.silhouette == true)
	return vp
end

function ChunkyUI.setViewportFish(vp: ViewportFrame, fishId: string, silhouette: boolean, mutationId: string?): (Instance?, Vector3?, number?)
	vp:ClearAllChildren()
	-- Always prefer live cached MagicaVoxel blueprints (27/27 fish) over any legacy Studio Asset placeholders!
	local clone: Instance
	if BrickFishBuilder.hasCustomModel(fishId) or mutationId then
		clone = BrickFishBuilder.build(fishId, mutationId)
	else
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local fishModels = if assets then assets:FindFirstChild("FishModels") else nil
		local template = if fishModels then fishModels:FindFirstChild(fishId) else nil
		if template then
			clone = template:Clone()
		else
			clone = BrickFishBuilder.build(fishId, mutationId)
		end
	end

	local world = Instance.new("WorldModel")
	world.Parent = vp

	-- Clean out any scripts/prompts/effects/highlights inside cloned display model
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			if silhouette then
				d.Color = Color3.fromRGB(16, 18, 24)
				d.Material = Enum.Material.SmoothPlastic
			end
		elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Highlight") or d:IsA("PointLight") then
			d:Destroy()
		end
	end
	if clone:IsA("BasePart") then
		clone.Anchored = true
		clone.CanCollide = false
		if silhouette then
			clone.Color = Color3.fromRGB(16, 18, 24)
			clone.Material = Enum.Material.SmoothPlastic
		end
	end
	clone.Parent = world

	local cf: CFrame
	local size: Vector3
	if clone:IsA("Model") then
		cf, size = clone:GetBoundingBox()
	elseif clone:IsA("BasePart") then
		cf, size = clone.CFrame, clone.Size
	else
		return nil, nil, nil
	end

	-- Auto-framed bounding-sphere camera distance so wide (AmethystManta), tall (StarlightSeahorse), and long (PrismaticLeviathan) silhouettes NEVER clip!
	local maxDim = math.max(size.X, size.Y, size.Z, 1.2)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 38
	local tanHalf = math.tan(math.rad(cam.FieldOfView * 0.5))
	local sphereDist = (size.Magnitude * 0.5) / tanHalf * 0.86
	local frameDist = math.max(maxDim * 1.66, sphereDist)

	-- Elevated 3/4 view for wide flat swimmers (Manta / Flounder) so their broad wingspan shines; classic front 3/4 hero angle for all other fish!
	local viewDir = if size.X > size.Y * 1.85
		then Vector3.new(0.64, 0.56, -0.74).Unit
		elseif size.Y > size.Z * 1.25
		then Vector3.new(0.76, 0.14, -0.62).Unit
		else Vector3.new(0.74, 0.22, -0.64).Unit
	cam.CFrame = CFrame.lookAt(cf.Position + viewDir * frameDist, cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam

	if silhouette then
		vp.Ambient = Color3.fromRGB(0, 0, 0)
		vp.LightColor = Color3.fromRGB(0, 0, 0)
		vp.ImageColor3 = Color3.fromRGB(24, 26, 34)
	else
		vp.Ambient = Color3.fromRGB(196, 206, 224)
		vp.LightColor = Color3.fromRGB(255, 252, 246)
		vp.LightDirection = Vector3.new(-1, -1, 0.8)
		vp.ImageColor3 = Color3.fromRGB(255, 255, 255)
	end

	return clone, cf.Position, maxDim
end

function ChunkyUI.createLabel(props: {
	name: string,
	text: string,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	textColor: Color3?,
	textSize: number?,
	font: Font?,
	xAlign: Enum.TextXAlignment?,
	parent: Instance,
	zIndex: number?,
	stroke: boolean?,
}): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = props.name
	lbl.Size = props.size
	lbl.Position = props.position or UDim2.new(0, 0, 0, 0)
	lbl.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = props.font or Palette.Fonts.Heading
	lbl.Text = props.text
	lbl.TextColor3 = props.textColor or Color3.fromRGB(255, 255, 255)
	lbl.TextSize = props.textSize or 18
	lbl.TextXAlignment = props.xAlign or Enum.TextXAlignment.Center
	lbl.TextWrapped = true
	lbl.ZIndex = props.zIndex or 4
	lbl.Parent = props.parent

	if props.stroke then
		ChunkyUI.addTextStroke(lbl, 2, Palette.Colors.OutlineDark)
	end

	return lbl
end

function ChunkyUI.addRainbowGradient(inst: GuiObject): UIGradient
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 92, 206)),
		ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 212, 58)),
		ColorSequenceKeypoint.new(0.66, Color3.fromRGB(68, 224, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(186, 102, 255)),
	})
	grad.Parent = inst
	return grad
end

-- Unified sleek Active / Inactive Tab Styling across Shop, Bag, Aquarium, and Fish Index!
function ChunkyUI.styleTabButton(btn: TextButton, isActive: boolean, accentColor: Color3, edge: ("Bottom" | "Left")?)
	local inactiveBg = Color3.fromRGB(34, 39, 52)
	btn.BackgroundColor3 = if isActive then accentColor else inactiveBg
	btn.TextColor3 = if isActive then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(174, 184, 206)

	for _, child in ipairs(btn:GetChildren()) do
		if child:IsA("UIStroke") and child.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			child.Color = if isActive then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(18, 22, 32)
			child.Thickness = if isActive then 2.6 else 2.0
		end
	end

	local gloss = btn:FindFirstChild("Gloss")
	if gloss and gloss:IsA("Frame") then
		gloss.BackgroundTransparency = if isActive then 0.72 else 0.90
	end

	local indicator = btn:FindFirstChild("ActiveTabBar") :: Frame?
	if not indicator then
		indicator = Instance.new("Frame")
		indicator.Name = "ActiveTabBar"
		indicator.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		indicator.BorderSizePixel = 0
		indicator.ZIndex = btn.ZIndex + 2
		indicator.Parent = btn
		ChunkyUI.addCorner(indicator, UDim.new(1, 0))
	end
	if edge == "Left" then
		indicator.Size = UDim2.new(0, 4, 0.62, 0)
		indicator.Position = UDim2.new(0, 3, 0.5, 0)
		indicator.AnchorPoint = Vector2.new(0, 0.5)
	else
		indicator.Size = UDim2.new(0.62, 0, 0, 3)
		indicator.Position = UDim2.new(0.5, 0, 1, -3)
		indicator.AnchorPoint = Vector2.new(0.5, 1)
	end
	indicator.Visible = isActive
end

-- Crisp top-right notification dot for actionable Shop/Inventory tabs!
function ChunkyUI.setTabDot(btn: TextButton, visible: boolean, dotColor: Color3?)
	local dot = btn:FindFirstChild("TabNotifyDot") :: Frame?
	if not dot then
		dot = Instance.new("Frame")
		dot.Name = "TabNotifyDot"
		dot.Size = UDim2.fromOffset(10, 10)
		dot.Position = UDim2.new(1, -4, 0, 4)
		dot.AnchorPoint = Vector2.new(1, 0)
		dot.BorderSizePixel = 0
		dot.ZIndex = btn.ZIndex + 3
		dot.Parent = btn
		ChunkyUI.addCorner(dot, UDim.new(1, 0))
		ChunkyUI.addStroke(dot, 1.8, Palette.Colors.OutlineDark)
	end
	dot.BackgroundColor3 = dotColor or Palette.Colors.Success
	dot.Visible = visible
end

-- Sleek modern scrollbar treatment across every ScrollingFrame
function ChunkyUI.styleScrollFrame(scroll: ScrollingFrame)
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = Color3.fromRGB(118, 198, 255)
	scroll.ScrollBarImageTransparency = 0.28
	scroll.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
end

return ChunkyUI
