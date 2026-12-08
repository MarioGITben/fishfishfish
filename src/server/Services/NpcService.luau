--!strict

-- Server-authoritative Story NPC spawner + TalkToNpc + Messina Company Export Desk (+10% Bonus!).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NpcsConfig = require(Shared.Config.Npcs)
local Net = require(Shared.Net)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local QuestService = require(script.Parent.QuestService)

local NpcService = {}

local npcsFolder: Folder

local function buildNpcRig(spec: NpcsConfig.NpcSpec): Model
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = Color3.fromRGB(238, 198, 166)
	desc.TorsoColor = spec.shirtColor
	desc.LeftArmColor = spec.shirtColor
	desc.RightArmColor = spec.shirtColor
	desc.LeftLegColor = spec.pantsColor
	desc.RightLegColor = spec.pantsColor

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	desc:Destroy()

	local rig: Model
	if ok and model and model:IsA("Model") then
		rig = model
	else
		rig = Instance.new("Model")
		local body = Instance.new("Part")
		body.Name = "HumanoidRootPart"
		body.Size = Vector3.new(2, 4.5, 1.2)
		body.Color = spec.shirtColor
		body.Material = Enum.Material.SmoothPlastic
		body.Parent = rig
		rig.PrimaryPart = body
	end

	rig.Name = spec.id
	rig:SetAttribute("NpcId", spec.id)

	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = d.Name == "HumanoidRootPart"
			d.CastShadow = false
		end
	end

	local hrp = rig:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		rig.PrimaryPart = hrp
		local hum = rig:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			hum.AutoRotate = false
		end

		local bb = Instance.new("BillboardGui")
		bb.Name = "NpcOverhead"
		bb.Size = UDim2.fromOffset(190, 48)
		bb.StudsOffset = Vector3.new(0, 4.2, 0)
		bb.MaxDistance = 85
		bb.AlwaysOnTop = false
		bb.Parent = hrp

		local marker = Instance.new("TextLabel")
		marker.Name = "QuestMarker"
		marker.Size = UDim2.fromOffset(32, 22)
		marker.Position = UDim2.new(0.5, 0, 0, -4)
		marker.AnchorPoint = Vector2.new(0.5, 0)
		marker.BackgroundTransparency = 1
		marker.Text = ""
		marker.TextColor3 = Color3.fromRGB(255, 224, 72)
		marker.TextStrokeTransparency = 0.15
		marker.TextScaled = true
		marker.Font = Enum.Font.GothamBold
		marker.Parent = bb

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Name = "NpcName"
		nameLbl.Size = UDim2.new(1, 0, 0, 20)
		nameLbl.Position = UDim2.fromOffset(0, 16)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text = spec.name
		nameLbl.TextColor3 = Color3.fromRGB(255, 248, 224)
		nameLbl.TextStrokeTransparency = 0.2
		nameLbl.TextScaled = true
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.Parent = bb

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Name = "NpcTitle"
		titleLbl.Size = UDim2.new(1, 0, 0, 14)
		titleLbl.Position = UDim2.fromOffset(0, 34)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Text = spec.title
		titleLbl.TextColor3 = if spec.zone == "Messina"
			then Color3.fromRGB(118, 236, 255)
			else Color3.fromRGB(168, 224, 152)
		titleLbl.TextStrokeTransparency = 0.25
		titleLbl.TextScaled = true
		titleLbl.Font = Enum.Font.Gotham
		titleLbl.Parent = bb

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "TalkNpcPrompt"
		prompt.ActionText = "Talk"
		prompt.ObjectText = spec.name
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("NpcId", spec.id)
		prompt.Parent = hrp
	end

	local cf = CFrame.new(spec.position + Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, math.rad(spec.yawDeg), 0)
	rig:PivotTo(cf)
	return rig
end

function NpcService.Init()
	npcsFolder = Instance.new("Folder")
	npcsFolder.Name = "StoryNpcs"
	npcsFolder.Parent = workspace

	for _, spec in ipairs(NpcsConfig.List) do
		local rig = buildNpcRig(spec)
		rig.Parent = npcsFolder
	end

	Net.get("TalkToNpc").OnServerEvent:Connect(function(player, npcId)
		if not RateLimiter.allow(player, "TalkToNpc", 0.35) or type(npcId) ~= "string" then
			return
		end
		local spec = NpcsConfig.ById[npcId]
		if not spec then
			return
		end
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hrp or (hrp.Position - spec.position).Magnitude > 28 then
			return
		end
		QuestService.onNpcTalked(player, npcId)
	end)

	-- Messina Trading Co. Export Desk (+10% Bonus on unlocked bag fish once Company Ch.2 is completed!)
	Net.get("SellToMessinaCompany").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "SellToMessinaCompany", 0.6) then
			return
		end
		local data = DataService.get(player)
		if not data then
			return
		end
		if (tonumber(data.companyQuestIndex) or 1) < 3 then
			Net.get("ActionError"):FireClient(player, {
				code = "ExportLocked",
				message = "Complete Messina Contract Ch. 2 (Welcome to Messina Co.) to unlock Export Desk!",
			})
			return
		end
		local spec = NpcsConfig.ById.DirectorLorenzo
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hrp or not spec or (hrp.Position - spec.position).Magnitude > 30 then
			Net.get("ActionError"):FireClient(player, {
				code = "TooFarExport",
				message = "Stand near Director Lorenzo at Messina HQ to export fish!",
			})
			return
		end

		local kept: { DataService.CaughtFish } = {}
		local soldCount = 0
		local totalVal = 0
		for _, fish in ipairs(data.bagContents) do
			if fish.locked == true then
				table.insert(kept, fish)
			else
				soldCount += 1
				totalVal += math.max(1, math.floor((tonumber(fish.value) or 1) * 1.10 + 0.5))
			end
		end
		if soldCount <= 0 then
			Net.get("ActionError"):FireClient(player, {
				code = "NoUnlockedFish",
				message = "No unlocked fish in your Bag to export!",
			})
			return
		end

		data.bagContents = kept
		DataService.addMoney(player, totalVal)
		data.stats.totalEarned = (data.stats.totalEarned or 0) + totalVal
		DataService.syncClient(player)
		DataService.saveNow(player)
		Net.get("SellFeedback"):FireClient(player, {
			count = soldCount,
			earned = totalVal,
			source = "MessinaExport",
		})
	end)

	-- Wholesome Beggar NPC ("Old Matteo") coin toss: $50 -> +35 XP blessing!
	local beggarPos = Vector3.new(3744, 7.2, -4270)
	local beggarTipsByPlayer: { [Player]: number } = {}
	Net.get("TipMessinaBeggar").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "TipMessinaBeggar", 2.0) then
			return
		end
		local data = DataService.get(player)
		if not data then
			return
		end
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hrp or (hrp.Position - beggarPos).Magnitude > 30 then
			return
		end
		if (tonumber(data.money) or 0) < 50 then
			Net.get("ActionError"):FireClient(player, {
				code = "NotEnoughCoins",
				message = "You need $50 to toss a coin to Old Matteo!",
			})
			return
		end
		data.money -= 50
		DataService.addXp(player, 35)
		local count = (beggarTipsByPlayer[player] or 0) + 1
		beggarTipsByPlayer[player] = count
		DataService.syncClient(player)
		Net.get("SellFeedback"):FireClient(player, {
			source = "MessinaBeggarTip",
			tipCount = count,
			xp = 35,
		})
	end)
end

function NpcService.Start() end

return NpcService
