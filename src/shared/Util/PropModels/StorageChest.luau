--!strict

-- Reusable Modular Prop: StorageChest (Lv.0 Blueprint Pad -> Lv.1..4 MagicaVoxel Vaults)
-- Used by both HarborPropBuilder (live Plot world stations) and ShopPreviewBuilder (3D UI previews).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local HarborConfig = require(Shared.Config.Harbor)
local PropKit = require(script.Parent.PropKit)

local makePart = PropKit.makePart

local StorageChest = {}

function StorageChest.build(anchorCF: CFrame, level: number?): {
	model: Model,
	lidPivot: Model?,
	lidBaseCF: CFrame?,
	promptPart: BasePart,
	billboard: BillboardGui,
	billboardLabel: TextLabel,
	fillGlow: BasePart?,
}
	local lvl = math.clamp(math.floor(tonumber(level) or 0), 0, #HarborConfig.Chest.levels)
	local model = Instance.new("Model")
	model.Name = "PlotStorageChest_Lv" .. tostring(lvl)

	local C_OAK_LIGHT = Color3.fromRGB(178, 122, 68)
	local C_OAK_MID = Color3.fromRGB(142, 90, 44)
	local C_OAK_DARK = Color3.fromRGB(96, 58, 28)
	local C_MAHOGANY = Color3.fromRGB(116, 44, 38)
	local C_SLATE_BLUE = Color3.fromRGB(36, 56, 78)
	local C_ABYSS_TEAL = Color3.fromRGB(18, 48, 66)
	local C_IRON = Color3.fromRGB(64, 72, 86)
	local C_STEEL = Color3.fromRGB(142, 156, 174)
	local C_BRASS = Color3.fromRGB(238, 194, 64)
	local C_GOLD = Color3.fromRGB(255, 212, 68)
	local C_CYAN_NEON = Color3.fromRGB(72, 238, 255)
	local C_EMERALD = Color3.fromRGB(62, 232, 138)
	local C_ROPE = Color3.fromRGB(204, 178, 124)

	-- Slatted timber foundation pallet (always grounded flush at anchorCF Y)
	local padW = if lvl >= 4 then 6.2 elseif lvl == 3 then 5.8 elseif lvl == 2 then 5.4 else 5.0
	local padD = if lvl >= 4 then 4.4 elseif lvl == 3 then 4.2 elseif lvl == 2 then 4.0 else 3.8
	local basePad = makePart({
		name = "ChestPalletBase",
		size = Vector3.new(padW, 0.24, padD),
		cf = anchorCF * CFrame.new(0, 0.12, 0),
		color = if lvl >= 4 then C_ABYSS_TEAL else C_OAK_DARK,
		canCollide = true,
		parent = model,
	})
	model.PrimaryPart = basePad

	for i = -2, 2 do
		local slatZ = i * (padD * 0.18)
		makePart({
			name = "PalletSlat_" .. tostring(i + 3),
			size = Vector3.new(padW - 0.24, 0.10, 0.44),
			cf = anchorCF * CFrame.new(0, 0.27, slatZ),
			color = if lvl >= 4 then C_SLATE_BLUE else C_OAK_MID,
			parent = model,
		})
	end

	local lidPivot: Model? = nil
	local lidBaseCF: CFrame? = nil
	local fillGlow: BasePart? = nil
	local signOffsetY = 3.2

	if lvl == 0 then
		-- Lv.0 Unowned Blueprint Storage Pad: four corner mooring pegs + subtle glowing cyan wireframe outline!
		local halfW = (padW - 0.8) * 0.5
		local halfD = (padD - 0.8) * 0.5
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				makePart({
					name = "CornerPeg",
					size = Vector3.new(0.36, 0.85, 0.36),
					cf = anchorCF * CFrame.new(sx * halfW, 0.62, sz * halfD),
					color = C_OAK_LIGHT,
					parent = model,
				})
				makePart({
					name = "PegCap",
					size = Vector3.new(0.44, 0.18, 0.44),
					cf = anchorCF * CFrame.new(sx * halfW, 1.08, sz * halfD),
					color = C_BRASS,
					mat = Enum.Material.Metal,
					parent = model,
				})
			end
		end
		makePart({
			name = "BlueprintGhost",
			size = Vector3.new(3.6, 1.85, 2.4),
			cf = anchorCF * CFrame.new(0, 1.30, 0),
			color = C_CYAN_NEON,
			mat = Enum.Material.Neon,
			transparency = 0.78,
			parent = model,
		})
		signOffsetY = 3.0
	else
		-- Tier-scaled chest dimensions & palettes
		local bodyW = if lvl == 4 then 4.9 elseif lvl == 3 then 4.5 elseif lvl == 2 then 4.2 else 3.8
		local bodyH = if lvl == 4 then 2.25 elseif lvl == 3 then 2.05 elseif lvl == 2 then 1.85 else 1.65
		local bodyD = if lvl == 4 then 3.05 elseif lvl == 3 then 2.85 elseif lvl == 2 then 2.65 else 2.45

		local bodyCol = if lvl == 4 then C_ABYSS_TEAL elseif lvl == 3 then C_MAHOGANY elseif lvl == 2 then C_SLATE_BLUE else C_OAK_LIGHT
		local trimCol = if lvl >= 3 then C_GOLD elseif lvl == 2 then C_STEEL else C_IRON
		local trimMat = Enum.Material.Metal
		local floorY = 0.32

		makePart({
			name = "ChestBody",
			size = Vector3.new(bodyW, bodyH, bodyD),
			cf = anchorCF * CFrame.new(0, floorY + bodyH * 0.5, 0),
			color = bodyCol,
			canCollide = true,
			parent = model,
		})

		makePart({
			name = "ChestBaseRim",
			size = Vector3.new(bodyW + 0.14, 0.22, bodyD + 0.14),
			cf = anchorCF * CFrame.new(0, floorY + 0.12, 0),
			color = trimCol,
			mat = trimMat,
			parent = model,
		})
		makePart({
			name = "ChestTopRim",
			size = Vector3.new(bodyW + 0.14, 0.18, bodyD + 0.14),
			cf = anchorCF * CFrame.new(0, floorY + bodyH - 0.09, 0),
			color = trimCol,
			mat = trimMat,
			parent = model,
		})

		local bandXs = if lvl >= 3 then { -bodyW * 0.42, -bodyW * 0.18, bodyW * 0.18, bodyW * 0.42 } else { -bodyW * 0.36, bodyW * 0.36 }
		for idx, bx in ipairs(bandXs) do
			makePart({
				name = "ChestStrap_" .. tostring(idx),
				size = Vector3.new(0.28, bodyH - 0.02, bodyD + 0.22),
				cf = anchorCF * CFrame.new(bx, floorY + bodyH * 0.5, 0),
				color = trimCol,
				mat = trimMat,
				parent = model,
			})
		end

		makePart({
			name = "LockPlate",
			size = Vector3.new(0.76, 0.88, 0.16),
			cf = anchorCF * CFrame.new(0, floorY + bodyH * 0.68, bodyD * 0.5 + 0.14),
			color = if lvl >= 2 then C_GOLD else C_BRASS,
			mat = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "LockGem",
			size = Vector3.new(0.32, 0.36, 0.12),
			cf = anchorCF * CFrame.new(0, floorY + bodyH * 0.68, bodyD * 0.5 + 0.24),
			color = if lvl == 4 then C_CYAN_NEON elseif lvl == 3 then C_EMERALD else C_OAK_DARK,
			mat = if lvl >= 3 then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			parent = model,
		})

		if lvl >= 2 then
			for _, side in ipairs({ -1, 1 }) do
				makePart({
					name = "SideHandle",
					size = Vector3.new(0.22, 0.26, 0.92),
					cf = anchorCF * CFrame.new(side * (bodyW * 0.5 + 0.12), floorY + bodyH * 0.58, 0),
					color = trimCol,
					mat = trimMat,
					parent = model,
				})
			end
		end

		fillGlow = makePart({
			name = "ChestFillGlow",
			size = Vector3.new(bodyW - 0.34, 0.06, bodyD - 0.34),
			cf = anchorCF * CFrame.new(0, floorY + bodyH + 0.03, 0),
			color = if lvl == 4 then C_CYAN_NEON else Color3.fromRGB(255, 224, 118),
			mat = Enum.Material.Neon,
			transparency = 0.85,
			parent = model,
		})

		-- Articulated Rear-Hinged MagicaVoxel Lid
		local lidM = Instance.new("Model")
		lidM.Name = "LidPivot"
		lidM.Parent = model
		local hingeCF = anchorCF * CFrame.new(0, floorY + bodyH + 0.06, -bodyD * 0.5 - 0.06)
		local hingePart = makePart({
			name = "HingeBar",
			size = Vector3.new(bodyW - 0.40, 0.18, 0.16),
			cf = hingeCF * CFrame.new(0, 0.02, -0.10),
			color = trimCol,
			mat = trimMat,
			parent = lidM,
		})
		lidM.PrimaryPart = hingePart

		local lidH = if lvl >= 3 then 0.62 else 0.46
		local lidCenterZ = bodyD * 0.5 + 0.06
		makePart({
			name = "LidBase",
			size = Vector3.new(bodyW + 0.12, lidH, bodyD + 0.12),
			cf = hingeCF * CFrame.new(0, lidH * 0.5, lidCenterZ),
			color = bodyCol,
			parent = lidM,
		})
		makePart({
			name = "LidCrown1",
			size = Vector3.new(bodyW - 0.16, 0.34, bodyD * 0.72),
			cf = hingeCF * CFrame.new(0, lidH + 0.17, lidCenterZ),
			color = if lvl == 1 then C_OAK_MID else bodyCol,
			parent = lidM,
		})
		if lvl >= 3 then
			makePart({
				name = "LidCrown2",
				size = Vector3.new(bodyW - 0.64, 0.24, bodyD * 0.42),
				cf = hingeCF * CFrame.new(0, lidH + 0.46, lidCenterZ),
				color = trimCol,
				mat = trimMat,
				parent = lidM,
			})
		end
		for idx, bx in ipairs(bandXs) do
			makePart({
				name = "LidStrapLower_" .. tostring(idx),
				size = Vector3.new(0.28, lidH + 0.04, bodyD + 0.20),
				cf = hingeCF * CFrame.new(bx, lidH * 0.5 + 0.02, lidCenterZ),
				color = trimCol,
				mat = trimMat,
				parent = lidM,
			})
			makePart({
				name = "LidStrapCrown_" .. tostring(idx),
				size = Vector3.new(0.28, 0.38, bodyD * 0.72 + 0.10),
				cf = hingeCF * CFrame.new(bx, lidH + 0.19, lidCenterZ),
				color = trimCol,
				mat = trimMat,
				parent = lidM,
			})
		end
		if lvl == 4 then
			makePart({
				name = "RelicCrest",
				size = Vector3.new(0.75, 0.75, 0.75),
				cf = hingeCF * CFrame.new(0, lidH + 1.00, lidCenterZ) * CFrame.Angles(math.rad(45), math.rad(45), 0),
				color = C_CYAN_NEON,
				mat = Enum.Material.Neon,
				parent = lidM,
			})
		end

		lidPivot = lidM
		lidBaseCF = hingePart.CFrame

		if lvl == 2 then
			for ring = 1, 3 do
				makePart({
					name = "LockerRope_" .. tostring(ring),
					size = Vector3.new(0.18, 1.2 - ring * 0.16, 1.2 - ring * 0.16),
					cf = anchorCF * CFrame.new(bodyW * 0.5 + 0.42, floorY + 0.08 + (ring - 1) * 0.16, bodyD * 0.25) * CFrame.Angles(0, 0, math.rad(90)),
					color = C_ROPE,
					shape = Enum.PartType.Cylinder,
					parent = model,
				})
			end
		elseif lvl == 3 then
			local lx = bodyW * 0.5 + 0.55
			makePart({
				name = "VaultLanternPost",
				size = Vector3.new(0.26, 3.6, 0.26),
				cf = anchorCF * CFrame.new(lx, floorY + 1.8, -bodyD * 0.35),
				color = C_OAK_DARK,
				parent = model,
			})
			local lg = makePart({
				name = "VaultLanternGlow",
				size = Vector3.new(0.46, 0.54, 0.46),
				cf = anchorCF * CFrame.new(lx, floorY + 3.85, -bodyD * 0.35),
				color = Color3.fromRGB(255, 224, 118),
				mat = Enum.Material.Neon,
				parent = model,
			})
			CollectionService:AddTag(lg, "NightLantern")
		elseif lvl == 4 then
			for _, side in ipairs({ -1, 1 }) do
				local px = side * (bodyW * 0.5 + 0.52)
				makePart({
					name = "RelicPylon",
					size = Vector3.new(0.44, 3.4, 0.44),
					cf = anchorCF * CFrame.new(px, floorY + 1.7, -bodyD * 0.32),
					color = C_ABYSS_TEAL,
					parent = model,
				})
				makePart({
					name = "RelicPylonCap",
					size = Vector3.new(0.56, 0.20, 0.56),
					cf = anchorCF * CFrame.new(px, floorY + 3.48, -bodyD * 0.32),
					color = C_GOLD,
					mat = Enum.Material.Metal,
					parent = model,
				})
				local orb = makePart({
					name = "RelicPylonOrb",
					size = Vector3.new(0.48, 0.48, 0.48),
					cf = anchorCF * CFrame.new(px, floorY + 3.92, -bodyD * 0.32),
					color = C_CYAN_NEON,
					mat = Enum.Material.Neon,
					parent = model,
				})
				CollectionService:AddTag(orb, "NightLantern")
			end
		end

		signOffsetY = floorY + bodyH + lidH + (if lvl >= 4 then 1.9 else 1.4)
	end

	local promptPart = makePart({
		name = "ChestPromptAnchor",
		size = Vector3.new(2.2, 2.2, 2.2),
		cf = anchorCF * CFrame.new(0, 1.7, 0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		parent = model,
	})

	local bb = Instance.new("BillboardGui")
	bb.Name = "ChestBillboard"
	bb.Size = UDim2.fromOffset(172, 42)
	bb.StudsOffset = Vector3.new(0, signOffsetY, 0)
	bb.MaxDistance = 38
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.Parent = basePad

	local bg = Instance.new("Frame")
	bg.Name = "Bg"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Palette.Colors.DarkPanelBg
	bg.BackgroundTransparency = 0.14
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Color = if lvl == 4 then C_CYAN_NEON elseif lvl >= 1 then Palette.Colors.HarborBrass else Palette.Colors.HeaderSky
	st.LineJoinMode = Enum.LineJoinMode.Miter
	st.Parent = bg

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = Palette.Fonts.Heading
	lbl.TextSize = 13
	lbl.TextColor3 = Color3.fromRGB(246, 248, 255)
	lbl.Text = if lvl == 0 then "📦 BUY CHEST ($2.5K)" else "📦 CHEST 0/40"
	lbl.Parent = bg

	return {
		model = model,
		lidPivot = lidPivot,
		lidBaseCF = lidBaseCF,
		promptPart = promptPart,
		billboard = bb,
		billboardLabel = lbl,
		fillGlow = fillGlow,
	}
end

-- Reusable UI Preview builder: shares the exact world model geometry with front lock facing -Z!
function StorageChest.buildPreview(level: number?): Model
	local lvl = math.clamp(math.floor(tonumber(level) or 1), 0, #HarborConfig.Chest.levels)
	local built = StorageChest.build(CFrame.Angles(0, math.pi, 0), lvl)
	local model = built.model
	model.Name = "PreviewChest_Lv" .. tostring(lvl)
	return PropKit.sanitizeForPreview(model)
end

return StorageChest
