--!strict

-- Builds a server-side pool of 16 real Roblox R15 Avatar rigs from curated free catalog outfits.
-- Stored in ReplicatedStorage.Assets.CustomerRigs so all clients can clone & animate NPCs locally
-- with zero server Humanoid physics cost.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomersConfig = require(Shared.Config.Customers)

local CustomerRigService = {}

local rigsFolder: Folder
local builtCount = 0
local rng = Random.new()

local function pickRandom<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function sanitizeRig(rig: Model, index: number)
	rig.Name = "Rig_" .. tostring(index)

	for _, desc in ipairs(rig:GetDescendants()) do
		if desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("Sound") then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.CastShadow = false
		end
	end

	local hrp = rig:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		hrp.Anchored = true
		rig.PrimaryPart = hrp
	end

	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.AutoRotate = false
		hum.WalkSpeed = 12
		if not hum:FindFirstChildOfClass("Animator") then
			local animator = Instance.new("Animator")
			animator.Parent = hum
		end
	end
end

local function createFallbackDescription(): HumanoidDescription
	local outfits = CustomersConfig.Outfits
	local skin = pickRandom(outfits.skinTones)
	local shirtColor = pickRandom(outfits.fallbackShirtColors)
	local pantsColor = Color3.fromRGB(54, 68, 92)

	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = skin
	desc.LeftArmColor = shirtColor
	desc.RightArmColor = shirtColor
	desc.TorsoColor = shirtColor
	desc.LeftLegColor = pantsColor
	desc.RightLegColor = pantsColor
	return desc
end

local function createCatalogDescription(): HumanoidDescription
	local outfits = CustomersConfig.Outfits
	local skin = pickRandom(outfits.skinTones)

	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = skin
	desc.TorsoColor = skin
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.LeftLegColor = skin
	desc.RightLegColor = skin

	desc.Shirt = pickRandom(outfits.shirts)
	desc.Pants = pickRandom(outfits.pants)
	desc.Face = pickRandom(outfits.faces)

	local hairId = pickRandom(outfits.hair)
	if hairId and hairId > 0 then
		desc.HairAccessory = tostring(hairId)
	end

	local hatId = pickRandom(outfits.hats)
	if hatId and hatId > 0 then
		desc.HatAccessory = tostring(hatId)
	end

	return desc
end

local function buildOneRig(index: number): Model?
	local desc = createCatalogDescription()
	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	desc:Destroy()

	if ok and rig and rig:IsA("Model") then
		sanitizeRig(rig, index)
		return rig
	end

	-- Fallback: plain R15 avatar with random body colors
	local fbDesc = createFallbackDescription()
	local ok2, fbRig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(fbDesc, Enum.HumanoidRigType.R15)
	end)
	fbDesc:Destroy()

	if ok2 and fbRig and fbRig:IsA("Model") then
		sanitizeRig(fbRig, index)
		return fbRig
	end

	warn("[CustomerRigService] Could not build R15 rig #" .. tostring(index) .. ": " .. tostring(rig))
	return nil
end

function CustomerRigService.getRigCount(): number
	return builtCount
end

function CustomerRigService.pickRandomRigIndex(customRng: Random?): number
	local r = customRng or rng
	local count = math.max(1, builtCount)
	return r:NextInteger(1, count)
end

function CustomerRigService.Init()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = "Assets"
		assets.Parent = ReplicatedStorage
	end

	local existing = assets:FindFirstChild("CustomerRigs")
	if existing then
		existing:Destroy()
	end

	rigsFolder = Instance.new("Folder")
	rigsFolder.Name = "CustomerRigs"
	rigsFolder:SetAttribute("RigsReady", false)
	rigsFolder.Parent = assets
end

local function buildVipRig(): Model?
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = Color3.fromRGB(255, 224, 184)
	desc.TorsoColor = Color3.fromRGB(255, 198, 42)
	desc.LeftArmColor = Color3.fromRGB(255, 206, 54)
	desc.RightArmColor = Color3.fromRGB(255, 206, 54)
	desc.LeftLegColor = Color3.fromRGB(246, 248, 255)
	desc.RightLegColor = Color3.fromRGB(246, 248, 255)
	desc.Face = 86487700

	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	desc:Destroy()
	if not ok or not rig or not rig:IsA("Model") then
		return nil
	end
	sanitizeRig(rig, 99)
	rig.Name = "Rig_VIP"

	-- Distinct chunky golden crown + soft sparkle aura on VIP Buyer!
	local head = rig:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local crown = Instance.new("Part")
		crown.Name = "VipCrown"
		crown.Size = Vector3.new(1.5, 0.55, 1.5)
		crown.Color = Color3.fromRGB(255, 214, 48)
		crown.Material = Enum.Material.Neon
		crown.CanCollide = false
		crown.Massless = true
		crown.CFrame = head.CFrame * CFrame.new(0, 0.78, 0)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = crown
		weld.Parent = crown
		crown.Parent = rig

		local sp = Instance.new("ParticleEmitter")
		sp.Color = ColorSequence.new(Color3.fromRGB(255, 226, 72), Color3.fromRGB(255, 255, 255))
		sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
		sp.Lifetime = NumberRange.new(0.45, 0.9)
		sp.Rate = 8
		sp.Speed = NumberRange.new(1.0, 2.2)
		sp.Parent = crown
	end
	return rig
end

function CustomerRigService.Start()
	task.spawn(function()
		local poolSize = CustomersConfig.PoolSize
		for i = 1, poolSize do
			local rig = buildOneRig(i)
			if rig then
				rig.Parent = rigsFolder
				builtCount += 1
			end
			if i % 2 == 0 then
				task.wait(0.05)
			end
		end
		local vipRig = buildVipRig()
		if vipRig then
			vipRig.Parent = rigsFolder
		end
		rigsFolder:SetAttribute("RigsReady", true)
		print(string.format("[CustomerRigService] Built %d/%d R15 customer avatar rigs + VIP rig", builtCount, poolSize))
	end)
end

return CustomerRigService
