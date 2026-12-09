--!strict

-- Reusable Modular Prop: AquariumTank (Lv.1..4 Panoramic Plot Fish Aquariums)
-- Used by both HarborPropBuilder (live Plot world stations) and ShopPreviewBuilder (3D UI previews).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local HarborConfig = require(Shared.Config.Harbor)
local MagicaVoxelKit = require(Shared.Util.MagicaVoxelKit)
local PropKit = require(script.Parent.PropKit)

local makePart = PropKit.makePart

local AquariumTank = {}

function AquariumTank.build(anchorCF: CFrame, level: number)
	local lvl = math.clamp(math.floor(level or 1), 1, 4)
	local model = Instance.new("Model")
	model.Name = "AquariumTank_Lv" .. tostring(lvl)

	local aqCfg = HarborConfig.Aquarium
	local basePad = aqCfg.basePad or 0.8
	local dims = {
		[1] = { w = aqCfg.tankWidths[1], h = 8.4,  d = aqCfg.tankDepths[1], baseH = 2.4, baseCol = Color3.fromRGB(168, 110, 56),  trimCol = Color3.fromRGB(116, 72, 34),  trimMat = Enum.Material.SmoothPlastic, waterCol = Color3.fromRGB(42, 184, 218) },
		[2] = { w = aqCfg.tankWidths[2], h = 9.8,  d = aqCfg.tankDepths[2], baseH = 2.6, baseCol = Color3.fromRGB(148, 160, 176), trimCol = Color3.fromRGB(42, 178, 206), trimMat = Enum.Material.SmoothPlastic, waterCol = Color3.fromRGB(32, 192, 224) },
		[3] = { w = aqCfg.tankWidths[3], h = 11.4, d = aqCfg.tankDepths[3], baseH = 2.8, baseCol = Color3.fromRGB(54, 48, 56),    trimCol = Color3.fromRGB(38, 168, 160), trimMat = Enum.Material.Marble,        waterCol = Color3.fromRGB(28, 178, 220) },
		[4] = { w = aqCfg.tankWidths[4], h = 13.2, d = aqCfg.tankDepths[4], baseH = 3.0, baseCol = Color3.fromRGB(26, 46, 98),    trimCol = Color3.fromRGB(238, 184, 42), trimMat = Enum.Material.Metal,         waterCol = Color3.fromRGB(32, 196, 232) },
	}
	local cfg = dims[lvl]

	local base = makePart({
		name = "TankBase",
		size = Vector3.new(cfg.w + basePad, cfg.baseH, cfg.d + basePad),
		cf = anchorCF * CFrame.new(0, cfg.baseH * 0.5, 0),
		color = cfg.baseCol,
		canCollide = true,
		parent = model,
	})
	model.PrimaryPart = base

	makePart({
		name = "BaseTrim",
		size = Vector3.new(cfg.w + 1.05, 0.36, cfg.d + 1.05),
		cf = anchorCF * CFrame.new(0, cfg.baseH + 0.08, 0),
		color = cfg.trimCol,
		mat = cfg.trimMat,
		parent = model,
	})

	local glassWalls: { BasePart } = {}
	local tankEmitters: { ParticleEmitter } = {}

	local tankBottomY = cfg.baseH + 0.25
	makePart({
		name = "AquariumSand",
		size = Vector3.new(cfg.w - 0.35, 0.45, cfg.d - 0.35),
		cf = anchorCF * CFrame.new(0, tankBottomY + 0.22, 0),
		color = Color3.fromRGB(238, 214, 146),
		castShadow = false,
		parent = model,
	})

	local aqG = MagicaVoxelKit.createGrid(0.42)
	local halfWX = math.floor((cfg.w * 0.46) / 0.42)
	local halfDZ = math.floor((cfg.d * 0.42) / 0.42)
	aqG:drawLine(-halfWX + 2, 1, -halfDZ + 2, -halfWX + 2, 5, -halfDZ + 2, "kelp", false)
	aqG:drawLine(-halfWX + 3, 1, -halfDZ + 2, -halfWX + 4, 4, -halfDZ + 2, "kelpLight", false)
	aqG:drawLine(halfWX - 2, 1, halfDZ - 2, halfWX - 2, 4, halfDZ - 2, "coralPink", false)
	aqG:set(halfWX - 3, 3, halfDZ - 2, "coralPink")
	aqG:set(halfWX - 2, 5, halfDZ - 2, "coralGlow")
	aqG:fillBox(-1, 1, 0, 1, 2, 1, "reefStone", false)
	aqG:set(0, 3, 0, "coralTeal")

	MagicaVoxelKit.compile(aqG, {
		kelp = { color = Color3.fromRGB(36, 152, 82) },
		kelpLight = { color = Color3.fromRGB(72, 206, 114) },
		coralPink = { color = Color3.fromRGB(238, 86, 152) },
		coralTeal = { color = Color3.fromRGB(48, 218, 214) },
		coralGlow = { color = Color3.fromRGB(92, 240, 255), material = Enum.Material.Neon },
		reefStone = { color = Color3.fromRGB(112, 124, 146) },
	}, {
		name = "AquariumVoxelReef",
		originCF = anchorCF * CFrame.new(0, tankBottomY + 0.2, 0),
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		tagAsRemodel = false,
	})

	local waterCenterY = tankBottomY + 0.35 + (cfg.h - 0.5) * 0.5
	local waterCenterCF = anchorCF * CFrame.new(0, waterCenterY, 0)
	local waterCore = makePart({
		name = "AquariumWater",
		size = Vector3.new(cfg.w - 0.45, cfg.h - 0.55, cfg.d - 0.45),
		cf = waterCenterCF,
		color = cfg.waterCol,
		mat = Enum.Material.SmoothPlastic,
		transparency = 0.88,
		castShadow = false,
		parent = model,
	})

	local tankLight = Instance.new("PointLight")
	tankLight.Color = if lvl >= 4 then Color3.fromRGB(140, 232, 248) else Color3.fromRGB(82, 204, 236)
	tankLight.Brightness = 0.60 + lvl * 0.12
	tankLight.Range = 16 + lvl * 4
	tankLight.Parent = waterCore

	local glassH = cfg.h
	local glassY = tankBottomY + glassH * 0.5
	local wallT = 0.16
	for _, side in ipairs({
		{ "GlassFront", Vector3.new(cfg.w - 0.48, glassH - 0.08, wallT), Vector3.new(0, glassY, cfg.d * 0.5) },
		{ "GlassBack",  Vector3.new(cfg.w - 0.48, glassH - 0.08, wallT), Vector3.new(0, glassY, -cfg.d * 0.5) },
		{ "GlassLeft",  Vector3.new(wallT, glassH - 0.08, cfg.d - 0.48), Vector3.new(-cfg.w * 0.5, glassY, 0) },
		{ "GlassRight", Vector3.new(wallT, glassH - 0.08, cfg.d - 0.48), Vector3.new(cfg.w * 0.5, glassY, 0) },
	}) do
		local gw = makePart({
			name = side[1],
			size = side[2],
			cf = anchorCF * CFrame.new(side[3]),
			color = Color3.fromRGB(196, 236, 248),
			mat = Enum.Material.Glass,
			transparency = 0.90,
			canCollide = true,
			castShadow = false,
			parent = model,
		})
		table.insert(glassWalls, gw)
	end

	for _, cx in ipairs({ -cfg.w * 0.5, cfg.w * 0.5 }) do
		for _, cz in ipairs({ -cfg.d * 0.5, cfg.d * 0.5 }) do
			makePart({
				name = "TankPost",
				size = Vector3.new(0.45, glassH + 0.35, 0.45),
				cf = anchorCF * CFrame.new(cx, glassY, cz),
				color = cfg.trimCol,
				mat = cfg.trimMat,
				parent = model,
			})
		end
	end

	local topY = tankBottomY + glassH + 0.25
	makePart({
		name = "TankTopRim",
		size = Vector3.new(cfg.w + 0.6, 0.55, cfg.d + 0.6),
		cf = anchorCF * CFrame.new(0, topY, 0),
		color = cfg.trimCol,
		mat = cfg.trimMat,
		parent = model,
	})
	makePart({
		name = "TopGlowBar",
		size = Vector3.new(cfg.w - 1.2, 0.22, 0.5),
		cf = anchorCF * CFrame.new(0, topY - 0.32, 0),
		color = if lvl >= 4 then Color3.fromRGB(236, 206, 118) else Color3.fromRGB(132, 214, 232),
		mat = Enum.Material.SmoothPlastic,
		parent = model,
	})

	makePart({
		name = "CoralRockL",
		size = Vector3.new(1.4, 1.1, 1.2),
		cf = anchorCF * CFrame.new(-cfg.w * 0.28, tankBottomY + 0.85, -cfg.d * 0.14),
		color = Color3.fromRGB(255, 112, 146),
		parent = model,
	})
	makePart({
		name = "CoralBranch",
		size = Vector3.new(0.65, 1.4, 0.65),
		cf = anchorCF * CFrame.new(-cfg.w * 0.22, tankBottomY + 1.35, -cfg.d * 0.1) * CFrame.Angles(0, 0, math.rad(-14)),
		color = Color3.fromRGB(255, 152, 92),
		parent = model,
	})

	if lvl >= 2 then
		for k = 1, 3 do
			makePart({
				name = "Kelp_" .. tostring(k),
				size = Vector3.new(0.42, 1.8 + k * 0.55, 0.42),
				cf = anchorCF * CFrame.new(cfg.w * 0.28 - k * 0.55, tankBottomY + 1.1 + k * 0.25, -cfg.d * 0.22),
				color = Color3.fromRGB(52, 206, 128),
				parent = model,
			})
		end
		local bubbleSrc = makePart({
			name = "BubbleVent1",
			size = Vector3.new(0.6, 0.3, 0.6),
			cf = anchorCF * CFrame.new(-cfg.w * 0.3, tankBottomY + 0.4, 0),
			color = Color3.fromRGB(124, 134, 148),
			parent = model,
		})
		local bubbles = Instance.new("ParticleEmitter")
		bubbles.Color = ColorSequence.new(Color3.fromRGB(224, 250, 255))
		bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.32) })
		bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.85) })
		bubbles.Lifetime = NumberRange.new(1.2, 2.2)
		bubbles.Rate = 4 + lvl * 2
		bubbles.Speed = NumberRange.new(1.4, 2.4)
		bubbles.EmissionDirection = Enum.NormalId.Top
		bubbles.Parent = bubbleSrc
		table.insert(tankEmitters, bubbles)
	end

	if lvl >= 3 then
		makePart({
			name = "SunkenChestBase",
			size = Vector3.new(2.0, 1.1, 1.3),
			cf = anchorCF * CFrame.new(0.6, tankBottomY + 0.85, -0.5) * CFrame.Angles(0, math.rad(-22), 0),
			color = Color3.fromRGB(134, 78, 38),
			parent = model,
		})
		makePart({
			name = "SunkenChestGold",
			size = Vector3.new(1.6, 0.42, 0.9),
			cf = anchorCF * CFrame.new(0.6, tankBottomY + 1.42, -0.5) * CFrame.Angles(0, math.rad(-22), 0),
			color = Color3.fromRGB(255, 214, 58),
			mat = Enum.Material.Neon,
			parent = model,
		})
		for _, sideSign in ipairs({ -1, 1 }) do
			local rx = sideSign * cfg.w * 0.38
			makePart({
				name = if sideSign < 0 then "OuterReefL" else "OuterReefR",
				size = Vector3.new(2.0, 1.3, 1.6),
				cf = anchorCF * CFrame.new(rx, tankBottomY + 0.9, -cfg.d * 0.24) * CFrame.Angles(0, math.rad(sideSign * 16), 0),
				color = if sideSign < 0 then Color3.fromRGB(116, 134, 162) else Color3.fromRGB(255, 118, 166),
				parent = model,
			})
			makePart({
				name = if sideSign < 0 then "OuterCoralL" else "OuterCoralR",
				size = Vector3.new(0.75, 2.2, 0.75),
				cf = anchorCF * CFrame.new(rx - sideSign * 0.7, tankBottomY + 1.45, -cfg.d * 0.20) * CFrame.Angles(0, 0, math.rad(sideSign * 14)),
				color = if sideSign < 0 then Color3.fromRGB(58, 224, 214) else Color3.fromRGB(255, 196, 68),
				parent = model,
			})
			makePart({
				name = if sideSign < 0 then "OuterKelpL" else "OuterKelpR",
				size = Vector3.new(0.45, 3.0, 0.45),
				cf = anchorCF * CFrame.new(rx + sideSign * 0.65, tankBottomY + 1.8, -cfg.d * 0.28),
				color = Color3.fromRGB(48, 206, 122),
				parent = model,
			})
		end
		local bubbleSrcR = makePart({
			name = "BubbleVent2",
			size = Vector3.new(0.6, 0.3, 0.6),
			cf = anchorCF * CFrame.new(cfg.w * 0.34, tankBottomY + 0.4, -cfg.d * 0.14),
			color = Color3.fromRGB(124, 134, 148),
			parent = model,
		})
		local bubblesR = Instance.new("ParticleEmitter")
		bubblesR.Color = ColorSequence.new(Color3.fromRGB(224, 250, 255))
		bubblesR.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.32) })
		bubblesR.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.85) })
		bubblesR.Lifetime = NumberRange.new(1.2, 2.2)
		bubblesR.Rate = 4 + lvl * 2
		bubblesR.Speed = NumberRange.new(1.4, 2.4)
		bubblesR.EmissionDirection = Enum.NormalId.Top
		bubblesR.Parent = bubbleSrcR
		table.insert(tankEmitters, bubblesR)
	end

	if lvl >= 4 then
		makePart({
			name = "RoyalArchTop",
			size = Vector3.new(4.6, 0.75, 0.85),
			cf = anchorCF * CFrame.new(0, tankBottomY + 3.4, -0.4),
			color = Color3.fromRGB(255, 118, 224),
			mat = Enum.Material.Neon,
			parent = model,
		})
		for _, ax in ipairs({ -2.0, 2.0 }) do
			makePart({
				name = "RoyalArchPillar",
				size = Vector3.new(0.85, 3.2, 0.85),
				cf = anchorCF * CFrame.new(ax, tankBottomY + 1.8, -0.4),
				color = Color3.fromRGB(142, 108, 255),
				mat = Enum.Material.Neon,
				parent = model,
			})
		end
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 224, 92), Color3.fromRGB(122, 244, 255))
		sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		sparkles.Lifetime = NumberRange.new(1.0, 1.8)
		sparkles.Rate = 8
		sparkles.Speed = NumberRange.new(0.8, 1.6)
		sparkles.EmissionDirection = Enum.NormalId.Top
		sparkles.Parent = waterCore
		table.insert(tankEmitters, sparkles)
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "AquariumSign"
	bb.Size = UDim2.fromOffset(220, 42)
	bb.StudsOffset = Vector3.new(0, topY + 2.0, 0)
	bb.MaxDistance = 56
	bb.AlwaysOnTop = false
	bb.Parent = base

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
	bg.BackgroundTransparency = 0.08
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = bg
	local s = Instance.new("UIStroke")
	s.Thickness = 2.4
	s.Color = if lvl >= 4 then Color3.fromRGB(255, 204, 48) else Color3.fromRGB(58, 212, 246)
	s.Parent = bg

	local signLabel = Instance.new("TextLabel")
	signLabel.Name = "AquariumLabel"
	signLabel.Size = UDim2.new(1, -12, 1, 0)
	signLabel.Position = UDim2.new(0, 6, 0, 0)
	signLabel.BackgroundTransparency = 1
	signLabel.FontFace = Palette.Fonts.Heading
	signLabel.Text = "🐠 AQUARIUM Lv." .. tostring(lvl)
	signLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	signLabel.TextSize = 13
	signLabel.TextWrapped = true
	signLabel.Parent = bg

	local interior = Vector3.new(cfg.w - 0.5, cfg.h - 0.6, cfg.d - 0.5)
	return {
		model = model,
		level = lvl,
		promptPart = base,
		waterCenterCF = waterCenterCF,
		swimBounds = Vector3.new((cfg.w - 4.4) * 0.5, (cfg.h - 3.2) * 0.5, (cfg.d - 3.8) * 0.5),
		interior = interior,
		signLabel = signLabel,
		glassWalls = glassWalls,
		tankEmitters = tankEmitters,
	}
end

function AquariumTank.buildPreview(level: number?): Model
	local lvl = math.clamp(math.floor(tonumber(level) or 1), 1, 4)
	local built = AquariumTank.build(CFrame.new(), lvl)
	local model = built.model
	model.Name = "PreviewAquarium_Lv" .. tostring(lvl)
	-- Add 2 stylized miniature preview fish inside the tank for crisp 3D UI showcase
	makePart({
		name = "PreviewFishA",
		size = Vector3.new(2.2, 1.0, 0.7),
		cf = CFrame.new(-1.8, 7.2, 0.4),
		color = Color3.fromRGB(255, 162, 52),
		parent = model,
	})
	makePart({
		name = "PreviewFishB",
		size = Vector3.new(1.8, 0.85, 0.6),
		cf = CFrame.new(2.2, 8.2, -0.4),
		color = Color3.fromRGB(82, 232, 255),
		parent = model,
	})
	return PropKit.sanitizeForPreview(model)
end

return AquariumTank
