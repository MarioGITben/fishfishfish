--!strict

-- Reusable Modular Prop: BagPack (All 5 Fishing Bag Tiers: PocketBucket -> CargoContainer)
-- Extracted from ShopPreviewBuilder.luau for single-source modular reuse.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BagsConfig = require(Shared.Config.Bags)
local PropKit = require(script.Parent.PropKit)

local makePart = PropKit.makePart

local BagPack = {}

function BagPack.buildPreview(bagId: string): Model
	local info = BagsConfig.ById[bagId] or BagsConfig.List[1]
	local col = info.color or Color3.fromRGB(196, 134, 72)
	local dark = Color3.new(col.R * 0.65, col.G * 0.65, col.B * 0.65)
	local light = Color3.new(math.min(1, col.R + 0.18), math.min(1, col.G + 0.18), math.min(1, col.B + 0.18))

	local m = Instance.new("Model")
	m.Name = "PreviewBag_" .. bagId

	local function part(name: string, size: Vector3, cf: CFrame, c: Color3, mat: Enum.Material?)
		return makePart({
			name = name,
			size = size,
			cf = cf,
			color = c,
			mat = mat,
			castShadow = false,
			parent = m,
		})
	end

	if bagId == "PocketBucket" then
		part("Body", Vector3.new(2.0, 2.2, 2.0), CFrame.new(0, 0, 0), col)
		part("BandLow", Vector3.new(2.12, 0.24, 2.12), CFrame.new(0, -0.62, 0), Color3.fromRGB(168, 176, 188), Enum.Material.Metal)
		part("BandHigh", Vector3.new(2.14, 0.24, 2.14), CFrame.new(0, 0.62, 0), Color3.fromRGB(168, 176, 188), Enum.Material.Metal)
		part("Water", Vector3.new(1.76, 0.14, 1.76), CFrame.new(0, 0.96, 0), Color3.fromRGB(62, 206, 238))
		part("HandleL", Vector3.new(0.18, 1.15, 0.18), CFrame.new(-1.05, 1.45, 0), Color3.fromRGB(178, 186, 198), Enum.Material.Metal)
		part("HandleR", Vector3.new(0.18, 1.15, 0.18), CFrame.new(1.05, 1.45, 0), Color3.fromRGB(178, 186, 198), Enum.Material.Metal)
		part("HandleTop", Vector3.new(2.28, 0.22, 0.26), CFrame.new(0, 2.02, 0), dark)
	elseif bagId == "CanvasSack" then
		part("Base", Vector3.new(2.4, 1.9, 2.0), CFrame.new(0, -0.15, 0), col)
		part("Mid", Vector3.new(2.0, 0.85, 1.7), CFrame.new(0, 0.95, 0), light)
		part("Rope", Vector3.new(1.55, 0.30, 1.35), CFrame.new(0, 1.42, 0), Color3.fromRGB(224, 168, 52))
		part("TopFlare", Vector3.new(1.9, 0.52, 1.5), CFrame.new(0, 1.80, 0), col)
		part("Patch", Vector3.new(0.85, 0.72, 0.12), CFrame.new(0.25, -0.05, -1.04), dark)
	elseif bagId == "WoodenCrate" then
		part("Core", Vector3.new(2.5, 2.0, 2.1), CFrame.new(0, 0, 0), dark)
		for _, y in ipairs({ -0.68, 0, 0.68 }) do
			part("SlatF", Vector3.new(2.62, 0.44, 0.16), CFrame.new(0, y, -1.04), col)
			part("SlatB", Vector3.new(2.62, 0.44, 0.16), CFrame.new(0, y, 1.04), col)
		end
		for _, x in ipairs({ -1.24, 1.24 }) do
			part("Post", Vector3.new(0.28, 2.16, 2.24), CFrame.new(x, 0, 0), light)
		end
		part("RimTop", Vector3.new(2.68, 0.22, 2.28), CFrame.new(0, 1.04, 0), Color3.fromRGB(232, 178, 62))
	elseif bagId == "CoolerBox" then
		part("Body", Vector3.new(2.8, 1.75, 1.9), CFrame.new(0, -0.1, 0), col)
		part("Lid", Vector3.new(2.94, 0.46, 2.04), CFrame.new(0, 0.96, 0), Color3.fromRGB(242, 248, 255))
		part("Stripe", Vector3.new(2.86, 0.24, 1.94), CFrame.new(0, -0.2, 0), light)
		part("LatchL", Vector3.new(0.28, 0.42, 0.16), CFrame.new(-0.82, 0.68, -0.98), Color3.fromRGB(224, 232, 242), Enum.Material.Metal)
		part("LatchR", Vector3.new(0.28, 0.42, 0.16), CFrame.new(0.82, 0.68, -0.98), Color3.fromRGB(224, 232, 242), Enum.Material.Metal)
		part("GripL", Vector3.new(0.24, 0.46, 0.85), CFrame.new(-1.46, 0.35, 0), Color3.fromRGB(242, 248, 255))
		part("GripR", Vector3.new(0.24, 0.46, 0.85), CFrame.new(1.46, 0.35, 0), Color3.fromRGB(242, 248, 255))
	else
		part("Hull", Vector3.new(3.2, 2.0, 2.0), CFrame.new(0, 0, 0), col, Enum.Material.Metal)
		for i = -2, 2 do
			part("Rib_" .. tostring(i), Vector3.new(0.22, 1.72, 2.12), CFrame.new(i * 0.56, 0, 0), dark, Enum.Material.Metal)
		end
		part("FrameTop", Vector3.new(3.32, 0.24, 2.14), CFrame.new(0, 1.0, 0), Color3.fromRGB(245, 200, 66), Enum.Material.Metal)
		part("FrameBot", Vector3.new(3.32, 0.24, 2.14), CFrame.new(0, -1.0, 0), Color3.fromRGB(245, 200, 66), Enum.Material.Metal)
		part("Badge", Vector3.new(0.95, 0.55, 0.14), CFrame.new(0, 0.1, -1.06), Color3.fromRGB(255, 232, 108), Enum.Material.Neon)
	end

	return m
end

return BagPack
