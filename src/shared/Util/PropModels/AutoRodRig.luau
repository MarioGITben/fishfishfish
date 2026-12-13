--!strict

-- Modular 3D Prop: AutoRodRig (MagicaVoxel Edition)
-- Two cached builders:
--   • AutoRodRig.build(): Pier timber base, brass gear winch, angled rod & red-white bobber (Offline Recap card).
--   • AutoRodRig.buildDiorama(rodId, rodLevel): Full 360° pier + orange mooring pad + anchor + water cutout stage (Auto Rods Manager).
-- Zero Studs surfaces, SmoothPlastic matte + Metal/Neon accents, Anchored, CanCollide/CanTouch/CanQuery/CastShadow = false.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RodsConfig = require(Shared.Config.Rods)
local ShopPedestal = require(script.Parent:WaitForChild("ShopPedestal"))

local AutoRodRig = {}

local rigCache: Model? = nil
local dioramaCache: { [string]: Model } = {}

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	transparency: number?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	if transparency then
		p.Transparency = transparency
	end
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.FrontSurface = Enum.SurfaceType.Smooth
	p.BackSurface = Enum.SurfaceType.Smooth
	p.LeftSurface = Enum.SurfaceType.Smooth
	p.RightSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

function AutoRodRig.build(): Model
	if rigCache then
		return rigCache:Clone()
	end

	local m = Instance.new("Model")
	m.Name = "Prop_AutoRodRig"

	local woodLight = Color3.fromRGB(178, 120, 64)
	local woodDark = Color3.fromRGB(112, 68, 32)
	local brass = Color3.fromRGB(234, 184, 58)
	local iron = Color3.fromRGB(84, 96, 114)
	local rodWood = Color3.fromRGB(156, 98, 50)
	local lineCol = Color3.fromRGB(224, 240, 255)
	local bobberRed = Color3.fromRGB(232, 62, 62)
	local bobberWhite = Color3.fromRGB(246, 248, 252)

	-- Slatted wooden pier base with front water cutout
	local base = part(m, "PierDeck", Vector3.new(2.8, 0.28, 2.4), CFrame.new(0, -1.04, 0), woodDark)
	m.PrimaryPart = base
	for i = -2, 2 do
		part(m, "Plank_" .. tostring(i + 3), Vector3.new(2.6, 0.14, 0.38), CFrame.new(0, -0.84, i * 0.44), woodLight)
	end
	part(m, "NotchBlock", Vector3.new(0.84, 0.22, 0.84), CFrame.new(0.82, -0.92, -0.78), Color3.fromRGB(44, 168, 204), nil, 0.22)

	-- Mechanical brass gear winch & timber cradle
	part(m, "CradleL", Vector3.new(0.28, 0.96, 0.88), CFrame.new(-0.62, -0.32, 0.12), woodDark)
	part(m, "CradleR", Vector3.new(0.28, 0.96, 0.88), CFrame.new(-0.08, -0.32, 0.12), woodDark)
	part(m, "WinchDrum", Vector3.new(0.42, 0.68, 0.68), CFrame.new(-0.35, -0.06, 0.12), brass, Enum.Material.Metal, nil, Enum.PartType.Cylinder)
	part(m, "GearRim", Vector3.new(0.14, 0.96, 0.96), CFrame.new(-0.76, -0.06, 0.12), iron, Enum.Material.Metal, nil, Enum.PartType.Cylinder)
	part(m, "GearHub", Vector3.new(0.22, 0.36, 0.36), CFrame.new(-0.80, -0.06, 0.12), brass, Enum.Material.Metal, nil, Enum.PartType.Cylinder)
	part(m, "CrankArm", Vector3.new(0.14, 0.56, 0.14), CFrame.new(-0.84, 0.18, -0.08) * CFrame.Angles(math.rad(35), 0, 0), iron, Enum.Material.Metal)

	-- Angled fishing rod shaft + brass rings + hanging line & bobber
	local rodPivot = CFrame.new(-0.22, 0.18, 0.08) * CFrame.Angles(0, 0, math.rad(-42))
	part(m, "RodGrip", Vector3.new(0.24, 0.72, 0.24), rodPivot * CFrame.new(0, 0.22, 0), woodDark)
	part(m, "RodShaft", Vector3.new(0.16, 2.25, 0.16), rodPivot * CFrame.new(0, 1.35, 0), rodWood)
	part(m, "RodTip", Vector3.new(0.11, 0.68, 0.11), rodPivot * CFrame.new(0, 2.60, 0), brass, Enum.Material.Metal)
	part(m, "Ring1", Vector3.new(0.24, 0.10, 0.24), rodPivot * CFrame.new(0, 1.15, 0), brass, Enum.Material.Metal)
	part(m, "Ring2", Vector3.new(0.20, 0.10, 0.20), rodPivot * CFrame.new(0, 2.05, 0), brass, Enum.Material.Metal)

	-- Tip world-approx position: hanging line + red/white bobber
	part(m, "FishingLine", Vector3.new(0.05, 1.68, 0.05), CFrame.new(1.56, 0.78, 0.08), lineCol)
	part(m, "BobberTop", Vector3.new(0.28, 0.20, 0.28), CFrame.new(1.56, -0.08, 0.08), bobberRed)
	part(m, "BobberBot", Vector3.new(0.26, 0.18, 0.26), CFrame.new(1.56, -0.26, 0.08), bobberWhite)

	rigCache = m
	return m:Clone()
end

function AutoRodRig.buildDiorama(rodId: string?, rodLevel: number?): Model
	local rId = if type(rodId) == "string" and RodsConfig.ById[rodId] then rodId else "StarterRod"
	local rLvl = math.clamp(math.floor(tonumber(rodLevel) or 1), 1, 5)
	local cacheKey = rId .. "@" .. tostring(rLvl)
	local cached = dioramaCache[cacheKey]
	if cached then
		return cached:Clone()
	end

	local rodInfo = RodsConfig.ById[rId] or RodsConfig.List[1]
	local shaftCol = rodInfo.color
	local accentCol = rodInfo.accentColor

	local stage = Instance.new("Model")
	stage.Name = "Prop_AutoRodDiorama_" .. cacheKey

	local woodLight = Color3.fromRGB(178, 120, 64)
	local woodDark = Color3.fromRGB(112, 68, 32)
	local orangePad = Color3.fromRGB(238, 132, 38)
	local orangeRim = Color3.fromRGB(186, 86, 18)
	local brass = Color3.fromRGB(238, 188, 58)
	local steel = Color3.fromRGB(154, 170, 188)
	local waterDeep = Color3.fromRGB(36, 152, 196)
	local waterFoam = Color3.fromRGB(174, 242, 255)
	local lineCol = Color3.fromRGB(224, 240, 255)

	-- 1. Pedestal base
	local pedestal = ShopPedestal.build("Stone", 2.38)
	pedestal.Parent = stage
	local pedCF, pedSize = pedestal:GetBoundingBox()
	local topY = pedCF.Position.Y + pedSize.Y * 0.5

	-- 2. Wooden pier deck on back/left + water cutout on front/right
	part(stage, "PierSubFrame", Vector3.new(3.15, 0.34, 2.15), CFrame.new(-0.18, topY + 0.16, 0.42), woodDark)
	for i = -2, 2 do
		part(stage, "DeckPlank_" .. tostring(i + 3), Vector3.new(3.04, 0.14, 0.36), CFrame.new(-0.18, topY + 0.38, 0.42 + i * 0.40), woodLight)
	end
	for _, px in ipairs({ -1.42, 1.06 }) do
		part(stage, "PierPost", Vector3.new(0.24, 0.72, 0.24), CFrame.new(px, topY + 0.12, 1.24), woodDark)
	end

	-- Shallow turquoise water basin at front-right
	part(stage, "WaterRim", Vector3.new(2.24, 0.26, 1.38), CFrame.new(0.32, topY + 0.12, -1.06), Color3.fromRGB(48, 62, 82))
	part(stage, "WaterPool", Vector3.new(2.04, 0.22, 1.18), CFrame.new(0.32, topY + 0.16, -1.06), waterDeep, nil, 0.18)
	part(stage, "WaterFoam1", Vector3.new(0.46, 0.08, 0.22), CFrame.new(-0.22, topY + 0.28, -0.92), waterFoam, Enum.Material.Neon, 0.16)
	part(stage, "WaterFoam2", Vector3.new(0.38, 0.08, 0.24), CFrame.new(0.76, topY + 0.28, -1.24), waterFoam, Enum.Material.Neon, 0.16)

	-- 3. Orange Pier Mooring Pad + Steel Anchor Emblem
	part(stage, "OrangePadRim", Vector3.new(1.52, 0.14, 1.32), CFrame.new(-0.66, topY + 0.48, 0.34), orangeRim)
	part(stage, "OrangePadTop", Vector3.new(1.36, 0.12, 1.16), CFrame.new(-0.66, topY + 0.54, 0.34), orangePad)
	part(stage, "AnchorStem", Vector3.new(0.14, 0.56, 0.14), CFrame.new(-0.66, topY + 0.84, 0.34), steel, Enum.Material.Metal)
	part(stage, "AnchorCross", Vector3.new(0.42, 0.12, 0.12), CFrame.new(-0.66, topY + 0.98, 0.34), steel, Enum.Material.Metal)
	part(stage, "AnchorFluke", Vector3.new(0.56, 0.14, 0.14), CFrame.new(-0.66, topY + 0.66, 0.34), steel, Enum.Material.Metal)

	-- 4. Auto-Rod Mechanical Mount & Selected Rod angled over Water
	part(stage, "MountBase", Vector3.new(0.62, 0.48, 0.62), CFrame.new(0.38, topY + 0.66, 0.16), woodDark)
	part(stage, "MountGear", Vector3.new(0.24, 0.52, 0.52), CFrame.new(0.10, topY + 0.72, 0.16), brass, Enum.Material.Metal, nil, Enum.PartType.Cylinder)

	local rodPivot = CFrame.new(0.38, topY + 0.86, 0.12) * CFrame.Angles(math.rad(-34), math.rad(-12), 0)
	part(stage, "RodHandle", Vector3.new(0.20, 0.62, 0.20), rodPivot * CFrame.new(0, 0.16, 0), woodDark)
	part(stage, "RodShaft", Vector3.new(0.14, 1.72, 0.14), rodPivot * CFrame.new(0, 1.12, 0), shaftCol)
	part(stage, "RodTip", Vector3.new(0.10, 0.54, 0.10), rodPivot * CFrame.new(0, 2.08, 0), accentCol, if rLvl >= 4 then Enum.Material.Neon else Enum.Material.Metal)
	part(stage, "RodRing", Vector3.new(0.22, 0.10, 0.22), rodPivot * CFrame.new(0, 1.48, 0), brass, Enum.Material.Metal)

	-- Line dropping to bobber in the water basin
	local tipPos = (rodPivot * CFrame.new(0, 2.32, 0)).Position
	local waterY = topY + 0.28
	local lineLen = math.max(0.4, tipPos.Y - waterY)
	part(stage, "Line", Vector3.new(0.04, lineLen, 0.04), CFrame.new(tipPos.X, waterY + lineLen * 0.5, tipPos.Z), lineCol)
	part(stage, "BobberRed", Vector3.new(0.22, 0.16, 0.22), CFrame.new(tipPos.X, waterY + 0.08, tipPos.Z), Color3.fromRGB(232, 62, 62))
	part(stage, "BobberWhite", Vector3.new(0.20, 0.12, 0.20), CFrame.new(tipPos.X, waterY - 0.02, tipPos.Z), Color3.fromRGB(246, 248, 252))
	part(stage, "RippleRing", Vector3.new(0.56, 0.05, 0.56), CFrame.new(tipPos.X, waterY + 0.01, tipPos.Z), waterFoam, Enum.Material.Neon, 0.28)

	stage.PrimaryPart = pedestal.PrimaryPart
	dioramaCache[cacheKey] = stage
	return stage:Clone()
end

return AutoRodRig
