--!strict

-- Ornate RPG Title Banner Factory (used by both Server TitleService overhead Billboards & Client BagController Titles Tab):
-- Compact, transparent-outer, translucent-inner metallic/crystalline banners matching the 6 prestige badge designs!

local CollectionService = game:GetService("CollectionService")

export type BadgeMode = "Overhead" | "Card" | "Banner"

local TitleBadgeBuilder = {}

local C_BLACK = Color3.fromRGB(12, 10, 14)

local function addStroke(parent: GuiObject, thickness: number, color: Color3, transparency: number?)
	local st = Instance.new("UIStroke")
	st.Thickness = thickness
	st.Color = color
	st.LineJoinMode = Enum.LineJoinMode.Bevel
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Transparency = transparency or 0
	st.Parent = parent
	return st
end

local function addTextStroke(lbl: TextLabel, thickness: number, color: Color3?)
	local st = Instance.new("UIStroke")
	st.Thickness = thickness
	st.Color = color or C_BLACK
	st.LineJoinMode = Enum.LineJoinMode.Round
	st.Parent = lbl
	return st
end

local function addCorner(parent: GuiObject, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
	return c
end

local function mkBox(name: string, size: UDim2, pos: UDim2, col: Color3, z: number, parent: Instance, anchor: Vector2?, trans: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.AnchorPoint = anchor or Vector2.new(0, 0)
	f.BackgroundColor3 = col
	f.BackgroundTransparency = trans or 0
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function mkLabel(name: string, text: string, size: UDim2, pos: UDim2, col: Color3, z: number, parent: Instance, anchor: Vector2?, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Size = size
	l.Position = pos
	l.AnchorPoint = anchor or Vector2.new(0, 0)
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.GothamBold
	l.Text = text
	l.TextColor3 = col
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.ZIndex = z
	l.Parent = parent
	return l
end

type BannerTheme = {
	text: string,
	bgCol: Color3,
	borderOuter: Color3,
	borderInner: Color3,
	textCol: Color3,
	diamondCol: Color3?,
	crownTop: boolean?,
	archivistIcons: boolean?,
	rainbow: boolean?,
}

local THEMES: { [string]: BannerTheme } = {
	MythicChampion = {
		text = "MYTHIC CHAMPION",
		bgCol = Color3.fromRGB(32, 12, 54),
		borderOuter = Color3.fromRGB(238, 108, 255),
		borderInner = Color3.fromRGB(168, 72, 224),
		textCol = Color3.fromRGB(255, 198, 255),
		diamondCol = Color3.fromRGB(246, 122, 255),
	},
	PrismOfTheFirstSea = {
		text = "PRISM OF THE FIRST SEA",
		bgCol = Color3.fromRGB(22, 18, 34),
		borderOuter = Color3.fromRGB(255, 255, 255),
		borderInner = Color3.fromRGB(210, 210, 240),
		textCol = Color3.fromRGB(255, 255, 255),
		rainbow = true,
	},
	AbyssalLaureate = {
		text = "ABYSSAL LAUREATE",
		bgCol = Color3.fromRGB(8, 26, 44),
		borderOuter = Color3.fromRGB(88, 242, 255),
		borderInner = Color3.fromRGB(38, 168, 196),
		textCol = Color3.fromRGB(142, 246, 255),
		diamondCol = Color3.fromRGB(96, 246, 255),
	},
	SovereignOfTheTides = {
		text = "SOVEREIGN OF THE TIDES",
		bgCol = Color3.fromRGB(10, 48, 72),
		borderOuter = Color3.fromRGB(244, 198, 78),
		borderInner = Color3.fromRGB(54, 198, 228),
		textCol = Color3.fromRGB(255, 228, 134),
		diamondCol = Color3.fromRGB(84, 240, 255),
		crownTop = true,
	},
	HarborArchivist = {
		text = "HARBOR ARCHIVIST",
		bgCol = Color3.fromRGB(72, 42, 22),
		borderOuter = Color3.fromRGB(224, 178, 86),
		borderInner = Color3.fromRGB(158, 114, 48),
		textCol = Color3.fromRGB(252, 224, 148),
		archivistIcons = true,
	},
	OceanLegend = {
		text = "OCEAN LEGEND",
		bgCol = Color3.fromRGB(14, 46, 78),
		borderOuter = Color3.fromRGB(248, 204, 82),
		borderInner = Color3.fromRGB(72, 178, 224),
		textCol = Color3.fromRGB(255, 224, 118),
		crownTop = true,
	},
}

local function applyRainbowGrad(inst: Instance)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 96, 136)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 214, 78)),
		ColorSequenceKeypoint.new(0.50, Color3.fromRGB(92, 240, 168)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(88, 186, 255)),
		ColorSequenceKeypoint.new(1.00, Color3.fromRGB(218, 112, 255)),
	})
	grad.Parent = inst
end

function TitleBadgeBuilder.build(titleId: string, parent: Instance, mode: BadgeMode?, baseZIndex: number?): Frame
	local m = mode or "Overhead"
	local z0 = baseZIndex or 10
	local strokeScale = if m == "Overhead" then 1.6 elseif m == "Card" then 1.5 else 1.3
	local textStrokeScale = if m == "Overhead" then 1.5 elseif m == "Card" then 1.4 else 1.2

	local theme = THEMES[titleId] or THEMES.OceanLegend

	local root = Instance.new("Frame")
	root.Name = "PixelTitleBadge_" .. titleId
	root.Size = UDim2.fromScale(1, 1)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.BackgroundTransparency = 1
	root.ZIndex = z0
	root:SetAttribute("TitleId", titleId)
	root.Parent = parent

	CollectionService:AddTag(root, "AnimatedTitleBadge")

	local barY = if theme.crownTop then 0.58 else 0.50
	local barH = if theme.crownTop then 0.56 else 0.60
	local banner = mkBox("BannerPlate", UDim2.fromScale(0.88, barH), UDim2.fromScale(0.50, barY), theme.bgCol, z0 + 2, root, Vector2.new(0.5, 0.5), 0.22)
	addCorner(banner, 5)
	local outerSt = addStroke(banner, strokeScale * 1.25, theme.borderOuter, 0.05)

	local inner = mkBox("InnerRim", UDim2.fromScale(0.96, 0.82), UDim2.fromScale(0.50, 0.50), theme.bgCol, z0 + 3, banner, Vector2.new(0.5, 0.5), 1)
	addCorner(inner, 3)
	local innerSt = addStroke(inner, math.max(1, strokeScale * 0.65), theme.borderInner, 0.15)

	if theme.rainbow then
		applyRainbowGrad(outerSt)
		applyRainbowGrad(innerSt)
	end

	-- Optional top-center golden crown crest (SovereignOfTheTides / OceanLegend)
	if theme.crownTop then
		local crown = mkLabel("CrownCrest", "👑", UDim2.fromScale(0.16, 0.34), UDim2.fromScale(0.50, 0.18), Color3.fromRGB(255, 218, 86), z0 + 6, root, Vector2.new(0.5, 0.5), Enum.Font.GothamBold)
		addTextStroke(crown, textStrokeScale * 0.9)
	end

	-- Optional side diamond gems or sparkle/archivist motifs
	if theme.diamondCol then
		for idx, gx in ipairs({ 0.04, 0.96 }) do
			local gem = mkBox("SideGem_" .. idx, UDim2.fromScale(0.05, 0.22), UDim2.fromScale(gx, barY), theme.diamondCol, z0 + 5, root, Vector2.new(0.5, 0.5), 0.05)
			gem.Rotation = 45
			addStroke(gem, math.max(1, strokeScale * 0.7), C_BLACK)
			local asp = Instance.new("UIAspectRatioConstraint")
			asp.AspectRatio = 1
			asp.Parent = gem
		end
	elseif theme.rainbow then
		for idx, gx in ipairs({ 0.06, 0.94 }) do
			local sp = mkLabel("Spark_" .. idx, "✦", UDim2.fromScale(0.08, 0.65), UDim2.fromScale(gx, 0.5), Color3.fromRGB(132, 248, 255), z0 + 5, banner, Vector2.new(0.5, 0.5))
			addTextStroke(sp, textStrokeScale * 0.8)
		end
	elseif theme.archivistIcons then
		local lIcon = mkLabel("ArchL", "⚓", UDim2.fromScale(0.10, 0.68), UDim2.fromScale(0.08, 0.5), Color3.fromRGB(236, 196, 108), z0 + 5, banner, Vector2.new(0.5, 0.5))
		addTextStroke(lIcon, textStrokeScale * 0.8)
		local rIcon = mkLabel("ArchR", "📖", UDim2.fromScale(0.10, 0.68), UDim2.fromScale(0.92, 0.5), Color3.fromRGB(236, 196, 108), z0 + 5, banner, Vector2.new(0.5, 0.5))
		addTextStroke(rIcon, textStrokeScale * 0.8)
	end

	local textW = if theme.archivistIcons or theme.rainbow then 0.74 else 0.86
	local titleLbl = mkLabel("BannerText", theme.text, UDim2.fromScale(textW, 0.68), UDim2.fromScale(0.50, 0.50), theme.textCol, z0 + 6, inner, Vector2.new(0.5, 0.5), Enum.Font.GothamBold)
	addTextStroke(titleLbl, textStrokeScale)
	if theme.rainbow then
		applyRainbowGrad(titleLbl)
	end

	return root
end

return TitleBadgeBuilder
