--!strict

-- Lightweight MagicaVoxel Living Diorama Controller:
-- 1. Night-Tide Reactive Lanterns ("NightLanternLight" & "NightLantern") smoothly glow warm amber at dusk/night!
-- 2. Rotating Coral Lighthouse Beam ("LighthouseBeamPivot") sweeps across the sea!
-- 3. Wave-Bobbing Ocean Channel Buoys & Harbor Charter Boat ("WaveBobber")!
-- 4. Gently Spinning Fusion Station Fish & Crystal Core ("FusionSpinner")!
-- 5. Slowly Drifting MagicaVoxel Cumulus Clouds ("VoxelCloud")!
-- 6. Dual Counter-Scrolling Animated Ocean Water Waves ("AnimatedWaterTex") & Lapping Harbor Shore Foam ("HarborShoreFoam")!
-- 7. Gliding Coastal Seagulls circling high above the Harbor skyline + Subtle Coastal Wave Soundscape!

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)

local DioramaMotionController = {}

type Mutated3DEntry = {
	model: Model,
	parts: { BasePart },
	mutId: string,
	phase: number,
}
local mutatedFish3D: { [Instance]: Mutated3DEntry } = {}

type BobEntry = {
	model: Model,
	baseCF: CFrame,
	phase: number,
	ampY: number,
	rollAmp: number,
}

type SpinEntry = {
	model: Model,
	baseCF: CFrame,
	phase: number,
	speed: number,
}

type CloudEntry = {
	model: Model,
	baseCF: CFrame,
	speed: number,
	spanX: number,
	offset: number,
}

type WaterTexEntry = {
	tex: Texture,
	scrollU: number,
	scrollV: number,
	dayColor: Color3,
}

type ShoreFoamEntry = {
	part: BasePart,
	basePos: Vector3,
	dirZ: number,
	phase: number,
}

type SeagullEntry = {
	model: Model,
	wingL: BasePart,
	wingR: BasePart,
	center: Vector3,
	radiusX: number,
	radiusZ: number,
	speed: number,
	angle: number,
	phase: number,
}

type OrbitalRingEntry = {
	model: Model,
	baseCF: CFrame,
	speed: number,
	phase: number,
}

type StallFloatEntry = {
	inst: Instance,
	isModel: boolean,
	baseCF: CFrame,
	phase: number,
	bobAmp: number,
	bobSpeed: number,
	spinSpeed: number,
	pitchAmp: number,
	swayX: number,
}

local bobbers: { [Instance]: BobEntry } = {}
local spinners: { [Instance]: SpinEntry } = {}
local clouds: { [Instance]: CloudEntry } = {}
local lighthouseBeams: { [Instance]: { part: BasePart, baseCF: CFrame } } = {}
local waterTextures: { [Instance]: WaterTexEntry } = {}
local shoreFoams: { [Instance]: ShoreFoamEntry } = {}
local orbitalRings: { [Instance]: OrbitalRingEntry } = {}
local stallFloaters: { [Instance]: StallFloatEntry } = {}
local seagulls: { SeagullEntry } = {}
local harborWaveSound: Sound? = nil
local deepSwellSound: Sound? = nil

local NIGHT_WAVE_TINT = Color3.fromRGB(118, 212, 255)
local SUNSET_WAVE_TINT = Color3.fromRGB(255, 224, 186)

local function syncWaterTexColors(isNight: boolean, sunsetBlend: number)
	for _, entry in pairs(waterTextures) do
		if entry.tex.Parent then
			if isNight then
				entry.tex.Color3 = entry.dayColor:Lerp(NIGHT_WAVE_TINT, 0.55)
			elseif sunsetBlend > 0.01 then
				entry.tex.Color3 = entry.dayColor:Lerp(SUNSET_WAVE_TINT, 0.35 * sunsetBlend)
			else
				entry.tex.Color3 = entry.dayColor
			end
		end
	end
end

local function registerWaterTex(inst: Instance)
	if not inst:IsA("Texture") or waterTextures[inst] then
		return
	end
	local dc = inst:GetAttribute("DayTexColor")
	waterTextures[inst] = {
		tex = inst,
		scrollU = tonumber(inst:GetAttribute("ScrollU")) or 2.0,
		scrollV = tonumber(inst:GetAttribute("ScrollV")) or 1.2,
		dayColor = if typeof(dc) == "Color3" then dc else inst.Color3,
	}
end

local function registerShoreFoam(inst: Instance)
	if not inst:IsA("BasePart") or shoreFoams[inst] then
		return
	end
	shoreFoams[inst] = {
		part = inst,
		basePos = inst.Position,
		dirZ = tonumber(inst:GetAttribute("LapDirZ")) or 1,
		phase = tonumber(inst:GetAttribute("LapPhase")) or 0,
	}
end

local function spawnCoastalSeagulls()
	local existing = workspace:FindFirstChild("ClientHarborSeagulls")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientHarborSeagulls"
	folder.Parent = workspace

	local routes = {
		{ center = Vector3.new(-160, 44, -20), rx = 140, rz = 72, speed = 0.24, angle = 0.2 },
		{ center = Vector3.new(-40,  52,  10), rx = 165, rz = 88, speed = -0.21, angle = 1.8 },
		{ center = Vector3.new(-260, 48, -30), rx = 120, rz = 65, speed = 0.26, angle = 3.5 },
		{ center = Vector3.new(60,   42, -15), rx = 105, rz = 68, speed = -0.25, angle = 4.9 },
		{ center = Vector3.new(-120, 58,  25), rx = 190, rz = 95, speed = 0.19, angle = 2.6 },
	}

	local function makePart(name: string, size: Vector3, color: Color3, parent: Instance): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end

	for i, rt in ipairs(routes) do
		local m = Instance.new("Model")
		m.Name = "CoastalSeagull_" .. tostring(i)
		local body = makePart("Body", Vector3.new(0.85, 0.55, 2.2), Color3.fromRGB(246, 248, 252), m)
		local beak = makePart("Beak", Vector3.new(0.32, 0.24, 0.65), Color3.fromRGB(246, 172, 46), m)
		local wingL = makePart("WingL", Vector3.new(2.2, 0.16, 0.85), Color3.fromRGB(224, 232, 242), m)
		local wingR = makePart("WingR", Vector3.new(2.2, 0.16, 0.85), Color3.fromRGB(224, 232, 242), m)
		beak.CFrame = body.CFrame * CFrame.new(0, -0.04, -1.35)
		m.PrimaryPart = body
		m.Parent = folder
		table.insert(seagulls, {
			model = m,
			wingL = wingL,
			wingR = wingR,
			center = rt.center,
			radiusX = rt.rx,
			radiusZ = rt.rz,
			speed = rt.speed,
			angle = rt.angle,
			phase = i * 1.4,
		})
	end
end

local function setupCoastalSoundscape()
	local old = SoundService:FindFirstChild("HarborCoastalAmbience")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "HarborCoastalAmbience"
	folder.Parent = SoundService

	local hw = Instance.new("Sound")
	hw.Name = "HarborWaveLap"
	hw.SoundId = "rbxasset://sounds/action_swim.mp3"
	hw.Looped = true
	hw.Volume = 0
	hw.PlaybackSpeed = 0.24
	hw.Parent = folder
	pcall(function() hw:Play() end)
	harborWaveSound = hw

	local ds = Instance.new("Sound")
	ds.Name = "DeepSeaSwell"
	ds.SoundId = "rbxasset://sounds/action_swim.mp3"
	ds.Looped = true
	ds.Volume = 0
	ds.PlaybackSpeed = 0.16
	ds.Parent = folder
	pcall(function() ds:Play() end)
	deepSwellSound = ds
end

local function syncLanterns(isNight: boolean)
	local twInfo = TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, inst in ipairs(CollectionService:GetTagged("NightLanternLight")) do
		if inst:IsA("PointLight") then
			local dayB = tonumber(inst:GetAttribute("DayBrightness")) or 0.35
			local nightB = tonumber(inst:GetAttribute("NightBrightness")) or 2.4
			TweenService:Create(inst, twInfo, { Brightness = if isNight then nightB else dayB }):Play()
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("NightLantern")) do
		if inst:IsA("BasePart") then
			local dayCol = inst:GetAttribute("DayColor")
			local baseCol = if typeof(dayCol) == "Color3" then dayCol else inst.Color
			if isNight then
				inst.Material = Enum.Material.Neon
				inst.Color = baseCol:Lerp(Color3.fromRGB(255, 244, 186), 0.05)
			else
				inst.Material = Enum.Material.Neon
				inst.Color = baseCol
			end
		end
	end
	for _, entry in pairs(lighthouseBeams) do
		if entry.part.Parent then
			TweenService:Create(entry.part, twInfo, { Transparency = if isNight then 0.58 else 0.84 }):Play()
		end
	end
end

local function registerBobber(inst: Instance)
	if not inst:IsA("Model") or bobbers[inst] then
		return
	end
	local piv = inst:GetPivot()
	local isBoat = string.find(inst.Name, "Boat", 1, true) ~= nil
	bobbers[inst] = {
		model = inst,
		baseCF = piv,
		phase = (piv.Position.X * 0.13 + piv.Position.Z * 0.09) % (math.pi * 2),
		ampY = if isBoat then 0.26 else 0.38,
		rollAmp = if isBoat then math.rad(2.2) else math.rad(4.8),
	}
end

local function registerSpinner(inst: Instance)
	if not inst:IsA("Model") or spinners[inst] then
		return
	end
	spinners[inst] = {
		model = inst,
		baseCF = inst:GetPivot(),
		phase = math.random() * math.pi * 2,
		speed = 0.85,
	}
end

local function registerCloud(inst: Instance)
	if not inst:IsA("Model") or clouds[inst] then
		return
	end
	local piv = inst:GetPivot()
	clouds[inst] = {
		model = inst,
		baseCF = piv,
		speed = 1.4 + (math.abs(math.floor(piv.Position.Z)) % 4) * 0.35,
		spanX = 680,
		offset = 0,
	}
end

local function registerLighthouseBeam(inst: Instance)
	if not inst:IsA("BasePart") or lighthouseBeams[inst] then
		return
	end
	lighthouseBeams[inst] = {
		part = inst,
		baseCF = inst.CFrame,
	}
end

local function registerOrbitalRing(inst: Instance)
	if not inst:IsA("Model") or orbitalRings[inst] or not inst:IsDescendantOf(workspace) then
		return
	end
	local piv = inst:GetPivot()
	orbitalRings[inst] = {
		model = inst,
		baseCF = piv,
		speed = tonumber(inst:GetAttribute("SpinSpeed")) or 0.65,
		phase = (piv.Position.X * 0.07 + piv.Position.Z * 0.11) % (math.pi * 2),
	}
end

local function registerStallFloater(inst: Instance)
	if stallFloaters[inst] or not inst:IsDescendantOf(workspace) then
		return
	end
	local isModel = inst:IsA("Model")
	if not isModel and not inst:IsA("BasePart") then
		return
	end
	local baseCF = if isModel then (inst :: Model):GetPivot() else (inst :: BasePart).CFrame
	stallFloaters[inst] = {
		inst = inst,
		isModel = isModel,
		baseCF = baseCF,
		phase = (baseCF.Position.X * 0.17 + baseCF.Position.Z * 0.13) % (math.pi * 2),
		bobAmp = tonumber(inst:GetAttribute("BobAmp")) or 0.40,
		bobSpeed = tonumber(inst:GetAttribute("BobSpeed")) or 1.8,
		spinSpeed = tonumber(inst:GetAttribute("SpinSpeed")) or 0,
		pitchAmp = math.rad(tonumber(inst:GetAttribute("PitchAmp")) or 0),
		swayX = tonumber(inst:GetAttribute("SwayX")) or 0,
	}
end

function DioramaMotionController.Init()
	for _, inst in ipairs(CollectionService:GetTagged("WaveBobber")) do registerBobber(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("FusionSpinner")) do registerSpinner(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("VoxelCloud")) do registerCloud(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("LighthouseBeamPivot")) do registerLighthouseBeam(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("AnimatedWaterTex")) do registerWaterTex(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HarborShoreFoam")) do registerShoreFoam(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("StallOrbitalRing")) do registerOrbitalRing(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("StallFloatBob")) do registerStallFloater(inst) end

	-- Live Animated Mutation Gradients on overhead 3D BillboardGui tags ("MutatedUiGradient") & 3D held fish shimmer ("MutatedFish3D")!
	local function registerMutatedUi(inst: Instance)
		local m1 = inst:GetAttribute("MutationId")
		local m2 = inst:GetAttribute("MutationId2")
		if type(m1) == "string" and m1 ~= "" then
			local list = if type(m2) == "string" and m2 ~= "" then { m1, m2 } else m1
			ChunkyUI.applyMutationGradient(inst, list, { rotation = 14, speed = 1.4 })
		end
	end
	local function registerMutated3D(inst: Instance)
		if not inst:IsA("Model") then
			return
		end
		local mutId = tostring(inst:GetAttribute("MutationId") or "")
		if mutId ~= "Rainbow" and mutId ~= "Glitched" then
			return
		end
		local bodyParts: { BasePart } = {}
		for _, d in ipairs(inst:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 0.9 and not string.find(d.Name, "Eye") and not string.find(d.Name, "Pupil") then
				table.insert(bodyParts, d)
			end
		end
		if #bodyParts > 0 then
			mutatedFish3D[inst] = {
				model = inst,
				parts = bodyParts,
				mutId = mutId,
				phase = math.random() * math.pi * 2,
			}
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("MutatedUiGradient")) do registerMutatedUi(inst) end
	CollectionService:GetInstanceAddedSignal("MutatedUiGradient"):Connect(registerMutatedUi)
	for _, inst in ipairs(CollectionService:GetTagged("MutatedFish3D")) do registerMutated3D(inst) end
	CollectionService:GetInstanceAddedSignal("MutatedFish3D"):Connect(function(inst)
		task.defer(registerMutated3D, inst)
	end)
	CollectionService:GetInstanceRemovedSignal("MutatedFish3D"):Connect(function(inst) mutatedFish3D[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("WaveBobber"):Connect(registerBobber)
	CollectionService:GetInstanceRemovedSignal("WaveBobber"):Connect(function(inst) bobbers[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("FusionSpinner"):Connect(registerSpinner)
	CollectionService:GetInstanceRemovedSignal("FusionSpinner"):Connect(function(inst) spinners[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("VoxelCloud"):Connect(registerCloud)
	CollectionService:GetInstanceRemovedSignal("VoxelCloud"):Connect(function(inst) clouds[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("LighthouseBeamPivot"):Connect(registerLighthouseBeam)
	CollectionService:GetInstanceRemovedSignal("LighthouseBeamPivot"):Connect(function(inst) lighthouseBeams[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("AnimatedWaterTex"):Connect(registerWaterTex)
	CollectionService:GetInstanceRemovedSignal("AnimatedWaterTex"):Connect(function(inst) waterTextures[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("HarborShoreFoam"):Connect(registerShoreFoam)
	CollectionService:GetInstanceRemovedSignal("HarborShoreFoam"):Connect(function(inst) shoreFoams[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("StallOrbitalRing"):Connect(function(inst)
		task.defer(registerOrbitalRing, inst)
	end)
	CollectionService:GetInstanceRemovedSignal("StallOrbitalRing"):Connect(function(inst) orbitalRings[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("StallFloatBob"):Connect(function(inst)
		task.defer(registerStallFloater, inst)
	end)
	CollectionService:GetInstanceRemovedSignal("StallFloatBob"):Connect(function(inst) stallFloaters[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("NightLanternLight"):Connect(function()
		syncLanterns(workspace:GetAttribute("IsNightTide") == true)
	end)

	local function refreshAtmosphereVisuals()
		local isNight = workspace:GetAttribute("IsNightTide") == true
		local sunsetBlend = tonumber(workspace:GetAttribute("SunsetBlend")) or 0
		syncLanterns(isNight)
		syncWaterTexColors(isNight, sunsetBlend)
	end
	refreshAtmosphereVisuals()
	workspace:GetAttributeChangedSignal("IsNightTide"):Connect(refreshAtmosphereVisuals)
	workspace:GetAttributeChangedSignal("SunsetBlend"):Connect(refreshAtmosphereVisuals)

	spawnCoastalSeagulls()
	setupCoastalSoundscape()

	-- Smooth 60-144 FPS dual counter-scrolling ocean ripples + coastal wave ambience crossfade
	RunService.RenderStepped:Connect(function(dt)
		local safeDt = math.min(dt, 0.05)
		for inst, wt in pairs(waterTextures) do
			if wt.tex.Parent then
				local tileU = math.max(1, wt.tex.StudsPerTileU)
				local tileV = math.max(1, wt.tex.StudsPerTileV)
				wt.tex.OffsetStudsU = (wt.tex.OffsetStudsU + wt.scrollU * safeDt) % tileU
				wt.tex.OffsetStudsV = (wt.tex.OffsetStudsV + wt.scrollV * safeDt) % tileV
			else
				waterTextures[inst] = nil
			end
		end

		if harborWaveSound and deepSwellSound then
			local sfxMuted = SoundService:GetAttribute("_HarborSfxMuted") == true
			local lp = Players.LocalPlayer
			local ch = if lp then lp.Character else nil
			local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			local targetHarborVol = 0
			local targetDeepVol = 0
			if not sfxMuted and hrp then
				local dx = hrp.Position.X - (-134)
				local dz = hrp.Position.Z
				local dist = math.sqrt(dx * dx + dz * dz)
				local deepFrac = math.clamp((dist - 420) / 700, 0, 1)
				targetHarborVol = 0.07 * (1 - deepFrac * 0.75)
				targetDeepVol = 0.09 * deepFrac
			end
			local lerpA = math.min(1, safeDt * 3.0)
			harborWaveSound.Volume += (targetHarborVol - harborWaveSound.Volume) * lerpA
			deepSwellSound.Volume += (targetDeepVol - deepSwellSound.Volume) * lerpA
		end
	end)

	RunService.Heartbeat:Connect(function(dt)
		local t = os.clock()

		for inst, b in pairs(bobbers) do
			if b.model.Parent then
				local bob = math.sin(t * 1.85 + b.phase) * b.ampY
				local roll = math.sin(t * 1.35 + b.phase) * b.rollAmp
				local pitch = math.cos(t * 1.15 + b.phase) * (b.rollAmp * 0.65)
				b.model:PivotTo(b.baseCF * CFrame.new(0, bob, 0) * CFrame.Angles(pitch, 0, roll))
			else
				bobbers[inst] = nil
			end
		end

		for inst, sp in pairs(spinners) do
			if sp.model.Parent then
				local hover = math.sin(t * 2.4 + sp.phase) * 0.35
				sp.model:PivotTo(sp.baseCF * CFrame.new(0, hover, 0) * CFrame.Angles(0, t * sp.speed + sp.phase, 0))
			else
				spinners[inst] = nil
			end
		end

		for inst, cl in pairs(clouds) do
			if cl.model.Parent then
				cl.offset = (cl.offset + cl.speed * dt) % cl.spanX
				local shift = cl.offset - cl.spanX * 0.5
				cl.model:PivotTo(cl.baseCF + Vector3.new(shift, 0, 0))
			else
				clouds[inst] = nil
			end
		end

		for inst, lb in pairs(lighthouseBeams) do
			if lb.part.Parent then
				lb.part.CFrame = lb.baseCF * CFrame.Angles(0, t * 0.42, 0)
			else
				lighthouseBeams[inst] = nil
			end
		end

		-- Gentle Harbor Shoreline Foam wave lapping (pure horizontal Z lap + soft opacity breathing; never dips into water!)
		for inst, sf in pairs(shoreFoams) do
			if sf.part.Parent then
				local wave = math.sin(t * 1.45 + sf.phase)
				sf.part.Position = sf.basePos + Vector3.new(0, 0, wave * 0.30 * sf.dirZ)
				sf.part.Transparency = 0.28 - wave * 0.08
			else
				shoreFoams[inst] = nil
			end
		end

		-- Level 9 & Level 10 Animated Landmarks: Spinning 3D Celestial Orbital Rings & Floating/Gliding Mythic Objects!
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil

		for inst, orb in pairs(orbitalRings) do
			if orb.model.Parent then
				if not camPos or (camPos - orb.baseCF.Position).Magnitude <= 180 then
					orb.model:PivotTo(orb.baseCF * CFrame.Angles(0, t * orb.speed + orb.phase, 0))
				end
			else
				orbitalRings[inst] = nil
			end
		end

		for inst, fl in pairs(stallFloaters) do
			if fl.inst.Parent then
				if not camPos or (camPos - fl.baseCF.Position).Magnitude <= 165 then
					local bob = math.sin(t * fl.bobSpeed + fl.phase) * fl.bobAmp
					local swayX = if fl.swayX ~= 0 then math.sin(t * (fl.bobSpeed * 0.55) + fl.phase) * fl.swayX else 0
					local pitch = if fl.pitchAmp ~= 0 then math.cos(t * fl.bobSpeed + fl.phase) * fl.pitchAmp else 0
					local yaw = if fl.spinSpeed ~= 0 then t * fl.spinSpeed + fl.phase else 0
					local roll = if fl.swayX ~= 0 then -math.cos(t * (fl.bobSpeed * 0.55) + fl.phase) * math.rad(10) else 0
					local targetCF = fl.baseCF * CFrame.new(swayX, bob, 0) * CFrame.Angles(pitch, yaw, roll)
					if fl.isModel then
						(fl.inst :: Model):PivotTo(targetCF)
					else
						(fl.inst :: BasePart).CFrame = targetCF
					end
				end
			else
				stallFloaters[inst] = nil
			end
		end

		-- Live 3D Rainbow / Glitched color-shimmer on held mutated trophy fish!
		for inst, entry in pairs(mutatedFish3D) do
			if entry.model.Parent then
				if entry.mutId == "Rainbow" then
					local baseHue = (t * 0.28 + entry.phase) % 1
					for idx, part in ipairs(entry.parts) do
						if part.Parent then
							part.Color = Color3.fromHSV((baseHue + idx * 0.045) % 1, 0.72, 1.0)
						end
					end
				elseif entry.mutId == "Glitched" then
					local pulse = math.floor((t * 7.0 + entry.phase) % 5)
					for idx, part in ipairs(entry.parts) do
						if part.Parent then
							local pick = (pulse + idx) % 3
							if pick == 0 then
								part.Color = Color3.fromRGB(0, 255, 224)
							elseif pick == 1 then
								part.Color = Color3.fromRGB(255, 56, 214)
							else
								part.Color = Color3.fromRGB(235, 255, 255)
							end
						end
					end
				end
			else
				mutatedFish3D[inst] = nil
			end
		end

		-- Gliding coastal seagulls circling above the Harbor skyline
		for _, g in ipairs(seagulls) do
			local body = g.model.PrimaryPart
			if g.model.Parent and body then
				g.angle += g.speed * dt
				local x = g.center.X + math.cos(g.angle) * g.radiusX
				local z = g.center.Z + math.sin(g.angle) * g.radiusZ
				local y = g.center.Y + math.sin(t * 0.85 + g.phase) * 2.4
				local step = if g.speed > 0 then 0.08 else -0.08
				local nx = g.center.X + math.cos(g.angle + step) * g.radiusX
				local nz = g.center.Z + math.sin(g.angle + step) * g.radiusZ
				local bank = (if g.speed > 0 then -1 else 1) * math.rad(14)
				local bodyCF = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(nx, y, nz)) * CFrame.Angles(0, 0, bank)
				body.CFrame = bodyCF
				local beak = g.model:FindFirstChild("Beak")
				if beak and beak:IsA("BasePart") then
					beak.CFrame = bodyCF * CFrame.new(0, -0.04, -1.35)
				end
				-- Smooth alternating glide & slow wing-flap cycle
				local flapCycle = math.max(0, math.sin(t * 0.65 + g.phase))
				local flap = math.sin(t * 7.2 + g.phase) * math.rad(24) * flapCycle + math.rad(8) * (1 - flapCycle)
				g.wingL.CFrame = bodyCF * CFrame.new(-1.35, math.sin(flap) * 0.55, 0.05) * CFrame.Angles(0, 0, -flap)
				g.wingR.CFrame = bodyCF * CFrame.new(1.35, math.sin(flap) * 0.55, 0.05) * CFrame.Angles(0, 0, flap)
			end
		end
	end)
end

return DioramaMotionController
