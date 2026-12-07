--!strict

-- MagicaVoxel Matte Voxel Boats (Rowboat, Motorboat, Captain's Trawler)
-- • Tapered stepped voxel hulls (curved prow & sheerline), cabin windows, life rings, oars & NightLanterns
-- • Preserves exact HullBase PrimaryPart, VehicleSeat/Seat names, BoardBoatPrompt, and -Z bow orientation!

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoatsConfig = require(Shared.Config.Boats)
local MagicaVoxelKit = require(Shared.Util.MagicaVoxelKit)

local BoatBuilder = {}

local BOAT_LIGHT_LABELS: { [string]: string } = {
	Rowboat = "Bow Oil Lantern",
	Motorboat = "Searchlight & Nav Lights",
	Trawler = "T-Top LED Light Bar",
	SolarYacht = "Yacht LEDs & Aqua Glow",
	RoyalSchooner = "Brass Ship Lanterns",
}

function BoatBuilder.getLightLabel(boatId: string): string
	return BOAT_LIGHT_LABELS[boatId] or "Boat Lights"
end

-- Registers an emissive boat lamp/lens part that cleanly switches between Neon (ON) and unlit tinted Glass (OFF).
local function registerBoatToggleGlow(part: BasePart, litColor: Color3, unlitColor: Color3?, flickerAmp: number?)
	part:SetAttribute("BoatToggleGlow", true)
	part:SetAttribute("LitColor", litColor)
	part:SetAttribute("UnlitColor", unlitColor or Color3.fromRGB(54, 62, 74))
	part:SetAttribute("FlickerAmp", flickerAmp or 0)
	part.Material = Enum.Material.Glass
	part.Color = unlitColor or Color3.fromRGB(54, 62, 74)
end

-- Registers a PointLight / SpotLight controlled strictly by the boat's LightsOn attribute (smooth, steady per-pixel Future illumination!).
local function registerBoatToggleLight(
	light: Light,
	litBrightness: number,
	_flickerAmp: number?,
	ignitionMode: ("Warm" | "Snap")?
)
	light:SetAttribute("BoatToggleLight", true)
	light:SetAttribute("LitBrightness", litBrightness)
	light:SetAttribute("FlickerAmp", 0)
	light:SetAttribute("IgnitionMode", ignitionMode or "Warm")
	light.Shadows = false
	light.Brightness = 0
	light.Enabled = false
end

-- Adds a silky-fading crossed volumetric Roblox Beam light cone (narrow at lens -> wide & fading to transparent over dark waves, zero hard box edges!).
local function addBoatHeadlightBeam(
	parent: Instance,
	namePrefix: string,
	originCF: CFrame,
	width: number,
	height: number,
	length: number,
	color: Color3,
	coreTrans: number?,
	_outerTrans: number?
)
	local startTrans = math.clamp((coreTrans or 0.72) - 0.14, 0.58, 0.84)
	local pitchDown = CFrame.Angles(math.rad(-7), 0, 0)

	local host = Instance.new("Part")
	host.Name = namePrefix .. "_BeamHost"
	host.Size = Vector3.new(0.2, 0.2, 0.2)
	host.CFrame = originCF * pitchDown
	host.Transparency = 1
	host.Anchored = false
	host.Massless = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Parent = parent

	local function makeCrossedBeam(suffix: string, rotZ: number, w0: number, w1: number)
		local att0 = Instance.new("Attachment")
		att0.Name = namePrefix .. "_Att0_" .. suffix
		att0.CFrame = CFrame.new(0, 0, -0.08) * CFrame.Angles(0, 0, rotZ)
		att0.Parent = host

		local att1 = Instance.new("Attachment")
		att1.Name = namePrefix .. "_Att1_" .. suffix
		att1.CFrame = CFrame.new(0, 0, -length) * CFrame.Angles(0, 0, rotZ)
		att1.Parent = host

		local beam = Instance.new("Beam")
		beam.Name = namePrefix .. "_Beam_" .. suffix
		beam.Attachment0 = att0
		beam.Attachment1 = att1
		beam.Color = ColorSequence.new(color)
		beam.LightEmission = 0.85
		beam.LightInfluence = 0
		beam.Width0 = w0
		beam.Width1 = w1
		beam.FaceCamera = false
		beam.Segments = 4
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, startTrans),
			NumberSequenceKeypoint.new(0.45, math.min(0.95, startTrans + 0.16)),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Enabled = false
		beam:SetAttribute("BoatLightBeam", true)
		beam:SetAttribute("LitTransparency", startTrans)
		beam.Parent = host
	end

	-- Crossed horizontal & vertical fan planes so the light cone looks smooth & volumetric from every camera angle!
	makeCrossedBeam("H", 0, math.max(0.35, width * 0.24), width * 2.15)
	makeCrossedBeam("V", math.rad(90), math.max(0.28, height * 0.26), height * 1.85)
end

local function makeHullBase(size: Vector3, cf: CFrame, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = "HullBase"
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = true
	p.CustomPhysicalProperties = PhysicalProperties.new(0.8, 0.0, 0.0, 1.0, 1.0)
	p.Parent = parent

	local centerAtt = Instance.new("Attachment")
	centerAtt.Name = "HullCenterAtt"
	centerAtt.Parent = p

	local linVel = Instance.new("LinearVelocity")
	linVel.Name = "BoatLinVel"
	linVel.Attachment0 = centerAtt
	linVel.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	linVel.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	linVel.RelativeTo = Enum.ActuatorRelativeTo.World
	linVel.MaxForce = 1e7
	linVel.VectorVelocity = Vector3.zero
	linVel.Enabled = false
	linVel.Parent = p

	local alignOri = Instance.new("AlignOrientation")
	alignOri.Name = "BoatAlignOri"
	alignOri.Attachment0 = centerAtt
	alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOri.RigidityEnabled = false
	alignOri.MaxTorque = 1e7
	alignOri.Responsiveness = 22
	alignOri.CFrame = cf - cf.Position
	alignOri.Enabled = false
	alignOri.Parent = p

	return p
end

local function makeSeat(name: string, cf: CFrame, color: Color3, parent: Instance, hull: BasePart, isDriver: boolean?): Seat | VehicleSeat
	local seat: any = Instance.new(if isDriver then "VehicleSeat" else "Seat")
	seat.Name = name
	seat.Size = Vector3.new(2.2, 0.7, 2.2)
	seat.CFrame = cf
	seat.Color = color
	seat.Material = Enum.Material.SmoothPlastic
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.BottomSurface = Enum.SurfaceType.Smooth
	seat.Anchored = false
	seat.Massless = true
	seat.CanCollide = true
	seat.Disabled = false
	if isDriver then
		seat.HeadsUpDisplay = false
		seat.MaxSpeed = 0
		seat.Torque = 0
	end
	seat.Parent = parent

	local w = Instance.new("WeldConstraint")
	w.Part0 = hull
	w.Part1 = seat
	w.Parent = seat
	return seat
end

local function weldTreeToRoot(tree: Instance, root: BasePart)
	for _, desc in ipairs(tree:GetDescendants()) do
		if desc:IsA("BasePart") and desc ~= root then
			desc.Anchored = false
			desc.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = desc
			w.Parent = desc
		end
	end
end

-- Helper: creates a clean matte SmoothPlastic decorative boat part (0 Studs, CanCollide = false)
local function makeBoatPart(props: {
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?,
	transparency: number?,
	castShadow: boolean?,
	parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.CFrame = props.cf
	p.Color = props.color
	p.Material = props.material or Enum.Material.SmoothPlastic
	if props.shape then
		p.Shape = props.shape
	end
	p.Transparency = props.transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.FrontSurface = Enum.SurfaceType.Smooth
	p.BackSurface = Enum.SurfaceType.Smooth
	p.LeftSurface = Enum.SurfaceType.Smooth
	p.RightSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = if props.castShadow ~= nil then props.castShadow else (p.Transparency < 0.5)
	p.Parent = props.parent
	return p
end

-- Helper: builds a seamless curved strake panel spanning 4 3D quad corners (bl, br, tl, tr) in local boat space
local function makeStrakePanel(
	name: string,
	originCF: CFrame,
	bl: Vector3,
	br: Vector3,
	tl: Vector3,
	tr: Vector3,
	thickness: number,
	color: Color3,
	parent: Instance
): Part
	local mid = (bl + br + tl + tr) * 0.25
	local longVec = ((br + tr) * 0.5) - ((bl + tl) * 0.5)
	local upVec = ((tl + tr) * 0.5) - ((bl + br) * 0.5)
	local length = math.max(0.12, longVec.Magnitude)
	local height = math.max(0.12, upVec.Magnitude)

	local backUnit = longVec.Unit
	local rightUnit = upVec:Cross(backUnit)
	if rightUnit.Magnitude < 1e-4 then
		rightUnit = Vector3.new(1, 0, 0)
	else
		rightUnit = rightUnit.Unit
	end
	local upUnit = backUnit:Cross(rightUnit).Unit

	local localCF = CFrame.fromMatrix(mid, rightUnit, upUnit, backUnit)
	return makeBoatPart({
		name = name,
		size = Vector3.new(thickness, height + 0.08, length + 0.14),
		cf = originCF * localCF,
		color = color,
		parent = parent,
	})
end

-- Helper: builds a watertight trapezoidal horizontal deck segment between z0 (half-width hw0) and z1 (half-width hw1).
-- Uses a center rectangular plank plus twin flush horizontal WedgePart side triangles so curved hulls have ZERO surface
-- gaps AND ZERO poking corners!
local function addTaperedDeckSegment(
	namePrefix: string,
	originCF: CFrame,
	z0: number,
	z1: number,
	hw0: number,
	hw1: number,
	deckY: number,
	thickness: number,
	color: Color3,
	parent: Instance
)
	local zMin = math.min(z0, z1)
	local zMax = math.max(z0, z1)
	local segLen = math.max(0.08, zMax - zMin)
	local zMid = (zMin + zMax) * 0.5
	local w0 = math.max(0, if z0 <= z1 then hw0 else hw1)
	local w1 = math.max(0, if z0 <= z1 then hw1 else hw0)
	local minHw = math.min(w0, w1)
	local maxHw = math.max(w0, w1)
	local deltaHw = maxHw - minHw

	if maxHw < 0.04 then
		return
	end

	-- Center rectangular plank covering [-minHw, +minHw]
	if minHw >= 0.04 then
		makeBoatPart({
			name = namePrefix,
			size = Vector3.new(minHw * 2.0, thickness, segLen + 0.04),
			cf = originCF * CFrame.new(0, deckY, zMid),
			color = color,
			parent = parent,
		})
	end

	-- Twin horizontal WedgePart side triangles filling [minHw .. maxHw] seamlessly along the hull curve
	if deltaHw >= 0.03 then
		-- wideDir = +1 when widening toward +Z (zMax, typical bow), -1 when widening toward -Z (zMin, typical stern)
		local wideDir = if w1 >= w0 then 1 else -1
		local backV = Vector3.new(0, 0, wideDir)
		local wedgeW = deltaHw + 0.02
		local wedgeLen = segLen + 0.04
		local wedgeY = deckY - 0.002 -- hairline anti-Z-fight recess against center slab

		for _, side in ipairs({ -1, 1 }) do
			local upV = Vector3.new(side, 0, 0) -- -localY = inner edge (minHw), +localY = outer edge (maxHw)
			local rightV = upV:Cross(backV) -- strictly vertical (0, ±1, 0), guaranteeing det = +1 right-handed basis
			local cx = side * (minHw + deltaHw * 0.5 - 0.01)
			local localCF = CFrame.fromMatrix(Vector3.new(cx, wedgeY, zMid), rightV, upV, backV)

			local w = Instance.new("WedgePart")
			w.Name = namePrefix .. "_Tri" .. (if side < 0 then "L" else "R")
			w.Size = Vector3.new(thickness, wedgeW, wedgeLen)
			w.CFrame = originCF * localCF
			w.Color = color
			w.Material = Enum.Material.SmoothPlastic
			w.TopSurface = Enum.SurfaceType.Smooth
			w.BottomSurface = Enum.SurfaceType.Smooth
			w.FrontSurface = Enum.SurfaceType.Smooth
			w.BackSurface = Enum.SurfaceType.Smooth
			w.LeftSurface = Enum.SurfaceType.Smooth
			w.RightSurface = Enum.SurfaceType.Smooth
			w.Anchored = false
			w.Massless = true
			w.CanCollide = false
			w.CanQuery = false
			w.CanTouch = false
			w.CastShadow = true
			w.Parent = parent
		end
	end
end

-- Articulated Rowboat Oars attached to BoatVisualRoot via Motor6D:
-- Default C0 stows neatly lengthwise across the wooden benches (matches reference turnaround!),
-- while RowC0 attribute lets BoatMotionController smoothly swing them out & row through the water when sailing!
local function attachAnimatedOars(visualRoot: BasePart, parent: Instance, scale: number?, yOffset: number?)
	local sc = scale or 1.0
	local dy = yOffset or 0
	local C_SHAFT = Color3.fromRGB(220, 174, 112)
	local C_BLADE = Color3.fromRGB(206, 152, 88)
	local C_GRIP = Color3.fromRGB(134, 82, 42)
	local C_BAND = Color3.fromRGB(76, 86, 102)

	for _, side in ipairs({ { name = "OarPivotL", sign = -1 }, { name = "OarPivotR", sign = 1 } }) do
		local s = side.sign
		-- Stowed pose: resting flat lengthwise across the interior thwart benches (clear of center driver seat!)
		local stowedC0 = CFrame.new(s * 1.48 * sc, 0.90 * sc + dy, 0.15 * sc) * CFrame.Angles(0, s * math.rad(88), 0)
		-- Active rowing pose: pivoted on the midship oarlocks, blades dipping cleanly into the +0.32 waterline!
		local rowC0 = CFrame.new(s * 2.52 * sc, 1.46 * sc + dy, 0.10 * sc) * CFrame.Angles(0, s * math.rad(-10), s * math.rad(-18))

		local hub = makeBoatPart({
			name = side.name .. "_Hub",
			size = Vector3.new(0.22, 0.22, 0.22) * sc,
			cf = visualRoot.CFrame * stowedC0,
			color = C_BAND,
			material = Enum.Material.Metal,
			transparency = 1,
			castShadow = false,
			parent = parent,
		})

		-- Oar local axis: extends along +s*X from handle (-s*1.2) -> collar (0) -> blade tip (+s*4.3)
		local grip = makeBoatPart({
			name = side.name .. "_Grip",
			size = Vector3.new(1.05, 0.17, 0.17) * sc,
			cf = hub.CFrame * CFrame.new(-s * 0.95 * sc, 0, 0),
			shape = Enum.PartType.Cylinder,
			color = C_GRIP,
			parent = parent,
		})
		local shaft = makeBoatPart({
			name = side.name .. "_Shaft",
			size = Vector3.new(3.95, 0.15, 0.15) * sc,
			cf = hub.CFrame * CFrame.new(s * 1.42 * sc, 0, 0),
			shape = Enum.PartType.Cylinder,
			color = C_SHAFT,
			parent = parent,
		})
		local collar = makeBoatPart({
			name = side.name .. "_Collar",
			size = Vector3.new(0.28, 0.21, 0.21) * sc,
			cf = hub.CFrame * CFrame.new(0, 0, 0),
			shape = Enum.PartType.Cylinder,
			color = C_BAND,
			material = Enum.Material.Metal,
			parent = parent,
		})
		local bladeNeck = makeBoatPart({
			name = side.name .. "_BladeNeck",
			size = Vector3.new(0.75, 0.11, 0.34) * sc,
			cf = hub.CFrame * CFrame.new(s * 3.45 * sc, 0, 0),
			color = C_BLADE,
			parent = parent,
		})
		local blade = makeBoatPart({
			name = side.name .. "_Blade",
			size = Vector3.new(1.45, 0.09, 0.56) * sc,
			cf = hub.CFrame * CFrame.new(s * 4.25 * sc, 0, 0),
			color = C_BLADE,
			parent = parent,
		})

		for _, part in ipairs({ grip, shaft, collar, bladeNeck, blade }) do
			local w = Instance.new("WeldConstraint")
			w.Part0 = hub
			w.Part1 = part
			w.Parent = part
		end

		local m6d = Instance.new("Motor6D")
		m6d.Name = side.name
		m6d.Part0 = visualRoot
		m6d.Part1 = hub
		m6d.C0 = stowedC0
		m6d.C1 = CFrame.new()
		m6d:SetAttribute("RowC0", rowC0)
		m6d.Parent = visualRoot
	end
end

-- Articulated Pennant / Tri-Color Marine Ensign Flag attached to BoatVisualRoot via Motor6D (flutters smoothly in breeze!)
local function attachAnimatedSternFlag(
	visualRoot: BasePart,
	parent: Instance,
	customC0: CFrame?,
	scale: number?,
	tricolor: boolean?,
	horizontalTricolor: boolean?
)
	local sc = scale or 1.0
	local C_FLAG_BLUE = Color3.fromRGB(62, 134, 214)
	local C_FLAG_TIP = Color3.fromRGB(52, 118, 198)
	local flagC0 = customC0 or CFrame.new(0, 3.82 * sc, 6.32 * sc)

	local pivot = makeBoatPart({
		name = "SternFlag_Pivot",
		size = Vector3.new(0.14, 0.92, 0.14) * sc,
		cf = visualRoot.CFrame * flagC0,
		color = C_FLAG_BLUE,
		transparency = 1,
		castShadow = false,
		parent = parent,
	})
	local parts: { BasePart } = {}
	if horizontalTricolor then
		-- Horizontal Navy / Cream / Amber maritime ensign matching Level 5 Grand Schooner reference!
		local cols = { Color3.fromRGB(40, 74, 132), Color3.fromRGB(238, 240, 244), Color3.fromRGB(218, 126, 62) }
		for idx, col in ipairs(cols) do
			table.insert(parts, makeBoatPart({
				name = "SternFlag_Band_" .. tostring(idx),
				size = Vector3.new(0.10, 0.36, 1.85) * sc,
				cf = pivot.CFrame * CFrame.new(0, (0.36 - (idx - 1) * 0.36) * sc, 0.98 * sc),
				color = col,
				parent = parent,
			}))
		end
	elseif tricolor then
		-- Philippine-inspired maritime ensign on Level 4 Solar Flybridge Yacht!
		-- White hoist triangle on pole side with 8-ray Golden Sun & 3 Golden Corner Stars (visible on BOTH faces!),
		-- Royal Blue upper horizontal stripe, Crimson Red lower horizontal stripe — zero coplanar Z-fighting!
		local C_PH_BLUE = Color3.fromRGB(0, 56, 168)
		local C_PH_RED = Color3.fromRGB(206, 17, 38)
		local C_PH_WHITE = Color3.fromRGB(244, 246, 250)
		local C_PH_GOLD = Color3.fromRGB(252, 209, 22)

		local flagT = 0.10 * sc
		local halfH = 0.54 * sc
		local triLen = 0.84 * sc
		local flyLen = 1.24 * sc
		local poleZ = 0.08 * sc

		local function makeFlagWedge(name: string, size: Vector3, cf: CFrame, col: Color3): WedgePart
			local w = Instance.new("WedgePart")
			w.Name = name
			w.Size = size
			w.CFrame = cf
			w.Color = col
			w.Material = Enum.Material.SmoothPlastic
			w.TopSurface = Enum.SurfaceType.Smooth
			w.BottomSurface = Enum.SurfaceType.Smooth
			w.Anchored = false
			w.Massless = true
			w.CanCollide = false
			w.CanQuery = false
			w.CanTouch = false
			w.CastShadow = true
			w.Parent = parent
			return w
		end

		-- White equilateral-style hoist triangle (split cleanly into top & bottom wedges along Y = 0)
		table.insert(parts, makeFlagWedge(
			"SternFlag_PH_WhiteTop",
			Vector3.new(flagT, halfH - 0.004 * sc, triLen),
			pivot.CFrame * CFrame.new(0, halfH * 0.5 + 0.002 * sc, poleZ + triLen * 0.5) * CFrame.Angles(0, math.pi, 0),
			C_PH_WHITE
		))
		table.insert(parts, makeFlagWedge(
			"SternFlag_PH_WhiteBot",
			Vector3.new(flagT, halfH - 0.004 * sc, triLen),
			pivot.CFrame * CFrame.new(0, -halfH * 0.5 - 0.002 * sc, poleZ + triLen * 0.5) * CFrame.Angles(math.pi, 0, 0),
			C_PH_WHITE
		))
		-- Complementary Royal Blue (top) & Crimson Red (bottom) hoist corner wedges (slightly thinner by 0.008 so zero Z-fighting!)
		table.insert(parts, makeFlagWedge(
			"SternFlag_PH_BlueCorner",
			Vector3.new(flagT - 0.008 * sc, halfH - 0.004 * sc, triLen),
			pivot.CFrame * CFrame.new(0, halfH * 0.5 + 0.002 * sc, poleZ + triLen * 0.5) * CFrame.Angles(0, 0, math.pi),
			C_PH_BLUE
		))
		table.insert(parts, makeFlagWedge(
			"SternFlag_PH_RedCorner",
			Vector3.new(flagT - 0.008 * sc, halfH - 0.004 * sc, triLen),
			pivot.CFrame * CFrame.new(0, -halfH * 0.5 - 0.002 * sc, poleZ + triLen * 0.5),
			C_PH_RED
		))
		-- Main Royal Blue (upper) & Crimson Red (lower) horizontal fly stripes (butt-jointed at poleZ + triLen)
		table.insert(parts, makeBoatPart({
			name = "SternFlag_PH_BlueFly",
			size = Vector3.new(flagT, halfH - 0.004 * sc, flyLen),
			cf = pivot.CFrame * CFrame.new(0, halfH * 0.5 + 0.002 * sc, poleZ + triLen + flyLen * 0.5),
			color = C_PH_BLUE,
			parent = parent,
		}))
		table.insert(parts, makeBoatPart({
			name = "SternFlag_PH_RedFly",
			size = Vector3.new(flagT, halfH - 0.004 * sc, flyLen),
			cf = pivot.CFrame * CFrame.new(0, -halfH * 0.5 - 0.002 * sc, poleZ + triLen + flyLen * 0.5),
			color = C_PH_RED,
			parent = parent,
		}))
		-- Golden 8-Ray Sun (proud on BOTH port & starboard faces for crisp visibility + zero Z-fighting!)
		local sunZ = poleZ + triLen * 0.36
		table.insert(parts, makeBoatPart({
			name = "SternFlag_PH_SunCore",
			size = Vector3.new(flagT + 0.036 * sc, 0.22 * sc, 0.22 * sc),
			cf = pivot.CFrame * CFrame.new(0, 0, sunZ),
			shape = Enum.PartType.Cylinder,
			color = C_PH_GOLD,
			parent = parent,
		}))
		for rayIdx = 0, 3 do
			table.insert(parts, makeBoatPart({
				name = "SternFlag_PH_SunRay_" .. tostring(rayIdx + 1),
				size = Vector3.new(flagT + (0.022 + rayIdx * 0.002) * sc, 0.38 * sc, 0.045 * sc),
				cf = pivot.CFrame * CFrame.new(0, 0, sunZ) * CFrame.Angles(math.rad(rayIdx * 45), 0, 0),
				color = C_PH_GOLD,
				parent = parent,
			}))
		end
		-- 3 Golden Corner Stars inside the white hoist triangle!
		local starCoords = {
			Vector3.new(0,  0.37 * sc, poleZ + 0.14 * sc),
			Vector3.new(0, -0.37 * sc, poleZ + 0.14 * sc),
			Vector3.new(0,  0.00,      poleZ + triLen - 0.16 * sc),
		}
		for sIdx, sPos in ipairs(starCoords) do
			table.insert(parts, makeBoatPart({
				name = "SternFlag_PH_Star_" .. tostring(sIdx),
				size = Vector3.new(flagT + 0.032 * sc, 0.10 * sc, 0.10 * sc),
				cf = pivot.CFrame * CFrame.new(sPos) * CFrame.Angles(math.rad(45), 0, 0),
				color = C_PH_GOLD,
				parent = parent,
			}))
		end
	else
		table.insert(parts, makeBoatPart({
			name = "SternFlag_Body",
			size = Vector3.new(0.10, 0.94, 1.32) * sc,
			cf = pivot.CFrame * CFrame.new(0, 0, 0.68 * sc),
			color = C_FLAG_BLUE,
			parent = parent,
		}))
		table.insert(parts, makeBoatPart({
			name = "SternFlag_Tip",
			size = Vector3.new(0.09, 0.72, 0.52) * sc,
			cf = pivot.CFrame * CFrame.new(0, 0.08 * sc, 1.48 * sc) * CFrame.Angles(math.rad(-14), 0, 0),
			color = C_FLAG_TIP,
			parent = parent,
		}))
	end
	for _, part in ipairs(parts) do
		local w = Instance.new("WeldConstraint")
		w.Part0 = pivot
		w.Part1 = part
		w.Parent = part
	end

	local m6d = Instance.new("Motor6D")
	m6d.Name = "SternFlagPivot"
	m6d.Part0 = visualRoot
	m6d.Part1 = pivot
	m6d.C0 = flagC0
	m6d.C1 = CFrame.new()
	m6d.Parent = visualRoot
end

-- Articulated Schooner Sail Booms & Triangular Cream-Canvas Marconi Sails (sway & tack with breeze via Motor6D!)
local function attachAnimatedSailBooms(visualRoot: BasePart, parent: Instance, scale: number?)
	local sc = scale or 1.0
	local C_BOOM_WOOD = Color3.fromRGB(186, 134, 80)
	local C_SAIL_CREAM = Color3.fromRGB(232, 224, 206)
	local C_SAIL_TRIM = Color3.fromRGB(198, 188, 168)

	local specs = {
		{ idx = 1, name = "Foresail", mastZ = -10.2, boomY = 6.35, boomLen = 10.6, sailH = 20.6 },
		{ idx = 2, name = "Mainsail", mastZ = 1.9, boomY = 6.30, boomLen = 9.2, sailH = 18.2 },
		{ idx = 3, name = "Mizzensail", mastZ = 11.9, boomY = 6.15, boomLen = 6.2, sailH = 13.8 },
	}

	for _, sp in ipairs(specs) do
		local pivotC0 = CFrame.new(0, sp.boomY * sc, (sp.mastZ + 0.35) * sc)
		local hub = makeBoatPart({
			name = "SailBoomHub_" .. tostring(sp.idx),
			size = Vector3.new(0.45, 0.45, 0.45) * sc,
			cf = visualRoot.CFrame * pivotC0,
			color = C_BOOM_WOOD,
			transparency = 1,
			castShadow = false,
			parent = parent,
		})

		local boom = makeBoatPart({
			name = sp.name .. "_Boom",
			size = Vector3.new(0.32, 0.34, sp.boomLen) * sc,
			cf = hub.CFrame * CFrame.new(0, 0, sp.boomLen * 0.5 * sc),
			color = C_BOOM_WOOD,
			parent = parent,
		})

		-- Crisp vertical-luff triangular Marconi sail (rotated 180 deg around Y so vertical leg hugs the mast at -Z!)
		local sail = Instance.new("WedgePart")
		sail.Name = sp.name .. "_Canvas"
		sail.Size = Vector3.new(0.18, sp.sailH, sp.boomLen - 0.35) * sc
		sail.CFrame = hub.CFrame * CFrame.new(0, (sp.sailH * 0.5 + 0.16) * sc, ((sp.boomLen - 0.35) * 0.5 + 0.08) * sc) * CFrame.Angles(0, math.pi, 0)
		sail.Color = C_SAIL_CREAM
		sail.Material = Enum.Material.SmoothPlastic
		sail.TopSurface = Enum.SurfaceType.Smooth
		sail.BottomSurface = Enum.SurfaceType.Smooth
		sail.Anchored = false
		sail.Massless = true
		sail.CanCollide = false
		sail.CanTouch = false
		sail.CanQuery = false
		sail.CastShadow = true
		sail.Parent = parent

		local footTrim = makeBoatPart({
			name = sp.name .. "_FootTrim",
			size = Vector3.new(0.22, 0.16, sp.boomLen - 0.35) * sc,
			cf = hub.CFrame * CFrame.new(0, 0.24 * sc, ((sp.boomLen - 0.35) * 0.5 + 0.08) * sc),
			color = C_SAIL_TRIM,
			parent = parent,
		})

		for _, part in ipairs({ boom, sail, footTrim }) do
			local w = Instance.new("WeldConstraint")
			w.Part0 = hub
			w.Part1 = part
			w.Parent = part
		end

		local m6d = Instance.new("Motor6D")
		m6d.Name = "SailBoomPivot_" .. tostring(sp.idx)
		m6d.Part0 = visualRoot
		m6d.Part1 = hub
		m6d.C0 = pivotC0
		m6d.C1 = CFrame.new()
		m6d.Parent = visualRoot
	end
end

-- Articulated Spinning Rooftop Radar Scanner Bar attached to BoatVisualRoot via Motor6D
local function attachAnimatedRadar(visualRoot: BasePart, parent: Instance, radarC0: CFrame, scale: number?)
	local sc = scale or 1.0
	local C_WHITE = Color3.fromRGB(238, 240, 244)
	local C_GRAY = Color3.fromRGB(142, 152, 168)

	local hub = makeBoatPart({
		name = "Radar_Hub",
		size = Vector3.new(0.28, 0.28, 0.28) * sc,
		cf = visualRoot.CFrame * radarC0,
		shape = Enum.PartType.Cylinder,
		color = C_GRAY,
		parent = parent,
	})
	local bar = makeBoatPart({
		name = "Radar_ScannerBar",
		size = Vector3.new(1.48, 0.16, 0.24) * sc,
		cf = hub.CFrame * CFrame.new(0, 0.12 * sc, 0),
		color = C_WHITE,
		parent = parent,
	})
	local w = Instance.new("WeldConstraint")
	w.Part0 = hub
	w.Part1 = bar
	w.Parent = bar

	local m6d = Instance.new("Motor6D")
	m6d.Name = "RadarPivot"
	m6d.Part0 = visualRoot
	m6d.Part1 = hub
	m6d.C0 = radarC0
	m6d.C1 = CFrame.new()
	m6d.Parent = visualRoot
end

-- Articulated Swaying Rope Fish Net Hoisted by Aft Hydraulic Crane (Motor6D pendulum animated by BoatMotionController!)
local function attachAnimatedCraneNet(visualRoot: BasePart, parent: Instance, craneTipC0: CFrame, scale: number?)
	local sc = scale or 1.0
	local C_ROPE = Color3.fromRGB(224, 188, 132)
	local C_FISH_BLUE = Color3.fromRGB(48, 114, 184)
	local C_FISH_BELLY = Color3.fromRGB(184, 214, 236)
	local C_IRON = Color3.fromRGB(46, 56, 72)

	local hook = makeBoatPart({
		name = "CraneNet_Hook",
		size = Vector3.new(0.26, 0.34, 0.26) * sc,
		cf = visualRoot.CFrame * craneTipC0,
		color = C_IRON,
		material = Enum.Material.Metal,
		parent = parent,
	})
	local parts: { BasePart } = {}

	table.insert(parts, makeBoatPart({
		name = "CraneNet_Cable",
		size = Vector3.new(0.08, 0.85, 0.08) * sc,
		cf = hook.CFrame * CFrame.new(0, -0.45 * sc, 0),
		color = C_ROPE,
		parent = parent,
	}))

	local knotY = -0.85 * sc
	local midY = -2.25 * sc
	local botY = -3.15 * sc
	local netR = 1.15 * sc
	for i = 0, 5 do
		local ang = (i / 6) * math.pi * 2
		local nextAng = ((i + 1) / 6) * math.pi * 2
		local topPt = Vector3.new(0, knotY, 0)
		local midPt = Vector3.new(math.cos(ang) * netR, midY, math.sin(ang) * netR)
		local nextMid = Vector3.new(math.cos(nextAng) * netR, midY, math.sin(nextAng) * netR)
		local botPt = Vector3.new(math.cos(ang) * 0.42 * sc, botY, math.sin(ang) * 0.42 * sc)

		local uDir = midPt - topPt
		table.insert(parts, makeBoatPart({
			name = "CraneNet_UpperRope_" .. tostring(i + 1),
			size = Vector3.new(0.08 * sc, 0.08 * sc, uDir.Magnitude),
			cf = hook.CFrame * CFrame.lookAt((topPt + midPt) * 0.5, midPt),
			color = C_ROPE,
			parent = parent,
		}))
		local mDir = nextMid - midPt
		table.insert(parts, makeBoatPart({
			name = "CraneNet_MidRope_" .. tostring(i + 1),
			size = Vector3.new(0.08 * sc, 0.08 * sc, mDir.Magnitude),
			cf = hook.CFrame * CFrame.lookAt((midPt + nextMid) * 0.5, nextMid),
			color = C_ROPE,
			parent = parent,
		}))
		local lDir = botPt - midPt
		table.insert(parts, makeBoatPart({
			name = "CraneNet_LowerRope_" .. tostring(i + 1),
			size = Vector3.new(0.08 * sc, 0.08 * sc, lDir.Magnitude),
			cf = hook.CFrame * CFrame.lookAt((midPt + botPt) * 0.5, botPt),
			color = C_ROPE,
			parent = parent,
		}))
	end
	table.insert(parts, makeBoatPart({
		name = "CraneNet_Bottom",
		size = Vector3.new(0.14, 0.95, 0.95) * sc,
		cf = hook.CFrame * CFrame.new(0, botY, 0) * CFrame.Angles(0, 0, math.rad(90)),
		shape = Enum.PartType.Cylinder,
		color = C_ROPE,
		parent = parent,
	}))

	for fIdx, fSpec in ipairs({
		{ off = Vector3.new(-0.18, -2.62, 0.08) * sc, rot = CFrame.Angles(math.rad(12), math.rad(28), math.rad(-10)) },
		{ off = Vector3.new(0.22, -2.42, -0.16) * sc, rot = CFrame.Angles(math.rad(-14), math.rad(-140), math.rad(8)) },
	}) do
		local fCF = hook.CFrame * CFrame.new(fSpec.off) * fSpec.rot
		table.insert(parts, makeBoatPart({
			name = "CraneNet_FishBody_" .. tostring(fIdx),
			size = Vector3.new(0.56, 0.62, 1.35) * sc,
			cf = fCF,
			shape = Enum.PartType.Ball,
			color = C_FISH_BLUE,
			parent = parent,
		}))
		table.insert(parts, makeBoatPart({
			name = "CraneNet_FishBelly_" .. tostring(fIdx),
			size = Vector3.new(0.42, 0.34, 1.05) * sc,
			cf = fCF * CFrame.new(0, -0.18 * sc, 0),
			shape = Enum.PartType.Ball,
			color = C_FISH_BELLY,
			parent = parent,
		}))
		table.insert(parts, makeBoatPart({
			name = "CraneNet_FishTail_" .. tostring(fIdx),
			size = Vector3.new(0.12, 0.54, 0.44) * sc,
			cf = fCF * CFrame.new(0, 0.02 * sc, 0.72 * sc),
			color = C_FISH_BLUE,
			parent = parent,
		}))
	end

	for _, part in ipairs(parts) do
		local w = Instance.new("WeldConstraint")
		w.Part0 = hook
		w.Part1 = part
		w.Parent = part
	end

	local m6d = Instance.new("Motor6D")
	m6d.Name = "CraneNetPivot"
	m6d.Part0 = visualRoot
	m6d.Part1 = hook
	m6d.C0 = craneTipC0
	m6d.C1 = CFrame.new()
	m6d.Parent = visualRoot
end

-- Articulated Brass Stern Propeller attached to BoatVisualRoot via Motor6D (Motorboat & Trawler)
local function attachAnimatedPropeller(visualRoot: BasePart, parent: Instance, zOffset: number, scale: number)
	local hub = Instance.new("Part")
	hub.Name = "PropellerHub"
	hub.Shape = Enum.PartType.Cylinder
	hub.Size = Vector3.new(0.75 * scale, 0.48 * scale, 0.48 * scale)
	hub.Color = Color3.fromRGB(236, 186, 58)
	hub.Material = Enum.Material.Metal
	hub.TopSurface = Enum.SurfaceType.Smooth
	hub.BottomSurface = Enum.SurfaceType.Smooth
	hub.Anchored = false
	hub.Massless = true
	hub.CanCollide = false
	hub.CanQuery = false
	hub.CanTouch = false
	hub.CFrame = visualRoot.CFrame * CFrame.new(0, -0.55, zOffset) * CFrame.Angles(0, math.rad(90), 0)
	hub.Parent = parent

	for b = 0, 2 do
		local ang = math.rad(b * 120)
		local blade = Instance.new("Part")
		blade.Name = "PropBlade_" .. tostring(b + 1)
		blade.Size = Vector3.new(0.14 * scale, 1.1 * scale, 0.42 * scale)
		blade.Color = Color3.fromRGB(246, 206, 78)
		blade.Material = Enum.Material.Metal
		blade.TopSurface = Enum.SurfaceType.Smooth
		blade.BottomSurface = Enum.SurfaceType.Smooth
		blade.Anchored = false
		blade.Massless = true
		blade.CanCollide = false
		blade.CanQuery = false
		blade.CanTouch = false
		blade.CFrame = hub.CFrame * CFrame.Angles(ang, 0, 0) * CFrame.new(0, 0.52 * scale, 0)
		blade.Parent = parent

		local w = Instance.new("WeldConstraint")
		w.Part0 = hub
		w.Part1 = blade
		w.Parent = blade
	end

	local m6d = Instance.new("Motor6D")
	m6d.Name = "PropellerPivot"
	m6d.Part0 = visualRoot
	m6d.Part1 = hub
	m6d.C0 = CFrame.new(0, -0.55, zOffset) * CFrame.Angles(0, math.rad(90), 0)
	m6d.C1 = CFrame.new()
	m6d.Parent = visualRoot
end

-- Bespoke Level 1 Boat ("Brick Rowboat"): Sculpted double-ended coastal wooden skiff
-- matching the multi-view reference turnaround: navy keel, 3-strake chestnut planking, Harbor Blue gunwale,
-- pale birch inner cap, upturned blue-capped stem posts, 3 oak thwarts, ribbed floorboards, bow lantern,
-- coiled cream rope, stern cobalt pennant mast, slatted fish crate & blue-lid fishing barrel!
local function buildRowboatVoxels(originCF: CFrame, _info: any, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "RowboatHull"
	model.Parent = parent

	local C_KEEL = Color3.fromRGB(32, 42, 62)
	local C_STRAKE_LO_A = Color3.fromRGB(112, 62, 34)
	local C_STRAKE_LO_B = Color3.fromRGB(124, 70, 38)
	local C_STRAKE_MID_A = Color3.fromRGB(148, 84, 44)
	local C_STRAKE_MID_B = Color3.fromRGB(136, 76, 40)
	local C_STRAKE_HI_A = Color3.fromRGB(176, 108, 58)
	local C_STRAKE_HI_B = Color3.fromRGB(164, 98, 52)
	local C_GUNWALE_BLUE = Color3.fromRGB(48, 102, 182)
	local C_CAP_CREAM = Color3.fromRGB(232, 218, 192)
	local C_DECK_LIGHT = Color3.fromRGB(206, 154, 96)
	local C_DECK_RIB = Color3.fromRGB(134, 84, 46)
	local C_BENCH = Color3.fromRGB(224, 174, 112)
	local C_BENCH_SHADE = Color3.fromRGB(168, 116, 66)
	local C_POST_WOOD = Color3.fromRGB(122, 68, 34)
	local C_IRON = Color3.fromRGB(46, 56, 72)
	local C_LANTERN = Color3.fromRGB(255, 224, 120)
	local C_ROPE = Color3.fromRGB(238, 224, 194)
	local C_BUCKET_BLUE = Color3.fromRGB(56, 128, 212)
	local C_BRASS = Color3.fromRGB(218, 172, 62)

	local HALF_LEN = 7.8
	local MAX_HALF_W = 2.65
	local NUM_SEGS = 10

	local function halfWidth(u: number): number
		local clamped = math.clamp(1 - u * u, 0, 1)
		return MAX_HALF_W * math.pow(clamped, 0.62)
	end

	local function sheerRise(u: number): number
		return 0.62 * (u * u)
	end

	local function keelY(u: number): number
		return -0.68 + 0.22 * (u * u * u * u)
	end

	-- Precompute longitudinal stations from Bow (u = -1, z = -7.8) to Stern (u = +1, z = +7.8)
	local stations: { { u: number, z: number, w: number, sheer: number, ky: number } } = {}
	for i = 0, NUM_SEGS do
		local u = -1 + (i / NUM_SEGS) * 2
		stations[i + 1] = {
			u = u,
			z = u * HALF_LEN,
			w = halfWidth(u),
			sheer = sheerRise(u),
			ky = keelY(u),
		}
	end

	-- 1. CURVED MULTI-STRAKE DOUBLE-ENDED HULL (Port & Starboard) + NAVY KEEL + FLOORBOARDS
	for i = 1, NUM_SEGS do
		local s0 = stations[i]
		local s1 = stations[i + 1]
		local zMid = (s0.z + s1.z) * 0.5
		local segLen = math.abs(s1.z - s0.z)
		local kyMid = (s0.ky + s1.ky) * 0.5
		local wMin = math.min(s0.w, s1.w)
		local wAvg = (s0.w + s1.w) * 0.5
		local alt = (i % 2 == 0)

		-- Deep Navy-Charcoal Keel spine
		local keelA = Vector3.new(0, s0.ky, s0.z)
		local keelB = Vector3.new(0, s1.ky, s1.z)
		makeBoatPart({
			name = "Keel_" .. tostring(i),
			size = Vector3.new(math.max(0.30, wAvg * 0.34), 0.24, (keelB - keelA).Magnitude + 0.14),
			cf = originCF * CFrame.lookAt((keelA + keelB) * 0.5, keelB),
			color = C_KEEL,
			parent = model,
		})

		-- Solid Recessed Warm Golden-Oak Bilge Floorboards + Dark Walnut Rib Strips (tapered flush to curved hull!)
		if math.max(s0.w, s1.w) > 0.25 then
			local floorY = kyMid + 0.56
			addTaperedDeckSegment(
				"FloorDeck_" .. tostring(i),
				originCF,
				s0.z,
				s1.z,
				s0.w * 0.72,
				s1.w * 0.72,
				floorY,
				0.18,
				if alt then C_DECK_LIGHT else Color3.fromRGB(194, 142, 86),
				model
			)
			if wMin > 0.30 then
				local ribW = math.max(0.42, wMin * 1.32)
				makeBoatPart({
					name = "FloorRib_" .. tostring(i),
					size = Vector3.new(ribW, 0.08, 0.22),
					cf = originCF * CFrame.new(0, floorY + 0.11, zMid),
					color = C_DECK_RIB,
					parent = model,
				})
			end
		end

		-- Port (-1) and Starboard (+1) 4-Tier Curved Hull Strakes + Pale Birch Cap Rim
		for _, sign in ipairs({ -1, 1 }) do
			local function pt(st: any, fracW: number, yVal: number): Vector3
				return Vector3.new(sign * st.w * fracW, yVal, st.z)
			end
			local p0_k = pt(s0, 0.14, s0.ky + 0.06)
			local p1_k = pt(s1, 0.14, s1.ky + 0.06)
			local p0_c1 = pt(s0, 0.64, s0.ky + 0.52)
			local p1_c1 = pt(s1, 0.64, s1.ky + 0.52)
			local p0_c2 = pt(s0, 0.92, 0.54 + s0.sheer * 0.64)
			local p1_c2 = pt(s1, 0.92, 0.54 + s1.sheer * 0.64)
			local p0_c3 = pt(s0, 1.00, 1.04 + s0.sheer * 0.88)
			local p1_c3 = pt(s1, 1.00, 1.04 + s1.sheer * 0.88)
			local p0_top = pt(s0, 1.03, 1.40 + s0.sheer)
			local p1_top = pt(s1, 1.03, 1.40 + s1.sheer)

			local sideTag = if sign < 0 then "L" else "R"
			local loCol = if alt then C_STRAKE_LO_B else C_STRAKE_LO_A
			local midCol = if alt then C_STRAKE_MID_B else C_STRAKE_MID_A
			local hiCol = if alt then C_STRAKE_HI_B else C_STRAKE_HI_A

			makeStrakePanel("HullLo_" .. sideTag .. i, originCF, p0_k, p1_k, p0_c1, p1_c1, 0.22, loCol, model)
			makeStrakePanel("HullMid_" .. sideTag .. i, originCF, p0_c1, p1_c1, p0_c2, p1_c2, 0.22, midCol, model)
			makeStrakePanel("HullHi_" .. sideTag .. i, originCF, p0_c2, p1_c2, p0_c3, p1_c3, 0.22, hiCol, model)
			makeStrakePanel("GunwaleBlue_" .. sideTag .. i, originCF, p0_c3, p1_c3, p0_top, p1_top, 0.24, C_GUNWALE_BLUE, model)

			-- Pale Birch/Cream Inner Cap Rim along top edge of gunwale
			local capA = Vector3.new(sign * (s0.w * 0.97), 1.44 + s0.sheer, s0.z)
			local capB = Vector3.new(sign * (s1.w * 0.97), 1.44 + s1.sheer, s1.z)
			makeBoatPart({
				name = "GunwaleCap_" .. sideTag .. i,
				size = Vector3.new(0.24, 0.14, (capB - capA).Magnitude + 0.12),
				cf = originCF * CFrame.lookAt((capA + capB) * 0.5, capB),
				color = C_CAP_CREAM,
				parent = model,
			})
		end
	end

	-- 2. UPTURNED BOW & STERN STEM POSTS WITH HARBOR BLUE FINIAL CAPS!
	for _, endSpec in ipairs({ { name = "BowStem", z = -HALF_LEN - 0.04 }, { name = "SternStem", z = HALF_LEN + 0.04 } }) do
		local tipTopY = 1.40 + sheerRise(1)
		makeBoatPart({
			name = endSpec.name .. "_Post",
			size = Vector3.new(0.32, 2.55, 0.36),
			cf = originCF * CFrame.new(0, tipTopY - 0.85, endSpec.z),
			color = C_POST_WOOD,
			parent = model,
		})
		makeBoatPart({
			name = endSpec.name .. "_BlueCap",
			size = Vector3.new(0.42, 0.26, 0.44),
			cf = originCF * CFrame.new(0, tipTopY + 0.52, endSpec.z),
			color = C_GUNWALE_BLUE,
			parent = model,
		})
	end
	-- Tapered bow & stern inner triangular deck shelves supporting the lantern post & stern mast (flush inside hull!)
	addTaperedDeckSegment("BowShelf", originCF, -7.35, -5.52, halfWidth(-7.35 / HALF_LEN) * 0.86, halfWidth(-5.52 / HALF_LEN) * 0.86, 0.22, 0.18, C_DECK_LIGHT, model)
	addTaperedDeckSegment("SternShelf", originCF, 5.52, 7.35, halfWidth(5.52 / HALF_LEN) * 0.86, halfWidth(7.35 / HALF_LEN) * 0.86, 0.22, 0.18, C_DECK_LIGHT, model)

	-- 3. THREE TRANSVERSE HONEY-OAK THWART BENCHES (Fore, Center Driver, Aft) + BRASS OARLOCKS!
	for idx, bz in ipairs({ -2.85, 0.0, 2.85 }) do
		local bw = halfWidth(bz / HALF_LEN) * 1.86
		makeBoatPart({
			name = "ThwartBench_" .. tostring(idx),
			size = Vector3.new(bw, 0.22, 1.38),
			cf = originCF * CFrame.new(0, 0.68, bz),
			color = C_BENCH,
			parent = model,
		})
		makeBoatPart({
			name = "ThwartSupport_" .. tostring(idx),
			size = Vector3.new(bw - 0.20, 0.14, 1.18),
			cf = originCF * CFrame.new(0, 0.52, bz),
			color = C_BENCH_SHADE,
			parent = model,
		})
	end
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({
			name = "Oarlock_" .. (if s < 0 then "L" else "R"),
			size = Vector3.new(0.24, 0.26, 0.24),
			cf = originCF * CFrame.new(s * 2.54, 1.54, 0.10),
			color = C_BRASS,
			material = Enum.Material.Metal,
			parent = model,
		})
	end

	-- 4. BOW LANTERN POST + PEAKED IRON LANTERN + NIGHT-TIDE WARM GLOW (Z = -6.25)
	local lx, lz = 0, -6.25
	makeBoatPart({ name = "BowLanternPost", size = Vector3.new(0.26, 2.65, 0.26), cf = originCF * CFrame.new(lx, 1.58, lz), color = C_POST_WOOD, parent = model })
	makeBoatPart({ name = "BowLanternBase", size = Vector3.new(0.56, 0.14, 0.56), cf = originCF * CFrame.new(lx, 2.94, lz), color = C_IRON, material = Enum.Material.Metal, parent = model })
	local lanternGlass = makeBoatPart({
		name = "BowLanternGlow",
		size = Vector3.new(0.42, 0.64, 0.42),
		cf = originCF * CFrame.new(lx, 3.32, lz),
		color = C_LANTERN,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = model,
	})
	registerBoatToggleGlow(lanternGlass, C_LANTERN, Color3.fromRGB(64, 58, 48), 0.08)
	-- 4 crisp dark-iron lantern corner mullions
	for _, cx in ipairs({ -0.22, 0.22 }) do
		for _, cz in ipairs({ -0.22, 0.22 }) do
			makeBoatPart({
				name = "BowLanternCageBar",
				size = Vector3.new(0.08, 0.68, 0.08),
				cf = originCF * CFrame.new(lx + cx, 3.32, lz + cz),
				color = C_IRON,
				material = Enum.Material.Metal,
				parent = model,
			})
		end
	end
	makeBoatPart({ name = "BowLanternRoof", size = Vector3.new(0.62, 0.14, 0.62), cf = originCF * CFrame.new(lx, 3.70, lz), color = C_IRON, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "BowLanternPeak", size = Vector3.new(0.36, 0.20, 0.36), cf = originCF * CFrame.new(lx, 3.86, lz), color = C_IRON, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "BowLanternFinial", size = Vector3.new(0.16, 0.18, 0.16), cf = originCF * CFrame.new(lx, 4.02, lz), color = C_IRON, material = Enum.Material.Metal, parent = model })

	-- Classic warm flickering Oil Bow Lantern PointLight (toggleable via [K] / 💡; zero modern spotlight!)
	local bowLight = Instance.new("PointLight")
	bowLight.Name = "BowLanternPointLight"
	bowLight.Color = Color3.fromRGB(255, 206, 108)
	bowLight.Range = 20
	bowLight.Parent = lanternGlass
	registerBoatToggleLight(bowLight, 1.55, 0.10, "Warm")

	-- 5. COILED CREAM MOORING ROPE / LIFEBUOY RING ON FORE FLOORBOARDS (Z = -4.85)
	local ropeCenter = Vector3.new(0, 0.04, -4.85)
	local ropeRad = 0.56
	for seg = 0, 7 do
		local a0 = (seg / 8) * math.pi * 2
		local a1 = ((seg + 1) / 8) * math.pi * 2
		local p0 = ropeCenter + Vector3.new(math.cos(a0) * ropeRad, 0, math.sin(a0) * ropeRad)
		local p1 = ropeCenter + Vector3.new(math.cos(a1) * ropeRad, 0, math.sin(a1) * ropeRad)
		makeBoatPart({
			name = "BowRopeCoil_" .. tostring(seg + 1),
			size = Vector3.new(0.26, 0.22, (p1 - p0).Magnitude + 0.10),
			cf = originCF * CFrame.lookAt((p0 + p1) * 0.5, p1),
			color = C_ROPE,
			parent = model,
		})
	end

	-- 6. STERN FLAG MAST (Z = +6.25 — live fluttering blue pennant attached via SternFlagPivot Motor6D!)
	makeBoatPart({ name = "SternFlagMast", size = Vector3.new(0.24, 4.15, 0.24), cf = originCF * CFrame.new(0, 2.34, 6.25), color = C_POST_WOOD, parent = model })
	makeBoatPart({ name = "SternMastBlueCap", size = Vector3.new(0.32, 0.22, 0.32), cf = originCF * CFrame.new(0, 4.48, 6.25), color = C_GUNWALE_BLUE, parent = model })

	-- 7. AFT STARBOARD SLATTED WOODEN FISH CRATE (X = +0.72, Z = +4.78)
	local crateCF = originCF * CFrame.new(0.72, 0.36, 4.78) * CFrame.Angles(0, math.rad(-10), 0)
	makeBoatPart({ name = "FishCrateBody", size = Vector3.new(1.12, 0.66, 1.18), cf = crateCF, color = C_STRAKE_MID_A, parent = model })
	for slat = -1, 1 do
		makeBoatPart({
			name = "FishCrateSlat_" .. tostring(slat + 2),
			size = Vector3.new(1.16, 0.10, 0.26),
			cf = crateCF * CFrame.new(0, 0.34, slat * 0.36),
			color = C_BENCH,
			parent = model,
		})
	end
	makeBoatPart({ name = "FishCrateRimL", size = Vector3.new(0.14, 0.70, 1.20), cf = crateCF * CFrame.new(-0.52, 0.02, 0), color = C_DECK_RIB, parent = model })
	makeBoatPart({ name = "FishCrateRimR", size = Vector3.new(0.14, 0.70, 1.20), cf = crateCF * CFrame.new(0.52, 0.02, 0), color = C_DECK_RIB, parent = model })

	-- 8. AFT PORT BLUE-LID FISHING BUCKET / BARREL (X = -0.68, Z = +5.15)
	local barrelCF = originCF * CFrame.new(-0.68, 0.42, 5.15)
	makeBoatPart({
		name = "FishingBarrelBody",
		size = Vector3.new(0.84, 0.96, 0.96),
		cf = barrelCF * CFrame.Angles(0, 0, math.rad(90)),
		shape = Enum.PartType.Cylinder,
		color = C_POST_WOOD,
		parent = model,
	})
	makeBoatPart({
		name = "FishingBarrelHoop",
		size = Vector3.new(0.12, 1.00, 1.00),
		cf = barrelCF * CFrame.Angles(0, 0, math.rad(90)),
		shape = Enum.PartType.Cylinder,
		color = C_IRON,
		material = Enum.Material.Metal,
		parent = model,
	})
	makeBoatPart({
		name = "FishingBarrelBlueLid",
		size = Vector3.new(0.16, 1.04, 1.04),
		cf = barrelCF * CFrame.new(0, 0.46, 0) * CFrame.Angles(0, 0, math.rad(90)),
		shape = Enum.PartType.Cylinder,
		color = C_BUCKET_BLUE,
		parent = model,
	})
end

-- Bespoke Level 2 Boat ("Harbor Motorboat" — Coastal Fishing Trawler Remodel matching uploaded 6-view turnaround!):
-- Curved multi-strake harbor-blue hull, gold waterline trim, planked oak deck, white/cream forward wheelhouse
-- with sloped wrap-around teal glass bridge windows, rooftop radome + spinning radar bar, fluttering blue flag,
-- aft hydraulic boom crane + swaying rope fish net, side boarding ladders, portholes, fenders, lifebuoys,
-- bow anchor & lantern, and stacked cargo crates & barrels!
local function buildMotorboatVoxels(originCF: CFrame, _info: any, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "MotorboatHull"
	model.Parent = parent

	local C_KEEL = Color3.fromRGB(28, 38, 56)
	local C_WATER_GOLD = Color3.fromRGB(196, 152, 92)
	local C_BLUE_LO = Color3.fromRGB(30, 68, 126)
	local C_BLUE_MID = Color3.fromRGB(38, 84, 152)
	local C_BLUE_HI = Color3.fromRGB(46, 96, 166)
	local C_CREAM = Color3.fromRGB(232, 228, 218)
	local C_WOOD_CAP = Color3.fromRGB(186, 136, 84)
	local C_WOOD_DARK = Color3.fromRGB(124, 76, 40)
	local C_DECK_A = Color3.fromRGB(196, 144, 90)
	local C_DECK_B = Color3.fromRGB(148, 96, 56)
	local C_GLASS = Color3.fromRGB(46, 132, 174)
	local C_NAVY_FRAME = Color3.fromRGB(24, 42, 72)
	local C_IRON = Color3.fromRGB(46, 54, 68)
	local C_TIRE = Color3.fromRGB(42, 46, 54)
	local C_BRASS = Color3.fromRGB(214, 168, 66)
	local C_BUOY_ORG = Color3.fromRGB(224, 114, 58)
	local C_CRANE_BLUE = Color3.fromRGB(58, 106, 174)
	local C_BARREL_BLUE = Color3.fromRGB(52, 118, 198)
	local C_WARM_GLOW = Color3.fromRGB(255, 222, 120)

	local Z_BOW = -8.2
	local Z_STERN = 7.8
	local MAX_HALF_W = 3.65
	local NUM_SEGS = 10

	local function halfWidth(z: number): number
		if z < -1.4 then
			local t = math.clamp((z - Z_BOW) / (-1.4 - Z_BOW), 0, 1)
			return MAX_HALF_W * math.pow(t, 0.56)
		else
			local t = math.clamp((z - (-1.4)) / (Z_STERN - (-1.4)), 0, 1)
			return MAX_HALF_W * (1 - 0.10 * t * t)
		end
	end

	local function sheerRise(z: number): number
		if z < -1.0 then
			local t = math.clamp((-1.0 - z) / (-1.0 - Z_BOW), 0, 1)
			return 0.58 * t * t
		else
			local t = math.clamp((z - (-1.0)) / (Z_STERN - (-1.0)), 0, 1)
			return 0.14 * t * t
		end
	end

	local function keelY(z: number): number
		if z < -2.2 then
			local t = math.clamp((-2.2 - z) / (-2.2 - Z_BOW), 0, 1)
			return -0.78 + 0.42 * t * t * t
		end
		return -0.78
	end

	local stations: { { z: number, w: number, sheer: number, ky: number } } = {}
	for i = 0, NUM_SEGS do
		local frac = i / NUM_SEGS
		local z = Z_BOW + frac * (Z_STERN - Z_BOW)
		stations[i + 1] = {
			z = z,
			w = halfWidth(z),
			sheer = sheerRise(z),
			ky = keelY(z),
		}
	end

	-- 1. CURVED MULTI-STRAKE HARBOR-BLUE HULL + GOLD WATERLINE STRIPE + CREAM BULWARK + PLANKED DECK
	for i = 1, NUM_SEGS do
		local s0 = stations[i]
		local s1 = stations[i + 1]
		local zMid = (s0.z + s1.z) * 0.5
		local segLen = math.abs(s1.z - s0.z)
		local wAvg = (s0.w + s1.w) * 0.5
		local alt = (i % 2 == 0)

		-- Deep navy bottom hull flat/keel
		local kA = Vector3.new(0, s0.ky, s0.z)
		local kB = Vector3.new(0, s1.ky, s1.z)
		makeBoatPart({
			name = "TrawlerKeel_" .. tostring(i),
			size = Vector3.new(math.max(0.36, wAvg * 1.15), 0.28, (kB - kA).Magnitude + 0.14),
			cf = originCF * CFrame.lookAt((kA + kB) * 0.5, kB),
			color = C_KEEL,
			parent = model,
		})

		-- Watertight Tapered Timber Plank Deck across the working hull (Y = 1.12)
		addTaperedDeckSegment(
			"WorkingDeck_" .. tostring(i),
			originCF,
			s0.z,
			s1.z,
			s0.w * 0.96,
			s1.w * 0.96,
			1.12,
			0.22,
			if alt then C_DECK_A else C_DECK_B,
			model
		)

		for _, sign in ipairs({ -1, 1 }) do
			local function pt(st: any, fracW: number, yVal: number): Vector3
				return Vector3.new(sign * st.w * fracW, yVal, st.z)
			end
			local p0_k = pt(s0, 0.42, s0.ky + 0.06)
			local p1_k = pt(s1, 0.42, s1.ky + 0.06)
			local p0_g = pt(s0, 0.86, s0.ky + 0.52)
			local p1_g = pt(s1, 0.86, s1.ky + 0.52)
			local p0_b1 = pt(s0, 0.96, 0.52 + s0.sheer * 0.55)
			local p1_b1 = pt(s1, 0.96, 0.52 + s1.sheer * 0.55)
			local p0_b2 = pt(s0, 1.00, 1.24 + s0.sheer * 0.88)
			local p1_b2 = pt(s1, 1.00, 1.24 + s1.sheer * 0.88)
			local p0_top = pt(s0, 1.02, 1.56 + s0.sheer)
			local p1_top = pt(s1, 1.02, 1.56 + s1.sheer)

			local sideTag = if sign < 0 then "L" else "R"
			makeStrakePanel("HullWaterGold_" .. sideTag .. i, originCF, p0_k, p1_k, p0_g, p1_g, 0.24, C_WATER_GOLD, model)
			makeStrakePanel("HullBlueLo_" .. sideTag .. i, originCF, p0_g, p1_g, p0_b1, p1_b1, 0.24, if alt then C_BLUE_LO else C_BLUE_MID, model)
			makeStrakePanel("HullBlueHi_" .. sideTag .. i, originCF, p0_b1, p1_b1, p0_b2, p1_b2, 0.24, if alt then C_BLUE_HI else C_BLUE_MID, model)
			makeStrakePanel("BulwarkCream_" .. sideTag .. i, originCF, p0_b2, p1_b2, p0_top, p1_top, 0.24, C_CREAM, model)

			-- Timber cap rail + open perimeter timber-and-wire deck railings!
			local capA = Vector3.new(sign * (s0.w * 0.99), 1.62 + s0.sheer, s0.z)
			local capB = Vector3.new(sign * (s1.w * 0.99), 1.62 + s1.sheer, s1.z)
			makeBoatPart({
				name = "DeckCapRail_" .. sideTag .. i,
				size = Vector3.new(0.24, 0.14, (capB - capA).Magnitude + 0.12),
				cf = originCF * CFrame.lookAt((capA + capB) * 0.5, capB),
				color = C_WOOD_CAP,
				parent = model,
			})
			local topRailA = capA + Vector3.new(0, 0.86, 0)
			local topRailB = capB + Vector3.new(0, 0.86, 0)
			makeBoatPart({
				name = "TopDeckRail_" .. sideTag .. i,
				size = Vector3.new(0.12, 0.10, (topRailB - topRailA).Magnitude + 0.08),
				cf = originCF * CFrame.lookAt((topRailA + topRailB) * 0.5, topRailB),
				color = C_WOOD_CAP,
				parent = model,
			})
			local midRailA = capA + Vector3.new(0, 0.44, 0)
			local midRailB = capB + Vector3.new(0, 0.44, 0)
			makeBoatPart({
				name = "MidDeckWire_" .. sideTag .. i,
				size = Vector3.new(0.06, 0.06, (midRailB - midRailA).Magnitude + 0.06),
				cf = originCF * CFrame.lookAt((midRailA + midRailB) * 0.5, midRailB),
				color = C_IRON,
				parent = model,
			})
			if i % 2 == 1 and (s0.w >= 0.15 or sign < 0) then
				makeBoatPart({
					name = "DeckRailPost_" .. sideTag .. i,
					size = Vector3.new(0.14, 0.92, 0.14),
					cf = originCF * CFrame.new(capA + Vector3.new(0, 0.44, 0)),
					color = C_WOOD_CAP,
					parent = model,
				})
			end
		end
	end

	-- Pointed Bow Stem Post + Sealed Broad Stern Transom Wall & Stern Rail
	makeBoatPart({ name = "BowStemPost", size = Vector3.new(0.36, 3.05, 0.42), cf = originCF * CFrame.new(0, 1.15, Z_BOW - 0.04), color = C_WOOD_DARK, parent = model })
	local sternW = halfWidth(Z_STERN) * 2.02
	makeBoatPart({ name = "SternTransomKeel", size = Vector3.new(sternW * 0.88, 0.48, 0.28), cf = originCF * CFrame.new(0, -0.52, Z_STERN), color = C_KEEL, parent = model })
	makeBoatPart({ name = "SternTransomBlue", size = Vector3.new(sternW, 1.65, 0.28), cf = originCF * CFrame.new(0, 0.48, Z_STERN), color = C_BLUE_MID, parent = model })
	makeBoatPart({ name = "SternTransomCream", size = Vector3.new(sternW, 0.36, 0.28), cf = originCF * CFrame.new(0, 1.48, Z_STERN), color = C_CREAM, parent = model })
	makeBoatPart({ name = "SternRailTop", size = Vector3.new(sternW, 0.12, 0.14), cf = originCF * CFrame.new(0, 2.58, Z_STERN), color = C_WOOD_CAP, parent = model })
	makeBoatPart({ name = "SternRailMid", size = Vector3.new(sternW, 0.06, 0.08), cf = originCF * CFrame.new(0, 2.14, Z_STERN), color = C_IRON, parent = model })
	for _, rx in ipairs({ -sternW * 0.48, 0, sternW * 0.48 }) do
		makeBoatPart({ name = "SternRailPost", size = Vector3.new(0.14, 0.96, 0.14), cf = originCF * CFrame.new(rx, 2.12, Z_STERN), color = C_WOOD_CAP, parent = model })
	end

	-- 2. HOLLOW WALK-IN DRIVING WHEELHOUSE CABIN + INTERIOR HELM STATION + SLOPED TEAL GLASS BRIDGE!
	local cabZ = -1.45
	local cabW, cabD = 4.65, 4.75
	local wallT = 0.22
	-- Hollow 4-wall cream lower cabin leaving a wide walk-in open aft doorway so Captain drives INSIDE!
	makeBoatPart({ name = "CabinWallFront", size = Vector3.new(cabW, 1.72, wallT), cf = originCF * CFrame.new(0, 2.08, cabZ - cabD * 0.5 + wallT * 0.5), color = C_CREAM, parent = model })
	makeBoatPart({ name = "CabinWallPort", size = Vector3.new(wallT, 1.72, cabD), cf = originCF * CFrame.new(-cabW * 0.5 + wallT * 0.5, 2.08, cabZ), color = C_CREAM, parent = model })
	makeBoatPart({ name = "CabinWallStbd", size = Vector3.new(wallT, 1.72, cabD), cf = originCF * CFrame.new(cabW * 0.5 - wallT * 0.5, 2.08, cabZ), color = C_CREAM, parent = model })
	-- Split aft bulkhead framing open center companionway doorway (X = -0.85..+0.85 open!)
	makeBoatPart({ name = "CabinWallRearL", size = Vector3.new(1.42, 1.72, wallT), cf = originCF * CFrame.new(-cabW * 0.5 + 0.71, 2.08, cabZ + cabD * 0.5 - wallT * 0.5), color = C_CREAM, parent = model })
	makeBoatPart({ name = "CabinWallRearR", size = Vector3.new(1.42, 1.72, wallT), cf = originCF * CFrame.new(cabW * 0.5 - 0.71, 2.08, cabZ + cabD * 0.5 - wallT * 0.5), color = C_CREAM, parent = model })
	-- Starboard decorative timber side cabin door + teak interior wheelhouse floor mat
	makeBoatPart({ name = "CabinDoorTrim", size = Vector3.new(0.14, 1.56, 1.12), cf = originCF * CFrame.new(cabW * 0.5 + 0.04, 2.04, cabZ + 0.85), color = C_WOOD_DARK, parent = model })
	makeBoatPart({ name = "CabinDoorPanel", size = Vector3.new(0.16, 1.38, 0.92), cf = originCF * CFrame.new(cabW * 0.5 + 0.05, 2.04, cabZ + 0.85), color = C_WOOD_CAP, parent = model })
	makeBoatPart({ name = "CabinInteriorFloor", size = Vector3.new(cabW - 0.44, 0.14, cabD - 0.44), cf = originCF * CFrame.new(0, 1.24, cabZ), color = C_DECK_A, parent = model })

	-- DETAILED WHEELHOUSE DRIVING INTERIOR (Helm Dash, Ship's Wheel, Dual Sonar Screens, Compass, Throttles & Captain's Chair!)
	local helmZ = cabZ - cabD * 0.5 + 0.82
	makeBoatPart({ name = "InteriorHelmDesk", size = Vector3.new(3.65, 1.48, 1.05), cf = originCF * CFrame.new(0, 2.00, helmZ), color = C_NAVY_FRAME, parent = model })
	makeBoatPart({ name = "InteriorHelmTop", size = Vector3.new(3.75, 0.16, 1.18), cf = originCF * CFrame.new(0, 2.78, helmZ + 0.04), color = C_WOOD_DARK, parent = model })
	for sIdx, sx in ipairs({ -0.95, 0.95 }) do
		local scr = makeBoatPart({
			name = "BridgeSonarScreen_" .. tostring(sIdx),
			size = Vector3.new(0.95, 0.48, 0.08),
			cf = originCF * CFrame.new(sx, 2.98, helmZ - 0.14) * CFrame.Angles(math.rad(-26), 0, 0),
			color = if sIdx == 1 then Color3.fromRGB(58, 224, 255) else Color3.fromRGB(82, 232, 164),
			material = Enum.Material.Neon,
			castShadow = false,
			parent = model,
		})
		CollectionService:AddTag(scr, "NightLantern")
		scr:SetAttribute("DayColor", scr.Color)
	end
	-- Brass Magnetic Compass Binnacle + Ship's Steering Wheel + Twin Chrome Throttles
	makeBoatPart({ name = "BridgeCompassBinnacle", size = Vector3.new(0.42, 0.34, 0.42), cf = originCF * CFrame.new(0, 2.98, helmZ - 0.22), shape = Enum.PartType.Ball, color = C_BRASS, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "BridgeWheelColumn", size = Vector3.new(0.20, 0.20, 0.52), cf = originCF * CFrame.new(0, 2.58, helmZ + 0.65) * CFrame.Angles(math.rad(18), 0, 0), color = C_IRON, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "BridgeSteeringWheel", size = Vector3.new(0.14, 0.96, 0.96), cf = originCF * CFrame.new(0, 2.66, helmZ + 0.88) * CFrame.Angles(math.rad(18), math.rad(90), 0), shape = Enum.PartType.Cylinder, color = C_WOOD_CAP, parent = model })
	makeBoatPart({ name = "BridgeWheelHub", size = Vector3.new(0.22, 0.32, 0.32), cf = originCF * CFrame.new(0, 2.66, helmZ + 0.88) * CFrame.Angles(math.rad(18), math.rad(90), 0), shape = Enum.PartType.Cylinder, color = C_BRASS, material = Enum.Material.Metal, parent = model })
	for _, tx in ipairs({ 0.52, 0.68 }) do
		makeBoatPart({ name = "BridgeThrottleLever", size = Vector3.new(0.08, 0.48, 0.08), cf = originCF * CFrame.new(tx, 2.98, helmZ + 0.26) * CFrame.Angles(math.rad(-18), 0, 0), color = Color3.fromRGB(174, 184, 198), material = Enum.Material.Metal, parent = model })
	end
	-- Captain's Swivel Helm Chair (inside wheelhouse directly under DriverSeat!)
	local chairZ = cabZ + 0.22
	makeBoatPart({ name = "CaptainChairPedestal", size = Vector3.new(0.32, 0.68, 0.32), cf = originCF * CFrame.new(0, 1.58, chairZ), color = C_IRON, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "CaptainChairSeat", size = Vector3.new(1.38, 0.24, 1.28), cf = originCF * CFrame.new(0, 1.98, chairZ), color = C_WOOD_DARK, parent = model })
	makeBoatPart({ name = "CaptainChairBack", size = Vector3.new(1.34, 1.05, 0.22), cf = originCF * CFrame.new(0, 2.55, chairZ + 0.56), color = C_NAVY_FRAME, parent = model })
	makeBoatPart({ name = "CaptainChairArmL", size = Vector3.new(0.16, 0.14, 0.96), cf = originCF * CFrame.new(-0.72, 2.34, chairZ + 0.06), color = C_WOOD_CAP, parent = model })
	makeBoatPart({ name = "CaptainChairArmR", size = Vector3.new(0.16, 0.14, 0.96), cf = originCF * CFrame.new(0.72, 2.34, chairZ + 0.06), color = C_WOOD_CAP, parent = model })

	-- Upper Bridge: slightly taller flared wrap-around Teal Glass windows (100% transparent interior view!)
	local bridgeW, bridgeD = 5.05, 5.15
	local roofW, roofD, roofY = 5.55, 5.65, 5.05
	-- Cozy Warm Overhead Wheelhouse Dome Lamp mounted flush under the roof ceiling
	local bridgeGlow = makeBoatPart({
		name = "BridgeInteriorGlow",
		size = Vector3.new(1.35, 0.14, 1.35),
		cf = originCF * CFrame.new(0, roofY - 0.18, cabZ),
		color = C_WARM_GLOW,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = model,
	})
	registerBoatToggleGlow(bridgeGlow, C_WARM_GLOW, Color3.fromRGB(68, 66, 58), 0.03)

	-- Wrap-around sloped Teal-Blue Glass bridge windows (Front, Left, Right + open aft companionway frame!)
	makeBoatPart({ name = "BridgeGlassFront", size = Vector3.new(bridgeW - 0.24, 1.92, 0.14), cf = originCF * CFrame.new(0, 3.94, cabZ - bridgeD * 0.5) * CFrame.Angles(math.rad(-10), 0, 0), color = C_GLASS, material = Enum.Material.Glass, transparency = 0.44, castShadow = false, parent = model })
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "BridgeGlassSide_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.14, 1.92, bridgeD - 0.24), cf = originCF * CFrame.new(s * (bridgeW * 0.5), 3.94, cabZ) * CFrame.Angles(0, 0, s * math.rad(-7)), color = C_GLASS, material = Enum.Material.Glass, transparency = 0.44, castShadow = false, parent = model })
		makeBoatPart({ name = "BridgeGlassRear_" .. (if s < 0 then "L" else "R"), size = Vector3.new(1.42, 1.88, 0.14), cf = originCF * CFrame.new(s * (bridgeW * 0.5 - 0.78), 3.94, cabZ + bridgeD * 0.5) * CFrame.Angles(math.rad(6), 0, 0), color = C_GLASS, material = Enum.Material.Glass, transparency = 0.44, castShadow = false, parent = model })
		-- Corner & mid navy window mullions
		for _, mz in ipairs({ -bridgeD * 0.48, 0, bridgeD * 0.48 }) do
			makeBoatPart({ name = "BridgeMullion", size = Vector3.new(0.24, 1.98, 0.24), cf = originCF * CFrame.new(s * (bridgeW * 0.49), 3.94, cabZ + mz), color = C_NAVY_FRAME, parent = model })
		end
		-- Port (Red) & Starboard (Green) Marine Wing Navigation Lights!
		local navCol = if s < 0 then Color3.fromRGB(255, 76, 76) else Color3.fromRGB(64, 240, 128)
		local navOff = if s < 0 then Color3.fromRGB(92, 34, 34) else Color3.fromRGB(32, 86, 52)
		local wingNav = makeBoatPart({
			name = if s < 0 then "PortNavLight" else "StbdNavLight",
			size = Vector3.new(0.22, 0.24, 0.32),
			cf = originCF * CFrame.new(s * (bridgeW * 0.5 + 0.12), roofY - 0.24, cabZ - 1.65),
			color = navCol,
			material = Enum.Material.Neon,
			castShadow = false,
			parent = model,
		})
		registerBoatToggleGlow(wingNav, navCol, navOff, 0)
	end
	for _, fx in ipairs({ -1.15, 1.15 }) do
		makeBoatPart({ name = "BridgeFrontMullion", size = Vector3.new(0.18, 1.98, 0.20), cf = originCF * CFrame.new(fx, 3.94, cabZ - bridgeD * 0.5) * CFrame.Angles(math.rad(-10), 0, 0), color = C_NAVY_FRAME, parent = model })
	end
	-- Slim open-center perimeter navy window sill frame (preserves walk-in interior!)
	makeBoatPart({ name = "BridgeSillFront", size = Vector3.new(bridgeW + 0.08, 0.24, 0.34), cf = originCF * CFrame.new(0, 2.96, cabZ - bridgeD * 0.5 + 0.14), color = C_NAVY_FRAME, parent = model })
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "BridgeSillSide", size = Vector3.new(0.34, 0.24, bridgeD + 0.08), cf = originCF * CFrame.new(s * (bridgeW * 0.5 - 0.12), 2.96, cabZ), color = C_NAVY_FRAME, parent = model })
	end

	-- Overhanging Cream Roof Cornice + Warm Timber Flybridge Deck + Perimeter Flybridge Railings!
	makeBoatPart({ name = "WheelhouseRoofCream", size = Vector3.new(roofW, 0.24, roofD), cf = originCF * CFrame.new(0, roofY, cabZ), color = C_CREAM, parent = model })
	makeBoatPart({ name = "WheelhouseRoofTimber", size = Vector3.new(roofW - 0.36, 0.12, roofD - 0.36), cf = originCF * CFrame.new(0, roofY + 0.16, cabZ), color = C_WOOD_CAP, parent = model })
	local fRailY = roofY + 0.96
	local fHalfW, fHalfD = roofW * 0.46, roofD * 0.46
	makeBoatPart({ name = "FlyRailFront", size = Vector3.new(fHalfW * 2, 0.10, 0.10), cf = originCF * CFrame.new(0, fRailY, cabZ - fHalfD), color = C_WOOD_CAP, parent = model })
	makeBoatPart({ name = "FlyRailRear", size = Vector3.new(fHalfW * 2, 0.10, 0.10), cf = originCF * CFrame.new(0, fRailY, cabZ + fHalfD), color = C_WOOD_CAP, parent = model })
	makeBoatPart({ name = "FlyRailLeft", size = Vector3.new(0.10, 0.10, fHalfD * 2), cf = originCF * CFrame.new(-fHalfW, fRailY, cabZ), color = C_WOOD_CAP, parent = model })
	makeBoatPart({ name = "FlyRailRight", size = Vector3.new(0.10, 0.10, fHalfD * 2), cf = originCF * CFrame.new(fHalfW, fRailY, cabZ), color = C_WOOD_CAP, parent = model })
	for _, cx in ipairs({ -fHalfW, 0, fHalfW }) do
		for _, cz in ipairs({ -fHalfD, fHalfD }) do
			makeBoatPart({ name = "FlyRailPost", size = Vector3.new(0.12, 0.86, 0.12), cf = originCF * CFrame.new(cx, roofY + 0.56, cabZ + cz), color = C_WOOD_CAP, parent = model })
		end
	end

	-- 3. ROOFTOP WHITE RADOME + FLAG MAST + NAVIGATION LIGHT (Spinning Radar & Fluttering Flag attached via Motor6D!)
	makeBoatPart({ name = "RadomeBase", size = Vector3.new(0.76, 1.38, 1.38), cf = originCF * CFrame.new(0, roofY + 0.52, cabZ - 0.15) * CFrame.Angles(0, 0, math.rad(90)), shape = Enum.PartType.Cylinder, color = C_CREAM, parent = model })
	makeBoatPart({ name = "RadomeDome", size = Vector3.new(1.32, 1.24, 1.32), cf = originCF * CFrame.new(0, roofY + 0.92, cabZ - 0.15), shape = Enum.PartType.Ball, color = Color3.fromRGB(238, 240, 244), parent = model })
	makeBoatPart({ name = "RoofFlagMast", size = Vector3.new(0.18, 2.75, 0.18), cf = originCF * CFrame.new(0.15, roofY + 1.48, cabZ + 1.85), color = C_CREAM, parent = model })
	makeBoatPart({ name = "RoofAntennaWhip", size = Vector3.new(0.10, 2.15, 0.10), cf = originCF * CFrame.new(-1.05, roofY + 1.18, cabZ + 1.85), color = Color3.fromRGB(162, 170, 184), parent = model })
	local navBulb = makeBoatPart({
		name = "RoofNavLight",
		size = Vector3.new(0.32, 0.36, 0.32),
		cf = originCF * CFrame.new(0.15, roofY + 2.94, cabZ + 1.85),
		shape = Enum.PartType.Ball,
		color = C_WARM_GLOW,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = model,
	})
	registerBoatToggleGlow(navBulb, C_WARM_GLOW, Color3.fromRGB(68, 66, 58), 0.03)
	-- Warm toggleable wheelhouse deck PointLight
	local bridgeLight = Instance.new("PointLight")
	bridgeLight.Name = "BridgeNightLight"
	bridgeLight.Color = Color3.fromRGB(255, 224, 146)
	bridgeLight.Range = 22
	bridgeLight.Parent = navBulb
	registerBoatToggleLight(bridgeLight, 1.15, 0.04, "Warm")

	-- Roof-Brow Halogen Maritime Searchlight (casts warm forward SpotLight + translucent beam over dark ocean!)
	local searchCF = originCF * CFrame.new(0, roofY + 0.54, cabZ - 2.38)
	makeBoatPart({ name = "SearchlightPedestal", size = Vector3.new(0.26, 0.42, 0.26), cf = originCF * CFrame.new(0, roofY + 0.28, cabZ - 2.30), color = C_IRON, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "SearchlightHousing", size = Vector3.new(0.68, 0.56, 0.72), cf = searchCF, color = C_IRON, material = Enum.Material.Metal, parent = model })
	local searchLens = makeBoatPart({
		name = "RoofSearchlightLens",
		size = Vector3.new(0.56, 0.44, 0.14),
		cf = searchCF * CFrame.new(0, 0, -0.38),
		color = Color3.fromRGB(255, 240, 194),
		material = Enum.Material.Neon,
		castShadow = false,
		parent = model,
	})
	registerBoatToggleGlow(searchLens, Color3.fromRGB(255, 240, 194), Color3.fromRGB(72, 76, 84), 0.02)
	local searchSpot = Instance.new("SpotLight")
	searchSpot.Name = "MotorboatSearchSpot"
	searchSpot.Face = Enum.NormalId.Front
	searchSpot.Color = Color3.fromRGB(255, 236, 184)
	searchSpot.Range = 60
	searchSpot.Angle = 52
	searchSpot.Parent = searchLens
	registerBoatToggleLight(searchSpot, 2.8, 0.02, "Warm")
	addBoatHeadlightBeam(model, "MotorboatSearch", searchLens.CFrame, 2.2, 1.4, 18.0, Color3.fromRGB(255, 238, 188), 0.85, 0.91)

	-- 4. AFT HYDRAULIC BOOM CRANE (Starboard-Center Pedestal -> Angled Over Stern Transom for Hanging Fish Net!)
	local crX = 0.95
	makeBoatPart({ name = "CranePedestal", size = Vector3.new(1.18, 1.38, 1.18), cf = originCF * CFrame.new(crX, 1.84, 3.05), color = C_NAVY_FRAME, parent = model })
	makeBoatPart({ name = "CranePivotHub", size = Vector3.new(0.68, 0.76, 0.76), cf = originCF * CFrame.new(crX, 2.72, 3.15), shape = Enum.PartType.Cylinder, color = C_IRON, material = Enum.Material.Metal, parent = model })
	-- Lower angled hydraulic boom + hydraulic piston cylinder
	local boomStart = Vector3.new(crX, 2.78, 3.25)
	local boomMid = Vector3.new(crX, 5.15, 5.55)
	local boomTip = Vector3.new(crX, 6.95, 8.75)
	makeBoatPart({ name = "CraneBoomLower", size = Vector3.new(0.46, 0.54, (boomMid - boomStart).Magnitude + 0.2), cf = originCF * CFrame.lookAt((boomStart + boomMid) * 0.5, boomMid), color = C_CRANE_BLUE, parent = model })
	makeBoatPart({ name = "CraneBoomUpper", size = Vector3.new(0.38, 0.44, (boomTip - boomMid).Magnitude + 0.2), cf = originCF * CFrame.lookAt((boomMid + boomTip) * 0.5, boomTip), color = C_CRANE_BLUE, parent = model })
	makeBoatPart({ name = "CranePiston", size = Vector3.new(0.22, 0.22, 2.65), cf = originCF * CFrame.lookAt(Vector3.new(crX, 3.05, 4.35), boomMid), color = C_IRON, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "CraneWinchDrum", size = Vector3.new(0.76, 0.58, 0.58), cf = originCF * CFrame.new(crX, 2.28, 3.85), shape = Enum.PartType.Cylinder, color = C_BRASS, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "CraneTipPulley", size = Vector3.new(0.48, 0.52, 0.52), cf = originCF * CFrame.new(boomTip), shape = Enum.PartType.Cylinder, color = C_IRON, material = Enum.Material.Metal, parent = model })

	-- 5. BOW LANTERN, IRON ANCHOR, FOREDECK CRATE & BOLLARD!
	makeBoatPart({ name = "BowLanternPost", size = Vector3.new(0.18, 1.35, 0.18), cf = originCF * CFrame.new(0, 2.22, -7.25), color = C_WOOD_DARK, parent = model })
	local bowLamp = makeBoatPart({ name = "BowLanternGlow", size = Vector3.new(0.32, 0.44, 0.32), cf = originCF * CFrame.new(0, 3.04, -7.25), color = C_WARM_GLOW, material = Enum.Material.Neon, castShadow = false, parent = model })
	registerBoatToggleGlow(bowLamp, C_WARM_GLOW, Color3.fromRGB(64, 58, 48), 0.04)
	makeBoatPart({ name = "BowLanternCap", size = Vector3.new(0.46, 0.14, 0.46), cf = originCF * CFrame.new(0, 3.30, -7.25), color = C_IRON, material = Enum.Material.Metal, parent = model })
	-- Port bow hanging dark iron anchor
	makeBoatPart({ name = "BowAnchorShaft", size = Vector3.new(0.16, 1.25, 0.16), cf = originCF * CFrame.new(-2.45, 0.95, -5.65) * CFrame.Angles(math.rad(14), 0, math.rad(-12)), color = C_IRON, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "BowAnchorFluke", size = Vector3.new(0.18, 0.22, 0.92), cf = originCF * CFrame.new(-2.48, 0.42, -5.55) * CFrame.Angles(math.rad(14), 0, 0), color = C_IRON, material = Enum.Material.Metal, parent = model })
	-- Foredeck mooring bollard, coiled hawser rope + wooden crate
	makeBoatPart({ name = "ForeBollard", size = Vector3.new(0.56, 0.72, 0.72), cf = originCF * CFrame.new(0.85, 1.48, -5.85) * CFrame.Angles(0, 0, math.rad(90)), shape = Enum.PartType.Cylinder, color = C_IRON, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "ForeRopeCoil", size = Vector3.new(0.22, 1.02, 1.02), cf = originCF * CFrame.new(1.05, 1.32, -4.85) * CFrame.Angles(0, 0, math.rad(90)), shape = Enum.PartType.Cylinder, color = Color3.fromRGB(228, 206, 166), parent = model })
	makeBoatPart({ name = "ForeCrate", size = Vector3.new(1.35, 0.95, 1.25), cf = originCF * CFrame.new(-0.95, 1.68, -5.15), color = C_WOOD_CAP, parent = model })

	-- 6. HULL EXTERIOR DETAILS (3 PORTHOLES, 4 RUBBER FENDERS, 2 ORANGE LIFEBUOYS, 2 SIDE BOARDING LADDERS!)
	for _, s in ipairs({ -1, 1 }) do
		-- 3 Brass-rimmed portholes along blue hull flank
		for pIdx, pz in ipairs({ -1.2, 0.35, 1.9 }) do
			local pw = halfWidth(pz) * 0.99
			makeBoatPart({ name = "PortholeRim_" .. tostring(pIdx), size = Vector3.new(0.16, 0.72, 0.72), cf = originCF * CFrame.new(s * pw, 0.68, pz), shape = Enum.PartType.Cylinder, color = C_BRASS, material = Enum.Material.Metal, parent = model })
			makeBoatPart({ name = "PortholeGlass_" .. tostring(pIdx), size = Vector3.new(0.20, 0.50, 0.50), cf = originCF * CFrame.new(s * pw, 0.68, pz), shape = Enum.PartType.Cylinder, color = C_GLASS, material = Enum.Material.Glass, parent = model })
		end
		-- 2 Rubber Tire Fenders per side (fore & aft)
		for _, fz in ipairs({ -4.4, 4.4 }) do
			local fw = halfWidth(fz) * 1.04
			makeBoatPart({ name = "TireFender", size = Vector3.new(0.32, 0.92, 0.92), cf = originCF * CFrame.new(s * fw, 1.05, fz), shape = Enum.PartType.Cylinder, color = C_TIRE, parent = model })
		end
		-- Midship Orange-and-White Lifebuoy mounted on upper rail
		local lw = halfWidth(0.9) * 1.04
		makeBoatPart({ name = "LifebuoyRing", size = Vector3.new(0.26, 1.18, 1.18), cf = originCF * CFrame.new(s * lw, 1.98, 0.9), shape = Enum.PartType.Cylinder, color = C_BUOY_ORG, parent = model })
		makeBoatPart({ name = "LifebuoyCenter", size = Vector3.new(0.30, 0.64, 0.64), cf = originCF * CFrame.new(s * lw, 1.98, 0.9), shape = Enum.PartType.Cylinder, color = C_CREAM, parent = model })
		-- Aft Vertical Wooden Side Boarding Ladder
		local ladW = halfWidth(5.85) * 1.03
		for _, offZ in ipairs({ -0.34, 0.34 }) do
			makeBoatPart({ name = "SideLadderRail", size = Vector3.new(0.12, 2.35, 0.12), cf = originCF * CFrame.new(s * ladW, 0.85, 5.85 + offZ), color = C_WOOD_CAP, parent = model })
		end
		for rung = 0, 3 do
			makeBoatPart({ name = "SideLadderRung", size = Vector3.new(0.10, 0.10, 0.72), cf = originCF * CFrame.new(s * ladW, 0.05 + rung * 0.56, 5.85), color = C_WOOD_CAP, parent = model })
		end
	end

	-- 7. AFT DECK CARGO CRATES & BLUE FISHING BARRELS (clear of the 2 open crew seats at Z = 2.6!)
	local aftCrates = {
		{ pos = Vector3.new(-2.05, 1.72, 6.25), sz = Vector3.new(1.45, 1.05, 1.35), col = C_WOOD_CAP },
		{ pos = Vector3.new(-2.05, 2.55, 6.35), sz = Vector3.new(1.15, 0.68, 1.10), col = C_DECK_B },
		{ pos = Vector3.new(-0.55, 1.62, 6.45), sz = Vector3.new(1.25, 0.86, 1.20), col = C_DECK_A },
	}
	for cIdx, cr in ipairs(aftCrates) do
		makeBoatPart({ name = "AftCargoCrate_" .. tostring(cIdx), size = cr.sz, cf = originCF * CFrame.new(cr.pos), color = cr.col, parent = model })
	end
	-- Fresh catch silver/blue fish peeking out of the open aft cargo crate!
	makeBoatPart({ name = "CrateCatchFish_1", size = Vector3.new(0.36, 0.34, 0.86), cf = originCF * CFrame.new(-0.55, 2.12, 6.42) * CFrame.Angles(math.rad(16), math.rad(22), 0), shape = Enum.PartType.Ball, color = Color3.fromRGB(54, 128, 198), parent = model })
	makeBoatPart({ name = "CrateCatchFish_2", size = Vector3.new(0.32, 0.30, 0.78), cf = originCF * CFrame.new(-0.34, 2.10, 6.52) * CFrame.Angles(math.rad(-14), math.rad(-26), 0), shape = Enum.PartType.Ball, color = Color3.fromRGB(168, 206, 232), parent = model })
	for bIdx, bPos in ipairs({ Vector3.new(-2.25, 1.72, 4.15), Vector3.new(-2.25, 1.72, 5.05) }) do
		makeBoatPart({ name = "AftBarrel_" .. tostring(bIdx), size = Vector3.new(1.05, 0.92, 0.92), cf = originCF * CFrame.new(bPos) * CFrame.Angles(0, 0, math.rad(90)), shape = Enum.PartType.Cylinder, color = if bIdx == 1 then C_BARREL_BLUE else C_WOOD_DARK, parent = model })
	end
	-- Aft Crew Passenger Bench (PassengerSeat1; DriverSeat now sits INSIDE the sunlit Wheelhouse Cabin!)
	makeBoatPart({ name = "CrewSeatBench_R", size = Vector3.new(1.75, 0.44, 1.40), cf = originCF * CFrame.new(-1.35, 1.40, 2.65), color = C_WOOD_CAP, parent = model })
	makeBoatPart({ name = "CrewSeatBack_R", size = Vector3.new(1.70, 0.65, 0.20), cf = originCF * CFrame.new(-1.35, 1.88, 3.28), color = C_WOOD_DARK, parent = model })
end

-- Bespoke Level 3 Boat ("Captain's Trawler" — Sleek Deep-V Offshore Center-Console Sportfisher matching 6-view turnaround!):
-- Flared Deep-V pearl-white fiberglass hull, steel-gray lower boot stripe, navy gunwale rub-rail, stainless bow rails,
-- protruding bow anchor roller & plow anchor, wrap-around V-bow lounge seating, center console with sloped teal glass
-- windshield & sonar dash, floating T-Top canopy with spinning RadarPivot & swept VHF antenna, aft fish-box hatch,
-- transom lounge bench, 4 tall aft-raked offshore trolling rods with reels, and heavy-duty sculpted stern outboard motor!
local function buildTrawlerVoxels(originCF: CFrame, _info: any, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "TrawlerHull"
	model.Parent = parent

	local C_HULL_WHITE = Color3.fromRGB(206, 212, 220)
	local C_HULL_BRIGHT = Color3.fromRGB(224, 228, 234)
	local C_HULL_LOWER = Color3.fromRGB(168, 176, 188)
	local C_KEEL_GRAY = Color3.fromRGB(122, 132, 146)
	local C_RUB_NAVY = Color3.fromRGB(42, 54, 74)
	local C_DECK_SAND = Color3.fromRGB(204, 194, 172)
	local C_CUSHION = Color3.fromRGB(220, 208, 184)
	local C_CUSHION_TRIM = Color3.fromRGB(178, 166, 144)
	local C_METAL = Color3.fromRGB(164, 174, 188)
	local C_IRON = Color3.fromRGB(46, 54, 68)
	local C_GLASS = Color3.fromRGB(56, 144, 178)
	local C_CONSOLE = Color3.fromRGB(216, 220, 226)
	local C_ROD_DARK = Color3.fromRGB(36, 44, 58)
	local C_CORK = Color3.fromRGB(162, 108, 64)
	local C_SONAR = Color3.fromRGB(64, 222, 255)
	local C_WARM_GLOW = Color3.fromRGB(255, 232, 168)

	local Z_BOW = -10.2
	local Z_STERN = 9.4
	local MAX_HALF_W = 3.85
	local NUM_SEGS = 11

	local function halfWidth(z: number): number
		if z < -2.2 then
			local t = math.clamp((z - Z_BOW) / (-2.2 - Z_BOW), 0, 1)
			return MAX_HALF_W * math.pow(t, 0.58)
		else
			local t = math.clamp((z - (-2.2)) / (Z_STERN - (-2.2)), 0, 1)
			return MAX_HALF_W * (1 - 0.06 * t * t)
		end
	end

	local function sheerRise(z: number): number
		if z < 0.0 then
			local t = math.clamp((-z) / (-Z_BOW), 0, 1)
			return 0.78 * t * t
		end
		return 0.0
	end

	local function keelY(z: number): number
		if z < -2.6 then
			local t = math.clamp((-2.6 - z) / (-2.6 - Z_BOW), 0, 1)
			return -0.92 + 0.72 * t * t * t
		end
		return -0.92
	end

	local stations: { { z: number, w: number, sheer: number, ky: number } } = {}
	for i = 0, NUM_SEGS do
		local frac = i / NUM_SEGS
		local z = Z_BOW + frac * (Z_STERN - Z_BOW)
		stations[i + 1] = {
			z = z,
			w = halfWidth(z),
			sheer = sheerRise(z),
			ky = keelY(z),
		}
	end

	-- 1. SLEEK DEEP-V FLARED OFFSHORE FIBERGLASS HULL + NAVY RUB-RAIL + SAND NON-SKID DECK
	for i = 1, NUM_SEGS do
		local s0 = stations[i]
		local s1 = stations[i + 1]
		local zMid = (s0.z + s1.z) * 0.5
		local segLen = math.abs(s1.z - s0.z)
		local wAvg = (s0.w + s1.w) * 0.5

		-- Deep-V lower keel spine
		local kA = Vector3.new(0, s0.ky, s0.z)
		local kB = Vector3.new(0, s1.ky, s1.z)
		makeBoatPart({
			name = "SportKeel_" .. tostring(i),
			size = Vector3.new(math.max(0.28, wAvg * 0.36), 0.24, (kB - kA).Magnitude + 0.14),
			cf = originCF * CFrame.lookAt((kA + kB) * 0.5, kB),
			color = C_KEEL_GRAY,
			parent = model,
		})

		-- Watertight Tapered Warm-Sand Non-Skid Fiberglass Interior Deck (Y = 0.62)
		addTaperedDeckSegment(
			"SportDeck_" .. tostring(i),
			originCF,
			s0.z,
			s1.z,
			s0.w * 0.93,
			s1.w * 0.93,
			0.62,
			0.20,
			C_DECK_SAND,
			model
		)

		for _, sign in ipairs({ -1, 1 }) do
			local function pt(st: any, fracW: number, yVal: number): Vector3
				return Vector3.new(sign * st.w * fracW, yVal, st.z)
			end
			local p0_k = pt(s0, 0.14, s0.ky + 0.05)
			local p1_k = pt(s1, 0.14, s1.ky + 0.05)
			local p0_ch = pt(s0, 0.84, -0.18 + s0.sheer * 0.42)
			local p1_ch = pt(s1, 0.84, -0.18 + s1.sheer * 0.42)
			local p0_bt = pt(s0, 0.90, 0.06 + s0.sheer * 0.52)
			local p1_bt = pt(s1, 0.90, 0.06 + s1.sheer * 0.52)
			local p0_hi = pt(s0, 1.00, 1.48 + s0.sheer * 0.92)
			local p1_hi = pt(s1, 1.00, 1.48 + s1.sheer * 0.92)
			local p0_rb = pt(s0, 1.04, 1.66 + s0.sheer)
			local p1_rb = pt(s1, 1.04, 1.66 + s1.sheer)

			local sideTag = if sign < 0 then "L" else "R"
			makeStrakePanel("DeepVLower_" .. sideTag .. i, originCF, p0_k, p1_k, p0_ch, p1_ch, 0.24, C_HULL_LOWER, model)
			makeStrakePanel("BootStripe_" .. sideTag .. i, originCF, p0_ch, p1_ch, p0_bt, p1_bt, 0.25, C_KEEL_GRAY, model)
			makeStrakePanel("HullWhiteSide_" .. sideTag .. i, originCF, p0_bt, p1_bt, p0_hi, p1_hi, 0.24, C_HULL_WHITE, model)
			makeStrakePanel("RubRailNavy_" .. sideTag .. i, originCF, p0_hi, p1_hi, p0_rb, p1_rb, 0.26, C_RUB_NAVY, model)

			-- Sleek Marine-White Wide Gunwale Top Cap
			local capA = Vector3.new(sign * (s0.w * 0.94), 1.68 + s0.sheer, s0.z)
			local capB = Vector3.new(sign * (s1.w * 0.94), 1.68 + s1.sheer, s1.z)
			makeBoatPart({
				name = "GunwaleCapWhite_" .. sideTag .. i,
				size = Vector3.new(0.46, 0.14, (capB - capA).Magnitude + 0.12),
				cf = originCF * CFrame.lookAt((capA + capB) * 0.5, capB),
				color = C_HULL_BRIGHT,
				parent = model,
			})

			-- Low-profile Stainless-Steel Bow Grab Rail along forward segments (i = 1..4)
			if i <= 4 then
				local rA = capA + Vector3.new(0, 0.36, 0)
				local rB = capB + Vector3.new(0, 0.36, 0)
				makeBoatPart({
					name = "BowGrabRail_" .. sideTag .. i,
					size = Vector3.new(0.08, 0.08, (rB - rA).Magnitude + 0.06),
					cf = originCF * CFrame.lookAt((rA + rB) * 0.5, rB),
					color = C_METAL,
					material = Enum.Material.Metal,
					parent = model,
				})
				if (i == 1 and sign < 0) or i == 4 then
					makeBoatPart({
						name = "BowGrabPost_" .. sideTag .. i,
						size = Vector3.new(0.08, 0.36, 0.08),
						cf = originCF * CFrame.new(capA + Vector3.new(0, 0.18, 0)),
						color = C_METAL,
						material = Enum.Material.Metal,
						parent = model,
					})
				end
			end
		end
	end

	-- Sealed Deep-V Transom Wall + Swim Platform Cutout + Bow Nose Cap
	local stW = halfWidth(Z_STERN) * 2.0
	makeBoatPart({ name = "TransomLower", size = Vector3.new(stW * 0.86, 0.88, 0.30), cf = originCF * CFrame.new(0, -0.44, Z_STERN), color = C_HULL_LOWER, parent = model })
	makeBoatPart({ name = "TransomUpper", size = Vector3.new(stW, 1.54, 0.30), cf = originCF * CFrame.new(0, 0.78, Z_STERN), color = C_HULL_WHITE, parent = model })
	makeBoatPart({ name = "TransomRubRail", size = Vector3.new(stW + 0.12, 0.20, 0.34), cf = originCF * CFrame.new(0, 1.62, Z_STERN), color = C_RUB_NAVY, parent = model })
	makeBoatPart({ name = "BowForedeckCap", size = Vector3.new(2.1, 0.18, 2.2), cf = originCF * CFrame.new(0, 2.28, Z_BOW + 1.15), color = C_HULL_BRIGHT, parent = model })

	-- 2. PROTRUDING BOW ANCHOR ROLLER + PLOW ANCHOR + CLEAT + V-BOW LOUNGE CUSHIONS!
	makeBoatPart({ name = "BowAnchorRoller", size = Vector3.new(0.32, 0.22, 1.35), cf = originCF * CFrame.new(0, 2.34, Z_BOW - 0.35) * CFrame.Angles(math.rad(-8), 0, 0), color = C_METAL, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "BowAnchorShank", size = Vector3.new(0.16, 1.22, 0.16), cf = originCF * CFrame.new(0, 1.62, Z_BOW - 0.72) * CFrame.Angles(math.rad(22), 0, 0), color = C_IRON, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "BowAnchorFluke", size = Vector3.new(0.76, 0.22, 0.36), cf = originCF * CFrame.new(0, 1.12, Z_BOW - 0.50) * CFrame.Angles(math.rad(28), 0, 0), color = C_IRON, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "BowCleat", size = Vector3.new(0.56, 0.14, 0.16), cf = originCF * CFrame.new(0, 2.44, Z_BOW + 1.35), color = C_IRON, material = Enum.Material.Metal, parent = model })

	-- Padded V-Bow Lounge Seating along port & starboard forward gunwales!
	for _, s in ipairs({ -1, 1 }) do
		local bowSeatCF = originCF * CFrame.new(s * 1.62, 1.16, -6.45) * CFrame.Angles(0, s * math.rad(20), 0)
		makeBoatPart({ name = "BowLoungeBase_" .. (if s < 0 then "L" else "R"), size = Vector3.new(1.15, 0.72, 3.85), cf = bowSeatCF * CFrame.new(0, -0.22, 0), color = C_HULL_BRIGHT, parent = model })
		makeBoatPart({ name = "BowLoungeCushion_" .. (if s < 0 then "L" else "R"), size = Vector3.new(1.22, 0.24, 3.92), cf = bowSeatCF * CFrame.new(0, 0.24, 0), color = C_CUSHION, parent = model })
		makeBoatPart({ name = "BowLoungeBack_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.24, 0.52, 3.72), cf = bowSeatCF * CFrame.new(s * 0.52, 0.58, 0), color = C_CUSHION_TRIM, parent = model })
	end

	-- 3. CENTER CONSOLE HELM + SLOPED TEAL WINDSHIELD + FORWARD LOUNGE + FLOATING T-TOP CANOPY!
	local cZ = -0.35
	-- Main sleek white Center Console housing
	makeBoatPart({ name = "CenterConsoleBase", size = Vector3.new(2.95, 2.35, 3.45), cf = originCF * CFrame.new(0, 1.88, cZ), color = C_CONSOLE, parent = model })
	makeBoatPart({ name = "CenterConsoleDash", size = Vector3.new(2.85, 0.42, 1.25), cf = originCF * CFrame.new(0, 3.08, cZ + 0.95) * CFrame.Angles(math.rad(-22), 0, 0), color = C_IRON, parent = model })
	-- Glowing Dual Marine Chartplotter/Sonar Screens, Toggle Switch Panel, Cup Holders & Helm Footrest!
	for sIdx, sx in ipairs({ 0.25, 0.98 }) do
		local scr = makeBoatPart({
			name = if sIdx == 1 then "HelmSonarScreen" else "HelmChartScreen",
			size = Vector3.new(0.66, 0.46, 0.10),
			cf = originCF * CFrame.new(sx, 3.22, cZ + 1.15) * CFrame.Angles(math.rad(-22), 0, 0),
			color = if sIdx == 1 then C_SONAR else Color3.fromRGB(78, 232, 168),
			material = Enum.Material.Neon,
			castShadow = false,
			parent = model,
		})
		CollectionService:AddTag(scr, "NightLantern")
		scr:SetAttribute("DayColor", scr.Color)
	end
	makeBoatPart({ name = "HelmSwitchPanel", size = Vector3.new(1.15, 0.18, 0.12), cf = originCF * CFrame.new(0.55, 2.86, cZ + 1.34) * CFrame.Angles(math.rad(-22), 0, 0), color = C_RUB_NAVY, parent = model })
	for _, cx in ipairs({ -1.16, 1.16 }) do
		makeBoatPart({ name = "HelmCupHolder", size = Vector3.new(0.10, 0.26, 0.26), cf = originCF * CFrame.new(cx, 3.06, cZ + 1.38) * CFrame.Angles(0, 0, math.rad(90)), shape = Enum.PartType.Cylinder, color = C_METAL, material = Enum.Material.Metal, parent = model })
	end
	-- Stainless Spoked Steering Wheel + Dual-Lever Chrome Binnacle Throttle + Footrest Bar
	makeBoatPart({ name = "SteeringColumn", size = Vector3.new(0.22, 0.22, 0.58), cf = originCF * CFrame.new(-0.56, 2.86, cZ + 1.85) * CFrame.Angles(math.rad(18), 0, 0), color = C_IRON, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "SteeringWheel", size = Vector3.new(0.14, 0.94, 0.94), cf = originCF * CFrame.new(-0.56, 2.94, cZ + 2.08) * CFrame.Angles(math.rad(18), math.rad(90), 0), shape = Enum.PartType.Cylinder, color = C_METAL, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "SteeringWheelHub", size = Vector3.new(0.20, 0.30, 0.30), cf = originCF * CFrame.new(-0.56, 2.94, cZ + 2.08) * CFrame.Angles(math.rad(18), math.rad(90), 0), shape = Enum.PartType.Cylinder, color = C_IRON, material = Enum.Material.Metal, parent = model })
	for _, tx in ipairs({ 0.18, 0.34 }) do
		makeBoatPart({ name = "ThrottleLever", size = Vector3.new(0.08, 0.56, 0.08), cf = originCF * CFrame.new(tx, 3.36, cZ + 1.38) * CFrame.Angles(math.rad(-20), 0, 0), color = C_METAL, material = Enum.Material.Metal, parent = model })
	end
	makeBoatPart({ name = "HelmFootrestBar", size = Vector3.new(2.25, 0.10, 0.10), cf = originCF * CFrame.new(0, 1.15, cZ + 1.88), color = C_METAL, material = Enum.Material.Metal, parent = model })

	-- Sloped Teal-Blue Tinted Glass Windshield wrapping Front & Sides of Console!
	makeBoatPart({ name = "ConsoleWindshieldF", size = Vector3.new(2.76, 1.56, 0.14), cf = originCF * CFrame.new(0, 3.74, cZ - 1.18) * CFrame.Angles(math.rad(22), 0, 0), color = C_GLASS, material = Enum.Material.Glass, transparency = 0.28, castShadow = false, parent = model })
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "ConsoleWindshieldSide_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.12, 1.48, 1.45), cf = originCF * CFrame.new(s * 1.40, 3.72, cZ - 0.45), color = C_GLASS, material = Enum.Material.Glass, transparency = 0.28, castShadow = false, parent = model })
	end

	-- Forward Console Seat + Backrest (front of center console, hosts PassengerSeat1!)
	makeBoatPart({ name = "FrontConsoleSeatBase", size = Vector3.new(2.55, 0.85, 1.38), cf = originCF * CFrame.new(0, 1.12, cZ - 2.35), color = C_HULL_BRIGHT, parent = model })
	makeBoatPart({ name = "FrontConsoleCushion", size = Vector3.new(2.62, 0.26, 1.46), cf = originCF * CFrame.new(0, 1.62, cZ - 2.35), color = C_CUSHION, parent = model })
	makeBoatPart({ name = "FrontConsoleBackrest", size = Vector3.new(2.45, 0.88, 0.24), cf = originCF * CFrame.new(0, 2.18, cZ - 1.72), color = C_CUSHION_TRIM, parent = model })

	-- Captain's Helm Leaning Post / Seat + Rear Insulated Livewell Baitwell Lid!
	makeBoatPart({ name = "HelmPostFrameL", size = Vector3.new(0.14, 1.52, 0.14), cf = originCF * CFrame.new(-1.12, 1.42, cZ + 3.05), color = C_METAL, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "HelmPostFrameR", size = Vector3.new(0.14, 1.52, 0.14), cf = originCF * CFrame.new(1.12, 1.42, cZ + 3.05), color = C_METAL, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "HelmBaitwellBase", size = Vector3.new(2.15, 1.35, 1.15), cf = originCF * CFrame.new(0, 1.36, cZ + 3.12), color = C_HULL_BRIGHT, parent = model })
	makeBoatPart({ name = "HelmBaitwellGlass", size = Vector3.new(1.45, 0.10, 0.65), cf = originCF * CFrame.new(0, 2.06, cZ + 3.45), color = C_GLASS, material = Enum.Material.Glass, transparency = 0.25, parent = model })
	makeBoatPart({ name = "HelmSeatCushion", size = Vector3.new(2.55, 0.30, 1.25), cf = originCF * CFrame.new(0, 2.22, cZ + 3.05), color = C_CUSHION, parent = model })
	makeBoatPart({ name = "HelmSeatBack", size = Vector3.new(2.48, 0.72, 0.22), cf = originCF * CFrame.new(0, 2.74, cZ + 3.58), color = C_CUSHION_TRIM, parent = model })

	-- Tubular Stainless-Steel T-Top Support Frame (4 angled legs!) + Floating Chamfered White Hard T-Top Canopy!
	local tTopY = 5.42
	local legPairs = {
		{ bot = Vector3.new(-1.55, 0.72, cZ - 1.55), top = Vector3.new(-1.55, tTopY - 0.15, cZ - 0.95) },
		{ bot = Vector3.new( 1.55, 0.72, cZ - 1.55), top = Vector3.new( 1.55, tTopY - 0.15, cZ - 0.95) },
		{ bot = Vector3.new(-1.55, 0.72, cZ + 2.45), top = Vector3.new(-1.55, tTopY - 0.15, cZ + 1.85) },
		{ bot = Vector3.new( 1.55, 0.72, cZ + 2.45), top = Vector3.new( 1.55, tTopY - 0.15, cZ + 1.85) },
	}
	for lIdx, leg in ipairs(legPairs) do
		makeBoatPart({
			name = "TTopLeg_" .. tostring(lIdx),
			size = Vector3.new(0.14, 0.14, (leg.top - leg.bot).Magnitude),
			cf = originCF * CFrame.lookAt((leg.bot + leg.top) * 0.5, leg.top),
			color = C_METAL,
			material = Enum.Material.Metal,
			parent = model,
		})
	end
	-- Sleek Floating Marine-White Hard T-Top Canopy Roof + Overhead Electronics Box + 4-Rod Rocket Launcher Rack!
	makeBoatPart({ name = "TTopCanopyMain", size = Vector3.new(5.15, 0.28, 6.25), cf = originCF * CFrame.new(0, tTopY, cZ + 0.45), color = C_HULL_BRIGHT, parent = model })
	makeBoatPart({ name = "TTopCanopyCrown", size = Vector3.new(4.55, 0.18, 5.55), cf = originCF * CFrame.new(0, tTopY + 0.18, cZ + 0.45), color = C_HULL_WHITE, parent = model })
	makeBoatPart({ name = "TTopElectronicsBox", size = Vector3.new(1.95, 0.56, 1.15), cf = originCF * CFrame.new(0, tTopY - 0.38, cZ + 0.55), color = C_CONSOLE, parent = model })
	for _, rx in ipairs({ -1.35, -0.45, 0.45, 1.35 }) do
		makeBoatPart({ name = "TTopRocketLauncher", size = Vector3.new(0.16, 0.65, 0.16), cf = originCF * CFrame.new(rx, tTopY + 0.08, cZ + 3.68) * CFrame.Angles(math.rad(-22), 0, 0), shape = Enum.PartType.Cylinder, color = C_METAL, material = Enum.Material.Metal, parent = model })
	end
	-- Port/Starboard LED Bow Navigation Lights + Under-Gunwale Coaming Bolster Pads + Cleats!
	for _, s in ipairs({ -1, 1 }) do
		local nCol = if s < 0 then Color3.fromRGB(255, 76, 76) else Color3.fromRGB(64, 240, 128)
		local nOff = if s < 0 then Color3.fromRGB(92, 34, 34) else Color3.fromRGB(32, 86, 52)
		local bNav = makeBoatPart({
			name = if s < 0 then "SportPortNav" else "SportStbdNav",
			size = Vector3.new(0.18, 0.18, 0.36),
			cf = originCF * CFrame.new(s * 1.95, 2.08, -7.85),
			color = nCol,
			material = Enum.Material.Neon,
			castShadow = false,
			parent = model,
		})
		registerBoatToggleGlow(bNav, nCol, nOff, 0)
		makeBoatPart({ name = "CoamingBolster_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.24, 0.46, 6.25), cf = originCF * CFrame.new(s * 3.38, 1.28, 3.65), color = C_CUSHION, parent = model })
		for _, clZ in ipairs({ 0.4, 8.2 }) do
			makeBoatPart({ name = "DeckCleat", size = Vector3.new(0.14, 0.12, 0.52), cf = originCF * CFrame.new(s * (halfWidth(clZ) * 0.94), 1.80, clZ), color = C_METAL, material = Enum.Material.Metal, parent = model })
		end
	end
	makeBoatPart({ name = "TTopRadarPedestal", size = Vector3.new(0.46, 0.56, 0.56), cf = originCF * CFrame.new(0, tTopY + 0.44, cZ - 0.85) * CFrame.Angles(0, 0, math.rad(90)), shape = Enum.PartType.Cylinder, color = C_HULL_BRIGHT, parent = model })
	-- Swept-back VHF Antenna Whip atop aft T-Top
	makeBoatPart({ name = "TTopAntennaWhip", size = Vector3.new(0.08, 3.05, 0.08), cf = originCF * CFrame.new(0.85, tTopY + 1.65, cZ + 2.15) * CFrame.Angles(math.rad(-24), 0, 0), color = C_METAL, material = Enum.Material.Metal, parent = model })
	-- T-Top Forward High-Output LED Light Bar (crisp snap-ON white SpotLight + translucent beam!)
	local barCF = originCF * CFrame.new(0, tTopY + 0.16, cZ - 2.66)
	makeBoatPart({ name = "TTopLedBarHousing", size = Vector3.new(2.95, 0.24, 0.28), cf = barCF, color = C_IRON, material = Enum.Material.Metal, parent = model })
	local ledBarLens = makeBoatPart({
		name = "TTopLedBarLens",
		size = Vector3.new(2.70, 0.16, 0.10),
		cf = barCF * CFrame.new(0, 0, -0.14),
		color = Color3.fromRGB(228, 246, 255),
		material = Enum.Material.Neon,
		castShadow = false,
		parent = model,
	})
	registerBoatToggleGlow(ledBarLens, Color3.fromRGB(228, 246, 255), Color3.fromRGB(68, 78, 90), 0)
	local ledSpot = Instance.new("SpotLight")
	ledSpot.Name = "TrawlerLedBarSpot"
	ledSpot.Face = Enum.NormalId.Front
	ledSpot.Color = Color3.fromRGB(224, 244, 255)
	ledSpot.Range = 68
	ledSpot.Angle = 62
	ledSpot.Parent = ledBarLens
	registerBoatToggleLight(ledSpot, 3.1, 0, "Snap")
	addBoatHeadlightBeam(model, "TrawlerLedBar", ledBarLens.CFrame, 3.4, 1.5, 21.0, Color3.fromRGB(218, 242, 255), 0.85, 0.91)

	-- Toggleable Under-Canopy Spreader Working Deck Light (illuminates rear fishing deck at Night Tide!)
	local tLamp = makeBoatPart({
		name = "TTopDeckLight",
		size = Vector3.new(0.95, 0.12, 0.32),
		cf = originCF * CFrame.new(0, tTopY - 0.18, cZ + 1.65),
		color = Color3.fromRGB(238, 248, 255),
		material = Enum.Material.Neon,
		castShadow = false,
		parent = model,
	})
	registerBoatToggleGlow(tLamp, Color3.fromRGB(238, 248, 255), Color3.fromRGB(68, 76, 86), 0)
	local deckPL = Instance.new("PointLight")
	deckPL.Name = "SportDeckLight"
	deckPL.Color = Color3.fromRGB(232, 246, 255)
	deckPL.Range = 26
	deckPL.Parent = tLamp
	registerBoatToggleLight(deckPL, 1.45, 0, "Snap")

	-- 4. AFT FISH-BOX FLOOR HATCH + TRANSOM LOUNGE BENCH (hosts PassengerSeat2 & PassengerSeat3!)
	makeBoatPart({ name = "AftFishBoxHatch", size = Vector3.new(2.25, 0.10, 2.55), cf = originCF * CFrame.new(0, 0.74, 4.95), color = C_HULL_BRIGHT, parent = model })
	makeBoatPart({ name = "AftFishBoxLatch", size = Vector3.new(0.28, 0.12, 0.28), cf = originCF * CFrame.new(0, 0.78, 5.95), color = C_METAL, material = Enum.Material.Metal, parent = model })
	-- Plush Aft Transom Bench Seat
	makeBoatPart({ name = "AftBenchBase", size = Vector3.new(5.65, 0.82, 1.55), cf = originCF * CFrame.new(0, 1.10, 7.65), color = C_HULL_BRIGHT, parent = model })
	makeBoatPart({ name = "AftBenchCushion", size = Vector3.new(5.72, 0.26, 1.62), cf = originCF * CFrame.new(0, 1.60, 7.65), color = C_CUSHION, parent = model })
	makeBoatPart({ name = "AftBenchBackrest", size = Vector3.new(5.55, 0.78, 0.26), cf = originCF * CFrame.new(0, 2.12, 8.38), color = C_CUSHION_TRIM, parent = model })

	-- 5. FOUR TALL AFT-RAKED OFFSHORE TROLLING RODS & REELS (2 Port, 2 Starboard — Signature Silhouette!)
	for _, s in ipairs({ -1, 1 }) do
		for rIdx, rz in ipairs({ 5.55, 6.85 }) do
			local rw = halfWidth(rz) * 0.94
			local holderCF = originCF * CFrame.new(s * rw, 1.98, rz) * CFrame.Angles(math.rad(-22), 0, s * math.rad(-5))
			makeBoatPart({ name = "RodHolder_" .. (if s < 0 then "L" else "R") .. rIdx, size = Vector3.new(0.22, 0.68, 0.22), cf = holderCF, shape = Enum.PartType.Cylinder, color = C_METAL, material = Enum.Material.Metal, parent = model })
			makeBoatPart({ name = "TrollingRodGrip_" .. (if s < 0 then "L" else "R") .. rIdx, size = Vector3.new(0.14, 1.05, 0.14), cf = holderCF * CFrame.new(0, 0.55, 0), color = C_CORK, parent = model })
			makeBoatPart({ name = "TrollingReel_" .. (if s < 0 then "L" else "R") .. rIdx, size = Vector3.new(0.32, 0.42, 0.42), cf = holderCF * CFrame.new(0, 1.15, -0.18), shape = Enum.PartType.Cylinder, color = C_METAL, material = Enum.Material.Metal, parent = model })
			makeBoatPart({ name = "TrollingRodBlank_" .. (if s < 0 then "L" else "R") .. rIdx, size = Vector3.new(0.09, 6.45, 0.09), cf = holderCF * CFrame.new(0, 4.25, 0), color = C_ROD_DARK, parent = model })
		end
	end

	-- 6. HEAVY-DUTY SCULPTED STERN OUTBOARD MOTOR COWLING & LOWER UNIT (PropellerPivot attached cleanly behind!)
	makeBoatPart({ name = "OutboardBracket", size = Vector3.new(1.05, 0.92, 0.68), cf = originCF * CFrame.new(0, 1.05, Z_STERN + 0.35), color = C_IRON, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "OutboardCowling", size = Vector3.new(1.75, 2.05, 1.85), cf = originCF * CFrame.new(0, 1.88, Z_STERN + 1.15), color = C_HULL_BRIGHT, parent = model })
	makeBoatPart({ name = "OutboardCowlingCrown", size = Vector3.new(1.52, 0.32, 1.56), cf = originCF * CFrame.new(0, 2.98, Z_STERN + 1.12), color = C_HULL_WHITE, parent = model })
	makeBoatPart({ name = "OutboardNavyBand", size = Vector3.new(1.80, 0.44, 1.88), cf = originCF * CFrame.new(0, 0.92, Z_STERN + 1.15), color = C_RUB_NAVY, parent = model })
	makeBoatPart({ name = "OutboardMidShaft", size = Vector3.new(0.76, 1.55, 1.15), cf = originCF * CFrame.new(0, -0.05, Z_STERN + 1.10), color = C_HULL_LOWER, parent = model })
	makeBoatPart({ name = "OutboardGearcase", size = Vector3.new(0.46, 0.66, 1.38), cf = originCF * CFrame.new(0, -0.78, Z_STERN + 1.15), color = C_IRON, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "OutboardSkeg", size = Vector3.new(0.14, 0.65, 0.56), cf = originCF * CFrame.new(0, -1.25, Z_STERN + 1.15), color = C_IRON, material = Enum.Material.Metal, parent = model })
	-- Hydraulic Steering Cylinder + Twin Stern Trim Tabs!
	makeBoatPart({ name = "OutboardHydroRam", size = Vector3.new(1.95, 0.16, 0.16), cf = originCF * CFrame.new(0, 0.85, Z_STERN + 0.58), shape = Enum.PartType.Cylinder, color = C_METAL, material = Enum.Material.Metal, parent = model })
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "SternTrimTab_" .. (if s < 0 then "L" else "R"), size = Vector3.new(1.05, 0.10, 0.85), cf = originCF * CFrame.new(s * 2.15, -0.68, Z_STERN + 0.48) * CFrame.Angles(math.rad(-8), 0, 0), color = C_METAL, material = Enum.Material.Metal, parent = model })
	end
end

-- Bespoke Level 4 Flagship Boat ("Solar Flybridge Yacht" — 2-Story Walkable Luxury Yacht matching 6-view turnaround!):
-- Deep-navy waterline hull, cool pearl-white stepped fiberglass flanks with 4 dark recessed oblong portholes per side,
-- aft teak swim platform & cockpit lounge, enclosed smoked-glass salon with signature slatted teak sliding side louver doors
-- & furnished lower interior, bow sun-lounger pads, walkable 2nd-story teak flybridge deck + stairs, upper driving helm
-- (2 swivel chairs), outdoor flybridge dining lounge, cantilevered 6-panel Photovoltaic Solar Hardtop, spinning RadarPivot,
-- and fluttering Blue/White/Orange marine ensign!
local function buildSolarYachtVoxels(originCF: CFrame, _info: any, parent: Instance, hullCollider: BasePart, colliderScale: number?)
	local cSc = colliderScale or 1.0
	local model = Instance.new("Model")
	model.Name = "SolarYachtHull"
	model.Parent = parent

	local C_NAVY = Color3.fromRGB(16, 62, 168) -- PH Royal Blue
	local C_PH_RED = Color3.fromRGB(206, 26, 46) -- PH Crimson Red accent
	local C_PH_GOLD = Color3.fromRGB(252, 209, 22) -- PH Golden Yellow emblem trim
	local C_HULL_WHITE = Color3.fromRGB(232, 236, 244)
	local C_HULL_BRIGHT = Color3.fromRGB(244, 246, 250)
	local C_HULL_SHADE = Color3.fromRGB(214, 222, 234)
	local C_TEAK = Color3.fromRGB(192, 134, 84)
	local C_TEAK_DARK = Color3.fromRGB(142, 92, 52)
	local C_GLASS_DARK = Color3.fromRGB(36, 52, 70)
	local C_METAL = Color3.fromRGB(172, 180, 192)
	local C_IRON = Color3.fromRGB(44, 52, 66)
	local C_CUSHION = Color3.fromRGB(224, 220, 210)
	local C_CUSHION_SIDE = Color3.fromRGB(192, 186, 174)
	local C_SOLAR_CELL = Color3.fromRGB(36, 78, 128)
	local C_SOLAR_FRAME = Color3.fromRGB(198, 206, 216)
	local C_SONAR = Color3.fromRGB(64, 222, 255)
	local C_WARM_GLOW = Color3.fromRGB(255, 228, 158)

	local Z_BOW = -15.4
	local Z_STERN = 14.8
	local MAX_HALF_W = 6.15
	local NUM_SEGS = 11

	local function halfWidth(z: number): number
		if z < -5.2 then
			local t = math.clamp((z - Z_BOW) / (-5.2 - Z_BOW), 0, 1)
			return MAX_HALF_W * math.pow(t, 0.56)
		else
			local t = math.clamp((z - (-5.2)) / (Z_STERN - (-5.2)), 0, 1)
			return MAX_HALF_W * (1 - 0.05 * t * t)
		end
	end

	local function sheerRise(z: number): number
		if z < -3.0 then
			local t = math.clamp((-3.0 - z) / (-3.0 - Z_BOW), 0, 1)
			return 0.95 * t * t
		end
		return 0.0
	end

	local function keelY(z: number): number
		if z < -7.5 then
			local t = math.clamp((-7.5 - z) / (-7.5 - Z_BOW), 0, 1)
			return -1.35 + 0.95 * t * t * t
		end
		return -1.35
	end

	local stations: { { z: number, w: number, sheer: number, ky: number } } = {}
	for i = 0, NUM_SEGS do
		local z = Z_BOW + (i / NUM_SEGS) * (Z_STERN - Z_BOW)
		stations[i + 1] = { z = z, w = halfWidth(z), sheer = sheerRise(z), ky = keelY(z) }
	end

	-- 1. MONUMENTAL PEARL-WHITE & DEEP-NAVY YACHT HULL + MAIN TEAK DECK + STAINLESS RAILINGS
	for i = 1, NUM_SEGS do
		local s0, s1 = stations[i], stations[i + 1]
		local zMid = (s0.z + s1.z) * 0.5
		local segLen = math.abs(s1.z - s0.z)
		local wAvg = (s0.w + s1.w) * 0.5

		-- Deep navy bottom hull flat
		local kA = Vector3.new(0, s0.ky, s0.z)
		local kB = Vector3.new(0, s1.ky, s1.z)
		makeBoatPart({
			name = "YachtKeel_" .. tostring(i),
			size = Vector3.new(math.max(0.55, wAvg * 1.18), 0.34, (kB - kA).Magnitude + 0.16),
			cf = originCF * CFrame.lookAt((kA + kB) * 0.5, kB),
			color = C_NAVY,
			parent = model,
		})

		-- Watertight Tapered Main-Deck Teak Floor (Y = 2.05 — exact flush triangles sealing bow to stern!)
		addTaperedDeckSegment(
			"YachtMainDeck_" .. tostring(i),
			originCF,
			s0.z,
			s1.z,
			s0.w * 0.97,
			s1.w * 0.97,
			2.05,
			0.24,
			if i % 2 == 0 then C_TEAK else Color3.fromRGB(182, 126, 78),
			model
		)

		for _, sign in ipairs({ -1, 1 }) do
			local function pt(st: any, fracW: number, yVal: number): Vector3
				return Vector3.new(sign * st.w * fracW, yVal, st.z)
			end
			local p0_k, p1_k = pt(s0, 0.48, s0.ky + 0.08), pt(s1, 0.48, s1.ky + 0.08)
			local p0_nv, p1_nv = pt(s0, 0.90, -0.18 + s0.sheer * 0.32), pt(s1, 0.90, -0.18 + s1.sheer * 0.32)
			local p0_lo, p1_lo = pt(s0, 0.98, 1.35 + s0.sheer * 0.68), pt(s1, 0.98, 1.35 + s1.sheer * 0.68)
			local p0_hi, p1_hi = pt(s0, 1.02, 2.55 + s0.sheer), pt(s1, 1.02, 2.55 + s1.sheer)

			local stTag = if sign < 0 then "L" else "R"
			makeStrakePanel("YachtNavyHull_" .. stTag .. i, originCF, p0_k, p1_k, p0_nv, p1_nv, 0.28, C_NAVY, model)
			makeStrakePanel("YachtWhiteLo_" .. stTag .. i, originCF, p0_nv, p1_nv, p0_lo, p1_lo, 0.28, C_PH_RED, model)
			makeStrakePanel("YachtWhiteHi_" .. stTag .. i, originCF, p0_lo, p1_lo, p0_hi, p1_hi, 0.28, C_HULL_WHITE, model)

			-- Sleek wide white deck gunwale cap + Bow & Aft Cockpit Stainless Safety Rails!
			local capA = Vector3.new(sign * (s0.w * 0.98), 2.60 + s0.sheer, s0.z)
			local capB = Vector3.new(sign * (s1.w * 0.98), 2.60 + s1.sheer, s1.z)
			makeBoatPart({
				name = "YachtGunwale_" .. stTag .. i,
				size = Vector3.new(0.46, 0.16, (capB - capA).Magnitude + 0.14),
				cf = originCF * CFrame.lookAt((capA + capB) * 0.5, capB),
				color = C_HULL_BRIGHT,
				parent = model,
			})
			if i <= 4 or i >= 9 then
				local rTopA, rTopB = capA + Vector3.new(0, 1.15, 0), capB + Vector3.new(0, 1.15, 0)
				local rMidA, rMidB = capA + Vector3.new(0, 0.58, 0), capB + Vector3.new(0, 0.58, 0)
				makeBoatPart({ name = "YachtRailTop_" .. stTag .. i, size = Vector3.new(0.10, 0.10, (rTopB - rTopA).Magnitude + 0.08), cf = originCF * CFrame.lookAt((rTopA + rTopB) * 0.5, rTopB), color = C_METAL, material = Enum.Material.Metal, parent = model })
				makeBoatPart({ name = "YachtRailMid_" .. stTag .. i, size = Vector3.new(0.07, 0.07, (rMidB - rMidA).Magnitude + 0.06), cf = originCF * CFrame.lookAt((rMidA + rMidB) * 0.5, rMidB), color = C_METAL, material = Enum.Material.Metal, parent = model })
				if s0.w >= 0.15 or sign < 0 then
					makeBoatPart({ name = "YachtRailPost_" .. stTag .. i, size = Vector3.new(0.10, 1.18, 0.10), cf = originCF * CFrame.new(capA + Vector3.new(0, 0.58, 0)), color = C_METAL, material = Enum.Material.Metal, parent = model })
				end
			end
		end
	end

	-- 4 Signature Dark-Tinted Oblong Cabin Hull Portholes along BOTH Port & Starboard Flanks!
	for _, s in ipairs({ -1, 1 }) do
		for wIdx, wz in ipairs({ -9.4, -5.4, 0.2, 6.2 }) do
			local wLen = if wIdx == 1 then 1.9 elseif wIdx == 2 then 2.6 elseif wIdx == 3 then 4.2 else 3.2
			local wx = halfWidth(wz) * 1.01
			makeBoatPart({
				name = "HullWindow_" .. (if s < 0 then "L" else "R") .. wIdx,
				size = Vector3.new(0.18, 0.92, wLen),
				cf = originCF * CFrame.new(s * wx, 1.52 + sheerRise(wz) * 0.65, wz),
				color = C_GLASS_DARK,
				material = Enum.Material.Glass,
				transparency = 0.14,
				parent = model,
			})
		end
	end

	-- 2. AFT TEAK SWIM PLATFORM + TRANSOM (PH Royal Blue / Crimson Red / White!) + AFT COCKPIT LOUNGE + BOW SUN LOUNGERS!
	local stW = halfWidth(Z_STERN) * 2.0
	makeBoatPart({ name = "YachtTransomNavy", size = Vector3.new(stW * 0.90, 1.10, 0.34), cf = originCF * CFrame.new(0, -0.78, Z_STERN), color = C_NAVY, parent = model })
	makeBoatPart({ name = "YachtTransomRed", size = Vector3.new(stW * 0.96, 0.85, 0.36), cf = originCF * CFrame.new(0, 0.22, Z_STERN + 0.02), color = C_PH_RED, parent = model })
	makeBoatPart({ name = "YachtTransomWhite", size = Vector3.new(stW, 1.72, 0.34), cf = originCF * CFrame.new(0, 1.56, Z_STERN), color = C_HULL_WHITE, parent = model })
	-- Wide Aft Teak Swim Platform (Z = 14.8 .. 17.6) + Dual Boarding Steps
	makeBoatPart({ name = "SwimPlatformBase", size = Vector3.new(stW - 0.6, 0.36, 2.85), cf = originCF * CFrame.new(0, 0.42, Z_STERN + 1.42), color = C_HULL_BRIGHT, parent = model })
	makeBoatPart({ name = "SwimPlatformTeak", size = Vector3.new(stW - 1.1, 0.14, 2.45), cf = originCF * CFrame.new(0, 0.64, Z_STERN + 1.42), color = C_TEAK, parent = model })
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "TransomStep1", size = Vector3.new(1.65, 0.32, 0.72), cf = originCF * CFrame.new(s * 3.85, 1.15, Z_STERN + 0.15), color = C_TEAK, parent = model })
		makeBoatPart({ name = "TransomStep2", size = Vector3.new(1.65, 0.32, 0.72), cf = originCF * CFrame.new(s * 3.85, 1.65, Z_STERN - 0.45), color = C_TEAK, parent = model })
	end
	-- Aft Cockpit Lounge Sofa (hosts PassengerSeat4 & PassengerSeat5!) + Teak Pedestal Cocktail Table
	makeBoatPart({ name = "AftCockpitSofaBase", size = Vector3.new(5.85, 1.05, 1.85), cf = originCF * CFrame.new(0, 2.68, 13.05), color = C_HULL_BRIGHT, parent = model })
	makeBoatPart({ name = "AftCockpitSofaCushion", size = Vector3.new(5.92, 0.30, 1.92), cf = originCF * CFrame.new(0, 3.28, 13.05), color = C_CUSHION, parent = model })
	makeBoatPart({ name = "AftCockpitSofaBack", size = Vector3.new(5.85, 1.25, 0.36), cf = originCF * CFrame.new(0, 3.92, 13.95), color = C_HULL_BRIGHT, parent = model })
	makeBoatPart({ name = "AftCocktailPost", size = Vector3.new(0.24, 1.42, 0.24), cf = originCF * CFrame.new(-3.45, 2.84, 11.45), color = C_METAL, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "AftCocktailTop", size = Vector3.new(1.65, 0.14, 1.25), cf = originCF * CFrame.new(-3.45, 3.58, 11.45), color = C_TEAK, parent = model })

	-- Twin Plush Bow Sun-Lounger Pads on Foredeck (Z = -12.6 .. -9.2)
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "BowSunLounger_" .. (if s < 0 then "L" else "R"), size = Vector3.new(2.05, 0.32, 3.35), cf = originCF * CFrame.new(s * 1.28, 2.48, -10.85), color = C_CUSHION, parent = model })
		makeBoatPart({ name = "BowSunPillow_" .. (if s < 0 then "L" else "R"), size = Vector3.new(1.95, 0.36, 0.85), cf = originCF * CFrame.new(s * 1.28, 2.74, -9.45) * CFrame.Angles(math.rad(-22), 0, 0), color = C_CUSHION_SIDE, parent = model })
	end

	-- 3. MAIN-DECK ENCLOSED SMOKED-GLASS SALON CABIN + SLATTED TEAK LOUVER DOORS + FURNISHED INTERIOR!
	local salZ0, salZ1 = -8.0, 8.2
	local salMidZ = (salZ0 + salZ1) * 0.5
	local salLen = salZ1 - salZ0
	local salW = 9.35
	-- Furnished Main-Deck Salon Interior (indoor lounge sofa, teak table, lower auxiliary helm & warm ceiling strip!)
	makeBoatPart({ name = "SalonLowerHelm", size = Vector3.new(3.2, 1.8, 1.4), cf = originCF * CFrame.new(0, 3.05, -6.2), color = C_NAVY, parent = model })
	makeBoatPart({ name = "SalonIndoorSofa", size = Vector3.new(2.2, 1.1, 6.2), cf = originCF * CFrame.new(-3.0, 2.75, 1.4), color = C_CUSHION, parent = model })
	makeBoatPart({ name = "SalonIndoorTable", size = Vector3.new(1.8, 0.18, 4.4), cf = originCF * CFrame.new(-0.8, 3.35, 1.4), color = C_TEAK, parent = model })
	local salGlow = makeBoatPart({ name = "SalonCeilingGlow", size = Vector3.new(3.8, 0.14, 9.5), cf = originCF * CFrame.new(0, 5.98, salMidZ), color = C_WARM_GLOW, material = Enum.Material.Neon, castShadow = false, parent = model })
	registerBoatToggleGlow(salGlow, C_WARM_GLOW, Color3.fromRGB(72, 74, 78), 0)
	local salInteriorLight = Instance.new("PointLight")
	salInteriorLight.Name = "YachtSalonLight"
	salInteriorLight.Color = Color3.fromRGB(255, 236, 192)
	salInteriorLight.Range = 22
	salInteriorLight.Parent = salGlow
	registerBoatToggleLight(salInteriorLight, 1.15, 0, "Snap")

	-- Wrap-Around Smoked-Glass Panoramic Salon Windows (Raked Forward Windscreen + Port/Starboard + Aft Glass!)
	makeBoatPart({ name = "SalonWindscreenF", size = Vector3.new(salW - 0.3, 4.15, 0.18), cf = originCF * CFrame.new(0, 4.18, salZ0 - 0.45) * CFrame.Angles(math.rad(16), 0, 0), color = C_GLASS_DARK, material = Enum.Material.Glass, transparency = 0.28, castShadow = false, parent = model })
	makeBoatPart({ name = "SalonAftGlass", size = Vector3.new(salW - 0.5, 3.85, 0.18), cf = originCF * CFrame.new(0, 4.12, salZ1), color = C_GLASS_DARK, material = Enum.Material.Glass, transparency = 0.34, castShadow = false, parent = model })
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "SalonSideGlassF_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.18, 3.88, 6.8), cf = originCF * CFrame.new(s * (salW * 0.5), 4.12, -4.55), color = C_GLASS_DARK, material = Enum.Material.Glass, transparency = 0.28, castShadow = false, parent = model })
		makeBoatPart({ name = "SalonSideGlassA_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.18, 3.88, 5.4), cf = originCF * CFrame.new(s * (salW * 0.5), 4.12, 5.45), color = C_GLASS_DARK, material = Enum.Material.Glass, transparency = 0.28, castShadow = false, parent = model })
		-- Signature Slatted Teak Sliding Side Louver Door (Z = -1.1 .. +2.7 — iconic feature in all 6 views!)
		makeBoatPart({ name = "LouverFrameL", size = Vector3.new(0.24, 3.92, 0.20), cf = originCF * CFrame.new(s * (salW * 0.5 + 0.04), 4.12, -1.1), color = C_NAVY, parent = model })
		makeBoatPart({ name = "LouverFrameR", size = Vector3.new(0.24, 3.92, 0.20), cf = originCF * CFrame.new(s * (salW * 0.5 + 0.04), 4.12, 2.7), color = C_NAVY, parent = model })
		for slat = 0, 6 do
			makeBoatPart({
				name = "TeakLouverSlat_" .. (if s < 0 then "L" else "R") .. slat,
				size = Vector3.new(0.22, 0.24, 3.65),
				cf = originCF * CFrame.new(s * (salW * 0.5 + 0.06), 2.55 + slat * 0.50, 0.8),
				color = if slat % 2 == 0 then C_TEAK else C_TEAK_DARK,
				parent = model,
			})
		end
		-- Aft Flybridge Roof Support Pillars connecting Main Cockpit to Upper Flybridge Overhang!
		makeBoatPart({ name = "AftFlySupportPillar_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.42, 4.35, 0.55), cf = originCF * CFrame.new(s * 4.55, 4.18, 11.45) * CFrame.Angles(math.rad(-12), 0, 0), color = C_HULL_BRIGHT, parent = model })
	end

	-- 4. WALKABLE 2ND-STORY TEAK FLYBRIDGE DECK + UPPER HELM + DINING LOUNGE + 6-PANEL SOLAR HARDTOP!
	local flyY = 6.28
	local flyW, flyZ0, flyZ1 = 9.55, -7.2, 11.8
	local flyMidZ = (flyZ0 + flyZ1) * 0.5
	local flyLen = flyZ1 - flyZ0

	-- Solid Walkable 2nd-Story Flybridge Deck Floor & Aft Staircase Collider (welded to HullBase & scaled cleanly!)
	local flyCollider = makeBoatPart({
		name = "WalkableFlybridgeFloor",
		size = Vector3.new(flyW - 0.4, 0.42, flyLen - 0.4) * cSc,
		cf = originCF * CFrame.new(0, (flyY - 0.14) * cSc, flyMidZ * cSc),
		color = C_HULL_BRIGHT,
		transparency = 1,
		castShadow = false,
		parent = hullCollider.Parent :: Instance,
	})
	flyCollider.CanCollide = true
	flyCollider.CanQuery = true
	local fw = Instance.new("WeldConstraint")
	fw.Part0 = hullCollider
	fw.Part1 = flyCollider
	fw.Parent = flyCollider

	-- Walkable Aft Starboard Staircase climbing from Main Cockpit (Y=2.15, Z=12.4) up to Flybridge (Y=6.28, Z=8.4)!
	local stairBot = Vector3.new(3.55, 2.25, 12.6) * cSc
	local stairTop = Vector3.new(3.55, flyY, 8.6) * cSc
	local stairCol = makeBoatPart({
		name = "WalkableFlybridgeStairRamp",
		size = Vector3.new(1.85 * cSc, 0.30 * cSc, (stairTop - stairBot).Magnitude),
		cf = originCF * CFrame.lookAt((stairBot + stairTop) * 0.5, stairTop),
		color = C_TEAK,
		transparency = 1,
		castShadow = false,
		parent = hullCollider.Parent :: Instance,
	})
	stairCol.CanCollide = true
	stairCol.CanQuery = true
	local sw = Instance.new("WeldConstraint")
	sw.Part0 = hullCollider
	sw.Part1 = stairCol
	sw.Parent = stairCol
	for step = 0, 5 do
		local frac = step / 5
		makeBoatPart({ name = "FlyStairStep_" .. tostring(step + 1), size = Vector3.new(1.75, 0.18, 0.72), cf = originCF * CFrame.new(3.55, 2.65 + frac * (flyY - 2.65), 12.2 - frac * 3.6), color = C_TEAK, parent = model })
	end

	-- Visual White Overhang Fascia + Warm Teak Flybridge Decking + Navy/White Perimeter Bulwark & Stainless Rails
	makeBoatPart({ name = "FlybridgeFascia", size = Vector3.new(flyW + 0.35, 0.42, flyLen + 0.35), cf = originCF * CFrame.new(0, flyY - 0.14, flyMidZ), color = C_HULL_BRIGHT, parent = model })
	makeBoatPart({ name = "FlybridgeTeakDeck", size = Vector3.new(flyW - 0.32, 0.14, flyLen - 0.32), cf = originCF * CFrame.new(0, flyY + 0.10, flyMidZ), color = C_TEAK, parent = model })
	-- Navy & White Half-Bulwark + PH Golden Sun Bow Medallion + Stainless Guardrail around Flybridge
	makeBoatPart({ name = "FlyBulwarkFront", size = Vector3.new(flyW, 1.15, 0.24), cf = originCF * CFrame.new(0, flyY + 0.65, flyZ0), color = C_NAVY, parent = model })
	makeBoatPart({ name = "FlyBrowGoldSun", size = Vector3.new(0.14, 0.72, 0.72), cf = originCF * CFrame.new(0, flyY + 0.65, flyZ0 - 0.14) * CFrame.Angles(0, math.rad(90), 0), shape = Enum.PartType.Cylinder, color = C_PH_GOLD, parent = model })
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "FlyBrowGoldStar_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.28, 0.28, 0.14), cf = originCF * CFrame.new(s * 1.45, flyY + 0.65, flyZ0 - 0.14) * CFrame.Angles(0, 0, math.rad(45)), color = C_PH_GOLD, parent = model })
	end
	makeBoatPart({ name = "FlyBulwarkRear", size = Vector3.new(flyW - 2.4, 1.15, 0.24), cf = originCF * CFrame.new(-1.1, flyY + 0.65, flyZ1), color = C_NAVY, parent = model })
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "FlyBulwarkSide_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.24, 1.15, flyLen - 0.26), cf = originCF * CFrame.new(s * (flyW * 0.5), flyY + 0.65, flyMidZ), color = C_NAVY, parent = model })
		makeBoatPart({ name = "FlyRailTop_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.10, 0.10, flyLen), cf = originCF * CFrame.new(s * (flyW * 0.5), flyY + 1.95, flyMidZ), color = C_METAL, material = Enum.Material.Metal, parent = model })
		for rz = -6, 10, 4 do
			makeBoatPart({ name = "FlyRailStanchion", size = Vector3.new(0.10, 0.85, 0.10), cf = originCF * CFrame.new(s * (flyW * 0.5), flyY + 1.55, rz), color = C_METAL, material = Enum.Material.Metal, parent = model })
		end
	end

	-- UPPER FLYBRIDGE DRIVING HELM STATION (2 Captain/Co-Pilot Swivel Chairs: DriverSeat & PassengerSeat1!)
	local uHelmZ = -5.65
	makeBoatPart({ name = "FlyHelmConsole", size = Vector3.new(5.45, 1.65, 1.65), cf = originCF * CFrame.new(0, flyY + 0.92, uHelmZ), color = C_NAVY, parent = model })
	makeBoatPart({ name = "FlyHelmWindscreen", size = Vector3.new(5.55, 0.85, 0.14), cf = originCF * CFrame.new(0, flyY + 2.02, uHelmZ - 0.72) * CFrame.Angles(math.rad(28), 0, 0), color = C_GLASS_DARK, material = Enum.Material.Glass, transparency = 0.32, castShadow = false, parent = model })
	for sIdx, sx in ipairs({ -1.35, 1.35 }) do
		local scr = makeBoatPart({
			name = "FlySonarScreen_" .. tostring(sIdx),
			size = Vector3.new(1.15, 0.55, 0.10),
			cf = originCF * CFrame.new(sx, flyY + 1.78, uHelmZ + 0.25) * CFrame.Angles(math.rad(-26), 0, 0),
			color = if sIdx == 1 then C_SONAR else Color3.fromRGB(78, 232, 168),
			material = Enum.Material.Neon,
			castShadow = false,
			parent = model,
		})
		CollectionService:AddTag(scr, "NightLantern")
		scr:SetAttribute("DayColor", scr.Color)
		-- Captain & Co-Pilot Swivel Helm Chairs
		makeBoatPart({ name = "FlyChairPed_" .. tostring(sIdx), size = Vector3.new(0.32, 0.88, 0.32), cf = originCF * CFrame.new(sx, flyY + 0.52, uHelmZ + 2.25), color = C_METAL, material = Enum.Material.Metal, parent = model })
		makeBoatPart({ name = "FlyChairSeat_" .. tostring(sIdx), size = Vector3.new(1.65, 0.28, 1.55), cf = originCF * CFrame.new(sx, flyY + 1.05, uHelmZ + 2.25), color = C_CUSHION, parent = model })
		makeBoatPart({ name = "FlyChairBack_" .. tostring(sIdx), size = Vector3.new(1.58, 1.25, 0.26), cf = originCF * CFrame.new(sx, flyY + 1.72, uHelmZ + 2.95), color = C_CUSHION_SIDE, parent = model })
	end
	-- Captain Steering Wheel & Twin Chrome Yacht Throttles
	makeBoatPart({ name = "FlySteeringWheel", size = Vector3.new(0.16, 1.12, 1.12), cf = originCF * CFrame.new(-1.35, flyY + 1.62, uHelmZ + 1.02) * CFrame.Angles(math.rad(18), math.rad(90), 0), shape = Enum.PartType.Cylinder, color = C_METAL, material = Enum.Material.Metal, parent = model })
	for _, tx in ipairs({ -0.35, -0.15 }) do
		makeBoatPart({ name = "FlyThrottle", size = Vector3.new(0.10, 0.58, 0.10), cf = originCF * CFrame.new(tx, flyY + 1.92, uHelmZ + 0.58) * CFrame.Angles(math.rad(-20), 0, 0), color = C_METAL, material = Enum.Material.Metal, parent = model })
	end

	-- UPPER FLYBRIDGE OUTDOOR DINING LOUNGE (Facing Plush White Sofas + Teak Dining Table: PassengerSeat2..5!)
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "FlyDiningSofaBase_" .. (if s < 0 then "L" else "R"), size = Vector3.new(1.85, 0.85, 5.45), cf = originCF * CFrame.new(s * 3.15, flyY + 0.52, 6.25), color = C_HULL_BRIGHT, parent = model })
		makeBoatPart({ name = "FlyDiningSofaCush_" .. (if s < 0 then "L" else "R"), size = Vector3.new(1.92, 0.28, 5.52), cf = originCF * CFrame.new(s * 3.15, flyY + 1.04, 6.25), color = C_CUSHION, parent = model })
		makeBoatPart({ name = "FlyDiningSofaBack_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.28, 0.86, 5.45), cf = originCF * CFrame.new(s * 3.98, flyY + 1.52, 6.25), color = C_CUSHION_SIDE, parent = model })
	end
	makeBoatPart({ name = "FlyDiningTableLeg", size = Vector3.new(0.42, 1.55, 0.42), cf = originCF * CFrame.new(0, flyY + 0.88, 6.25), color = C_METAL, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "FlyDiningTableTop", size = Vector3.new(2.25, 0.18, 4.45), cf = originCF * CFrame.new(0, flyY + 1.72, 6.25), color = C_TEAK, parent = model })

	-- 5. CANTILEVERED HARDTOP WITH 6 PHOTOVOLTAIC SOLAR PANELS + RADOME + TRICOLOR STERN FLAG MAST!
	local hardY = 11.45
	local hardW, hardD, hardZ = 9.25, 13.8, -0.55
	-- 4 Sleek Angled White Hardtop Structural Struts (exact forward/aft sweep matching reference!)
	local strutPairs = {
		{ bot = Vector3.new(-4.35, flyY + 0.8, -6.4), top = Vector3.new(-4.15, hardY - 0.15, -4.8) },
		{ bot = Vector3.new( 4.35, flyY + 0.8, -6.4), top = Vector3.new( 4.15, hardY - 0.15, -4.8) },
		{ bot = Vector3.new(-4.35, flyY + 0.8,  2.4), top = Vector3.new(-4.15, hardY - 0.15,  5.0) },
		{ bot = Vector3.new( 4.35, flyY + 0.8,  2.4), top = Vector3.new( 4.15, hardY - 0.15,  5.0) },
	}
	for sIdx, st in ipairs(strutPairs) do
		makeBoatPart({
			name = "SolarRoofStrut_" .. tostring(sIdx),
			size = Vector3.new(0.36, 0.42, (st.top - st.bot).Magnitude),
			cf = originCF * CFrame.lookAt((st.bot + st.top) * 0.5, st.top),
			color = C_HULL_BRIGHT,
			parent = model,
		})
	end
	-- Sleek Overhanging White Hardtop Canopy
	makeBoatPart({ name = "SolarHardtopRoof", size = Vector3.new(hardW, 0.42, hardD), cf = originCF * CFrame.new(0, hardY, hardZ), color = C_HULL_BRIGHT, parent = model })
	-- 6 Gleaming Deep-Blue Photovoltaic Solar Panels (2 columns x 3 rows — exact top/isometric signature!)
	for col = 0, 1 do
		for row = 0, 2 do
			local px = (if col == 0 then -2.15 else 2.15)
			local pz = hardZ - 3.95 + row * 3.95
			makeBoatPart({ name = "SolarPanelFrame_" .. col .. "_" .. row, size = Vector3.new(3.85, 0.14, 3.55), cf = originCF * CFrame.new(px, hardY + 0.24, pz), color = C_SOLAR_FRAME, material = Enum.Material.Metal, parent = model })
			makeBoatPart({ name = "SolarPanelCell_" .. col .. "_" .. row, size = Vector3.new(3.55, 0.16, 3.25), cf = originCF * CFrame.new(px, hardY + 0.27, pz), color = C_SOLAR_CELL, material = Enum.Material.Glass, parent = model })
		end
	end
	-- White Radome Pedestal + Aft VHF Antenna Whip + Stern Flag Staff (RadarPivot & Tricolor SternFlagPivot attached via Motor6D!)
	makeBoatPart({ name = "YachtRadomeBase", size = Vector3.new(0.85, 1.45, 1.45), cf = originCF * CFrame.new(0, hardY + 0.58, hardZ + 5.65) * CFrame.Angles(0, 0, math.rad(90)), shape = Enum.PartType.Cylinder, color = C_HULL_BRIGHT, parent = model })
	makeBoatPart({ name = "YachtAntennaWhip", size = Vector3.new(0.10, 3.65, 0.10), cf = originCF * CFrame.new(2.85, hardY + 1.95, hardZ + 5.85) * CFrame.Angles(math.rad(-16), 0, 0), color = C_METAL, material = Enum.Material.Metal, parent = model })
	makeBoatPart({ name = "YachtSternFlagStaff", size = Vector3.new(0.14, 2.85, 0.14), cf = originCF * CFrame.new(-3.85, flyY + 2.25, flyZ1 + 0.35) * CFrame.Angles(math.rad(16), 0, 0), color = C_METAL, material = Enum.Material.Metal, parent = model })

	-- Toggleable Under-Hardtop Canopy LED + PointLight
	local canopyLed = makeBoatPart({
		name = "SolarCanopyLed",
		size = Vector3.new(3.6, 0.14, 0.65),
		cf = originCF * CFrame.new(0, hardY - 0.24, hardZ),
		color = Color3.fromRGB(244, 248, 255),
		material = Enum.Material.Neon,
		castShadow = false,
		parent = model,
	})
	registerBoatToggleGlow(canopyLed, Color3.fromRGB(244, 248, 255), Color3.fromRGB(72, 76, 84), 0)
	local yachtLight = Instance.new("PointLight")
	yachtLight.Name = "YachtCanopyLight"
	yachtLight.Color = Color3.fromRGB(238, 246, 255)
	yachtLight.Range = 28
	yachtLight.Parent = canopyLed
	registerBoatToggleLight(yachtLight, 1.35, 0, "Snap")

	-- Dual Sleek Bow Cool-White LED Headlights (snap-ON SpotLights + translucent beams!)
	for _, s in ipairs({ -1, 1 }) do
		local sideTag = if s < 0 then "L" else "R"
		local hlCF = originCF * CFrame.new(s * 1.48, 1.92, -13.65)
		makeBoatPart({ name = "YachtBowBezel_" .. sideTag, size = Vector3.new(0.88, 0.34, 0.34), cf = hlCF, color = C_METAL, material = Enum.Material.Metal, parent = model })
		local hlLens = makeBoatPart({
			name = "YachtBowLed_" .. sideTag,
			size = Vector3.new(0.74, 0.22, 0.12),
			cf = hlCF * CFrame.new(0, 0, -0.16),
			color = Color3.fromRGB(232, 248, 255),
			material = Enum.Material.Neon,
			castShadow = false,
			parent = model,
		})
		registerBoatToggleGlow(hlLens, Color3.fromRGB(232, 248, 255), Color3.fromRGB(64, 72, 82), 0)
		local hlSpot = Instance.new("SpotLight")
		hlSpot.Name = "YachtBowSpot_" .. sideTag
		hlSpot.Face = Enum.NormalId.Front
		hlSpot.Color = Color3.fromRGB(230, 248, 255)
		hlSpot.Range = 76
		hlSpot.Angle = 56
		hlSpot.Parent = hlLens
		registerBoatToggleLight(hlSpot, 2.75, 0, "Snap")
		addBoatHeadlightBeam(model, "YachtBow_" .. sideTag, hlLens.CFrame, 2.0, 1.3, 22.0, Color3.fromRGB(218, 246, 255), 0.86, 0.92)
	end

	-- Signature Luxury Underwater Aqua Hull Glow (shimmers cyan-turquoise in the dark ocean around stern & aft flanks!)
	local aquaColor = Color3.fromRGB(42, 236, 255)
	local aquaOff = Color3.fromRGB(22, 62, 74)
	local aquaMounts = {
		{ name = "UnderwaterAquaStern", size = Vector3.new(6.4, 0.18, 0.18), cf = originCF * CFrame.new(0, -0.22, Z_STERN + 0.22) },
		{ name = "UnderwaterAquaL", size = Vector3.new(0.18, 0.18, 8.2), cf = originCF * CFrame.new(-5.15, -0.22, 5.4) },
		{ name = "UnderwaterAquaR", size = Vector3.new(0.18, 0.18, 8.2), cf = originCF * CFrame.new(5.15, -0.22, 5.4) },
	}
	for _, am in ipairs(aquaMounts) do
		local strip = makeBoatPart({
			name = am.name,
			size = am.size,
			cf = am.cf,
			color = aquaColor,
			material = Enum.Material.Neon,
			castShadow = false,
			parent = model,
		})
		registerBoatToggleGlow(strip, aquaColor, aquaOff, 0)
		local aLight = Instance.new("PointLight")
		aLight.Name = am.name .. "_Light"
		aLight.Color = Color3.fromRGB(36, 228, 255)
		aLight.Range = 26
		aLight.Parent = strip
		registerBoatToggleLight(aLight, 1.85, 0, "Snap")
	end
end

-- Level 5 Flagship: 3-Masted Classic Grand Harbor Schooner (1:1 Reference Turnaround + Walk-In Wheelhouse & Salon Interiors!)
local function buildRoyalSchoonerVoxels(originCF: CFrame, _info: BoatsConfig.BoatInfo, model: Instance)
	local C_HULL_WHITE = Color3.fromRGB(220, 224, 232)
	local C_HULL_BRIGHT = Color3.fromRGB(234, 238, 244)
	local C_NAVY_KEEL = Color3.fromRGB(34, 62, 108)
	local C_TEAK = Color3.fromRGB(184, 126, 76)
	local C_TEAK_DARK = Color3.fromRGB(154, 98, 56)
	local C_MAHOGANY = Color3.fromRGB(132, 74, 38)
	local C_MAHOGANY_DARK = Color3.fromRGB(98, 52, 26)
	local C_MAST_WOOD = Color3.fromRGB(196, 146, 92)
	local C_SAIL_CREAM = Color3.fromRGB(232, 224, 206)
	local C_GLASS_DARK = Color3.fromRGB(34, 52, 72)
	local C_BRASS = Color3.fromRGB(186, 144, 72)
	local C_ANCHOR = Color3.fromRGB(48, 56, 68)
	local C_CUSHION = Color3.fromRGB(232, 224, 206)
	local C_LEATHER = Color3.fromRGB(116, 68, 42)
	local C_ROPE = Color3.fromRGB(214, 196, 162)
	local C_WARM_GLOW = Color3.fromRGB(255, 226, 164)
	local C_CHART_CYAN = Color3.fromRGB(76, 214, 238)

	-- 1. 12-STATION CURVED PEARL-WHITE HULL + DEEP-NAVY TWIN-SKEG KEEL + 12 BRASS PORTHOLES!
	local stations = {
		{ z = -18.2, hw = 0.42, sheer = 1.25 },
		{ z = -15.8, hw = 2.65, sheer = 0.92 },
		{ z = -13.0, hw = 4.65, sheer = 0.62 },
		{ z = -9.6,  hw = 5.95, sheer = 0.36 },
		{ z = -5.8,  hw = 6.55, sheer = 0.16 },
		{ z = -1.8,  hw = 6.72, sheer = 0.04 },
		{ z =  2.2,  hw = 6.72, sheer = 0.00 },
		{ z =  6.2,  hw = 6.58, sheer = 0.06 },
		{ z = 10.0,  hw = 6.22, sheer = 0.18 },
		{ z = 13.4,  hw = 5.58, sheer = 0.34 },
		{ z = 15.8,  hw = 4.78, sheer = 0.48 },
		{ z = 17.0,  hw = 4.10, sheer = 0.56 },
	}

	local deckY = 2.05
	for i = 1, #stations - 1 do
		local a = stations[i]
		local b = stations[i + 1]
		local segLen = math.abs(b.z - a.z) + 0.16
		local midZ = (a.z + b.z) * 0.5
		local minHw = math.min(a.hw, b.hw)
		local avgHw = (a.hw + b.hw) * 0.5
		local sheerMid = (a.sheer + b.sheer) * 0.5
		local innerDeckW = math.max(0.45, minHw * 2.0 - 0.30)
		local innerKeelW = math.max(0.38, minHw * 2.0 - 0.50)

		-- Watertight Tapered Deep Royal-Navy Under-Hull Core (zero corner poke-out AND zero gaps!)
		addTaperedDeckSegment(
			"SchoonerKeel_" .. tostring(i),
			originCF,
			a.z,
			b.z,
			math.max(0, a.hw - 0.22),
			math.max(0, b.hw - 0.22),
			-0.36,
			0.96,
			C_NAVY_KEEL,
			model
		)
		-- Flush Twin-Skeg Keel Runners seated solidly into the navy hull bottom (zero floating bars!)
		if minHw >= 2.8 and midZ >= -11.5 and midZ <= 15.8 then
			for _, s in ipairs({ -1, 1 }) do
				makeBoatPart({
					name = "TwinSkeg_" .. tostring(i) .. "_" .. (if s < 0 then "L" else "R"),
					size = Vector3.new(1.25, 0.48, segLen),
					cf = originCF * CFrame.new(s * math.min(2.05, minHw * 0.40), -0.88, midZ),
					color = C_NAVY_KEEL,
					parent = model,
				})
			end
		end

		-- Watertight Tapered Planked Teak Main Deck (exact flush trapezoids sealing every bow & stern curve!)
		local deckCol = if i % 2 == 0 then C_TEAK else C_TEAK_DARK
		addTaperedDeckSegment(
			"SchoonerDeck_" .. tostring(i),
			originCF,
			a.z,
			b.z,
			math.max(0, a.hw - 0.08),
			math.max(0, b.hw - 0.08),
			deckY,
			0.34,
			deckCol,
			model
		)

		-- Seamless 2-Tier Curved Hull Flanks + Gold Waterline Pinstripe + Continuous Teak Gunwale & Mahogany Handrail!
		-- Uses exact station-to-station CFrame.lookAt(mid, ptB) so planks follow BOTH curved beam AND sheer rise with zero jagged fins!
		local function segmentCF(pA: Vector3, pB: Vector3, rollRad: number?): (CFrame, number)
			local delta = pB - pA
			local len = math.max(0.15, delta.Magnitude)
			local mid = (pA + pB) * 0.5
			local cf = originCF * CFrame.lookAt(mid, pB)
			if rollRad and rollRad ~= 0 then
				cf = cf * CFrame.Angles(0, 0, rollRad)
			end
			return cf, len
		end

		for _, side in ipairs({ -1, 1 }) do
			-- 1. Lower Royal-Navy waterline flank strake sealing the hull bottom cleanly into the keel
			local navyA = Vector3.new(side * (a.hw - 0.16), -0.30, a.z)
			local navyB = Vector3.new(side * (b.hw - 0.16), -0.30, b.z)
			local cfNavy, lenNavy = segmentCF(navyA, navyB, side * math.rad(12))
			makeBoatPart({
				name = "SchoonerNavyFlank_" .. tostring(i) .. "_" .. (if side < 0 then "L" else "R"),
				size = Vector3.new(0.54, 1.14, lenNavy + 0.18),
				cf = cfNavy,
				color = C_NAVY_KEEL,
				parent = model,
			})

			-- 2. Upper Pearl-White curved hull flank smoothly rising with bow/stern sheer
			local hullA = Vector3.new(side * a.hw, 1.24 + a.sheer * 0.30, a.z)
			local hullB = Vector3.new(side * b.hw, 1.24 + b.sheer * 0.30, b.z)
			local cfSide, lenSide = segmentCF(hullA, hullB, side * math.rad(-4))
			makeBoatPart({
				name = "SchoonerHull_" .. tostring(i) .. "_" .. (if side < 0 then "L" else "R"),
				size = Vector3.new(0.48, 2.34 + sheerMid * 0.56, lenSide + 0.18),
				cf = cfSide,
				color = C_HULL_WHITE,
				parent = model,
			})

			-- 3. Crisp Harbor-Brass waterline pinstripe along the navy-to-white hull seam!
			local trimA = Vector3.new(side * (a.hw + 0.05), 0.24, a.z)
			local trimB = Vector3.new(side * (b.hw + 0.05), 0.24, b.z)
			local cfTrim, lenTrim = segmentCF(trimA, trimB, 0)
			makeBoatPart({
				name = "SchoonerGoldTrim_" .. tostring(i) .. "_" .. (if side < 0 then "L" else "R"),
				size = Vector3.new(0.14, 0.16, lenTrim + 0.12),
				cf = cfTrim,
				color = C_BRASS,
				material = Enum.Material.Metal,
				parent = model,
			})

			-- 4. Continuous Teak Gunwale cap rail seamlessly hugging the top of the curved hull!
			local gunA = Vector3.new(side * (a.hw + 0.06), 2.38 + a.sheer * 0.56, a.z)
			local gunB = Vector3.new(side * (b.hw + 0.06), 2.38 + b.sheer * 0.56, b.z)
			local cfGun, lenGun = segmentCF(gunA, gunB, 0)
			makeBoatPart({
				name = "SchoonerGunwale_" .. tostring(i) .. "_" .. (if side < 0 then "L" else "R"),
				size = Vector3.new(0.56, 0.24, lenGun + 0.18),
				cf = cfGun,
				color = C_TEAK_DARK,
				parent = model,
			})

			-- 5. Continuous Mahogany Top Handrail smoothly following the curved gunwale sheer!
			local railA = Vector3.new(side * (a.hw + 0.02), 3.38 + a.sheer * 0.55, a.z)
			local railB = Vector3.new(side * (b.hw + 0.02), 3.38 + b.sheer * 0.55, b.z)
			local cfRail, lenRail = segmentCF(railA, railB, 0)
			makeBoatPart({
				name = "SchoonerTopRail_" .. tostring(i) .. "_" .. (if side < 0 then "L" else "R"),
				size = Vector3.new(0.22, 0.16, lenRail + 0.14),
				cf = cfRail,
				color = C_MAHOGANY,
				parent = model,
			})

			if i % 2 == 1 then
				makeBoatPart({
					name = "SchoonerStanchion_" .. tostring(i) .. "_" .. (if side < 0 then "L" else "R"),
					size = Vector3.new(0.14, 1.05, 0.14),
					cf = originCF * CFrame.new(side * (avgHw + 0.02), 2.86 + sheerMid * 0.55, midZ),
					color = C_HULL_BRIGHT,
					parent = model,
				})
			end
		end
	end

	-- Solid Raked Bow Stem Post (closes the sharp bow nose cleanly with zero V-gap!)
	makeBoatPart({ name = "SchoonerBowStemNavy", size = Vector3.new(0.76, 1.18, 0.92), cf = originCF * CFrame.new(0, -0.32, -18.08) * CFrame.Angles(math.rad(-14), 0, 0), color = C_NAVY_KEEL, parent = model })
	makeBoatPart({ name = "SchoonerBowStem", size = Vector3.new(0.84, 3.05, 0.96), cf = originCF * CFrame.new(0, 1.65, -18.22) * CFrame.Angles(math.rad(-14), 0, 0), color = C_HULL_WHITE, parent = model })

	-- Curved 2-Tier Stern Transom (Matching Lower Royal-Navy Boot + Upper Pearl-White Transom) & Quarterdeck Stern Rail
	makeBoatPart({ name = "SchoonerTransomNavy", size = Vector3.new(8.05, 1.12, 0.52), cf = originCF * CFrame.new(0, -0.32, 17.05), color = C_NAVY_KEEL, parent = model })
	makeBoatPart({ name = "SchoonerTransom", size = Vector3.new(8.35, 2.52, 0.50), cf = originCF * CFrame.new(0, 1.44, 17.05), color = C_HULL_WHITE, parent = model })
	makeBoatPart({ name = "SchoonerSternRail", size = Vector3.new(8.25, 0.18, 0.22), cf = originCF * CFrame.new(0, 3.68, 17.02), color = C_MAHOGANY, parent = model })
	for _, x in ipairs({ -3.6, -1.2, 1.2, 3.6 }) do
		makeBoatPart({ name = "SchoonerSternPost", size = Vector3.new(0.14, 1.05, 0.14), cf = originCF * CFrame.new(x, 3.18, 17.02), color = C_HULL_BRIGHT, parent = model })
	end

	-- 12 Brass Round Hull Portholes (6 per flank — interpolated & angled flush along the curved white hull!)
	local function sampleStationAtZ(zVal: number): (number, number)
		for k = 1, #stations - 1 do
			local sa = stations[k]
			local sb = stations[k + 1]
			if zVal >= sa.z and zVal <= sb.z then
				local t = (zVal - sa.z) / math.max(0.001, sb.z - sa.z)
				local hwInterp = sa.hw + (sb.hw - sa.hw) * t
				local slopeYaw = math.atan2(sb.hw - sa.hw, sb.z - sa.z)
				return hwInterp, slopeYaw
			end
		end
		return 6.68, 0
	end
	local portZ = { -10.8, -6.2, -1.6, 3.0, 7.6, 12.2 }
	for pIdx, pz in ipairs(portZ) do
		local hw, slopeYaw = sampleStationAtZ(pz)
		for _, s in ipairs({ -1, 1 }) do
			local portCF = originCF * CFrame.new(s * (hw + 0.16), 1.38, pz) * CFrame.Angles(0, s * slopeYaw, 0)
			makeBoatPart({
				name = "SchoonerPortholeRing_" .. tostring(pIdx) .. "_" .. (if s < 0 then "L" else "R"),
				size = Vector3.new(0.24, 0.92, 0.92),
				cf = portCF,
				shape = Enum.PartType.Cylinder,
				color = C_BRASS,
				material = Enum.Material.Metal,
				parent = model,
			})
			makeBoatPart({
				name = "SchoonerPortholeGlass_" .. tostring(pIdx) .. "_" .. (if s < 0 then "L" else "R"),
				size = Vector3.new(0.28, 0.62, 0.62),
				cf = portCF,
				shape = Enum.PartType.Cylinder,
				color = C_GLASS_DARK,
				material = Enum.Material.Glass,
				parent = model,
			})
		end
	end

	-- Protruding Varnished Wooden Bowsprit + Dolphin-Striker Stay + Twin Bow Anchors + Forward Deck Skylight!
	makeBoatPart({ name = "SchoonerBowsprit", size = Vector3.new(0.46, 0.46, 8.2), cf = originCF * CFrame.new(0, 3.62, -20.2) * CFrame.Angles(math.rad(11), 0, 0), color = C_MAST_WOOD, parent = model })
	makeBoatPart({ name = "SchoonerBowStay", size = Vector3.new(0.12, 0.12, 7.6), cf = originCF * CFrame.lookAt(Vector3.new(0, 2.35, -20.4), Vector3.new(0, 4.32, -24.0)), color = C_ANCHOR, material = Enum.Material.Metal, parent = model })
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "BowAnchorShank_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.18, 1.35, 0.18), cf = originCF * CFrame.new(s * 4.35, 1.85, -13.6) * CFrame.Angles(math.rad(28), 0, s * math.rad(16)), color = C_ANCHOR, material = Enum.Material.Metal, parent = model })
		makeBoatPart({ name = "BowAnchorFluke_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.18, 0.34, 1.15), cf = originCF * CFrame.new(s * 4.45, 1.32, -13.3) * CFrame.Angles(math.rad(28), 0, s * math.rad(16)), color = C_ANCHOR, material = Enum.Material.Metal, parent = model })
	end
	-- Forward Gridded Deck Skylight Hatch (Z = -13.2)
	makeBoatPart({ name = "ForeDeckSkylightFrame", size = Vector3.new(2.45, 0.36, 2.85), cf = originCF * CFrame.new(0, deckY + 0.32, -13.2), color = C_HULL_BRIGHT, parent = model })
	makeBoatPart({ name = "ForeDeckSkylightGlass", size = Vector3.new(2.05, 0.40, 2.45), cf = originCF * CFrame.new(0, deckY + 0.34, -13.2), color = C_GLASS_DARK, material = Enum.Material.Glass, parent = model })

	-- 2. FORWARD WALK-IN GRAND SALON DECKHOUSE (Z = -9.4 .. +1.4, Open Aft Doorway + Furnished Lounge Interior!)
	local salZ0, salZ1 = -9.4, 1.4
	local salMidZ = (salZ0 + salZ1) * 0.5
	local salLen = salZ1 - salZ0
	local salW = 6.95
	local salRoofY = 5.42

	-- Hollowed 4-Wall Mahogany Salon with Panoramic Windows & Open Aft Walk-In Doorway (center gap 2.7 studs!)
	makeBoatPart({ name = "SalonFrontWall", size = Vector3.new(salW, 3.15, 0.32), cf = originCF * CFrame.new(0, 3.78, salZ0), color = C_MAHOGANY, parent = model })
	makeBoatPart({ name = "SalonFrontGlass", size = Vector3.new(salW - 1.1, 1.48, 0.36), cf = originCF * CFrame.new(0, 4.18, salZ0), color = C_GLASS_DARK, material = Enum.Material.Glass, transparency = 0.32, castShadow = false, parent = model })
	for _, s in ipairs({ -1, 1 }) do
		-- Lower mahogany wainscoting + upper window frame + 6 dark glass salon panes per side
		makeBoatPart({ name = "SalonSideLower_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.28, 1.32, salLen), cf = originCF * CFrame.new(s * (salW * 0.5), 2.86, salMidZ), color = C_MAHOGANY, parent = model })
		makeBoatPart({ name = "SalonSideGlass_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.18, 1.42, salLen - 0.6), cf = originCF * CFrame.new(s * (salW * 0.5), 4.18, salMidZ), color = C_GLASS_DARK, material = Enum.Material.Glass, transparency = 0.34, castShadow = false, parent = model })
		makeBoatPart({ name = "SalonSideHeader_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.32, 0.42, salLen + 0.1), cf = originCF * CFrame.new(s * (salW * 0.5), 5.08, salMidZ), color = C_MAHOGANY_DARK, parent = model })
		for wIdx = 0, 5 do
			makeBoatPart({
				name = "SalonMullion_" .. (if s < 0 then "L" else "R") .. wIdx,
				size = Vector3.new(0.26, 1.52, 0.22),
				cf = originCF * CFrame.new(s * (salW * 0.5 + 0.02), 4.18, salZ0 + 0.8 + wIdx * 1.84),
				color = C_MAHOGANY,
				parent = model,
			})
		end
		-- Aft bulkhead pillars flanking the open walk-in Salon doorway!
		makeBoatPart({ name = "SalonRearWall_" .. (if s < 0 then "L" else "R"), size = Vector3.new(2.12, 3.15, 0.32), cf = originCF * CFrame.new(s * 2.42, 3.78, salZ1), color = C_MAHOGANY, parent = model })
	end
	makeBoatPart({ name = "SalonDoorHeader", size = Vector3.new(2.75, 0.52, 0.34), cf = originCF * CFrame.new(0, 5.10, salZ1), color = C_MAHOGANY_DARK, parent = model })
	-- White-Crowned Salon Roof + 3 Raised Teak Skylights (exact top-down signature!)
	makeBoatPart({ name = "SalonRoof", size = Vector3.new(salW + 0.35, 0.34, salLen + 0.35), cf = originCF * CFrame.new(0, salRoofY, salMidZ), color = C_HULL_BRIGHT, parent = model })
	for sk = -1, 1 do
		makeBoatPart({ name = "SalonSkylight_" .. tostring(sk + 2), size = Vector3.new(1.55, 0.28, 1.85), cf = originCF * CFrame.new(0, salRoofY + 0.26, salMidZ + sk * 3.15), color = C_MAHOGANY, parent = model })
	end
	-- Furnished Walk-In Salon Interior: Mahogany Dining Table, Twin Cream Banquette Sofas & Brass Bookshelf!
	makeBoatPart({ name = "SalonDiningTableLeg", size = Vector3.new(0.42, 1.38, 0.42), cf = originCF * CFrame.new(0, deckY + 0.82, salMidZ), color = C_MAHOGANY_DARK, parent = model })
	makeBoatPart({ name = "SalonDiningTableTop", size = Vector3.new(2.05, 0.18, 5.85), cf = originCF * CFrame.new(0, deckY + 1.56, salMidZ), color = C_MAHOGANY, parent = model })
	makeBoatPart({ name = "SalonBookshelf", size = Vector3.new(3.85, 2.05, 0.65), cf = originCF * CFrame.new(0, deckY + 1.18, salZ0 + 0.55), color = C_MAHOGANY_DARK, parent = model })
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "SalonBanquetteBase_" .. (if s < 0 then "L" else "R"), size = Vector3.new(1.38, 0.72, 6.2), cf = originCF * CFrame.new(s * 2.48, deckY + 0.52, salMidZ), color = C_MAHOGANY_DARK, parent = model })
		makeBoatPart({ name = "SalonBanquetteCush_" .. (if s < 0 then "L" else "R"), size = Vector3.new(1.32, 0.28, 6.1), cf = originCF * CFrame.new(s * 2.48, deckY + 1.00, salMidZ), color = C_CUSHION, parent = model })
	end
	local salGlow = makeBoatPart({ name = "SalonInteriorGlow", size = Vector3.new(1.4, 0.14, 4.8), cf = originCF * CFrame.new(0, salRoofY - 0.22, salMidZ), color = C_WARM_GLOW, material = Enum.Material.Neon, castShadow = false, parent = model })
	registerBoatToggleGlow(salGlow, C_WARM_GLOW, Color3.fromRGB(72, 62, 48), 0.06)
	local salLight = Instance.new("PointLight")
	salLight.Name = "SchoonerSalonLight"
	salLight.Color = Color3.fromRGB(255, 220, 142)
	salLight.Range = 24
	salLight.Parent = salGlow
	registerBoatToggleLight(salLight, 1.35, 0.08, "Warm")

	-- 3. AFT WALK-IN CAPTAIN'S DRIVING WHEELHOUSE (Z = +4.4 .. +11.4, Open Forward Doorway + Classic Helm Interior!)
	local whZ0, whZ1 = 4.4, 11.4
	local whMidZ = (whZ0 + whZ1) * 0.5
	local whLen = whZ1 - whZ0
	local whW = 6.55
	local whRoofY = 5.36

	makeBoatPart({ name = "WheelhouseAftWall", size = Vector3.new(whW, 3.08, 0.32), cf = originCF * CFrame.new(0, 3.74, whZ1), color = C_MAHOGANY, parent = model })
	makeBoatPart({ name = "WheelhouseAftGlass", size = Vector3.new(whW - 1.2, 1.38, 0.36), cf = originCF * CFrame.new(0, 4.14, whZ1), color = C_GLASS_DARK, material = Enum.Material.Glass, transparency = 0.32, castShadow = false, parent = model })
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "WheelhouseSideLower_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.28, 1.32, whLen), cf = originCF * CFrame.new(s * (whW * 0.5), 2.86, whMidZ), color = C_MAHOGANY, parent = model })
		makeBoatPart({ name = "WheelhouseSideGlass_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.18, 1.38, whLen - 0.6), cf = originCF * CFrame.new(s * (whW * 0.5), 4.14, whMidZ), color = C_GLASS_DARK, material = Enum.Material.Glass, transparency = 0.34, castShadow = false, parent = model })
		makeBoatPart({ name = "WheelhouseSideHeader_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.32, 0.40, whLen + 0.1), cf = originCF * CFrame.new(s * (whW * 0.5), 5.02, whMidZ), color = C_MAHOGANY_DARK, parent = model })
		for wIdx = 0, 3 do
			makeBoatPart({
				name = "WheelhouseMullion_" .. (if s < 0 then "L" else "R") .. wIdx,
				size = Vector3.new(0.26, 1.48, 0.22),
				cf = originCF * CFrame.new(s * (whW * 0.5 + 0.02), 4.14, whZ0 + 0.75 + wIdx * 1.82),
				color = C_MAHOGANY,
				parent = model,
			})
		end
		-- Forward bulkhead pillars flanking the open walk-in Wheelhouse doorway (facing mid-deck!)
		makeBoatPart({ name = "WheelhouseFrontWall_" .. (if s < 0 then "L" else "R"), size = Vector3.new(1.92, 3.08, 0.32), cf = originCF * CFrame.new(s * 2.32, 3.74, whZ0), color = C_MAHOGANY, parent = model })
	end
	makeBoatPart({ name = "WheelhouseDoorHeader", size = Vector3.new(2.75, 0.50, 0.34), cf = originCF * CFrame.new(0, 5.04, whZ0), color = C_MAHOGANY_DARK, parent = model })
	makeBoatPart({ name = "WheelhouseRoof", size = Vector3.new(whW + 0.35, 0.34, whLen + 0.35), cf = originCF * CFrame.new(0, whRoofY, whMidZ), color = C_HULL_BRIGHT, parent = model })
	for sk = 0, 1 do
		makeBoatPart({ name = "WheelhouseSkylight_" .. tostring(sk + 1), size = Vector3.new(1.45, 0.26, 1.75), cf = originCF * CFrame.new(0, whRoofY + 0.25, whMidZ - 1.45 + sk * 2.9), color = C_MAHOGANY, parent = model })
	end

	-- WALK-IN CAPTAIN'S DRIVING HELM INTERIOR (Spoked Ship's Wheel, Brass Compass, Twin Throttles, Chart Table & Captain Chair!)
	makeBoatPart({ name = "SchoonerHelmConsole", size = Vector3.new(4.25, 1.55, 1.15), cf = originCF * CFrame.new(0, deckY + 0.92, whZ0 + 1.55), color = C_MAHOGANY_DARK, parent = model })
	-- Classic Wooden Spoked Ship's Helm Wheel (right in front of Captain's DriverSeat!)
	local wheelCF = originCF * CFrame.new(-1.15, deckY + 1.72, whZ0 + 2.25) * CFrame.Angles(math.rad(-16), 0, 0)
	makeBoatPart({ name = "SchoonerHelmWheel", size = Vector3.new(1.42, 1.42, 0.14), cf = wheelCF, color = C_MAHOGANY, parent = model })
	makeBoatPart({ name = "SchoonerHelmHub", size = Vector3.new(0.36, 0.36, 0.26), cf = wheelCF, color = C_BRASS, material = Enum.Material.Metal, parent = model })
	for sp = 0, 3 do
		makeBoatPart({ name = "SchoonerHelmSpoke_" .. tostring(sp), size = Vector3.new(0.10, 1.66, 0.10), cf = wheelCF * CFrame.Angles(0, 0, math.rad(sp * 45)), color = C_MAST_WOOD, parent = model })
	end
	makeBoatPart({ name = "SchoonerCompass", size = Vector3.new(0.55, 0.62, 0.55), cf = originCF * CFrame.new(-1.15, deckY + 1.92, whZ0 + 1.52), shape = Enum.PartType.Cylinder, color = C_BRASS, material = Enum.Material.Metal, parent = model })
	for _, tx in ipairs({ -0.32, -0.04 }) do
		makeBoatPart({ name = "SchoonerThrottle", size = Vector3.new(0.10, 0.55, 0.10), cf = originCF * CFrame.new(tx, deckY + 1.88, whZ0 + 1.62) * CFrame.Angles(math.rad(18), 0, 0), color = C_BRASS, material = Enum.Material.Metal, parent = model })
	end
	makeBoatPart({ name = "SchoonerChartMap", size = Vector3.new(1.65, 0.12, 0.85), cf = originCF * CFrame.new(1.15, deckY + 1.72, whZ0 + 1.52) * CFrame.Angles(math.rad(-14), 0, 0), color = C_CHART_CYAN, material = Enum.Material.Neon, castShadow = false, parent = model })
	-- Twin Leather Captain & Navigator Swivel Chairs inside Wheelhouse (hosting DriverSeat & PassengerSeat1!)
	for _, s in ipairs({ -1, 1 }) do
		local cx = s * 1.15
		makeBoatPart({ name = "CaptainSeatPost_" .. (if s < 0 then "L" else "R"), size = Vector3.new(0.32, 0.92, 0.32), cf = originCF * CFrame.new(cx, deckY + 0.58, whZ0 + 3.18), color = C_BRASS, material = Enum.Material.Metal, parent = model })
		makeBoatPart({ name = "CaptainSeatBase_" .. (if s < 0 then "L" else "R"), size = Vector3.new(1.38, 0.28, 1.32), cf = originCF * CFrame.new(cx, deckY + 1.08, whZ0 + 3.18), color = C_LEATHER, parent = model })
		makeBoatPart({ name = "CaptainSeatBack_" .. (if s < 0 then "L" else "R"), size = Vector3.new(1.38, 1.18, 0.26), cf = originCF * CFrame.new(cx, deckY + 1.72, whZ0 + 3.74), color = C_LEATHER, parent = model })
	end
	makeBoatPart({ name = "WheelhouseChartDesk", size = Vector3.new(3.85, 1.48, 0.95), cf = originCF * CFrame.new(0, deckY + 0.88, whZ1 - 0.72), color = C_MAHOGANY, parent = model })
	local whGlow = makeBoatPart({ name = "WheelhouseInteriorGlow", size = Vector3.new(1.6, 0.14, 2.8), cf = originCF * CFrame.new(0, whRoofY - 0.22, whMidZ), color = C_WARM_GLOW, material = Enum.Material.Neon, castShadow = false, parent = model })
	registerBoatToggleGlow(whGlow, C_WARM_GLOW, Color3.fromRGB(72, 62, 48), 0.06)
	local whLight = Instance.new("PointLight")
	whLight.Name = "SchoonerWheelhouseLight"
	whLight.Color = Color3.fromRGB(255, 222, 148)
	whLight.Range = 24
	whLight.Parent = whGlow
	registerBoatToggleLight(whLight, 1.35, 0.08, "Warm")

	-- Classic Golden-Age Tall-Ship Brass Lantern Suite (Bow Bowsprit Lamp + Twin Quarterdeck Stern Lanterns + Foremast Beacon!)
	local function addSchoonerBrassLantern(lName: string, pos: Vector3, lightRange: number, lightBright: number, addBowSpot: boolean?)
		local lBaseCF = originCF * CFrame.new(pos)
		makeBoatPart({ name = lName .. "_Base", size = Vector3.new(0.62, 0.16, 0.62), cf = lBaseCF * CFrame.new(0, -0.40, 0), color = C_BRASS, material = Enum.Material.Metal, parent = model })
		local glass = makeBoatPart({
			name = lName .. "_Glow",
			size = Vector3.new(0.46, 0.68, 0.46),
			cf = lBaseCF,
			color = Color3.fromRGB(255, 224, 132),
			material = Enum.Material.Neon,
			castShadow = false,
			parent = model,
		})
		registerBoatToggleGlow(glass, Color3.fromRGB(255, 224, 132), Color3.fromRGB(76, 66, 48), 0.08)
		makeBoatPart({ name = lName .. "_Cap", size = Vector3.new(0.68, 0.18, 0.68), cf = lBaseCF * CFrame.new(0, 0.42, 0), color = C_BRASS, material = Enum.Material.Metal, parent = model })
		makeBoatPart({ name = lName .. "_Finial", size = Vector3.new(0.24, 0.24, 0.24), cf = lBaseCF * CFrame.new(0, 0.62, 0), color = C_BRASS, material = Enum.Material.Metal, parent = model })
		local pl = Instance.new("PointLight")
		pl.Name = lName .. "_PointLight"
		pl.Color = Color3.fromRGB(255, 214, 126)
		pl.Range = lightRange
		pl.Parent = glass
		registerBoatToggleLight(pl, lightBright, 0.09, "Warm")
		if addBowSpot then
			local sp = Instance.new("SpotLight")
			sp.Name = lName .. "_BowSpot"
			sp.Face = Enum.NormalId.Front
			sp.Color = Color3.fromRGB(255, 224, 148)
			sp.Range = 64
			sp.Angle = 54
			sp.Parent = glass
			registerBoatToggleLight(sp, 2.45, 0.06, "Warm")
			addBoatHeadlightBeam(model, "SchoonerBowLamp", glass.CFrame, 2.6, 1.5, 20.0, Color3.fromRGB(255, 226, 154), 0.87, 0.92)
		end
	end
	addSchoonerBrassLantern("SchoonerBowLantern", Vector3.new(0, 4.18, -18.55), 22, 1.35, true)
	addSchoonerBrassLantern("SchoonerSternLanternL", Vector3.new(-3.6, 4.18, 17.02), 22, 1.25, false)
	addSchoonerBrassLantern("SchoonerSternLanternR", Vector3.new(3.6, 4.18, 17.02), 22, 1.25, false)
	addSchoonerBrassLantern("SchoonerForemastLantern", Vector3.new(0, deckY + 26.8 * 0.66 + 0.52, -10.55), 30, 1.45, false)

	-- Open Mid-Deck & Aft Quarterdeck Benches (hosting PassengerSeat4..7!)
	for _, s in ipairs({ -1, 1 }) do
		makeBoatPart({ name = "MidDeckBench_" .. (if s < 0 then "L" else "R"), size = Vector3.new(1.45, 0.85, 2.15), cf = originCF * CFrame.new(s * 4.25, deckY + 0.56, 2.95), color = C_CUSHION, parent = model })
		makeBoatPart({ name = "QuarterdeckBench_" .. (if s < 0 then "L" else "R"), size = Vector3.new(2.25, 0.92, 1.85), cf = originCF * CFrame.new(s * 2.15, deckY + 0.60, 14.35), color = C_CUSHION, parent = model })
	end

	-- 4. THREE TALL VARNISHED WOODEN MASTS + RIGGING + SWEEPING BOW JIB + STERN JACKSTAFF!
	local masts = {
		{ name = "Foremast",   z = -10.2, h = 26.8, baseR = 0.52 },
		{ name = "Mainmast",   z =   1.9, h = 24.4, baseR = 0.48 },
		{ name = "Mizzenmast", z =  11.9, h = 19.6, baseR = 0.42 },
	}
	for mIdx, ms in ipairs(masts) do
		local mBotY = deckY + 0.1
		local mTopY = mBotY + ms.h
		makeBoatPart({
			name = ms.name,
			size = Vector3.new(ms.baseR, ms.h, ms.baseR),
			cf = originCF * CFrame.new(0, mBotY + ms.h * 0.5, ms.z),
			color = C_MAST_WOOD,
			parent = model,
		})
		-- Twin Wooden Crosstrees / Spreaders + Brass Masthead Finial
		makeBoatPart({ name = ms.name .. "_Spreader", size = Vector3.new(3.8 - mIdx * 0.45, 0.18, 0.22), cf = originCF * CFrame.new(0, mBotY + ms.h * 0.66, ms.z), color = C_MAST_WOOD, parent = model })
		makeBoatPart({ name = ms.name .. "_Finial", size = Vector3.new(0.36, 0.55, 0.36), cf = originCF * CFrame.new(0, mTopY + 0.25, ms.z), color = C_BRASS, material = Enum.Material.Metal, parent = model })
		-- Port & Starboard Rigging Shrouds anchoring masthead to gunwales
		for _, s in ipairs({ -1, 1 }) do
			local pBot = Vector3.new(s * 5.65, deckY + 1.1, ms.z + 0.45)
			local pTop = Vector3.new(s * 0.25, mTopY - 1.2, ms.z)
			makeBoatPart({
				name = ms.name .. "_Shroud_" .. (if s < 0 then "L" else "R"),
				size = Vector3.new(0.08, 0.08, (pTop - pBot).Magnitude),
				cf = originCF * CFrame.lookAt((pBot + pTop) * 0.5, pTop),
				color = C_ROPE,
				parent = model,
			})
		end
	end

	-- Top Stays connecting Foremast <-> Mainmast <-> Mizzenmast + Forestay to Bowsprit
	local stays = {
		{ a = Vector3.new(0, 4.35, -23.8), b = Vector3.new(0, deckY + 26.2, -10.2) },
		{ a = Vector3.new(0, deckY + 26.4, -10.2), b = Vector3.new(0, deckY + 24.0, 1.9) },
		{ a = Vector3.new(0, deckY + 24.0, 1.9), b = Vector3.new(0, deckY + 19.2, 11.9) },
	}
	for sIdx, st in ipairs(stays) do
		makeBoatPart({
			name = "SchoonerStay_" .. tostring(sIdx),
			size = Vector3.new(0.09, 0.09, (st.b - st.a).Magnitude),
			cf = originCF * CFrame.lookAt((st.a + st.b) * 0.5, st.b),
			color = C_ROPE,
			parent = model,
		})
	end

	-- Crisp Triangular Sweeping Bow Jib Sail (from Bowsprit tip up to Foremast head!)
	local jib = Instance.new("WedgePart")
	jib.Name = "BowJib_Canvas"
	jib.Size = Vector3.new(0.18, 21.8, 12.6)
	jib.CFrame = originCF * CFrame.new(0, 15.2, -17.0)
	jib.Color = C_SAIL_CREAM
	jib.Material = Enum.Material.SmoothPlastic
	jib.TopSurface = Enum.SurfaceType.Smooth
	jib.BottomSurface = Enum.SurfaceType.Smooth
	jib.Anchored = false
	jib.Massless = true
	jib.CanCollide = false
	jib.CanTouch = false
	jib.CanQuery = false
	jib.CastShadow = true
	jib.Parent = model

	-- Angled Stern Flag Jackstaff (horizontal Navy/White/Amber SternFlagPivot attached via Motor6D!)
	makeBoatPart({
		name = "SchoonerFlagStaff",
		size = Vector3.new(0.14, 3.2, 0.14),
		cf = originCF * CFrame.new(0, 4.35, 17.55) * CFrame.Angles(math.rad(28), 0, 0),
		color = C_MAST_WOOD,
		parent = model,
	})
end

-- Deterministic post-build de-Z-fighting pass across every visible BasePart in a boat model:
-- Finds any pair of overlapping coplanar faces (< 0.015 studs apart with positive 2D overlap) and separates them
-- cleanly along the shared normal using a unique per-part offset/shrink so chained segments NEVER re-align!
local function resolveBoatZFighting(container: Instance)
	local parts: { BasePart } = {}
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.98 and not d:IsA("WedgePart") then
			table.insert(parts, d)
		end
	end
	local count = #parts
	if count < 2 then
		return
	end
	local nudgeCount: { [number]: number } = {}
	for _pass = 1, 10 do
		local fixedAny = false
		for i = 1, count do
			local a = parts[i]
			local aPos, aCF, aSz = a.Position, a.CFrame, a.Size
			local aRad = aSz.Magnitude * 0.5
			local aVecs = { aCF.RightVector, aCF.UpVector, aCF.LookVector }
			local aHalf = { aSz.X * 0.5, aSz.Y * 0.5, aSz.Z * 0.5 }
			for j = i + 1, count do
				local b = parts[j]
				local bPos, bCF, bSz = b.Position, b.CFrame, b.Size
				if (aPos - bPos).Magnitude <= (aRad + bSz.Magnitude * 0.5 + 0.05) then
					local bVecs = { bCF.RightVector, bCF.UpVector, bCF.LookVector }
					local bHalf = { bSz.X * 0.5, bSz.Y * 0.5, bSz.Z * 0.5 }
					for axA = 1, 3 do
						local nA = aVecs[axA]
						local hA = aHalf[axA]
						local uIdx = if axA == 1 then 2 else 1
						local vIdx = if axA == 3 then 2 else 3
						local uA, vA = aVecs[uIdx], aVecs[vIdx]
						local huA, hvA = aHalf[uIdx], aHalf[vIdx]
						for axB = 1, 3 do
							local nB = bVecs[axB]
							if math.abs(nA:Dot(nB)) > 0.998 then
								local hB = bHalf[axB]
								local dp = (bPos - aPos):Dot(nA)
								local gapPos = math.abs((dp + hB) - hA)
								local gapNeg = math.abs((dp - hB) + hA)
								if gapPos < 0.015 or gapNeg < 0.015 then
									local du = math.abs((bPos - aPos):Dot(uA))
									local dv = math.abs((bPos - aPos):Dot(vA))
									local extU = math.abs(bVecs[1]:Dot(uA)) * bHalf[1] + math.abs(bVecs[2]:Dot(uA)) * bHalf[2] + math.abs(bVecs[3]:Dot(uA)) * bHalf[3]
									local extV = math.abs(bVecs[1]:Dot(vA)) * bHalf[1] + math.abs(bVecs[2]:Dot(vA)) * bHalf[2] + math.abs(bVecs[3]:Dot(vA)) * bHalf[3]
									if du < (huA + extU - 0.018) and dv < (hvA + extV - 0.018) then
										local nIdx = (nudgeCount[j] or 0) + 1
										nudgeCount[j] = nIdx
										-- Monotonic per-part separation: shrinks when thick enough, otherwise shifts uniquely off shared plane so all 5 boats reach 0 pairs!
										local shrink = 0.040 + ((nIdx % 3) * 0.012)
										local shiftSign = if ((j + nIdx) % 2 == 0) then 1 else -1
										local shiftAmt = 0.022 + (math.min(nIdx, 5) * 0.008)
										local sx, sy, sz = bSz.X, bSz.Y, bSz.Z
										if axB == 1 and sx > shrink + 0.03 and nIdx <= 2 then
											b.Size = Vector3.new(sx - shrink, sy, sz)
										elseif axB == 2 and sy > shrink + 0.03 and nIdx <= 2 then
											b.Size = Vector3.new(sx, sy - shrink, sz)
										elseif axB == 3 and sz > shrink + 0.03 and nIdx <= 2 then
											b.Size = Vector3.new(sx, sy, sz - shrink)
										else
											local pushDir = if gapPos < 0.015 and gapNeg >= 0.015 then -1 elseif gapNeg < 0.015 and gapPos >= 0.015 then 1 else shiftSign
											b.CFrame = bCF + nA * (pushDir * shiftAmt)
										end
										bPos, bCF, bSz = b.Position, b.CFrame, b.Size
										bVecs = { bCF.RightVector, bCF.UpVector, bCF.LookVector }
										bHalf = { bSz.X * 0.5, bSz.Y * 0.5, bSz.Z * 0.5 }
										fixedAny = true
										break
									end
								end
							end
						end
					end
				end
			end
		end
		if not fixedAny then
			break
		end
	end
end

-- Uniformly scales a boat's visual parts around waterline originCF BEFORE welding so every tier has roomy deck space!
local function scaleContainerAroundOrigin(originCF: CFrame, container: Instance, scale: number)
	if math.abs(scale - 1.0) < 0.001 then
		return
	end
	for _, desc in ipairs(container:GetDescendants()) do
		if desc:IsA("BasePart") then
			local rel = originCF:ToObjectSpace(desc.CFrame)
			desc.Size = desc.Size * scale
			desc.CFrame = originCF * (CFrame.new(rel.Position * scale) * rel.Rotation)
		end
	end
end

-- Adds a flush invisible walkable deck collider welded directly to HullBase so R15 avatars stand cleanly ON TOP of upscaled visual decks!
local function addWalkableMainDeck(originCF: CFrame, hull: BasePart, deckW: number, deckL: number, deckTopY: number, zOffset: number?)
	local thick = 0.42
	local deck = makeBoatPart({
		name = "WalkableMainDeckCollider",
		size = Vector3.new(deckW, thick, deckL),
		cf = originCF * CFrame.new(0, deckTopY - thick * 0.5, zOffset or 0),
		color = Color3.fromRGB(200, 200, 200),
		transparency = 1,
		castShadow = false,
		parent = hull.Parent :: Instance,
	})
	deck.CanCollide = true
	deck.CanQuery = true
	local w = Instance.new("WeldConstraint")
	w.Part0 = hull
	w.Part1 = deck
	w.Parent = deck
end

-- Adds low invisible perimeter gunwale guardrails welded to HullBase so avatars walking on deck at sea don't accidentally slide into Shark Water!
local function addDeckGuardrails(originCF: CFrame, hull: BasePart, halfW: number, zMin: number, zMax: number, deckTopY: number)
	local railH = 2.0
	local railThick = 0.36
	local len = math.max(1, zMax - zMin)
	local midZ = (zMin + zMax) * 0.5
	local railY = deckTopY + railH * 0.5
	local railSpecs = {
		{ name = "DeckGuardrail_Port", size = Vector3.new(railThick, railH, len), cf = originCF * CFrame.new(-halfW, railY, midZ) },
		{ name = "DeckGuardrail_Stbd", size = Vector3.new(railThick, railH, len), cf = originCF * CFrame.new( halfW, railY, midZ) },
		{ name = "DeckGuardrail_Bow",  size = Vector3.new(halfW * 2.0, railH, railThick), cf = originCF * CFrame.new(0, railY, zMin) },
		{ name = "DeckGuardrail_Stern", size = Vector3.new(halfW * 2.0, railH, railThick), cf = originCF * CFrame.new(0, railY, zMax) },
	}
	for _, rs in ipairs(railSpecs) do
		local rp = makeBoatPart({
			name = rs.name,
			size = rs.size,
			cf = rs.cf,
			color = Color3.fromRGB(200, 200, 200),
			transparency = 1,
			castShadow = false,
			parent = hull.Parent :: Instance,
		})
		rp.CanCollide = true
		rp.CanQuery = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = hull
		w.Part1 = rp
		w.Parent = rp
	end
end

-- Builds a sculpted matte boat whose bow faces -Z (standard Roblox LookVector).
function BoatBuilder.build(boatId: string, originCF: CFrame): Model
	local info = BoatsConfig.ById[boatId] or BoatsConfig.List[1]
	local model = Instance.new("Model")
	model.Name = info.id

	local C_DARK = Color3.fromRGB(40, 46, 62)
	local C_WOOD_DARK = Color3.fromRGB(132, 74, 34)
	local C_YELLOW = Color3.fromRGB(246, 196, 48)

	local hull: Part
	local visualContainer = Instance.new("Folder")
	visualContainer.Name = "BoatVisuals"
	visualContainer.Parent = model

	-- Grand progressive fleet-wide upscale: nimble Lv.1 skiff -> dramatically larger Lv.2 -> monumental Lv.5 flagship!
	local boatScale = if info.id == "Rowboat"
		then 1.22
		elseif info.id == "Motorboat" then 1.90
		elseif info.id == "Trawler" then 1.82
		elseif info.id == "SolarYacht" then 1.48
		else 1.42 -- RoyalSchooner towering 3-masted tall ship!

	local rowboatDraftStud = -0.38 -- Submerges Lv.1 Rowboat keel cleanly below +0.32 water even at peak wave bob!
	if info.id == "Rowboat" then
		hull = makeHullBase(Vector3.new(5.2, 1.0, 14.2) * boatScale, originCF, Color3.fromRGB(154, 96, 48), model)
		hull.Transparency = 1
		hull.CastShadow = false
		model.PrimaryPart = hull
		local rowboatOrigin = originCF * CFrame.new(0, rowboatDraftStud, 0)
		buildRowboatVoxels(rowboatOrigin, info, visualContainer)
		scaleContainerAroundOrigin(rowboatOrigin, visualContainer, boatScale)
		addWalkableMainDeck(originCF, hull, 3.8 * boatScale, 11.4 * boatScale, 0.05 * boatScale + rowboatDraftStud, 0)
		-- Seat top (Y + 0.35) sits 100% flush with ThwartBench_2 top (0.79 * boatScale + rowboatDraftStud) so player never floats!
		local benchTopY = 0.79 * boatScale + rowboatDraftStud
		local seat = makeSeat("DriverSeat", originCF * CFrame.new(0, benchTopY - 0.35, 0.0), C_WOOD_DARK, model, hull, true)
		seat.Transparency = 1
		seat.CastShadow = false
	elseif info.id == "Motorboat" then
		hull = makeHullBase(Vector3.new(7.4, 1.3, 15.8) * boatScale, originCF, Color3.fromRGB(184, 134, 76), model)
		hull.Transparency = 1
		hull.CastShadow = false
		model.PrimaryPart = hull
		buildMotorboatVoxels(originCF, info, visualContainer)
		scaleContainerAroundOrigin(originCF, visualContainer, boatScale)
		addWalkableMainDeck(originCF, hull, 6.4 * boatScale, 14.4 * boatScale, 1.23 * boatScale, 0.3 * boatScale)
		addDeckGuardrails(originCF, hull, 3.25 * boatScale, -6.7 * boatScale, 7.3 * boatScale, 1.23 * boatScale)
		-- Captain sits flush on CaptainChairSeat (top = 2.10 * boatScale) inside the sunlit walk-in driving wheelhouse!
		local dSeat = makeSeat("DriverSeat", originCF * CFrame.new(0, 2.10 * boatScale - 0.35, -1.23 * boatScale), C_DARK, model, hull, true)
		dSeat.Transparency = 1
		dSeat.CastShadow = false
		local pSeat = makeSeat("PassengerSeat1", originCF * CFrame.new(-1.35 * boatScale, 1.74 * boatScale, 2.65 * boatScale), C_DARK, model, hull)
		pSeat.Transparency = 1
		pSeat.CastShadow = false
	elseif info.id == "Trawler" then
		hull = makeHullBase(Vector3.new(7.8, 1.4, 19.6) * boatScale, originCF, Color3.fromRGB(168, 114, 62), model)
		hull.Transparency = 1
		hull.CastShadow = false
		model.PrimaryPart = hull
		buildTrawlerVoxels(originCF, info, visualContainer)
		scaleContainerAroundOrigin(originCF, visualContainer, boatScale)
		addWalkableMainDeck(originCF, hull, 6.8 * boatScale, 17.6 * boatScale, 0.72 * boatScale, 0.5 * boatScale)
		-- 4 flush invisible co-op seats: Captain at Helm (flush on HelmSeatCushion!), 1 Forward Console Lounge, 2 Aft Transom Bench!
		local seatsToHide: { BasePart } = {
			makeSeat("DriverSeat", originCF * CFrame.new(0, 2.38 * boatScale - 0.37, 2.70 * boatScale), C_YELLOW, model, hull, true),
			makeSeat("PassengerSeat1", originCF * CFrame.new(0, 1.82 * boatScale, -2.70 * boatScale), C_DARK, model, hull),
			makeSeat("PassengerSeat2", originCF * CFrame.new(-1.55 * boatScale, 1.80 * boatScale, 7.65 * boatScale), C_DARK, model, hull),
			makeSeat("PassengerSeat3", originCF * CFrame.new(1.55 * boatScale, 1.80 * boatScale, 7.65 * boatScale), C_DARK, model, hull),
		}
		for _, s in ipairs(seatsToHide) do
			s.Transparency = 1
			s.CastShadow = false
		end
	elseif info.id == "SolarYacht" then
		-- Level 4 Flagship: Solar Flybridge Yacht (6 Co-op Seats: 2 Upper Flybridge Helm + 2 Flybridge Dining + 2 Aft Cockpit!)
		hull = makeHullBase(Vector3.new(12.2, 2.2, 31.2) * boatScale, originCF, Color3.fromRGB(210, 216, 224), model)
		hull.Transparency = 1
		hull.CastShadow = false
		model.PrimaryPart = hull
		buildSolarYachtVoxels(originCF, info, visualContainer, hull, boatScale)
		scaleContainerAroundOrigin(originCF, visualContainer, boatScale)
		addWalkableMainDeck(originCF, hull, 10.6 * boatScale, 28.4 * boatScale, 2.17 * boatScale, 0.8 * boatScale)
		local yachtSeats: { BasePart } = {
			makeSeat("DriverSeat", originCF * CFrame.new(-1.35 * boatScale, 7.55 * boatScale - 0.47, -3.40 * boatScale), C_YELLOW, model, hull, true),
			makeSeat("PassengerSeat1", originCF * CFrame.new(1.35 * boatScale, 7.55 * boatScale - 0.47, -3.40 * boatScale), C_DARK, model, hull),
			makeSeat("PassengerSeat2", originCF * CFrame.new(-3.15 * boatScale, 7.55 * boatScale, 6.25 * boatScale), C_DARK, model, hull),
			makeSeat("PassengerSeat3", originCF * CFrame.new(3.15 * boatScale, 7.55 * boatScale, 6.25 * boatScale), C_DARK, model, hull),
			makeSeat("PassengerSeat4", originCF * CFrame.new(-1.65 * boatScale, 3.55 * boatScale, 13.05 * boatScale), C_DARK, model, hull),
			makeSeat("PassengerSeat5", originCF * CFrame.new(1.65 * boatScale, 3.55 * boatScale, 13.05 * boatScale), C_DARK, model, hull),
		}
		for _, s in ipairs(yachtSeats) do
			s.Transparency = 1
			s.CastShadow = false
		end
	else
		-- Level 5 Flagship: Grand Harbor Schooner (8 Co-op Seats: 2 Inside Wheelhouse + 2 Inside Salon + 2 Mid-Deck + 2 Quarterdeck!)
		hull = makeHullBase(Vector3.new(12.8, 2.3, 34.0) * boatScale, originCF, Color3.fromRGB(220, 224, 232), model)
		hull.Transparency = 1
		hull.CastShadow = false
		model.PrimaryPart = hull
		buildRoyalSchoonerVoxels(originCF, info, visualContainer)
		scaleContainerAroundOrigin(originCF, visualContainer, boatScale)
		addWalkableMainDeck(originCF, hull, 11.4 * boatScale, 31.4 * boatScale, 2.22 * boatScale, 0.4 * boatScale)
		addDeckGuardrails(originCF, hull, 5.75 * boatScale, -15.0 * boatScale, 16.0 * boatScale, 2.22 * boatScale)
		local schoonerSeats: { BasePart } = {
			-- Inside Walk-In Aft Captain's Wheelhouse (flush on CaptainSeatBase_L/R behind spoked Ship's Helm Wheel!)
			makeSeat("DriverSeat", originCF * CFrame.new(-1.15 * boatScale, 3.42 * boatScale - 0.56, 7.58 * boatScale), C_YELLOW, model, hull, true),
			makeSeat("PassengerSeat1", originCF * CFrame.new(1.15 * boatScale, 3.42 * boatScale - 0.56, 7.58 * boatScale), C_DARK, model, hull),
			-- Inside Walk-In Forward Grand Salon Banquette Lounges
			makeSeat("PassengerSeat2", originCF * CFrame.new(-2.48 * boatScale, 3.32 * boatScale, -4.0 * boatScale), C_DARK, model, hull),
			makeSeat("PassengerSeat3", originCF * CFrame.new(2.48 * boatScale, 3.32 * boatScale, -4.0 * boatScale), C_DARK, model, hull),
			-- Open Mid-Deck Breeze-Way & Aft Quarterdeck Seating
			makeSeat("PassengerSeat4", originCF * CFrame.new(-4.25 * boatScale, 3.15 * boatScale, 2.95 * boatScale), C_DARK, model, hull),
			makeSeat("PassengerSeat5", originCF * CFrame.new(4.25 * boatScale, 3.15 * boatScale, 2.95 * boatScale), C_DARK, model, hull),
			makeSeat("PassengerSeat6", originCF * CFrame.new(-2.15 * boatScale, 3.22 * boatScale, 14.35 * boatScale), C_DARK, model, hull),
			makeSeat("PassengerSeat7", originCF * CFrame.new(2.15 * boatScale, 3.22 * boatScale, 14.35 * boatScale), C_DARK, model, hull),
		}
		for _, s in ipairs(schoonerSeats) do
			s.Transparency = 1
			s.CastShadow = false
		end
	end

	-- Invisible BoatVisualRoot coupled to HullBase via Motor6D ("HullMotionJoint") so client RenderStepped
	-- smoothly animates wave bob, banking roll, bow pitch, oars & propeller at 60-144 FPS with zero network jitter!
	local visualRoot = Instance.new("Part")
	visualRoot.Name = "BoatVisualRoot"
	visualRoot.Size = Vector3.new(1, 1, 1)
	visualRoot.Transparency = 1
	visualRoot.TopSurface = Enum.SurfaceType.Smooth
	visualRoot.BottomSurface = Enum.SurfaceType.Smooth
	visualRoot.Anchored = false
	visualRoot.Massless = true
	visualRoot.CanCollide = false
	visualRoot.CanQuery = false
	visualRoot.CanTouch = false
	visualRoot.CastShadow = false
	visualRoot.CFrame = originCF
	visualRoot.Parent = model

	local motionJoint = Instance.new("Motor6D")
	motionJoint.Name = "HullMotionJoint"
	motionJoint.Part0 = hull
	motionJoint.Part1 = visualRoot
	motionJoint.C0 = CFrame.new()
	motionJoint.C1 = CFrame.new()
	motionJoint.Parent = hull

	-- Re-weld walkable decks, stairs, guardrails & ALL seats to visualRoot so BOTH standing and seated players follow HullMotionJoint wave animation!
	for _, ch in ipairs(model:GetChildren()) do
		if ch:IsA("BasePart") and (
			ch:IsA("Seat")
			or ch:IsA("VehicleSeat")
			or ch.Name == "WalkableMainDeckCollider"
			or ch.Name == "WalkableFlybridgeFloor"
			or ch.Name == "WalkableFlybridgeStairRamp"
			or string.sub(ch.Name, 1, 14) == "DeckGuardrail_"
		) then
			for _, w in ipairs(ch:GetChildren()) do
				if w:IsA("WeldConstraint") then
					w.Part0 = visualRoot
				end
			end
		end
	end

	resolveBoatZFighting(visualContainer)
	weldTreeToRoot(visualContainer, visualRoot)

	if info.id == "Rowboat" then
		attachAnimatedOars(visualRoot, visualContainer, boatScale, rowboatDraftStud)
		attachAnimatedSternFlag(visualRoot, visualContainer, CFrame.new(0, 3.82 * boatScale + rowboatDraftStud, 6.32 * boatScale), boatScale, false)
	elseif info.id == "Motorboat" then
		attachAnimatedPropeller(visualRoot, visualContainer, 8.2 * boatScale, 1.05 * boatScale)
		attachAnimatedRadar(visualRoot, visualContainer, CFrame.new(0, 6.58 * boatScale, -1.60 * boatScale), boatScale)
		attachAnimatedSternFlag(visualRoot, visualContainer, CFrame.new(0.15 * boatScale, 7.38 * boatScale, 0.42 * boatScale), boatScale, false)
		attachAnimatedCraneNet(visualRoot, visualContainer, CFrame.new(0.95 * boatScale, 6.85 * boatScale, 8.75 * boatScale), boatScale)
	elseif info.id == "Trawler" then
		attachAnimatedPropeller(visualRoot, visualContainer, 11.15 * boatScale, 1.15 * boatScale)
		attachAnimatedRadar(visualRoot, visualContainer, CFrame.new(0, 6.08 * boatScale, -1.20 * boatScale), boatScale)
	elseif info.id == "SolarYacht" then
		attachAnimatedPropeller(visualRoot, visualContainer, 15.6 * boatScale, 1.45 * boatScale)
		attachAnimatedRadar(visualRoot, visualContainer, CFrame.new(0, 12.55 * boatScale, 5.10 * boatScale), 1.20 * boatScale)
		attachAnimatedSternFlag(visualRoot, visualContainer, CFrame.new(-3.85 * boatScale, 9.65 * boatScale, 12.55 * boatScale), 1.15 * boatScale, true, false)
	else
		attachAnimatedPropeller(visualRoot, visualContainer, 17.2 * boatScale, 1.45 * boatScale)
		attachAnimatedSailBooms(visualRoot, visualContainer, boatScale)
		attachAnimatedSternFlag(visualRoot, visualContainer, CFrame.new(0, 5.55 * boatScale, 18.25 * boatScale), 1.18 * boatScale, false, true)
	end

	-- Add stern water foam wake Trail + bow water spray ParticleEmitter (driven smoothly by BoatMotionController!)
	local primary = model.PrimaryPart
	if primary then
		local halfW = primary.Size.X * 0.42
		local halfL = primary.Size.Z * 0.48
		local wakeY = if info.id == "Rowboat" then -0.50 else -0.35
		local aPort = Instance.new("Attachment")
		aPort.Name = "WakePort"
		aPort.Position = Vector3.new(-halfW, wakeY, halfL)
		aPort.Parent = primary

		local aStbd = Instance.new("Attachment")
		aStbd.Name = "WakeStarboard"
		aStbd.Position = Vector3.new(halfW, wakeY, halfL)
		aStbd.Parent = primary

		local wake = Instance.new("Trail")
		wake.Name = "BoatWakeTrail"
		wake.Attachment0 = aPort
		wake.Attachment1 = aStbd
		wake.Color = ColorSequence.new(Color3.fromRGB(240, 250, 255), Color3.fromRGB(116, 218, 255))
		wake.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.24),
			NumberSequenceKeypoint.new(0.6, 0.62),
			NumberSequenceKeypoint.new(1, 1),
		})
		wake.Lifetime = 1.25
		wake.MinLength = 0.25
		wake.LightEmission = 0.18
		wake.FaceCamera = false
		wake.Enabled = false
		wake.Parent = primary

		local bowAtt = Instance.new("Attachment")
		bowAtt.Name = "BowSprayAtt"
		bowAtt.Position = Vector3.new(0, -0.15, -halfL)
		bowAtt.Parent = primary

		local spray = Instance.new("ParticleEmitter")
		spray.Name = "BowSpray"
		spray.Color = ColorSequence.new(Color3.fromRGB(238, 250, 255), Color3.fromRGB(142, 224, 255))
		spray.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		spray.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		spray.Lifetime = NumberRange.new(0.35, 0.65)
		spray.Speed = NumberRange.new(4, 10)
		spray.SpreadAngle = Vector2.new(48, 32)
		spray.Acceleration = Vector3.new(0, -24, 0)
		spray.EmissionDirection = Enum.NormalId.Top
		spray.Rate = 0
		spray.Parent = bowAtt

		-- Gentle waterline lapping foam ripples around the hull (ALWAYS softly active when idle/docked!)
		local rippleAtt = Instance.new("Attachment")
		rippleAtt.Name = "WaterRippleAtt"
		rippleAtt.Position = Vector3.new(0, if info.id == "Rowboat" then -0.50 else -0.34, 0)
		rippleAtt.Parent = primary

		local ripple = Instance.new("ParticleEmitter")
		ripple.Name = "IdleWaterRipple"
		ripple.Color = ColorSequence.new(Color3.fromRGB(224, 248, 255), Color3.fromRGB(112, 214, 248))
		ripple.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, math.max(1.2, halfW * 0.55)),
			NumberSequenceKeypoint.new(0.65, math.max(2.4, halfW * 1.15)),
			NumberSequenceKeypoint.new(1, math.max(3.2, halfW * 1.55)),
		})
		ripple.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.62),
			NumberSequenceKeypoint.new(0.55, 0.78),
			NumberSequenceKeypoint.new(1, 1),
		})
		ripple.Lifetime = NumberRange.new(1.35, 2.15)
		ripple.Speed = NumberRange.new(1.2, 2.8)
		ripple.SpreadAngle = Vector2.new(88, 88)
		ripple.Acceleration = Vector3.new(0, -1.2, 0)
		ripple.EmissionDirection = Enum.NormalId.Top
		ripple.LightEmission = 0.22
		ripple.Rate = 5
		ripple.Parent = rippleAtt

		-- Frothy stern propeller / oar wash churn (scales up smoothly with sailing speed!)
		local sternAtt = Instance.new("Attachment")
		sternAtt.Name = "SternChurnAtt"
		sternAtt.Position = Vector3.new(0, -0.32, halfL + 0.35)
		sternAtt.Parent = primary

		local churn = Instance.new("ParticleEmitter")
		churn.Name = "SternChurn"
		churn.Color = ColorSequence.new(Color3.fromRGB(242, 252, 255), Color3.fromRGB(118, 222, 255))
		churn.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.55, 1.05),
			NumberSequenceKeypoint.new(1, 0.15),
		})
		churn.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(1, 1),
		})
		churn.Lifetime = NumberRange.new(0.55, 1.05)
		churn.Speed = NumberRange.new(2.2, 5.8)
		churn.SpreadAngle = Vector2.new(42, 28)
		churn.Acceleration = Vector3.new(0, -6.5, 0)
		churn.EmissionDirection = Enum.NormalId.Back
		churn.LightEmission = 0.25
		churn.Rate = 0
		churn.Parent = sternAtt
	end

	-- Add Board Boat ProximityPrompt on PrimaryPart (styled by CustomPromptController!)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BoardBoatPrompt"
	prompt.ActionText = "Board " .. info.displayName
	prompt.ObjectText = "Your Boat"
	prompt.MaxActivationDistance = if info.id == "RoyalSchooner"
		then 38
		elseif info.id == "SolarYacht" then 34
		elseif info.id == "Trawler" then 30
		elseif info.id == "Motorboat" then 28
		else 24
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = model.PrimaryPart

	model:SetAttribute("BoatId", info.id)
	model:SetAttribute("LightsOn", false)
	return model
end

return BoatBuilder
