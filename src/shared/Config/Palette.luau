--!strict

-- Chunky Brick Cartoon + Modern Dark-Slate Vibrant Simulator UI Palette
return {
	Colors = {
		Water = Color3.fromRGB(46, 198, 226),
		WaterDeep = Color3.fromRGB(28, 152, 196),
		DockWood = Color3.fromRGB(224, 134, 52),
		DockWoodDark = Color3.fromRGB(168, 94, 42),
		GrassLand = Color3.fromRGB(116, 208, 72),
		Sand = Color3.fromRGB(246, 218, 132),
		Highlight = Color3.fromRGB(255, 206, 42),
		HighlightDark = Color3.fromRGB(214, 154, 16),
		DangerAlert = Color3.fromRGB(238, 62, 56),
		Success = Color3.fromRGB(68, 214, 88),
		NeutralWhite = Color3.fromRGB(250, 252, 255),
		NeutralLight = Color3.fromRGB(164, 174, 192),
		PanelBg = Color3.fromRGB(28, 31, 40),
		PanelDark = Color3.fromRGB(38, 43, 56),
		OutlineDark = Color3.fromRGB(14, 16, 22),

		-- Modern Dark-Slate Simulator Tokens (matching reference screenshots)
		DarkPanelBg = Color3.fromRGB(26, 29, 38),
		DarkCardBg = Color3.fromRGB(40, 45, 58),
		DarkInnerBg = Color3.fromRGB(18, 20, 27),
		DarkMutedText = Color3.fromRGB(178, 188, 206),
		HeaderSky = Color3.fromRGB(36, 178, 255),
		HeaderRed = Color3.fromRGB(228, 42, 42),
		HeaderGold = Color3.fromRGB(242, 162, 28),
		HeaderPurple = Color3.fromRGB(146, 62, 242),
		HeaderGreen = Color3.fromRGB(46, 196, 86),
		CloseRed = Color3.fromRGB(232, 42, 42),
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
		Heading = Font.fromEnum(Enum.Font.FredokaOne),
		Banner = Font.fromEnum(Enum.Font.LuckiestGuy),
		Body = Font.fromEnum(Enum.Font.FredokaOne),
	},

	UI = {
		CornerRadius = UDim.new(0, 12),
		SmallCornerRadius = UDim.new(0, 8),
		StrokeThickness = 3,
		ThickStroke = 3.5,
	},
}
