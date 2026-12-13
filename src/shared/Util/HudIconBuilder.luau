--!strict

-- Handcrafted Miniature 3D MagicaVoxel Icons for the Bottom HUD Dock (PC Wings & Mobile Menu Dock):
-- Replaces flat emojis with cached, ultra-lightweight 3D SmoothPlastic models rendered inside ViewportFrames.
-- Zero physics, zero Studs, zero per-frame allocations — each template builds ONCE and clones in <0.1ms!

local HudIconBuilder = {}

export type HudIconId =
	"Bag"
	| "Index"
	| "Quests"
	| "Daily"
	| "Auto"
	| "Plot"
	| "Travel"
	| "Ranks"
	| "Guide"
	| "Setup"
	| "CashStack"
	| "PearlShell"
	| "AutoRobot"
	| "DailyClock"
	| "TravelMap"
	| "GuideBook"
	| "CourierParcel"
	| "ShipWheel"
	| "BoatPropeller"
	| "LockPadlock"
	| "DailyGiftBox"
	| "LuckPotionFlask"
	| "DualLuckPotions"
	| "MegaLuckFlask"
	| "JackpotChestCrown"

type ModularIconDef = {
	build: () -> (Model, Vector3, number),
}

type CachedIcon = {
	model: Model,
	viewDir: Vector3,
	zoomMult: number,
}

local templateCache: { [string]: CachedIcon } = {}

-- Hybrid Auto-Discovery (MODULAR_MODELS_ARCHITECTURE.md Section 2):
-- Any ModuleScript placed under src/shared/Util/HudIconModels/ is automatically registered
-- and takes priority over legacy inline builders!
local CUSTOM_MODULES: { [string]: ModularIconDef } = {}
local modelsFolder = script.Parent and script.Parent:FindFirstChild("HudIconModels")
if modelsFolder then
	for _, child in ipairs(modelsFolder:GetChildren()) do
		if child:IsA("ModuleScript") then
			local ok, mod = pcall(require, child)
			if ok and type(mod) == "table" and type((mod :: any).build) == "function" then
				CUSTOM_MODULES[child.Name] = mod :: ModularIconDef
			end
		end
	end
end

-- Seamlessly route legacy dock icon IDs to their upgraded modular 3D models in HudIconModels/
local ICON_ALIASES: { [string]: string } = {
	Auto = "AutoRobot",
	Daily = "DailyGiftBox",
	Travel = "TravelMap",
	Guide = "GuideBook",
}

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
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

local function buildDailyIcon(): (Model, Vector3, number)
	-- Crisp Emerald & Gold Ribbon-Wrapped Daily Gift Box with 3D Bow!
	local m = Instance.new("Model")
	m.Name = "HudIcon_Daily"
	local boxCol = Color3.fromRGB(48, 198, 116)
	local lidCol = Color3.fromRGB(64, 224, 136)
	local ribbon = Color3.fromRGB(255, 204, 46)
	local bowBright = Color3.fromRGB(255, 234, 118)

	part(m, "Box", Vector3.new(2.1, 1.72, 2.1), CFrame.new(0, -0.26, 0), boxCol)
	part(m, "Lid", Vector3.new(2.32, 0.52, 2.32), CFrame.new(0, 0.72, 0), lidCol)
	part(m, "RibbonX", Vector3.new(2.42, 2.32, 0.44), CFrame.new(0, -0.02, 0), ribbon)
	part(m, "RibbonZ", Vector3.new(0.44, 2.32, 2.42), CFrame.new(0, -0.02, 0), ribbon)
	part(m, "BowL", Vector3.new(0.86, 0.54, 0.48), CFrame.new(-0.48, 1.24, 0) * CFrame.Angles(0, 0, math.rad(22)), bowBright, Enum.Material.Neon)
	part(m, "BowR", Vector3.new(0.86, 0.54, 0.48), CFrame.new(0.48, 1.24, 0) * CFrame.Angles(0, 0, math.rad(-22)), bowBright, Enum.Material.Neon)
	part(m, "BowKnot", Vector3.new(0.44, 0.44, 0.48), CFrame.new(0, 1.12, 0), ribbon)
	return m, Vector3.new(0.62, 0.42, -0.66).Unit, 1.18
end

local function buildAutoIcon(): (Model, Vector3, number)
	-- Spring-Mounted Pier Auto-Rod Stand with Glowing Golden Lightning Bolt!
	local m = Instance.new("Model")
	m.Name = "HudIcon_Auto"
	local wood = Color3.fromRGB(168, 102, 46)
	local steel = Color3.fromRGB(192, 204, 218)
	local boltGold = Color3.fromRGB(255, 216, 48)
	local cyan = Color3.fromRGB(64, 224, 255)

	-- Pier mount + spring coils
	part(m, "Base", Vector3.new(1.8, 0.36, 1.4), CFrame.new(-0.2, -1.12, 0), wood)
	part(m, "Coil1", Vector3.new(0.72, 0.22, 0.72), CFrame.new(-0.2, -0.80, 0), steel)
	part(m, "Coil2", Vector3.new(0.64, 0.22, 0.64), CFrame.new(-0.2, -0.52, 0), steel)
	-- Angled Auto-Rod shaft
	part(m, "Rod", Vector3.new(0.24, 2.35, 0.24), CFrame.new(0.32, 0.48, 0) * CFrame.Angles(0, 0, math.rad(-26)), cyan)
	part(m, "TipOrb", Vector3.new(0.48, 0.48, 0.48), CFrame.new(0.88, 1.54, 0), boltGold, Enum.Material.Neon, Enum.PartType.Ball)
	-- Crisp 3D Lightning Bolt emblem in front
	part(m, "BoltTop", Vector3.new(0.56, 1.18, 0.32), CFrame.new(-0.56, 0.56, -0.45) * CFrame.Angles(0, 0, math.rad(-24)), boltGold, Enum.Material.Neon)
	part(m, "BoltBot", Vector3.new(0.52, 1.18, 0.32), CFrame.new(-0.28, -0.22, -0.45) * CFrame.Angles(0, 0, math.rad(-24)), boltGold, Enum.Material.Neon)
	return m, Vector3.new(0.44, 0.28, -0.85).Unit, 1.16
end

local function buildTravelIcon(): (Model, Vector3, number)
	-- Brass Maritime Nautical Compass with Red-North / Cream-South Needle!
	local m = Instance.new("Model")
	m.Name = "HudIcon_Travel"
	local brass = Color3.fromRGB(246, 192, 54)
	local darkBrass = Color3.fromRGB(168, 116, 28)
	local dial = Color3.fromRGB(24, 46, 84)
	local northRed = Color3.fromRGB(248, 68, 68)
	local southWhite = Color3.fromRGB(244, 248, 255)

	local tilt = CFrame.Angles(math.rad(-14), 0, 0)
	part(m, "Case", Vector3.new(0.56, 2.48, 2.48), tilt * CFrame.Angles(0, math.rad(90), 0), brass, nil, Enum.PartType.Cylinder)
	part(m, "Dial", Vector3.new(0.62, 1.96, 1.96), tilt * CFrame.Angles(0, math.rad(90), 0), dial, nil, Enum.PartType.Cylinder)
	part(m, "RingTop", Vector3.new(0.62, 0.42, 0.32), tilt * CFrame.new(0, 1.38, 0), darkBrass)
	-- Magnetic needle angled NE
	part(m, "NeedleN", Vector3.new(0.32, 1.02, 0.28), tilt * CFrame.Angles(0, 0, math.rad(-32)) * CFrame.new(0, 0.46, -0.34), northRed, Enum.Material.Neon)
	part(m, "NeedleS", Vector3.new(0.32, 0.96, 0.28), tilt * CFrame.Angles(0, 0, math.rad(-32)) * CFrame.new(0, -0.44, -0.34), southWhite)
	part(m, "Pin", Vector3.new(0.36, 0.36, 0.36), tilt * CFrame.new(0, 0, -0.38), brass, Enum.Material.Neon, Enum.PartType.Ball)
	return m, Vector3.new(0.36, 0.26, -0.89).Unit, 1.18
end

local function buildGuideIcon(): (Model, Vector3, number)
	-- Iconic Red-and-White Harbor Lighthouse Beacon!
	local m = Instance.new("Model")
	m.Name = "HudIcon_Guide"
	local red = Color3.fromRGB(228, 58, 58)
	local white = Color3.fromRGB(246, 248, 252)
	local rock = Color3.fromRGB(116, 126, 140)
	local lamp = Color3.fromRGB(255, 236, 112)

	part(m, "Rock", Vector3.new(2.05, 0.46, 2.05), CFrame.new(0, -1.24, 0), rock)
	part(m, "Band1", Vector3.new(1.36, 0.56, 1.36), CFrame.new(0, -0.74, 0), red)
	part(m, "Band2", Vector3.new(1.18, 0.56, 1.18), CFrame.new(0, -0.18, 0), white)
	part(m, "Band3", Vector3.new(1.02, 0.56, 1.02), CFrame.new(0, 0.38, 0), red)
	part(m, "Balcony", Vector3.new(1.42, 0.22, 1.42), CFrame.new(0, 0.76, 0), rock)
	part(m, "Lantern", Vector3.new(0.86, 0.62, 0.86), CFrame.new(0, 1.16, 0), lamp, Enum.Material.Neon)
	part(m, "Cap", Vector3.new(1.12, 0.36, 1.12), CFrame.new(0, 1.62, 0), red)
	return m, Vector3.new(0.54, 0.34, -0.77).Unit, 1.18
end

local BUILDERS: { [string]: () -> (Model, Vector3, number) } = {
	Daily = buildDailyIcon,
	Auto = buildAutoIcon,
	Travel = buildTravelIcon,
	Guide = buildGuideIcon,
}

function HudIconBuilder.build(iconId: string): (Model, Vector3, number)
	local resolvedId = ICON_ALIASES[iconId] or iconId
	local cached = templateCache[resolvedId]
	if cached then
		return cached.model:Clone(), cached.viewDir, cached.zoomMult
	end
	local customMod = CUSTOM_MODULES[resolvedId]
	local m: Model, dir: Vector3, zoom: number
	if customMod then
		m, dir, zoom = customMod.build()
	else
		local fn = BUILDERS[resolvedId] or BUILDERS[iconId]
		if fn then
			m, dir, zoom = fn()
		else
			m, dir, zoom = CUSTOM_MODULES.Quests.build()
		end
	end
	templateCache[resolvedId] = {
		model = m,
		viewDir = dir,
		zoomMult = zoom,
	}
	return m:Clone(), dir, zoom
end

function HudIconBuilder.getAllIds(): { string }
	local seen: { [string]: boolean } = {}
	local list: { string } = {}
	for _, id in ipairs({ "Bag", "Index", "Quests", "Daily", "Auto", "Plot", "Travel", "Ranks", "Guide", "Setup" }) do
		seen[id] = true
		table.insert(list, id)
	end
	local extra: { string } = {}
	for modName in pairs(CUSTOM_MODULES) do
		if not seen[modName] then
			seen[modName] = true
			table.insert(extra, modName)
		end
	end
	table.sort(extra)
	for _, modName in ipairs(extra) do
		table.insert(list, modName)
	end
	return list
end

return HudIconBuilder
