--!strict

-- Server-authoritative Story NPC spawner + TalkToNpc + Messina Company Export Desk (+10% Bonus!).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NpcsConfig = require(Shared.Config.Npcs)
local QuestConfig = require(Shared.Config.Quest)
local ShipwrightsConfig = require(Shared.Config.Shipwrights)
local Net = require(Shared.Net)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local QuestService = require(script.Parent.QuestService)

local NpcService = {}

local npcsFolder: Folder

local function attachNpcPart(rig: Model, parentPart: BasePart, name: string, size: Vector3, relCF: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = "NpcGear_" .. name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = parentPart.CFrame * relCF
	p.Parent = rig
	local w = Instance.new("WeldConstraint")
	w.Part0 = parentPart
	w.Part1 = p
	w.Parent = p
	return p
end

local function attachNpcSignatureGear(rig: Model, npcId: string)
	local head = rig:FindFirstChild("Head")
	local hand = rig:FindFirstChild("RightHand") or rig:FindFirstChild("Right Arm")
	if not head or not head:IsA("BasePart") then
		return
	end
	local C_GOLD = Color3.fromRGB(238, 192, 72)
	local C_NAVY = Color3.fromRGB(28, 54, 96)
	local C_WOOD = Color3.fromRGB(142, 92, 48)
	if npcId == "HarbormasterBarnaby" then
		attachNpcPart(rig, head, "CapBrim", Vector3.new(1.5, 0.14, 1.8), CFrame.new(0, 0.56, -0.18), C_NAVY)
		attachNpcPart(rig, head, "CapCrown", Vector3.new(1.38, 0.42, 1.38), CFrame.new(0, 0.78, 0), C_NAVY)
		attachNpcPart(rig, head, "CapBand", Vector3.new(1.42, 0.12, 1.42), CFrame.new(0, 0.64, 0), C_GOLD, Enum.Material.Metal)
		if hand and hand:IsA("BasePart") then
			attachNpcPart(rig, hand, "Ledger", Vector3.new(0.85, 0.18, 1.05), CFrame.new(0, -0.22, -0.35), Color3.fromRGB(112, 58, 36))
		end
	elseif npcId == "CaptainMaris" then
		attachNpcPart(rig, head, "CapBrim", Vector3.new(1.6, 0.14, 1.85), CFrame.new(0, 0.56, -0.22), Color3.fromRGB(24, 34, 58))
		attachNpcPart(rig, head, "CapCrown", Vector3.new(1.44, 0.46, 1.44), CFrame.new(0, 0.80, 0), Color3.fromRGB(24, 34, 58))
		attachNpcPart(rig, head, "CapCrest", Vector3.new(0.32, 0.24, 0.12), CFrame.new(0, 0.78, -0.74), C_GOLD, Enum.Material.Metal)
		if hand and hand:IsA("BasePart") then
			attachNpcPart(rig, hand, "Spyglass", Vector3.new(0.24, 0.24, 1.25), CFrame.new(0, -0.15, -0.45), C_GOLD, Enum.Material.Metal)
		end
	elseif npcId == "OldAnglerSal" then
		attachNpcPart(rig, head, "StrawBrim", Vector3.new(2.2, 0.14, 2.2), CFrame.new(0, 0.54, 0), Color3.fromRGB(218, 186, 108))
		attachNpcPart(rig, head, "StrawCrown", Vector3.new(1.35, 0.44, 1.35), CFrame.new(0, 0.76, 0), Color3.fromRGB(204, 170, 92))
		attachNpcPart(rig, head, "StrawBand", Vector3.new(1.38, 0.12, 1.38), CFrame.new(0, 0.62, 0), Color3.fromRGB(54, 108, 72))
		attachNpcPart(rig, head, "Beard", Vector3.new(0.95, 0.48, 0.35), CFrame.new(0, -0.32, -0.45), Color3.fromRGB(232, 232, 236))
		if hand and hand:IsA("BasePart") then
			attachNpcPart(rig, hand, "BambooRod", Vector3.new(0.14, 0.14, 4.2), CFrame.new(0, 0.25, -1.6) * CFrame.Angles(math.rad(28), 0, 0), C_WOOD)
		end
	elseif npcId == "DirectorLorenzo" then
		attachNpcPart(rig, head, "MercBrim", Vector3.new(1.75, 0.14, 1.75), CFrame.new(0, 0.56, 0), Color3.fromRGB(118, 34, 42))
		attachNpcPart(rig, head, "MercCrown", Vector3.new(1.32, 0.48, 1.32), CFrame.new(0, 0.80, 0), Color3.fromRGB(118, 34, 42))
		attachNpcPart(rig, head, "MercBand", Vector3.new(1.36, 0.12, 1.36), CFrame.new(0, 0.64, 0), C_GOLD, Enum.Material.Metal)
	elseif npcId == "KeeperElena" then
		attachNpcPart(rig, head, "KeeperCap", Vector3.new(1.42, 0.44, 1.42), CFrame.new(0, 0.72, 0), Color3.fromRGB(48, 132, 158))
		attachNpcPart(rig, head, "KeeperBrim", Vector3.new(1.46, 0.12, 1.72), CFrame.new(0, 0.55, -0.18), Color3.fromRGB(36, 98, 124))
		if hand and hand:IsA("BasePart") then
			attachNpcPart(rig, hand, "LanternFrame", Vector3.new(0.45, 0.62, 0.45), CFrame.new(0, -0.45, -0.35), C_GOLD, Enum.Material.Metal)
			attachNpcPart(rig, hand, "LanternGlow", Vector3.new(0.32, 0.40, 0.32), CFrame.new(0, -0.45, -0.35), Color3.fromRGB(255, 224, 128), Enum.Material.Neon)
		end
	elseif npcId == "ExplorerSofia" then
		attachNpcPart(rig, head, "ExpBrim", Vector3.new(2.05, 0.14, 2.05), CFrame.new(0, 0.55, 0), Color3.fromRGB(158, 118, 76))
		attachNpcPart(rig, head, "ExpCrown", Vector3.new(1.34, 0.46, 1.34), CFrame.new(0, 0.78, 0), Color3.fromRGB(138, 98, 60))
		attachNpcPart(rig, head, "ExpBand", Vector3.new(1.38, 0.12, 1.38), CFrame.new(0, 0.64, 0), Color3.fromRGB(142, 92, 168))
		if hand and hand:IsA("BasePart") then
			attachNpcPart(rig, hand, "RelicCrystal", Vector3.new(0.44, 0.64, 0.44), CFrame.new(0, -0.15, -0.35) * CFrame.Angles(math.rad(18), 0, math.rad(15)), Color3.fromRGB(196, 118, 255), Enum.Material.Neon)
		end
	elseif npcId == "OldExplorerRemo" then
		attachNpcPart(rig, head, "ExpBrim", Vector3.new(2.15, 0.14, 2.15), CFrame.new(0, 0.55, 0), Color3.fromRGB(134, 102, 68))
		attachNpcPart(rig, head, "ExpCrown", Vector3.new(1.36, 0.44, 1.36), CFrame.new(0, 0.77, 0), Color3.fromRGB(116, 86, 56))
		attachNpcPart(rig, head, "ExpBand", Vector3.new(1.40, 0.12, 1.40), CFrame.new(0, 0.64, 0), C_GOLD, Enum.Material.Metal)
		attachNpcPart(rig, head, "CompassPin", Vector3.new(0.24, 0.24, 0.10), CFrame.new(0, 0.78, -0.71), C_GOLD, Enum.Material.Metal)
		attachNpcPart(rig, head, "Beard", Vector3.new(0.92, 0.46, 0.34), CFrame.new(0, -0.32, -0.44), Color3.fromRGB(214, 214, 220))
		if hand and hand:IsA("BasePart") then
			attachNpcPart(rig, hand, "WalkingStaff", Vector3.new(0.18, 4.4, 0.18), CFrame.new(0, -0.45, -0.38) * CFrame.Angles(math.rad(10), 0, 0), C_WOOD)
			attachNpcPart(rig, hand, "StaffCap", Vector3.new(0.24, 0.22, 0.24), CFrame.new(0, 1.72, -0.76) * CFrame.Angles(math.rad(10), 0, 0), C_GOLD, Enum.Material.Metal)
		end
		local lHand = rig:FindFirstChild("LeftHand") or rig:FindFirstChild("Left Arm")
		if lHand and lHand:IsA("BasePart") then
			attachNpcPart(rig, lHand, "RolledMap", Vector3.new(0.28, 0.28, 1.15), CFrame.new(0, -0.18, -0.32) * CFrame.Angles(math.rad(15), 0, 0), Color3.fromRGB(238, 224, 186))
			attachNpcPart(rig, lHand, "MapRibbon", Vector3.new(0.32, 0.32, 0.14), CFrame.new(0, -0.18, -0.32) * CFrame.Angles(math.rad(15), 0, 0), Color3.fromRGB(186, 48, 48))
		end
	elseif string.sub(npcId, 1, 11) == "Shipwright_" then
		attachNpcPart(rig, head, "CapBrim", Vector3.new(1.5, 0.14, 1.8), CFrame.new(0, 0.56, -0.18), Color3.fromRGB(48, 72, 108))
		attachNpcPart(rig, head, "CapCrown", Vector3.new(1.38, 0.42, 1.38), CFrame.new(0, 0.78, 0), Color3.fromRGB(48, 72, 108))
		attachNpcPart(rig, head, "CapBand", Vector3.new(1.42, 0.12, 1.42), CFrame.new(0, 0.64, 0), C_GOLD, Enum.Material.Metal)
		if hand and hand:IsA("BasePart") then
			attachNpcPart(rig, hand, "MalletHandle", Vector3.new(0.16, 0.16, 1.4), CFrame.new(0, -0.20, -0.35), C_WOOD)
			attachNpcPart(rig, hand, "MalletHead", Vector3.new(0.46, 0.42, 0.72), CFrame.new(0, -0.20, -1.02), C_GOLD, Enum.Material.Metal)
		end
	end
end

local function resolveGroundedNpcCFrame(rig: Model, spec: NpcsConfig.NpcSpec): CFrame
	local origin = Vector3.new(spec.position.X, spec.position.Y + 8, spec.position.Z)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { rig }
	rp.IgnoreWater = true
	local floorY = spec.position.Y
	for _ = 1, 5 do
		local hit = workspace:Raycast(origin, Vector3.new(0, -24, 0), rp)
		if not hit then
			break
		end
		if hit.Instance:IsA("BasePart") and hit.Instance.CanCollide and hit.Instance.Transparency < 0.95 then
			floorY = hit.Position.Y
			break
		end
		local nextList = table.clone(rp.FilterDescendantsInstances)
		table.insert(nextList, hit.Instance)
		rp.FilterDescendantsInstances = nextList
		origin = hit.Position - Vector3.new(0, 0.05, 0)
	end
	local hum = rig:FindFirstChildOfClass("Humanoid")
	local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hipH = if hum and hum.HipHeight > 0.2 then hum.HipHeight else 2.0
	local halfH = if hrp then hrp.Size.Y * 0.5 else 1.0
	local rootPos = Vector3.new(spec.position.X, floorY + hipH + halfH, spec.position.Z)
	if spec.lookAt then
		local tgt = Vector3.new(spec.lookAt.X, rootPos.Y, spec.lookAt.Z)
		if (tgt - rootPos).Magnitude > 0.5 then
			return CFrame.lookAt(rootPos, tgt)
		end
	end
	return CFrame.new(rootPos) * CFrame.Angles(0, math.rad(spec.yawDeg), 0)
end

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
		bb.StudsOffset = Vector3.new(0, 4.4, 0)
		bb.MaxDistance = 120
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

	local cf = resolveGroundedNpcCFrame(rig, spec)
	rig:PivotTo(cf)
	attachNpcSignatureGear(rig, spec.id)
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

	-- Spawn Messina Island Shipwrights in workspace.ShipwrightNpcs with dedicated ShipwrightDockPrompt
	local shipwrightFolder = Instance.new("Folder")
	shipwrightFolder.Name = "ShipwrightNpcs"
	shipwrightFolder.Parent = workspace
	for _, dock in ipairs(ShipwrightsConfig.List) do
		local swSpec: NpcsConfig.NpcSpec = {
			id = "Shipwright_" .. dock.id,
			name = dock.npcName,
			title = dock.npcTitle,
			zone = "Messina",
			position = dock.npcPosition,
			lookAt = dock.lookAt,
			yawDeg = dock.yawDeg,
			shirtColor = dock.shirtColor,
			pantsColor = dock.pantsColor,
			hatId = 0,
			hairId = 0,
			greeting = "",
			loreLines = {},
			idleLines = {},
			postStoryLines = {},
		}
		local rig = buildNpcRig(swSpec)
		rig.Name = dock.id
		local hrp = rig:FindFirstChild("HumanoidRootPart")
		local oldPrompt = if hrp then hrp:FindFirstChild("TalkNpcPrompt") else nil
		if oldPrompt and oldPrompt:IsA("ProximityPrompt") then
			oldPrompt:Destroy()
		end
		if hrp then
			local swPrompt = Instance.new("ProximityPrompt")
			swPrompt.Name = "ShipwrightDockPrompt"
			swPrompt.ActionText = "Open Dockyard"
			swPrompt.ObjectText = dock.islandName .. " Shipwright"
			swPrompt.HoldDuration = 0
			swPrompt.MaxActivationDistance = 14
			swPrompt.RequiresLineOfSight = false
			swPrompt.Style = Enum.ProximityPromptStyle.Custom
			swPrompt:SetAttribute("DockId", dock.id)
			swPrompt.Parent = hrp
		end
		rig.Parent = shipwrightFolder
	end

	Net.get("TalkToNpc").OnServerEvent:Connect(function(player, npcId)
		if not RateLimiter.allow(player, "TalkToNpc", 0.35) or type(npcId) ~= "string" then
			return
		end
		local spec = NpcsConfig.ById[npcId]
		if not spec or spec.isAmbientGuide == true then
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
		DataService.syncClient(player)
		DataService.saveNow(player)
		Net.get("SellFeedback"):FireClient(player, {
			count = soldCount,
			earned = totalVal,
			source = "MessinaExport",
		})
	end)

	-- Wholesome Beggar NPC ("Old Matteo") coin toss: $50 -> +35 XP blessing (capped at 5 XP blessings/day!)
	local beggarPos = Vector3.new(3744, 7.2, -4270)
	local MAX_DAILY_BEGGAR_XP_TIPS = 5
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
		local dayKey = QuestConfig.getDailyMissionDayKey()
		if data.dailyBeggarXpDay ~= dayKey then
			data.dailyBeggarXpDay = dayKey
			data.dailyBeggarXpCount = 0
		end
		local curCount = math.max(0, math.floor(tonumber(data.dailyBeggarXpCount) or 0))
		local xpAwarded = 0
		if curCount < MAX_DAILY_BEGGAR_XP_TIPS then
			curCount += 1
			data.dailyBeggarXpCount = curCount
			xpAwarded = 35
			DataService.addXp(player, xpAwarded)
		end
		DataService.syncClient(player)
		Net.get("SellFeedback"):FireClient(player, {
			source = "MessinaBeggarTip",
			tipCount = curCount,
			maxDailyXpTips = MAX_DAILY_BEGGAR_XP_TIPS,
			xp = xpAwarded,
		})
	end)
end

function NpcService.Start() end

return NpcService
