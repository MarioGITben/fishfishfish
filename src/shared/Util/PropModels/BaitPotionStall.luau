--!strict

-- Modular MagicaVoxel 3D Prop: Bait & Elixir Apothecary Stall
-- Deployed at Capo Peloro (Messina Town) and Trading Island (Grand Bazaar).
-- • Local origin Y = 0 sits flush on ground; local +Z faces customers.
-- • Matte SmoothPlastic / Metal brass / Neon glowing elixir vials, 0 Studs, 0 Z-fighting, < 140 parts.
-- • Tagged "NightLantern" / "NightLanternLight" for DioramaMotionController automatic Night-Tide lighting.

local CollectionService = game:GetService("CollectionService")

local PropKit = require(script.Parent:WaitForChild("PropKit"))

export type BaitStallSpec = {
	id: string,
	theme: "Messina" | "Trading",
	signTitle: string,
	signSubtitle: string,
	originCF: CFrame,
	parent: Instance?,
}

export type BuiltBaitStall = {
	model: Model,
	prompt: ProximityPrompt,
	promptAnchor: BasePart,
	npcStandCF: CFrame,
}

local BaitPotionStall = {}

local THEMES = {
	Messina = {
		woodMain = Color3.fromRGB(132, 82, 46),
		woodDark = Color3.fromRGB(78, 48, 28),
		woodLight = Color3.fromRGB(174, 118, 68),
		stoneBase = Color3.fromRGB(186, 174, 152),
		stoneTrim = Color3.fromRGB(146, 134, 114),
		awningA = Color3.fromRGB(188, 64, 48), -- Sicilian terracotta
		awningB = Color3.fromRGB(246, 236, 212), -- Sunlit cream
		cloth = Color3.fromRGB(152, 46, 38),
		brass = Color3.fromRGB(236, 190, 68),
		signAccent = Color3.fromRGB(246, 196, 76),
		lanternGlow = Color3.fromRGB(255, 216, 118),
	},
	Trading = {
		woodMain = Color3.fromRGB(142, 92, 48),
		woodDark = Color3.fromRGB(84, 52, 30),
		woodLight = Color3.fromRGB(188, 132, 74),
		stoneBase = Color3.fromRGB(204, 190, 158),
		stoneTrim = Color3.fromRGB(158, 144, 116),
		awningA = Color3.fromRGB(32, 154, 168), -- Bazaar ocean teal
		awningB = Color3.fromRGB(246, 194, 64), -- Saffron gold
		cloth = Color3.fromRGB(26, 118, 134),
		brass = Color3.fromRGB(244, 196, 72),
		signAccent = Color3.fromRGB(72, 228, 240),
		lanternGlow = Color3.fromRGB(255, 224, 132),
	},
}

function BaitPotionStall.build(spec: BaitStallSpec): BuiltBaitStall
	local theme = THEMES[spec.theme] or THEMES.Trading
	local origin = spec.originCF

	local model = Instance.new("Model")
	model.Name = spec.id
	model.ModelStreamingMode = Enum.ModelStreamingMode.Default

	local function add(
		name: string,
		size: Vector3,
		localCF: CFrame,
		color: Color3,
		mat: Enum.Material?,
		canCollide: boolean?,
		castShadow: boolean?,
		transparency: number?,
		shape: Enum.PartType?
	): Part
		return PropKit.makePart({
			name = name,
			size = size,
			cf = origin * localCF,
			color = color,
			mat = mat or Enum.Material.SmoothPlastic,
			canCollide = if canCollide ~= nil then canCollide else false,
			castShadow = if castShadow ~= nil then castShadow else false,
			transparency = transparency,
			shape = shape,
			parent = model,
		})
	end

	-- 1. Stepped stone plinth & timber floor deck (13.4W x 9.2D, Y = 0..0.46)
	local plinth = add("FloorPlinth", Vector3.new(13.4, 0.36, 9.2), CFrame.new(0, 0.18, 0), theme.stoneBase, nil, true, true)
	model.PrimaryPart = plinth
	add("PlinthTrim", Vector3.new(13.0, 0.12, 8.8), CFrame.new(0, 0.42, 0), theme.woodDark, nil, true, false)

	-- 2. Main Front Counter & Side Wing Counters (Customer side = +Z)
	add("CounterBody", Vector3.new(11.4, 2.9, 2.2), CFrame.new(0, 1.92, 2.55), theme.woodMain, nil, true, true)
	add("CounterTop", Vector3.new(12.0, 0.32, 2.65), CFrame.new(0, 3.53, 2.55), theme.woodLight, nil, true, true)
	add("CounterFrontPlankA", Vector3.new(11.1, 0.34, 0.14), CFrame.new(0, 1.15, 3.68), theme.woodDark)
	add("CounterFrontPlankB", Vector3.new(11.1, 0.34, 0.14), CFrame.new(0, 2.65, 3.68), theme.woodDark)
	-- Decorative woven front cloth runner (inset cleanly > 0.06 studs in front of counter face)
	add("FrontCloth", Vector3.new(4.2, 2.35, 0.12), CFrame.new(0, 2.15, 3.74), theme.cloth)
	add("FrontClothTrim", Vector3.new(4.2, 0.18, 0.14), CFrame.new(0, 0.96, 3.76), theme.brass, Enum.Material.Metal)

	-- 3. Four Sturdy Corner Timber Posts + Brass Base Collars + Upper Crossbeams
	local postCoords = {
		{ x = -5.9, z = 3.55, h = 8.4 },
		{ x = 5.9, z = 3.55, h = 8.4 },
		{ x = -5.9, z = -3.75, h = 9.4 },
		{ x = 5.9, z = -3.75, h = 9.4 },
	}
	for i, pc in ipairs(postCoords) do
		add("Post_" .. tostring(i), Vector3.new(0.62, pc.h, 0.62), CFrame.new(pc.x, 0.48 + pc.h * 0.5, pc.z), theme.woodDark, nil, true, true)
		add("PostCollar_" .. tostring(i), Vector3.new(0.76, 0.28, 0.76), CFrame.new(pc.x, 0.68, pc.z), theme.brass, Enum.Material.Metal)
	end
	add("FrontHeaderBeam", Vector3.new(12.6, 0.52, 0.52), CFrame.new(0, 8.68, 3.55), theme.woodDark, nil, false, true)
	add("RearHeaderBeam", Vector3.new(12.6, 0.52, 0.52), CFrame.new(0, 9.68, -3.75), theme.woodDark, nil, false, true)
	add("SideBeamL", Vector3.new(0.46, 0.46, 7.6), CFrame.new(-5.9, 9.18, -0.10) * CFrame.Angles(math.rad(-7.6), 0, 0), theme.woodDark)
	add("SideBeamR", Vector3.new(0.46, 0.46, 7.6), CFrame.new(5.9, 9.18, -0.10) * CFrame.Angles(math.rad(-7.6), 0, 0), theme.woodDark)

	-- 4. Sloped MagicaVoxel Striped Canopy (9 alternating slats, zero Z-fighting, peak Y ~ 10.6)
	local numStripes = 9
	local stripeW = 1.46
	for i = 1, numStripes do
		local x = (i - (numStripes + 1) * 0.5) * (stripeW + 0.04)
		local col = if i % 2 == 1 then theme.awningA else theme.awningB
		add(
			"CanopyStripe_" .. tostring(i),
			Vector3.new(stripeW, 0.28, 9.2),
			CFrame.new(x, 9.52, -0.05) * CFrame.Angles(math.rad(7.6), 0, 0),
			col,
			nil,
			false,
			true
		)
		-- Front scalloped valance flap
		add(
			"Valance_" .. tostring(i),
			Vector3.new(stripeW, 0.72, 0.18),
			CFrame.new(x, 8.62, 4.44),
			col
		)
	end
	add("CanopyRidgeCap", Vector3.new(13.5, 0.28, 0.42), CFrame.new(0, 10.24, -4.42), theme.brass, Enum.Material.Metal)

	-- 5. Rear Apothecary Backboard & Glowing Tiered Elixir Shelves (Z = -3.35)
	add("BackWall", Vector3.new(11.1, 6.2, 0.34), CFrame.new(0, 3.58, -3.65), theme.woodMain, nil, true, true)
	add("ShelfLower", Vector3.new(10.4, 0.24, 1.15), CFrame.new(0, 3.35, -3.00), theme.woodLight)
	add("ShelfUpper", Vector3.new(10.4, 0.24, 1.15), CFrame.new(0, 5.15, -3.00), theme.woodLight)

	-- Glowing Potion & Elixir Flasks arrayed along the two shelves (4 distinct tier colors!)
	local flaskColors = {
		Color3.fromRGB(62, 236, 138), -- Luck Potion (emerald)
		Color3.fromRGB(255, 198, 48), -- Mega Luck (gold)
		Color3.fromRGB(66, 220, 255), -- Sovereign Elixir (cyan)
		Color3.fromRGB(192, 98, 255), -- Abyssal Mythic (violet)
	}
	for row = 1, 2 do
		local shelfY = if row == 1 then 3.48 else 5.28
		for idx = 1, 6 do
			local fx = -4.2 + (idx - 1) * 1.68
			local fCol = flaskColors[((idx + row) % #flaskColors) + 1]
			add(
				string.format("ShelfFlask_%d_%d", row, idx),
				Vector3.new(0.68, 0.86, 0.68),
				CFrame.new(fx, shelfY + 0.44, -2.96),
				fCol,
				Enum.Material.Neon
			)
			add(
				string.format("ShelfCork_%d_%d", row, idx),
				Vector3.new(0.34, 0.24, 0.34),
				CFrame.new(fx, shelfY + 0.99, -2.96),
				Color3.fromRGB(186, 134, 78)
			)
		end
	end

	-- 6. Countertop Display Props: Glowing Counter Elixir Pair + Bait Buckets + Tackle Box
	-- Left Counter: Two showcase Luck Elixir vials on brass tray
	add("ShowcaseTray", Vector3.new(2.6, 0.14, 1.5), CFrame.new(-3.6, 3.76, 2.55), theme.brass, Enum.Material.Metal)
	add("CounterFlaskA", Vector3.new(0.76, 0.96, 0.76), CFrame.new(-4.15, 4.31, 2.55), Color3.fromRGB(66, 224, 255), Enum.Material.Neon)
	add("CounterFlaskACork", Vector3.new(0.36, 0.26, 0.36), CFrame.new(-4.15, 4.92, 2.55), Color3.fromRGB(188, 134, 78))
	add("CounterFlaskB", Vector3.new(0.84, 1.08, 0.84), CFrame.new(-3.05, 4.37, 2.55), Color3.fromRGB(192, 98, 255), Enum.Material.Neon)
	add("CounterFlaskBCork", Vector3.new(0.38, 0.28, 0.38), CFrame.new(-3.05, 5.05, 2.55), Color3.fromRGB(244, 198, 66), Enum.Material.Metal)

	-- Right Counter: Open Wooden Bait Crate + Glowing Bait Lures
	add("BaitCrate", Vector3.new(2.4, 0.88, 1.55), CFrame.new(3.55, 4.13, 2.55), theme.woodDark)
	add("BaitIceFill", Vector3.new(2.1, 0.24, 1.25), CFrame.new(3.55, 4.50, 2.55), Color3.fromRGB(186, 236, 248))
	add("BaitShrimpA", Vector3.new(0.46, 0.26, 0.46), CFrame.new(3.05, 4.72, 2.48), Color3.fromRGB(72, 238, 218), Enum.Material.Neon)
	add("BaitSquidB", Vector3.new(0.46, 0.26, 0.46), CFrame.new(3.60, 4.72, 2.66), Color3.fromRGB(255, 162, 54), Enum.Material.Neon)
	add("BaitLureC", Vector3.new(0.46, 0.26, 0.46), CFrame.new(4.12, 4.72, 2.45), Color3.fromRGB(255, 210, 52), Enum.Material.Neon)

	-- Side Floor Bait Barrels (Left & Right flanks inside footprint)
	for _, bx in ipairs({ -4.85, 4.85 }) do
		add("BaitBarrel_" .. tostring(bx > 0 and "R" or "L"), Vector3.new(1.55, 2.1, 1.55), CFrame.new(bx, 1.52, 0.45), theme.woodMain, nil, false, false, nil, Enum.PartType.Cylinder)
		add("BarrelHoop_" .. tostring(bx > 0 and "R" or "L"), Vector3.new(1.64, 0.20, 1.64), CFrame.new(bx, 2.05, 0.45), theme.brass, Enum.Material.Metal)
	end

	-- 7. Twin Hanging Brass Night Lanterns (tagged for DioramaMotionController dark-only glow!)
	for _, lx in ipairs({ -4.65, 4.65 }) do
		local tagSuffix = if lx < 0 then "L" else "R"
		add("LanternChain_" .. tagSuffix, Vector3.new(0.14, 0.95, 0.14), CFrame.new(lx, 7.98, 3.85), theme.brass, Enum.Material.Metal)
		add("LanternCap_" .. tagSuffix, Vector3.new(0.92, 0.24, 0.92), CFrame.new(lx, 7.42, 3.85), theme.brass, Enum.Material.Metal)
		local orb = add("LanternOrb_" .. tagSuffix, Vector3.new(0.68, 0.84, 0.68), CFrame.new(lx, 6.88, 3.85), theme.lanternGlow, Enum.Material.Neon)
		add("LanternBase_" .. tagSuffix, Vector3.new(0.84, 0.20, 0.84), CFrame.new(lx, 6.38, 3.85), theme.brass, Enum.Material.Metal)
		CollectionService:AddTag(orb, "NightLantern")

		local light = Instance.new("PointLight")
		light.Name = "StallLanternLight"
		light.Color = theme.lanternGlow
		light.Brightness = 1.65
		light.Range = 22
		light.Shadows = false
		light.Parent = orb
		CollectionService:AddTag(light, "NightLanternLight")
	end

	-- 8. Crest Signboard Anchor + Wood-and-Brass World Signboard
	local signAnchor = add("SignAnchor", Vector3.new(6.8, 1.2, 0.28), CFrame.new(0, 9.65, 3.92), theme.woodDark)
	add("SignBrassTrim", Vector3.new(7.04, 1.38, 0.18), CFrame.new(0, 9.65, 3.84), theme.brass, Enum.Material.Metal)
	local sign = PropKit.createWorldSignboard({
		name = "BaitShopSignboard",
		parent = signAnchor,
		size = UDim2.fromOffset(250, 56),
		studsOffset = Vector3.new(0, 1.8, 0),
		maxDistance = 68,
		text = spec.signTitle .. "\n" .. spec.signSubtitle,
		textColor = Color3.fromRGB(255, 240, 186),
		textScaled = true,
		accentColor = theme.signAccent,
	})
	sign.billboard.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- 9. Invisible Customer Interaction Anchor + BaitPotionShopPrompt
	local promptAnchor = add("PromptAnchor", Vector3.new(2.0, 2.0, 2.0), CFrame.new(0, 3.8, 3.65), theme.woodMain, nil, false, false, 1)
	promptAnchor:SetAttribute("StoreId", spec.id)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BaitPotionShopPrompt"
	prompt.ObjectText = spec.signTitle
	prompt.ActionText = "Open Store"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt:SetAttribute("StoreId", spec.id)
	prompt.Parent = promptAnchor

	model:SetAttribute("StoreId", spec.id)
	if spec.parent then
		model.Parent = spec.parent
	end

	-- Shopkeeper NPC stands right behind the counter facing customers (+Z)
	local npcStandCF = origin * CFrame.new(0, 0.48, -0.35) * CFrame.Angles(0, math.pi, 0)

	return {
		model = model,
		prompt = prompt,
		promptAnchor = promptAnchor,
		npcStandCF = npcStandCF,
	}
end

return BaitPotionStall
