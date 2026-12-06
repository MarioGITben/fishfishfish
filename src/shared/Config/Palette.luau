--!strict

-- MagicaVoxel Clean Dark Voxel (Flat Retro Pixel-RPG) UI Palette:
-- • Neutral dark charcoal/slate 0px double-bordered pixel boxes
-- • Zero gloss strips, zero soft gradients — pure crisp matte pixel fills & Miter borders
-- • Enum.Font.Arcade pixel headers/badges/numbers + clean GothamBold body copy
return {
	Colors = {
		Water = Color3.fromRGB(46, 198, 226),
		WaterDeep = Color3.fromRGB(28, 152, 196),
		DockWood = Color3.fromRGB(198, 118, 52),
		DockWoodDark = Color3.fromRGB(138, 78, 30),
		GrassLand = Color3.fromRGB(116, 208, 72),
		Sand = Color3.fromRGB(246, 218, 132),
		Highlight = Color3.fromRGB(245, 200, 66),
		HighlightDark = Color3.fromRGB(174, 128, 24),
		DangerAlert = Color3.fromRGB(228, 66, 66),
		Success = Color3.fromRGB(62, 194, 108),
		NeutralWhite = Color3.fromRGB(242, 244, 248),
		NeutralLight = Color3.fromRGB(156, 166, 186),
		PanelBg = Color3.fromRGB(26, 29, 36),
		PanelDark = Color3.fromRGB(36, 41, 52),
		OutlineDark = Color3.fromRGB(10, 12, 16),

		-- Clean Dark Voxel Core Tokens (backward-compatible keys across all 11 modals!)
		DarkPanelBg = Color3.fromRGB(26, 29, 36),
		DarkCardBg = Color3.fromRGB(36, 41, 52),
		DarkInnerBg = Color3.fromRGB(18, 21, 28),
		DarkMutedText = Color3.fromRGB(156, 166, 186),
		HeaderSky = Color3.fromRGB(48, 148, 218),
		HeaderRed = Color3.fromRGB(214, 62, 66),
		HeaderGold = Color3.fromRGB(232, 168, 42),
		HeaderPurple = Color3.fromRGB(142, 86, 224),
		HeaderGreen = Color3.fromRGB(58, 188, 106),
		CloseRed = Color3.fromRGB(218, 62, 66),

		-- Dedicated Voxel Pixel-Frame Signature Tokens
		PixelBorder = Color3.fromRGB(68, 77, 96),
		PixelCorner = Color3.fromRGB(112, 124, 150),
		HarborBrass = Color3.fromRGB(245, 200, 66),
		HarborBrassDark = Color3.fromRGB(158, 108, 26),
		SeafoamRim = Color3.fromRGB(92, 208, 214),
		SailCream = Color3.fromRGB(242, 244, 248),
		SlateSilver = Color3.fromRGB(92, 102, 122),
		CardHoverBg = Color3.fromRGB(48, 55, 70),
		BackdropSea = Color3.fromRGB(8, 10, 14),
	},

	Zones = {
		ShallowDock = {
			primary = Color3.fromRGB(214, 128, 62),
			water = Color3.fromRGB(78, 206, 238),
			accent = Color3.fromRGB(255, 212, 48),
		},
		CoralBay = {
			primary = Color3.fromRGB(255, 112, 166),
			water = Color3.fromRGB(40, 204, 196),
			accent = Color3.fromRGB(255, 222, 72),
		},
	},

	Fonts = {
		Heading = Font.fromEnum(Enum.Font.Arcade),
		Banner = Font.fromEnum(Enum.Font.Arcade),
		Body = Font.fromEnum(Enum.Font.GothamBold),
	},

	UI = {
		CornerRadius = UDim.new(0, 0),
		SmallCornerRadius = UDim.new(0, 0),
		CardCornerRadius = UDim.new(0, 0),
		StrokeThickness = 2.5,
		ThickStroke = 3,
	},
}
