--!strict

-- Lightweight MagicaVoxel Living Diorama Controller:
-- 1. Night-Tide Reactive Lanterns ("NightLanternLight" & "NightLantern") smoothly glow warm amber at dusk/night!
-- 2. Rotating Coral Lighthouse Beam ("LighthouseBeamPivot") sweeps across the sea!
-- 3. Wave-Bobbing Ocean Channel Buoys & Harbor Charter Boat ("WaveBobber")!
-- 4. Gently Spinning Fusion Station Fish & Crystal Core ("FusionSpinner")!
-- 5. Slowly Drifting MagicaVoxel Cumulus Clouds ("VoxelCloud")!

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local DioramaMotionController = {}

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

local bobbers: { [Instance]: BobEntry } = {}
local spinners: { [Instance]: SpinEntry } = {}
local clouds: { [Instance]: CloudEntry } = {}
local lighthouseBeams: { [Instance]: { part: BasePart, baseCF: CFrame } } = {}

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
				inst.Color = baseCol:Lerp(Color3.fromRGB(255, 244, 186), 0.22)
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

function DioramaMotionController.Init()
	for _, inst in ipairs(CollectionService:GetTagged("WaveBobber")) do registerBobber(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("FusionSpinner")) do registerSpinner(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("VoxelCloud")) do registerCloud(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("LighthouseBeamPivot")) do registerLighthouseBeam(inst) end

	CollectionService:GetInstanceAddedSignal("WaveBobber"):Connect(registerBobber)
	CollectionService:GetInstanceRemovedSignal("WaveBobber"):Connect(function(inst) bobbers[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("FusionSpinner"):Connect(registerSpinner)
	CollectionService:GetInstanceRemovedSignal("FusionSpinner"):Connect(function(inst) spinners[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("VoxelCloud"):Connect(registerCloud)
	CollectionService:GetInstanceRemovedSignal("VoxelCloud"):Connect(function(inst) clouds[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("LighthouseBeamPivot"):Connect(registerLighthouseBeam)
	CollectionService:GetInstanceRemovedSignal("LighthouseBeamPivot"):Connect(function(inst) lighthouseBeams[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("NightLanternLight"):Connect(function()
		syncLanterns(workspace:GetAttribute("IsNightTide") == true)
	end)

	syncLanterns(workspace:GetAttribute("IsNightTide") == true)
	workspace:GetAttributeChangedSignal("IsNightTide"):Connect(function()
		syncLanterns(workspace:GetAttribute("IsNightTide") == true)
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
	end)
end

return DioramaMotionController
