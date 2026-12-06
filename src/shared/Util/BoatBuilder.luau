--!strict

-- MagicaVoxel Matte Voxel Boats (Rowboat, Motorboat, Captain's Trawler)
-- • Tapered stepped voxel hulls (curved prow & sheerline), cabin windows, life rings, oars & NightLanterns
-- • Preserves exact HullBase PrimaryPart, VehicleSeat/Seat names, BoardBoatPrompt, and -Z bow orientation!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoatsConfig = require(Shared.Config.Boats)
local MagicaVoxelKit = require(Shared.Util.MagicaVoxelKit)

local BoatBuilder = {}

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

-- Articulated Rowboat Oars attached to BoatVisualRoot via Motor6D (animated smoothly at 60-144 FPS on client!)
local function attachAnimatedOars(visualRoot: BasePart, parent: Instance)
	local woodDark = Color3.fromRGB(118, 66, 30)
	local woodLight = Color3.fromRGB(214, 162, 102)
	for _, side in ipairs({ { name = "OarPivotL", sign = -1 }, { name = "OarPivotR", sign = 1 } }) do
		local s = side.sign
		local hub = Instance.new("Part")
		hub.Name = side.name .. "_Hub"
		hub.Size = Vector3.new(0.4, 0.4, 0.4)
		hub.Color = Color3.fromRGB(236, 186, 58)
		hub.Material = Enum.Material.Metal
		hub.Anchored = false
		hub.Massless = true
		hub.CanCollide = false
		hub.CanQuery = false
		hub.CanTouch = false
		hub.CFrame = visualRoot.CFrame * CFrame.new(s * 3.05, 1.55, 0.0)
		hub.Parent = parent

		local shaft = Instance.new("Part")
		shaft.Name = side.name .. "_Shaft"
		shaft.Size = Vector3.new(3.8, 0.24, 0.24)
		shaft.Color = woodDark
		shaft.Material = Enum.Material.SmoothPlastic
		shaft.Anchored = false
		shaft.Massless = true
		shaft.CanCollide = false
		shaft.CanQuery = false
		shaft.CanTouch = false
		shaft.CFrame = hub.CFrame * CFrame.new(s * 1.8, -0.45, 0.65) * CFrame.Angles(0, s * math.rad(-18), s * math.rad(-16))
		shaft.Parent = parent

		local blade = Instance.new("Part")
		blade.Name = side.name .. "_Blade"
		blade.Size = Vector3.new(1.5, 0.16, 0.68)
		blade.Color = woodLight
		blade.Material = Enum.Material.SmoothPlastic
		blade.Anchored = false
		blade.Massless = true
		blade.CanCollide = false
		blade.CanQuery = false
		blade.CanTouch = false
		blade.CFrame = shaft.CFrame * CFrame.new(s * 2.1, 0, 0)
		blade.Parent = parent

		for _, part in ipairs({ shaft, blade }) do
			local w = Instance.new("WeldConstraint")
			w.Part0 = hub
			w.Part1 = part
			w.Parent = part
		end

		local m6d = Instance.new("Motor6D")
		m6d.Name = side.name
		m6d.Part0 = visualRoot
		m6d.Part1 = hub
		m6d.C0 = CFrame.new(s * 3.05, 1.55, 0.0)
		m6d.C1 = CFrame.new()
		m6d.Parent = visualRoot
	end
end

-- Articulated Brass Stern Propeller attached to BoatVisualRoot via Motor6D (Motorboat & Trawler)
local function attachAnimatedPropeller(visualRoot: BasePart, parent: Instance, zOffset: number, scale: number)
	local hub = Instance.new("Part")
	hub.Name = "PropellerHub"
	hub.Shape = Enum.PartType.Cylinder
	hub.Size = Vector3.new(0.75 * scale, 0.48 * scale, 0.48 * scale)
	hub.Color = Color3.fromRGB(236, 186, 58)
	hub.Material = Enum.Material.Metal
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

local function buildRowboatVoxels(originCF: CFrame, info: any, parent: Instance)
	local g = MagicaVoxelKit.createGrid(0.5)
	local pal: MagicaVoxelKit.VoxelPalette = {
		woodMid = { color = info.color },
		woodLight = { color = info.accentColor },
		woodDark = { color = Color3.fromRGB(118, 66, 30) },
		trimBrass = { color = Color3.fromRGB(236, 186, 58) },
		ropeTan = { color = Color3.fromRGB(218, 192, 134) },
		lantern = { color = Color3.fromRGB(255, 224, 128), material = Enum.Material.Neon, nightLantern = true },
	}

	-- Curved stepped cedar hull sides & tapered bow (-Z = bow, +Z = stern)
	for z = -15, 11 do
		local halfW: number
		local gunwaleY = 3
		if z < -6 then
			local t = (z + 15) / 9 -- 0 at prow tip, 1 at shoulder
			halfW = math.max(1, math.floor(1 + t * 5.2))
			if z <= -12 then gunwaleY = 4 end
		elseif z > 8 then
			halfW = 5
		else
			halfW = 6
		end
		-- Stepped lower strake & upper gunwale rail
		g:setMirrored(halfW, 1, z, "woodDark")
		g:setMirrored(halfW, 2, z, "woodMid")
		g:setMirrored(halfW, gunwaleY, z, "woodLight")
		-- Floor planks inside tapered bow
		if z < -9 then
			for x = -halfW + 1, halfW - 1 do
				g:set(x, 1, z, "woodDark")
			end
		end
	end
	-- Prow stempost & bow lantern
	g:fillBox(0, 1, -16, 0, 4, -15, "woodDark", false)
	g:set(0, 5, -15, "trimBrass")
	g:set(0, 5, -14, "lantern")
	g:set(0, 4, -13, "ropeTan")
	g:setMirrored(1, 3, -13, "ropeTan")

	-- Stern transom wall
	g:fillBox(-5, 1, 11, 5, 3, 11, "woodDark", false)
	g:fillBox(-5, 3, 11, 5, 3, 11, "woodLight", false)

	-- Cross benches (forward & aft thwarts)
	g:fillBox(-4, 2, -6, 4, 2, -5, "woodLight", false)
	g:fillBox(-5, 2, 6, 5, 2, 7, "woodLight", false)

	-- Brass oarlocks (articulated Motor6D oars are mounted dynamically in BoatBuilder.build!)
	g:setMirrored(6, 4, 0, "trimBrass")

	MagicaVoxelKit.compile(g, pal, {
		name = "RowboatVoxels",
		originCF = originCF * CFrame.new(0, -0.25, 0),
		parent = parent,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = Color3.fromRGB(255, 212, 118),
		lightOffset = Vector3.new(0, 2.8, -7.2),
		lightRange = 14,
		lightDayBrightness = 0.25,
		lightNightBrightness = 1.6,
	})
end

local function buildMotorboatVoxels(originCF: CFrame, info: any, parent: Instance)
	local g = MagicaVoxelKit.createGrid(0.55)
	local pal: MagicaVoxelKit.VoxelPalette = {
		hullCyan = { color = info.color },
		hullNavy = { color = Color3.fromRGB(22, 52, 108) },
		whiteClean = { color = Color3.fromRGB(244, 248, 255) },
		deckTeak = { color = Color3.fromRGB(184, 134, 76) },
		darkTrim = { color = Color3.fromRGB(36, 42, 58) },
		glass = { color = Color3.fromRGB(134, 224, 255), material = Enum.Material.Glass, transparency = 0.35 },
		goldAccent = { color = Color3.fromRGB(255, 206, 54) },
		navRed = { color = Color3.fromRGB(255, 72, 72), material = Enum.Material.Neon, nightLantern = true },
		navGreen = { color = Color3.fromRGB(64, 244, 128), material = Enum.Material.Neon, nightLantern = true },
		headlight = { color = Color3.fromRGB(255, 244, 186), material = Enum.Material.Neon, nightLantern = true },
	}

	-- Sleek V-prow stepped speedboat hull
	for z = -17, 12 do
		local halfW: number
		local railY = 3
		if z < -6 then
			local t = (z + 17) / 11
			halfW = math.max(1, math.floor(1 + t * 6.2))
			if z <= -12 then railY = 4 end
		else
			halfW = 7
		end
		g:setMirrored(halfW, 1, z, "hullNavy")
		g:setMirrored(halfW, 2, z, "hullCyan")
		g:setMirrored(halfW, railY, z, "whiteClean")
		-- Foredeck cap covering the pointed bow
		if z <= -7 then
			for x = -halfW + 1, halfW - 1 do
				g:set(x, 3, z, if math.abs(x) <= 1 then "hullCyan" else "whiteClean")
			end
		end
	end
	-- Pointed bow nose & nav lights (red port, green starboard, white bow lamp)
	g:fillBox(0, 1, -18, 0, 4, -17, "hullNavy", false)
	g:set(0, 4, -17, "headlight")
	g:set(-4, 4, -11, "navRed")
	g:set(4, 4, -11, "navGreen")

	-- Wrap-around swept MagicaVoxel windshield & helm dashboard
	g:fillBox(-5, 4, -7, 5, 4, -6, "darkTrim", false)
	g:fillBox(-5, 5, -6, 5, 6, -6, "glass", false)
	g:fillBox(-6, 5, -5, -6, 6, -3, "glass", false)
	g:fillBox(6, 5, -5, 6, 6, -3, "glass", false)
	g:fillBox(-5, 7, -6, 5, 7, -6, "whiteClean", false)
	-- Steering wheel console
	g:fillBox(-3, 2, -6, -1, 4, -5, "darkTrim", false)
	g:set(-2, 4, -4, "goldAccent")

	-- Stern transom & detailed outboard motor cowling
	g:fillBox(-6, 1, 12, 6, 3, 12, "whiteClean", false)
	g:fillBox(-2, 1, 13, 2, 5, 15, "darkTrim", false)
	g:fillBox(-2, 5, 13, 2, 6, 15, "goldAccent", false)
	g:fillBox(-1, 2, 15, 1, 4, 16, "hullCyan", false)

	MagicaVoxelKit.compile(g, pal, {
		name = "MotorboatVoxels",
		originCF = originCF * CFrame.new(0, -0.2, 0),
		parent = parent,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = Color3.fromRGB(255, 240, 180),
		lightOffset = Vector3.new(0, 2.8, -9.5),
		lightRange = 18,
		lightDayBrightness = 0.25,
		lightNightBrightness = 1.8,
	})
end

local function buildTrawlerVoxels(originCF: CFrame, info: any, parent: Instance)
	local g = MagicaVoxelKit.createGrid(0.6)
	local pal: MagicaVoxelKit.VoxelPalette = {
		hullBlue = { color = info.color },
		hullNavy = { color = Color3.fromRGB(18, 36, 78) },
		trimRed = { color = info.accentColor },
		trimGold = { color = Color3.fromRGB(246, 192, 48) },
		cabinCream = { color = Color3.fromRGB(244, 244, 238) },
		deckWood = { color = Color3.fromRGB(168, 114, 62) },
		darkIron = { color = Color3.fromRGB(36, 42, 56) },
		glass = { color = Color3.fromRGB(128, 224, 255), material = Enum.Material.Glass, transparency = 0.3 },
		warmGlow = { color = Color3.fromRGB(255, 218, 116), material = Enum.Material.Neon, nightLantern = true },
		lifeRed = { color = Color3.fromRGB(238, 62, 62) },
		lifeWhite = { color = Color3.fromRGB(250, 250, 252) },
	}

	-- Grand stepped sheerline fishing trawler hull (-Z = bow, +Z = stern)
	for z = -20, 15 do
		local halfW: number
		local railY = 4
		if z < -8 then
			local t = (z + 20) / 12
			halfW = math.max(1, math.floor(1 + t * 7.4))
			if z <= -14 then railY = 5 end
		else
			halfW = 8
		end
		g:setMirrored(halfW, 1, z, "hullNavy")
		g:setMirrored(halfW, 2, z, "hullBlue")
		g:setMirrored(halfW, 3, z, "trimRed")
		g:setMirrored(halfW, railY, z, "trimGold")
		-- Raised bow foredeck
		if z <= -11 then
			for x = -halfW + 1, halfW - 1 do
				g:set(x, 3, z, "deckWood")
			end
		end
	end
	g:fillBox(0, 1, -21, 0, 5, -20, "hullNavy", false)
	g:set(0, 6, -20, "trimGold")
	-- Stern bulwark
	g:fillBox(-8, 1, 15, 8, 3, 15, "hullBlue", false)
	g:fillBox(-8, 4, 15, 8, 4, 15, "trimGold", false)

	-- Iconic MagicaVoxel Wheelhouse Cabin (z = -10 .. -2)
	g:fillBox(-5, 2, -10, 5, 9, -2, "cabinCream", false)
	-- Recessed dark corner pillars & crisp wheelhouse windows
	g:fillBox(-5, 2, -10, -5, 9, -10, "hullNavy", true)
	g:fillBox(-5, 2, -2, -5, 9, -2, "hullNavy", true)
	g:fillBox(-4, 6, -10, 4, 8, -10, "glass", false)
	g:fillBox(-5, 6, -9, -5, 8, -4, "glass", true)
	-- Cozy glowing interior cabin lantern glow visible through glass
	g:fillBox(-3, 6, -8, 3, 7, -4, "warmGlow", false)

	-- Stepped overhanging cabin roof + navigation bridge rail
	g:fillBox(-6, 10, -11, 6, 10, -1, "trimRed", false)
	g:fillBox(-6, 11, -11, 6, 11, -1, "trimGold", false)
	g:fillBox(-5, 11, -10, 5, 11, -2, "hullNavy", false)

	-- Red-and-white banded Smokestack + Tall Mast with glowing Masthead Lantern!
	g:fillBox(-1, 11, -5, 1, 15, -3, "trimRed", false)
	g:fillBox(-1, 13, -5, 1, 13, -3, "cabinCream", false)
	g:fillBox(-1, 16, -5, 1, 16, -3, "darkIron", false)
	g:fillBox(0, 11, -9, 0, 19, -9, "darkIron", false)
	g:fillBox(-3, 16, -9, 3, 16, -9, "trimGold", false)
	g:set(0, 19, -8, "warmGlow")
	g:set(0, 20, -9, "warmGlow")

	-- Side red-and-white voxel Life Rings mounted on hull flanks!
	for _, zRing in ipairs({ 4, 10 }) do
		g:setMirrored(9, 3, zRing, "lifeRed")
		g:setMirrored(9, 4, zRing, "lifeWhite")
		g:setMirrored(9, 3, zRing + 1, "lifeWhite")
		g:setMirrored(9, 4, zRing + 1, "lifeRed")
	end

	MagicaVoxelKit.compile(g, pal, {
		name = "TrawlerVoxels",
		originCF = originCF * CFrame.new(0, -0.25, 0),
		parent = parent,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = Color3.fromRGB(255, 214, 112),
		lightOffset = Vector3.new(0, 11.5, -5.2),
		lightRange = 26,
		lightDayBrightness = 0.35,
		lightNightBrightness = 2.2,
	})
end

-- Builds a MagicaVoxel boat whose bow faces -Z (standard Roblox LookVector).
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

	if info.id == "Rowboat" then
		hull = makeHullBase(Vector3.new(5.8, 1.1, 10.6), originCF, Color3.fromRGB(154, 96, 48), model)
		model.PrimaryPart = hull
		buildRowboatVoxels(originCF, info, visualContainer)
		makeSeat("DriverSeat", originCF * CFrame.new(0, 1.1, 0.4), C_WOOD_DARK, model, hull, true)
	elseif info.id == "Motorboat" then
		hull = makeHullBase(Vector3.new(7.4, 1.2, 13.0), originCF, Color3.fromRGB(184, 134, 76), model)
		model.PrimaryPart = hull
		buildMotorboatVoxels(originCF, info, visualContainer)
		makeSeat("DriverSeat", originCF * CFrame.new(-1.5, 1.15, -0.2), C_DARK, model, hull, true)
		makeSeat("PassengerSeat1", originCF * CFrame.new(1.5, 1.15, -0.2), C_DARK, model, hull)
	else
		hull = makeHullBase(Vector3.new(9.2, 1.4, 17.0), originCF, Color3.fromRGB(168, 114, 62), model)
		model.PrimaryPart = hull
		buildTrawlerVoxels(originCF, info, visualContainer)
		makeSeat("DriverSeat", originCF * CFrame.new(-2.0, 1.35, 2.0), C_YELLOW, model, hull, true)
		makeSeat("PassengerSeat1", originCF * CFrame.new(2.0, 1.35, 2.0), C_DARK, model, hull)
		makeSeat("PassengerSeat2", originCF * CFrame.new(-2.0, 1.35, 5.2), C_DARK, model, hull)
		makeSeat("PassengerSeat3", originCF * CFrame.new(2.0, 1.35, 5.2), C_DARK, model, hull)
	end

	-- Invisible BoatVisualRoot coupled to HullBase via Motor6D ("HullMotionJoint") so client RenderStepped
	-- smoothly animates wave bob, banking roll, bow pitch, oars & propeller at 60-144 FPS with zero network jitter!
	local visualRoot = Instance.new("Part")
	visualRoot.Name = "BoatVisualRoot"
	visualRoot.Size = Vector3.new(1, 1, 1)
	visualRoot.Transparency = 1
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

	weldTreeToRoot(visualContainer, visualRoot)

	if info.id == "Rowboat" then
		attachAnimatedOars(visualRoot, visualContainer)
	elseif info.id == "Motorboat" then
		attachAnimatedPropeller(visualRoot, visualContainer, 8.6, 1.0)
	else
		attachAnimatedPropeller(visualRoot, visualContainer, 9.6, 1.35)
	end

	-- Add stern water foam wake Trail + bow water spray ParticleEmitter (driven smoothly by BoatMotionController!)
	local primary = model.PrimaryPart
	if primary then
		local halfW = primary.Size.X * 0.42
		local halfL = primary.Size.Z * 0.48
		local aPort = Instance.new("Attachment")
		aPort.Name = "WakePort"
		aPort.Position = Vector3.new(-halfW, -0.35, halfL)
		aPort.Parent = primary

		local aStbd = Instance.new("Attachment")
		aStbd.Name = "WakeStarboard"
		aStbd.Position = Vector3.new(halfW, -0.35, halfL)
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
	end

	-- Add Board Boat ProximityPrompt on PrimaryPart (styled by CustomPromptController!)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BoardBoatPrompt"
	prompt.ActionText = "Board " .. info.displayName
	prompt.ObjectText = "Your Boat"
	prompt.MaxActivationDistance = 18
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = model.PrimaryPart

	return model
end

return BoatBuilder
