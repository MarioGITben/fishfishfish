--!strict

-- Chunky Brick Cartoon color palette and fonts from Part 2 §3 & §7
return {
	Colors = {
		Water = Color3.fromRGB(46, 198, 226),
		WaterDeep = Color3.fromRGB(28, 152, 196),
		DockWood = Color3.fromRGB(214, 128, 62),
		DockWoodDark = Color3.fromRGB(168, 94, 42),
		GrassLand = Color3.fromRGB(116, 208, 72),
		Sand = Color3.fromRGB(246, 218, 132),
		Highlight = Color3.fromRGB(255, 212, 48),
		HighlightDark = Color3.fromRGB(214, 154, 16),
		DangerAlert = Color3.fromRGB(244, 78, 56),
		Success = Color3.fromRGB(76, 210, 96),
		NeutralWhite = Color3.fromRGB(250, 252, 255),
		NeutralLight = Color3.fromRGB(224, 232, 242),
		PanelBg = Color3.fromRGB(244, 248, 255),
		PanelDark = Color3.fromRGB(42, 54, 76),
		OutlineDark = Color3.fromRGB(32, 40, 56),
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
		CornerRadius = UDim.new(0, 14),
		SmallCornerRadius = UDim.new(0, 10),
		StrokeThickness = 3,
		ThickStroke = 4,
	},
}
