--!strict

-- Shared Pixel-Art Title Badge Factory (used by both Server TitleService overhead Billboards & Client BagController Titles Tab):
-- Recreates the 4 handcrafted pixel-RPG badges (HarborArchivist, SovereignOfTheTides, PrismOfTheFirstSea, AbyssalLaureate)
-- plus cohesive matching pixel emblems for OceanLegend and MythicChampion.

local CollectionService = game:GetService("CollectionService")

export type BadgeMode = "Overhead" | "Card" | "Banner"

local TitleBadgeBuilder = {}

local C_BLACK = Color3.fromRGB(16, 12, 10)

local function addStroke(parent: GuiObject, thickness: number, color: Color3, transparency: number?)
	local st = Instance.new("UIStroke")
	st.Thickness = thickness
	st.Color = color
	st.LineJoinMode = Enum.LineJoinMode.Miter
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Transparency = transparency or 0
	st.Parent = parent
	return st
end

local function addTextStroke(lbl: TextLabel, thickness: number, color: Color3?)
	local st = Instance.new("UIStroke")
	st.Thickness = thickness
	st.Color = color or C_BLACK
	st.LineJoinMode = Enum.LineJoinMode.Miter
	st.Parent = lbl
	return st
end

local function mkBox(name: string, size: UDim2, pos: UDim2, col: Color3, z: number, parent: Instance, anchor: Vector2?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.AnchorPoint = anchor or Vector2.new(0, 0)
	f.BackgroundColor3 = col
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function mkLabel(name: string, text: string, size: UDim2, pos: UDim2, col: Color3, z: number, parent: Instance, anchor: Vector2?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Size = size
	l.Position = pos
	l.AnchorPoint = anchor or Vector2.new(0, 0)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.Arcade
	l.Text = text
	l.TextColor3 = col
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.ZIndex = z
	l.Parent = parent
	return l
end

function TitleBadgeBuilder.build(titleId: string, parent: Instance, mode: BadgeMode?, baseZIndex: number?): Frame
	local m = mode or "Overhead"
	local z0 = baseZIndex or 10
	local strokeScale = if m == "Overhead" then 2.2 elseif m == "Card" then 1.8 else 1.5
	local textStrokeScale = if m == "Overhead" then 2.6 elseif m == "Card" then 2.0 else 1.8

	local root = Instance.new("Frame")
	root.Name = "PixelTitleBadge_" .. titleId
	root.Size = UDim2.fromScale(1, 1)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.BackgroundTransparency = 1
	root.ZIndex = z0
	root:SetAttribute("TitleId", titleId)
	root.Parent = parent

	if titleId == "HarborArchivist" then
		-- Hanging Wooden Signboard + Left Blue Hardcover Book
		root:SetAttribute("SwayBadge", true)
		CollectionService:AddTag(root, "AnimatedTitleBadge")

		-- Two top wooden hanging pegs
		for _, px in ipairs({ 0.22, 0.78 }) do
			local peg = mkBox("Peg", UDim2.fromScale(0.032, 0.14), UDim2.fromScale(px, 0.04), Color3.fromRGB(168, 94, 27), z0 + 1, root, Vector2.new(0.5, 0))
			addStroke(peg, strokeScale, C_BLACK)
		end

		-- Main oak signboard with dark drop shadow
		mkBox("BoardShadow", UDim2.fromScale(0.84, 0.72), UDim2.fromScale(0.52, 0.57), C_BLACK, z0 + 1, root, Vector2.new(0.5, 0.5))
		local board = mkBox("OakBoard", UDim2.fromScale(0.84, 0.72), UDim2.fromScale(0.52, 0.53), Color3.fromRGB(201, 120, 40), z0 + 2, root, Vector2.new(0.5, 0.5))
		addStroke(board, strokeScale, C_BLACK)

		-- 3 horizontal wood-grain plank strips
		for _, gy in ipairs({ 0.24, 0.54, 0.82 }) do
			mkBox("Grain", UDim2.fromScale(0.96, 0.07), UDim2.fromScale(0.5, gy), Color3.fromRGB(162, 88, 24), z0 + 3, board, Vector2.new(0.5, 0.5))
		end

		-- Overlapping left-edge blue hardcover book
		local book = mkBox("Book", UDim2.fromScale(0.14, 0.62), UDim2.fromScale(0.02, 0.50), Color3.fromRGB(38, 146, 242), z0 + 4, board, Vector2.new(0.5, 0.5))
		addStroke(book, strokeScale, C_BLACK)
		mkBox("BookPages", UDim2.fromScale(0.32, 0.94), UDim2.fromScale(0.82, 0.5), Color3.fromRGB(255, 244, 210), z0 + 5, book, Vector2.new(0.5, 0.5))

		local l1 = mkLabel("TopWord", "HARBOR", UDim2.fromScale(0.70, 0.30), UDim2.fromScale(0.54, 0.28), Color3.fromRGB(255, 255, 255), z0 + 6, board, Vector2.new(0.5, 0.5))
		addTextStroke(l1, textStrokeScale)
		local l2 = mkLabel("MainWord", "ARCHIVIST", UDim2.fromScale(0.82, 0.38), UDim2.fromScale(0.54, 0.64), Color3.fromRGB(255, 244, 204), z0 + 6, board, Vector2.new(0.5, 0.5))
		addTextStroke(l2, textStrokeScale)

	elseif titleId == "SovereignOfTheTides" then
		-- Royal Navy Plaque + Double Gold Pixel Border + 3-Prong Crown + Checkered Turquoise Strip
		CollectionService:AddTag(root, "AnimatedTitleBadge")
		mkBox("Shadow", UDim2.fromScale(0.88, 0.72), UDim2.fromScale(0.5, 0.59), C_BLACK, z0 + 1, root, Vector2.new(0.5, 0.5))
		local plaque = mkBox("NavyPlaque", UDim2.fromScale(0.88, 0.72), UDim2.fromScale(0.5, 0.54), Color3.fromRGB(16, 44, 72), z0 + 2, root, Vector2.new(0.5, 0.5))
		addStroke(plaque, strokeScale * 1.1, Color3.fromRGB(255, 210, 63))

		local inner = mkBox("InnerBorder", UDim2.fromScale(0.95, 0.88), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(16, 44, 72), z0 + 3, plaque, Vector2.new(0.5, 0.5))
		addStroke(inner, math.max(1.2, strokeScale * 0.7), Color3.fromRGB(255, 210, 63))

		-- 3-prong pixel golden crown on top border
		local crownCenter = mkBox("CrownMid", UDim2.fromScale(0.06, 0.24), UDim2.fromScale(0.50, 0.04), Color3.fromRGB(255, 210, 63), z0 + 5, root, Vector2.new(0.5, 0))
		addStroke(crownCenter, strokeScale * 0.8, C_BLACK)
		local crownL = mkBox("CrownL", UDim2.fromScale(0.05, 0.16), UDim2.fromScale(0.43, 0.10), Color3.fromRGB(255, 210, 63), z0 + 5, root, Vector2.new(0.5, 0))
		addStroke(crownL, strokeScale * 0.8, C_BLACK)
		local crownR = mkBox("CrownR", UDim2.fromScale(0.05, 0.16), UDim2.fromScale(0.57, 0.10), Color3.fromRGB(255, 210, 63), z0 + 5, root, Vector2.new(0.5, 0))
		addStroke(crownR, strokeScale * 0.8, C_BLACK)

		-- Checkered turquoise-cyan tide strip at bottom interior
		local tideStrip = mkBox("TideStrip", UDim2.fromScale(0.94, 0.14), UDim2.fromScale(0.5, 0.88), Color3.fromRGB(27, 168, 200), z0 + 4, inner, Vector2.new(0.5, 0.5))
		local segCount = 12
		for i = 0, segCount - 1 do
			local seg = mkBox(
				"TideCell_" .. i,
				UDim2.fromScale(1 / segCount, 1),
				UDim2.fromScale(i / segCount, 0),
				if i % 2 == 0 then Color3.fromRGB(48, 214, 236) else Color3.fromRGB(24, 156, 188),
				z0 + 5,
				tideStrip
			)
			seg:SetAttribute("TideIdx", i)
		end

		local l1 = mkLabel("MainWord", "SOVEREIGN", UDim2.fromScale(0.82, 0.36), UDim2.fromScale(0.5, 0.30), Color3.fromRGB(255, 210, 63), z0 + 6, inner, Vector2.new(0.5, 0.5))
		addTextStroke(l1, textStrokeScale)
		local l2 = mkLabel("SubWord", "OF THE TIDES", UDim2.fromScale(0.70, 0.24), UDim2.fromScale(0.5, 0.62), Color3.fromRGB(124, 238, 255), z0 + 6, inner, Vector2.new(0.5, 0.5))
		addTextStroke(l2, textStrokeScale)

	elseif titleId == "PrismOfTheFirstSea" then
		-- Background-free floating layout: 3 rotated diamond gems + rainbow P R I S M + 5-segment rainbow bar
		CollectionService:AddTag(root, "AnimatedTitleBadge")

		local gemSpecs = {
			{ x = 0.42, y = 0.16, sz = 0.09, col = Color3.fromRGB(104, 240, 255) },
			{ x = 0.50, y = 0.14, sz = 0.125, col = Color3.fromRGB(255, 100, 180) },
			{ x = 0.58, y = 0.16, sz = 0.09, col = Color3.fromRGB(255, 226, 82) },
		}
		for idx, gs in ipairs(gemSpecs) do
			local gem = mkBox("Gem_" .. idx, UDim2.fromScale(gs.sz, gs.sz * 1.45), UDim2.fromScale(gs.x, gs.y), gs.col, z0 + 3, root, Vector2.new(0.5, 0.5))
			gem.Rotation = 45
			addStroke(gem, strokeScale * 0.85, C_BLACK)
			local aspect = Instance.new("UIAspectRatioConstraint")
			aspect.AspectRatio = 1
			aspect.Parent = gem
		end

		-- Individual rainbow letters P R I S M
		local letters = { "P", "R", "I", "S", "M" }
		local lCols = {
			Color3.fromRGB(255, 94, 126),
			Color3.fromRGB(255, 152, 56),
			Color3.fromRGB(255, 224, 72),
			Color3.fromRGB(76, 224, 122),
			Color3.fromRGB(76, 168, 255),
		}
		local prismRow = mkBox("PrismLetters", UDim2.fromScale(0.68, 0.38), UDim2.fromScale(0.5, 0.44), C_BLACK, z0 + 3, root, Vector2.new(0.5, 0.5))
		prismRow.BackgroundTransparency = 1
		for i, ch in ipairs(letters) do
			local l = mkLabel("L_" .. i, ch, UDim2.fromScale(0.20, 1), UDim2.fromScale((i - 1) * 0.20, 0), lCols[i], z0 + 4, prismRow)
			addTextStroke(l, textStrokeScale * 1.15)
		end

		-- 5-segment horizontal rainbow bar at bottom
		local bar = mkBox("RainbowBar", UDim2.fromScale(0.84, 0.25), UDim2.fromScale(0.5, 0.78), C_BLACK, z0 + 3, root, Vector2.new(0.5, 0.5))
		addStroke(bar, strokeScale, C_BLACK)
		for i = 1, 5 do
			mkBox("Seg_" .. i, UDim2.fromScale(0.20, 1), UDim2.fromScale((i - 1) * 0.20, 0), lCols[i], z0 + 4, bar)
		end
		local sub = mkLabel("SubWord", "OF THE FIRST SEA", UDim2.fromScale(0.92, 0.72), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(16, 16, 20), z0 + 6, bar, Vector2.new(0.5, 0.5))
		sub.Font = Enum.Font.Arcade

	elseif titleId == "AbyssalLaureate" then
		-- Deep Midnight Abyssal Plaque + Neon-Aqua Border + 5 Stepped Side Fin Pixels + Top-Right Angler Lure
		CollectionService:AddTag(root, "AnimatedTitleBadge")

		local plaque = mkBox("AbyssPlaque", UDim2.fromScale(0.78, 0.68), UDim2.fromScale(0.5, 0.58), Color3.fromRGB(10, 22, 40), z0 + 2, root, Vector2.new(0.5, 0.5))
		addStroke(plaque, strokeScale * 1.15, Color3.fromRGB(54, 232, 216))

		-- Top-right anglerfish lure antenna + glowing gold lantern
		mkBox("LureStem", UDim2.fromScale(0.016, 0.16), UDim2.fromScale(0.76, 0.16), Color3.fromRGB(54, 232, 216), z0 + 3, root, Vector2.new(0.5, 0.5))
		local lanternGlow = mkBox("LureHalo", UDim2.fromScale(0.11, 0.22), UDim2.fromScale(0.76, 0.08), Color3.fromRGB(255, 224, 102), z0 + 2, root, Vector2.new(0.5, 0.5))
		lanternGlow.BackgroundTransparency = 0.65
		local lantern = mkBox("LureBulb", UDim2.fromScale(0.055, 0.11), UDim2.fromScale(0.76, 0.08), Color3.fromRGB(255, 228, 112), z0 + 4, root, Vector2.new(0.5, 0.5))
		lantern:SetAttribute("PulseLure", true)

		-- 5 stepped cyan side fin pixels on left & right flanks
		local sideXOffsets = { 0.038, 0.052, 0.064, 0.052, 0.038 }
		for i = 1, 5 do
			local fy = 0.30 + (i - 1) * 0.14
			local off = sideXOffsets[i]
			local pL = mkBox("FinL_" .. i, UDim2.fromScale(0.032, 0.075), UDim2.fromScale(0.11 - off, fy), Color3.fromRGB(54, 232, 216), z0 + 3, root, Vector2.new(0.5, 0.5))
			addStroke(pL, math.max(1, strokeScale * 0.65), C_BLACK)
			local pR = mkBox("FinR_" .. i, UDim2.fromScale(0.032, 0.075), UDim2.fromScale(0.89 + off, fy), Color3.fromRGB(54, 232, 216), z0 + 3, root, Vector2.new(0.5, 0.5))
			addStroke(pR, math.max(1, strokeScale * 0.65), C_BLACK)
		end

		local l1 = mkLabel("MainWord", "ABYSSAL", UDim2.fromScale(0.76, 0.42), UDim2.fromScale(0.5, 0.36), Color3.fromRGB(100, 244, 255), z0 + 5, plaque, Vector2.new(0.5, 0.5))
		addTextStroke(l1, textStrokeScale, Color3.fromRGB(14, 58, 78))
		local l2 = mkLabel("SubWord", "LAUREATE", UDim2.fromScale(0.56, 0.24), UDim2.fromScale(0.5, 0.72), Color3.fromRGB(255, 255, 255), z0 + 5, plaque, Vector2.new(0.5, 0.5))
		addTextStroke(l2, textStrokeScale)

	elseif titleId == "OceanLegend" then
		-- Golden-Yellow LEGO Brick Plaque (#FFD23F) + 4 Golden Top Studs + Top-Right Rainbow Prism Diamond
		CollectionService:AddTag(root, "AnimatedTitleBadge")

		-- 4 golden LEGO studs along the top rim
		for i, sx in ipairs({ 0.22, 0.40, 0.58, 0.76 }) do
			local stud = mkBox("LegoStud_" .. i, UDim2.fromScale(0.11, 0.14), UDim2.fromScale(sx, 0.14), Color3.fromRGB(255, 210, 63), z0 + 1, root, Vector2.new(0.5, 0.5))
			addStroke(stud, strokeScale * 0.9, C_BLACK)
			mkBox("StudTop_" .. i, UDim2.fromScale(0.84, 0.35), UDim2.fromScale(0.5, 0.24), Color3.fromRGB(255, 240, 138), z0 + 2, stud, Vector2.new(0.5, 0.5))
		end

		mkBox("BrickShadow", UDim2.fromScale(0.88, 0.68), UDim2.fromScale(0.50, 0.61), C_BLACK, z0 + 1, root, Vector2.new(0.5, 0.5))
		local plaque = mkBox("OceanPlaque", UDim2.fromScale(0.88, 0.68), UDim2.fromScale(0.50, 0.56), Color3.fromRGB(255, 210, 63), z0 + 2, root, Vector2.new(0.5, 0.5))
		addStroke(plaque, strokeScale * 1.1, C_BLACK)

		-- Top bright bevel + bottom shaded bevel
		mkBox("TopBevel", UDim2.fromScale(0.98, 0.12), UDim2.fromScale(0.5, 0.07), Color3.fromRGB(255, 240, 138), z0 + 3, plaque, Vector2.new(0.5, 0.5))
		mkBox("BotShade", UDim2.fromScale(0.98, 0.16), UDim2.fromScale(0.5, 0.91), Color3.fromRGB(212, 160, 23), z0 + 3, plaque, Vector2.new(0.5, 0.5))

		-- Top-right 45-degree rainbow prism diamond gem overlapping the corner
		local prismGem = mkBox("PrismGem", UDim2.fromScale(0.085, 0.18), UDim2.fromScale(0.93, 0.22), Color3.fromRGB(255, 255, 255), z0 + 5, root, Vector2.new(0.5, 0.5))
		prismGem.Rotation = 45
		addStroke(prismGem, strokeScale * 0.9, C_BLACK)
		local prismAspect = Instance.new("UIAspectRatioConstraint")
		prismAspect.AspectRatio = 1
		prismAspect.Parent = prismGem
		local prismGrad = Instance.new("UIGradient")
		prismGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 92, 138)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 224, 72)),
			ColorSequenceKeypoint.new(0.7, Color3.fromRGB(76, 224, 122)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(82, 210, 255)),
		})
		prismGrad.Rotation = 45
		prismGrad.Parent = prismGem

		local l1 = mkLabel("MainWord", "OCEAN", UDim2.fromScale(0.76, 0.42), UDim2.fromScale(0.5, 0.34), Color3.fromRGB(255, 248, 220), z0 + 6, plaque, Vector2.new(0.5, 0.5))
		addTextStroke(l1, textStrokeScale * 1.1)
		local l2 = mkLabel("SubWord", "LEGEND", UDim2.fromScale(0.68, 0.30), UDim2.fromScale(0.5, 0.71), Color3.fromRGB(100, 232, 255), z0 + 6, plaque, Vector2.new(0.5, 0.5))
		addTextStroke(l2, textStrokeScale * 1.05)

	else
		-- MythicChampion: Deep Dark-Violet Plaque (#220C3A) + Double Neon-Pink Border + Top Golden Trophy + Left/Right Gold Diamonds
		CollectionService:AddTag(root, "AnimatedTitleBadge")

		mkBox("Shadow", UDim2.fromScale(0.88, 0.68), UDim2.fromScale(0.5, 0.61), C_BLACK, z0 + 1, root, Vector2.new(0.5, 0.5))
		local plaque = mkBox("MythicPlaque", UDim2.fromScale(0.88, 0.68), UDim2.fromScale(0.5, 0.56), Color3.fromRGB(34, 12, 58), z0 + 2, root, Vector2.new(0.5, 0.5))
		addStroke(plaque, strokeScale * 1.1, Color3.fromRGB(255, 100, 180))

		local inner = mkBox("InnerBorder", UDim2.fromScale(0.95, 0.87), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(34, 12, 58), z0 + 3, plaque, Vector2.new(0.5, 0.5))
		addStroke(inner, math.max(1.2, strokeScale * 0.75), Color3.fromRGB(255, 100, 180))

		-- Top-center pixel-art Golden Trophy Cup rising above top border
		local cupBody = mkBox("TrophyCup", UDim2.fromScale(0.12, 0.19), UDim2.fromScale(0.50, 0.11), Color3.fromRGB(255, 210, 63), z0 + 5, root, Vector2.new(0.5, 0.5))
		addStroke(cupBody, strokeScale * 0.85, C_BLACK)
		mkBox("TrophyHighlight", UDim2.fromScale(0.28, 0.72), UDim2.fromScale(0.32, 0.5), Color3.fromRGB(255, 240, 148), z0 + 6, cupBody, Vector2.new(0.5, 0.5))
		local handleL = mkBox("TrophyHandleL", UDim2.fromScale(0.032, 0.11), UDim2.fromScale(0.425, 0.11), Color3.fromRGB(240, 178, 36), z0 + 4, root, Vector2.new(0.5, 0.5))
		addStroke(handleL, strokeScale * 0.75, C_BLACK)
		local handleR = mkBox("TrophyHandleR", UDim2.fromScale(0.032, 0.11), UDim2.fromScale(0.575, 0.11), Color3.fromRGB(240, 178, 36), z0 + 4, root, Vector2.new(0.5, 0.5))
		addStroke(handleR, strokeScale * 0.75, C_BLACK)
		local cupStem = mkBox("TrophyStem", UDim2.fromScale(0.036, 0.07), UDim2.fromScale(0.50, 0.22), Color3.fromRGB(224, 162, 28), z0 + 5, root, Vector2.new(0.5, 0.5))
		addStroke(cupStem, strokeScale * 0.75, C_BLACK)
		local cupBase = mkBox("TrophyBase", UDim2.fromScale(0.11, 0.055), UDim2.fromScale(0.50, 0.27), Color3.fromRGB(255, 210, 63), z0 + 5, root, Vector2.new(0.5, 0.5))
		addStroke(cupBase, strokeScale * 0.8, C_BLACK)

		-- Left & right rotated 45-degree golden diamond gems
		for idx, gx in ipairs({ 0.055, 0.945 }) do
			local gem = mkBox("SideGem_" .. idx, UDim2.fromScale(0.065, 0.14), UDim2.fromScale(gx, 0.56), Color3.fromRGB(255, 214, 72), z0 + 5, root, Vector2.new(0.5, 0.5))
			gem.Rotation = 45
			addStroke(gem, strokeScale * 0.85, C_BLACK)
			local gAspect = Instance.new("UIAspectRatioConstraint")
			gAspect.AspectRatio = 1
			gAspect.Parent = gem
		end

		local l1 = mkLabel("MainWord", "MYTHIC", UDim2.fromScale(0.76, 0.42), UDim2.fromScale(0.5, 0.36), Color3.fromRGB(255, 100, 180), z0 + 6, inner, Vector2.new(0.5, 0.5))
		addTextStroke(l1, textStrokeScale * 1.1)
		local l2 = mkLabel("SubWord", "CHAMPION", UDim2.fromScale(0.74, 0.29), UDim2.fromScale(0.5, 0.73), Color3.fromRGB(100, 232, 255), z0 + 6, inner, Vector2.new(0.5, 0.5))
		addTextStroke(l2, textStrokeScale * 1.05)
	end

	return root
end

return TitleBadgeBuilder
