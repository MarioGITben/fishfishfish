--!strict

-- Procedural R6 Swimming & Swim-Idle Animation Controller:
-- • Roblox's default R6 Animate script lacks `swim` / `swimidle` tracks, causing R6 avatars to freeze or
--   lock in a stiff standing/toolnone pose in Terrain Water.
-- • Drives smooth freestyle swimming & gentle treading-water idle via Motor6D.Transform on RunService.Stepped
--   (after Animator) for the local player and nearby remote R6 characters, blending cleanly on entry/exit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PerfConfig = require(Shared.Config.PerfConfig)

local localPlayer = Players.LocalPlayer

local R6SwimController = {}

type R6JointCache = {
	char: Model,
	hum: Humanoid,
	hrp: BasePart,
	rootJoint: Motor6D?,
	neck: Motor6D?,
	rShoulder: Motor6D?,
	lShoulder: Motor6D?,
	rHip: Motor6D?,
	lHip: Motor6D?,
	blend: number,
	phase: number,
	idlePhase: number,
}

local trackedRigs: { [Model]: R6JointCache } = {}

local function captureR6Joints(char: Model): R6JointCache?
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp or not hrp:IsA("BasePart") or hum.RigType ~= Enum.HumanoidRigType.R6 then
		return nil
	end
	local torso = char:FindFirstChild("Torso")
	local rj = hrp:FindFirstChild("RootJoint")
	local neck = if torso then torso:FindFirstChild("Neck") else nil
	local rs = if torso then torso:FindFirstChild("Right Shoulder") else nil
	local ls = if torso then torso:FindFirstChild("Left Shoulder") else nil
	local rh = if torso then torso:FindFirstChild("Right Hip") else nil
	local lh = if torso then torso:FindFirstChild("Left Hip") else nil

	return {
		char = char,
		hum = hum,
		hrp = hrp,
		rootJoint = if rj and rj:IsA("Motor6D") then rj else nil,
		neck = if neck and neck:IsA("Motor6D") then neck else nil,
		rShoulder = if rs and rs:IsA("Motor6D") then rs else nil,
		lShoulder = if ls and ls:IsA("Motor6D") then ls else nil,
		rHip = if rh and rh:IsA("Motor6D") then rh else nil,
		lHip = if lh and lh:IsA("Motor6D") then lh else nil,
		blend = 0,
		phase = 0,
		idlePhase = 0,
	}
end

local function clearJointTransforms(entry: R6JointCache)
	if entry.rootJoint and entry.rootJoint.Parent then
		entry.rootJoint.Transform = CFrame.new()
	end
	if entry.neck and entry.neck.Parent then
		entry.neck.Transform = CFrame.new()
	end
	if entry.rShoulder and entry.rShoulder.Parent then
		entry.rShoulder.Transform = CFrame.new()
	end
	if entry.lShoulder and entry.lShoulder.Parent then
		entry.lShoulder.Transform = CFrame.new()
	end
	if entry.rHip and entry.rHip.Parent then
		entry.rHip.Transform = CFrame.new()
	end
	if entry.lHip and entry.lHip.Parent then
		entry.lHip.Transform = CFrame.new()
	end
end

local function watchPlayer(player: Player)
	local function onChar(char: Model)
		task.defer(function()
			if not char.Parent then
				return
			end
			local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 4) :: Humanoid?
			if not hum or hum.RigType ~= Enum.HumanoidRigType.R6 then
				return
			end
			local entry = captureR6Joints(char)
			if entry then
				trackedRigs[char] = entry
			end
		end)
	end
	if player.Character then
		onChar(player.Character)
	end
	player.CharacterAdded:Connect(onChar)
	player.CharacterRemoving:Connect(function(char)
		trackedRigs[char] = nil
	end)
end

function R6SwimController.Init()
	for _, p in ipairs(Players:GetPlayers()) do
		watchPlayer(p)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(p)
		if p.Character then
			trackedRigs[p.Character] = nil
		end
	end)

	local frameIdx = 0
	RunService.Stepped:Connect(function(_, dt)
		frameIdx += 1
		local safeDt = math.min(dt, 0.05)
		local tier = PerfConfig.getTier(localPlayer)
		local maxDist = if tier >= 3 then 55 elseif tier == 2 then 85 elseif tier == 1 then 120 else 150
		local stepDiv = if tier >= 3 then 3 elseif tier == 2 then 2 else 1
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil

		for char, entry in pairs(trackedRigs) do
			if not char.Parent or not entry.hum.Parent or not entry.hrp.Parent then
				trackedRigs[char] = nil
				continue
			end

			local isLocal = (localPlayer.Character == char)
			if not isLocal then
				if stepDiv > 1 and (frameIdx % stepDiv) ~= 0 then
					continue
				end
				if camPos and (camPos - entry.hrp.Position).Magnitude > maxDist then
					if entry.blend > 0.001 then
						entry.blend = 0
						clearJointTransforms(entry)
					end
					continue
				end
			end

			local isSwimming = (entry.hum:GetState() == Enum.HumanoidStateType.Swimming) and entry.hum.Health > 0
			if isSwimming then
				entry.blend = math.min(1, entry.blend + safeDt / 0.14)
			else
				if entry.blend <= 0.001 then
					continue
				end
				entry.blend = math.max(0, entry.blend - safeDt / 0.14)
				if entry.blend <= 0.001 then
					entry.blend = 0
					clearJointTransforms(entry)
					continue
				end
			end

			local vel = entry.hrp.AssemblyLinearVelocity
			local horizSpeed = math.sqrt(vel.X * vel.X + vel.Z * vel.Z)
			local moveInput = entry.hum.MoveDirection.Magnitude
			local moveFrac = math.clamp(math.max(moveInput, (horizSpeed - 1.2) / 9.0), 0, 1)

			entry.phase += safeDt * (4.4 + moveFrac * 3.8)
			entry.idlePhase += safeDt * 2.5

			local p = entry.phase
			local ip = entry.idlePhase
			local b = entry.blend

			-- Blend between gentle upright treading-water idle and horizontal freestyle stroke
			local swimRoll = math.sin(p) * math.rad(11) * moveFrac
			local swimPitch = math.rad(-68 * moveFrac - 8 * (1 - moveFrac))
			local idleBobY = math.sin(ip) * 0.14 * (1 - moveFrac)
			local targetRoot = CFrame.new(0, idleBobY, 0) * CFrame.Angles(swimPitch, 0, swimRoll)

			local headPitch = math.rad(48 * moveFrac + 10 * (1 - moveFrac))
			local targetNeck = CFrame.Angles(headPitch, 0, -swimRoll * 0.5)

			-- Alternating freestyle overhead stroke when moving, gentle sculling when treading water
			local rSwimArm = CFrame.Angles(0, 0, math.rad(165) * moveFrac)
				* CFrame.Angles(math.sin(p) * math.rad(72 * moveFrac) + math.sin(ip) * math.rad(20 * (1 - moveFrac)), 0, math.rad(-18 * (1 - moveFrac)))
			local lSwimArm = CFrame.Angles(0, 0, math.rad(-165) * moveFrac)
				* CFrame.Angles(math.sin(p + math.pi) * math.rad(72 * moveFrac) + math.sin(ip + 0.6) * math.rad(20 * (1 - moveFrac)), 0, math.rad(18 * (1 - moveFrac)))

			-- Flutter kick when moving, soft treading kick when idle
			local kickAmp = math.rad(28 * moveFrac + 16 * (1 - moveFrac))
			local kickWave = math.sin(p * 1.8) * kickAmp
			local targetRHip = CFrame.Angles(0, 0, kickWave)
			local targetLHip = CFrame.Angles(0, 0, kickWave)

			if entry.rootJoint and entry.rootJoint.Parent then
				entry.rootJoint.Transform = CFrame.new():Lerp(targetRoot, b)
			end
			if entry.neck and entry.neck.Parent then
				entry.neck.Transform = CFrame.new():Lerp(targetNeck, b)
			end
			if entry.rShoulder and entry.rShoulder.Parent then
				entry.rShoulder.Transform = CFrame.new():Lerp(rSwimArm, b)
			end
			if entry.lShoulder and entry.lShoulder.Parent then
				entry.lShoulder.Transform = CFrame.new():Lerp(lSwimArm, b)
			end
			if entry.rHip and entry.rHip.Parent then
				entry.rHip.Transform = CFrame.new():Lerp(targetRHip, b)
			end
			if entry.lHip and entry.lHip.Parent then
				entry.lHip.Transform = CFrame.new():Lerp(targetLHip, b)
			end
		end
	end)
end

return R6SwimController
