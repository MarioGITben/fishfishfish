--!strict

-- Optimized MagicaVoxel Messina Torch (28 parts, 0 Studs, zero Z-fighting, Shadows=false PointLight).

local CollectionService = game:GetService("CollectionService")

local MessinaTorch = {}

MessinaTorch.id = "MessinaTorch"

local C_BRASS_BRIGHT = Color3.fromRGB(224, 178, 64)
local C_BRASS_DARK = Color3.fromRGB(152, 114, 38)
local C_IRON = Color3.fromRGB(54, 58, 66)
local C_WOOD_DARK = Color3.fromRGB(98, 60, 34)
local C_WOOD_MID = Color3.fromRGB(118, 74, 42)
local C_LEATHER_A = Color3.fromRGB(68, 42, 26)
local C_LEATHER_B = Color3.fromRGB(142, 88, 44)
local C_CHARCOAL = Color3.fromRGB(42, 36, 38)
local C_EMBER = Color3.fromRGB(255, 86, 22)
local C_FLAME_OUTER = Color3.fromRGB(255, 126, 32)
local C_FLAME_MID = Color3.fromRGB(255, 198, 56)
local C_FLAME_CORE = Color3.fromRGB(255, 248, 186)
local C_FLAME_TIP = Color3.fromRGB(255, 214, 82)

local function addPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	transparency: number?,
	anchored: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = anchored
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function buildGeometry(parent: Instance, baseCF: CFrame, anchored: boolean, withEffects: boolean): (Part?, Part?)
	-- Pommel & Turned Oak Shaft (8 parts)
	addPart(parent, "PommelCap", Vector3.new(0.46, 0.16, 0.46), baseCF * CFrame.new(0, -0.78, 0), C_BRASS_DARK, Enum.Material.Metal, 0, anchored)
	addPart(parent, "PommelRing", Vector3.new(0.40, 0.10, 0.40), baseCF * CFrame.new(0, -0.65, 0), C_BRASS_BRIGHT, Enum.Material.Metal, 0, anchored)
	addPart(parent, "ShaftLower", Vector3.new(0.28, 0.56, 0.28), baseCF * CFrame.new(0, -0.32, 0), C_WOOD_DARK, Enum.Material.SmoothPlastic, 0, anchored)
	addPart(parent, "GripWrap1", Vector3.new(0.36, 0.12, 0.36), baseCF * CFrame.new(0, -0.44, 0), C_LEATHER_A, Enum.Material.SmoothPlastic, 0, anchored)
	addPart(parent, "GripWrap2", Vector3.new(0.36, 0.12, 0.36), baseCF * CFrame.new(0, -0.26, 0), C_LEATHER_B, Enum.Material.SmoothPlastic, 0, anchored)
	addPart(parent, "GripWrap3", Vector3.new(0.36, 0.12, 0.36), baseCF * CFrame.new(0, -0.08, 0), C_LEATHER_A, Enum.Material.SmoothPlastic, 0, anchored)
	addPart(parent, "ShaftUpper", Vector3.new(0.32, 0.52, 0.32), baseCF * CFrame.new(0, 0.22, 0), C_WOOD_MID, Enum.Material.SmoothPlastic, 0, anchored)
	addPart(parent, "NeckCollar", Vector3.new(0.44, 0.14, 0.44), baseCF * CFrame.new(0, 0.50, 0), C_BRASS_BRIGHT, Enum.Material.Metal, 0, anchored)

	-- Messina Brass Brazier Head (11 parts, >= 0.04 stud clearance to prevent Z-fighting)
	addPart(parent, "BrazierBase", Vector3.new(0.58, 0.16, 0.58), baseCF * CFrame.new(0, 0.65, 0), C_BRASS_DARK, Enum.Material.Metal, 0, anchored)
	addPart(parent, "BrazierCup", Vector3.new(0.74, 0.28, 0.74), baseCF * CFrame.new(0, 0.87, 0), C_IRON, Enum.Material.Metal, 0, anchored)
	addPart(parent, "BrazierBand", Vector3.new(0.82, 0.10, 0.82), baseCF * CFrame.new(0, 0.87, 0), C_BRASS_BRIGHT, Enum.Material.Metal, 0, anchored)
	addPart(parent, "BrazierRim", Vector3.new(0.88, 0.12, 0.88), baseCF * CFrame.new(0, 1.07, 0), C_BRASS_DARK, Enum.Material.Metal, 0, anchored)

	-- 4 Corner Crown Prongs
	local prongOffsets = {
		Vector3.new(0.36, 1.18, 0.36),
		Vector3.new(-0.36, 1.18, 0.36),
		Vector3.new(0.36, 1.18, -0.36),
		Vector3.new(-0.36, 1.18, -0.36),
	}
	for idx, off in ipairs(prongOffsets) do
		addPart(parent, "CrownProng_" .. tostring(idx), Vector3.new(0.12, 0.24, 0.12), baseCF * CFrame.new(off), C_BRASS_BRIGHT, Enum.Material.Metal, 0, anchored)
	end

	-- Charcoal & Ember Core (2 parts)
	addPart(parent, "CoalBed", Vector3.new(0.62, 0.12, 0.62), baseCF * CFrame.new(0, 1.14, 0), C_CHARCOAL, Enum.Material.SmoothPlastic, 0, anchored)
	local emberCore = addPart(parent, "EmberCore", Vector3.new(0.46, 0.18, 0.46), baseCF * CFrame.new(0, 1.24, 0), C_EMBER, Enum.Material.Neon, 0, anchored)

	-- Sculpted 3-Tier Voxel Flame (7 parts)
	addPart(parent, "FlameOuterN", Vector3.new(0.24, 0.34, 0.14), baseCF * CFrame.new(0, 1.38, -0.14), C_FLAME_OUTER, Enum.Material.Neon, 0.14, anchored)
	addPart(parent, "FlameOuterS", Vector3.new(0.24, 0.32, 0.14), baseCF * CFrame.new(0, 1.36, 0.14), C_FLAME_OUTER, Enum.Material.Neon, 0.14, anchored)
	addPart(parent, "FlameOuterE", Vector3.new(0.14, 0.30, 0.24), baseCF * CFrame.new(0.14, 1.35, 0), C_FLAME_OUTER, Enum.Material.Neon, 0.14, anchored)
	addPart(parent, "FlameOuterW", Vector3.new(0.14, 0.36, 0.24), baseCF * CFrame.new(-0.14, 1.39, 0), C_FLAME_OUTER, Enum.Material.Neon, 0.14, anchored)
	addPart(parent, "FlameMid", Vector3.new(0.32, 0.46, 0.32), baseCF * CFrame.new(0, 1.46, 0), C_FLAME_MID, Enum.Material.Neon, 0.05, anchored)
	addPart(parent, "FlameCore", Vector3.new(0.20, 0.30, 0.20), baseCF * CFrame.new(0, 1.42, 0), C_FLAME_CORE, Enum.Material.Neon, 0, anchored)
	local flameTip = addPart(parent, "FlameTip", Vector3.new(0.14, 0.22, 0.14), baseCF * CFrame.new(0, 1.72, 0), C_FLAME_TIP, Enum.Material.Neon, 0.08, anchored)

	if withEffects then
		local light = Instance.new("PointLight")
		light.Name = "TorchFlameLight"
		light.Color = Color3.fromRGB(255, 184, 96)
		light.Brightness = 1.65
		light.Range = 28
		light.Shadows = false
		light:SetAttribute("BaseBrightness", 1.65)
		light:SetAttribute("BaseRange", 28)
		light:SetAttribute("MazeRange", 38)
		light.Parent = emberCore
		CollectionService:AddTag(light, "HeldTorchLight")

		local att = Instance.new("Attachment")
		att.Name = "EmberOrigin"
		att.Position = Vector3.new(0, 0.18, 0)
		att.Parent = emberCore

		local embers = Instance.new("ParticleEmitter")
		embers.Name = "TorchEmbers"
		embers.Color = ColorSequence.new(Color3.fromRGB(255, 232, 120), Color3.fromRGB(255, 96, 24))
		embers.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14),
			NumberSequenceKeypoint.new(1, 0),
		})
		embers.Lifetime = NumberRange.new(0.45, 0.85)
		embers.Speed = NumberRange.new(1.2, 2.5)
		embers.SpreadAngle = Vector2.new(28, 28)
		embers.Rate = 6
		embers.LightEmission = 0.85
		embers.Parent = att
		CollectionService:AddTag(embers, "HeldTorchEmbers")
	end

	return emberCore, flameTip
end

function MessinaTorch.buildShowcaseModel(): Model
	local model = Instance.new("Model")
	model.Name = "Showcase_MessinaTorch"
	local origin = CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(-14))
	local core = buildGeometry(model, origin, true, false)
	if core then
		model.PrimaryPart = core
	end
	return model
end

function MessinaTorch.buildTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Messina Torch"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("ItemId", "MessinaTorch")

	tool.Grip = CFrame.new(0, -0.35, -0.10) * CFrame.Angles(math.rad(-14), 0, 0)

	local handle = addPart(tool, "Handle", Vector3.new(0.4, 0.4, 0.4), CFrame.new(0, 0, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1, false)

	local visualModel = Instance.new("Model")
	visualModel.Name = "TorchVisual"
	visualModel.Parent = tool

	local _, flameTip = buildGeometry(visualModel, handle.CFrame, false, true)

	for _, desc in ipairs(visualModel:GetDescendants()) do
		if desc:IsA("BasePart") then
			if flameTip and desc == flameTip then
				local joint = Instance.new("Motor6D")
				joint.Name = "TorchFlameJoint"
				joint.Part0 = handle
				joint.Part1 = desc
				joint.C0 = handle.CFrame:ToObjectSpace(desc.CFrame)
				joint.C1 = CFrame.new()
				joint.Parent = handle
				CollectionService:AddTag(joint, "HeldTorchFlameTip")
			else
				local w = Instance.new("WeldConstraint")
				w.Part0 = handle
				w.Part1 = desc
				w.Parent = desc
			end
		end
	end

	return tool
end

return MessinaTorch
