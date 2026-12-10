--!strict

-- Global & Server Leaderboards Controller:
-- • Spawns the physical 3D Harbor Leaderboard Pavilion in Harbor Plaza with 3 live SurfaceGui boards
-- • Mounts the dark-slate Leaderboard SidePanel modal (Global Top 25 vs This Server, Richest / Catches / Level)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local HarborPropBuilder = require(Shared.Util.HarborPropBuilder)
local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)

local localPlayer = Players.LocalPlayer

local LeaderboardController = {}

type BoardEntry = {
	rank: number,
	userId: number,
	name: string,
	value: number,
}

type SyncPayload = {
	global: { [string]: { BoardEntry } },
	server: { [string]: { BoardEntry } },
	updatedAt: number,
	isGlobalLive: boolean?,
}

local panel: SidePanel.SidePanelHandle
local scroll: ScrollingFrame
local scopeButtons: { [string]: TextButton } = {}
local metricTabs: { [string]: { btn: TextButton, setActive: (boolean) -> () } } = {}
local searchQuery = ""
local podiumViewport: ViewportFrame? = nil
local podiumBannerLbl: TextLabel? = nil
local podiumTopLabels: { TextLabel } = {}
local standingTitleLbl: TextLabel? = nil
local standingRankLbl: TextLabel? = nil
local standingStatLbl: TextLabel? = nil
local standingGapLbl: TextLabel? = nil

local activeScope: "global" | "server" = "global"
local activeMetric: "TotalEarned" | "TotalCatches" | "Level" = "TotalEarned"
local latestData: SyncPayload? = nil
local avatarCache: { [number]: string } = {}
local lastRequestAt = 0

local pavilionModel: Model? = nil
local pavilionBoards: { [string]: { rows: { TextLabel }, titleLabel: TextLabel } }? = nil
local podiumAnchors: { CFrame }? = nil
local podiumLabels: { TextLabel }? = nil
local podiumStatues: { [number]: { userId: number, model: Model, animConn: RBXScriptConnection? } } = {}
local avatarDescCache: { [number]: HumanoidDescription } = {}
local podiumRefreshToken = 0

local METRIC_SPECS = {
	{ id = "TotalEarned", label = "RICHEST", icon3D = "MoneyBag", statTitle = "Total Wealth", color = Palette.Colors.Success },
	{ id = "TotalCatches", label = "CATCHES", icon3D = "CatchNet", statTitle = "Total Catches", color = Palette.Colors.HeaderSky },
	{ id = "Level", label = "LEVEL", icon3D = "LevelMedal", statTitle = "Angler Level", color = Palette.Colors.HeaderGold },
}

local function formatMetricValue(metric: string, val: number): string
	if metric == "TotalEarned" then
		return Format.money(val)
	elseif metric == "Level" then
		return string.format("Lv.%d", math.max(1, math.floor(val)))
	else
		return string.format("%s", tostring(math.floor(val)))
	end
end

local function loadAvatarThumb(userId: number, img: ImageLabel)
	if userId <= 0 then
		return
	end
	if avatarCache[userId] then
		img.Image = avatarCache[userId]
		return
	end
	task.spawn(function()
		local ok, url = pcall(function()
			return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size60x60)
		end)
		if ok and type(url) == "string" and url ~= "" then
			avatarCache[userId] = url
			if img.Parent then
				img.Image = url
			end
		end
	end)
end

local function normalizeR6Description(desc: HumanoidDescription, rank: number): HumanoidDescription
	desc.HeightScale = 1
	desc.WidthScale = 1
	desc.DepthScale = 1
	desc.HeadScale = 1
	desc.BodyTypeScale = 0
	desc.ProportionScale = 0
	-- If a player only wore R15 3D layered clothing, give their R6 statue a clean harbor outfit fallback
	if desc.Shirt == 0 then
		desc.TorsoColor = if rank == 1
			then Color3.fromRGB(218, 162, 42)
			elseif rank == 2 then Color3.fromRGB(72, 128, 198)
			else Color3.fromRGB(162, 92, 54)
		desc.LeftArmColor = desc.TorsoColor
		desc.RightArmColor = desc.TorsoColor
	end
	if desc.Pants == 0 then
		desc.LeftLegColor = Color3.fromRGB(38, 46, 62)
		desc.RightLegColor = Color3.fromRGB(38, 46, 62)
	end
	return desc
end

local function sanitizeR6StatueRig(rig: Model, rank: number)
	rig.Name = "PodiumStatue_" .. tostring(rank)
	local hrp = rig:FindFirstChild("HumanoidRootPart")
	for _, desc in ipairs(rig:GetDescendants()) do
		if desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("Sound") then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			-- Anchor ONLY HumanoidRootPart so R6 Motor6D joints animate cleanly!
			desc.Anchored = (desc == hrp)
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.Massless = (desc ~= hrp)
		end
	end
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.EvaluateStateMachine = false
	end
	if hrp and hrp:IsA("BasePart") then
		rig.PrimaryPart = hrp
	end
	if rank == 1 then
		local head = rig:FindFirstChild("Head")
		if head and head:IsA("BasePart") and not rig:FindFirstChild("ChampionCrown") then
			local crown = Instance.new("Part")
			crown.Name = "ChampionCrown"
			crown.Size = Vector3.new(1.35, 0.44, 1.35)
			crown.Color = Color3.fromRGB(255, 214, 52)
			crown.Material = Enum.Material.Neon
			crown.TopSurface = Enum.SurfaceType.Smooth
			crown.BottomSurface = Enum.SurfaceType.Smooth
			crown.Anchored = false
			crown.CanCollide = false
			crown.CanQuery = false
			crown.Massless = true
			crown.CFrame = head.CFrame * CFrame.new(0, 0.72, 0)
			crown.Parent = rig
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = head
			weld.Part1 = crown
			weld.Parent = crown
		end
	end
end

local function buildFallbackR6Rig(rank: number): Model
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = Color3.fromRGB(238, 198, 166)
	normalizeR6Description(desc, rank)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)
	end)
	desc:Destroy()
	if ok and model and model:IsA("Model") then
		sanitizeR6StatueRig(model, rank)
		return model
	end
	local fallback = Instance.new("Model")
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = Vector3.new(2, 2, 1)
	hrp.Transparency = 1
	hrp.Anchored = true
	hrp.Parent = fallback
	fallback.PrimaryPart = hrp
	sanitizeR6StatueRig(fallback, rank)
	return fallback
end

local function startR6PodiumAnimation(rig: Model, rank: number): RBXScriptConnection?
	local torso = rig:FindFirstChild("Torso")
	local hrp = rig:FindFirstChild("HumanoidRootPart")
	if not torso or not hrp then
		return nil
	end
	local rootJoint = hrp:FindFirstChild("RootJoint") :: Motor6D?
	local neck = torso:FindFirstChild("Neck") :: Motor6D?
	local rShoulder = torso:FindFirstChild("Right Shoulder") :: Motor6D?
	local lShoulder = torso:FindFirstChild("Left Shoulder") :: Motor6D?
	local rHip = torso:FindFirstChild("Right Hip") :: Motor6D?
	local lHip = torso:FindFirstChild("Left Hip") :: Motor6D?

	local t0 = os.clock() + rank * 0.9
	return RunService.Heartbeat:Connect(function()
		if not rig.Parent then
			return
		end
		local t = os.clock() - t0
		local breathe = math.sin(t * 2.1) * 0.04
		if rank == 1 then
			-- #1 Champion: Heroic breathing + periodic victory cheer raise!
			local cheerCycle = (t % 4.6)
			local cheerAmt = if cheerCycle < 1.6 then math.sin((cheerCycle / 1.6) * math.pi) else 0
			if rootJoint then
				rootJoint.Transform = CFrame.new(0, breathe * 0.4 + cheerAmt * 0.08, 0) * CFrame.Angles(0, 0, math.sin(t * 1.1) * 0.05)
			end
			if neck then
				neck.Transform = CFrame.Angles(cheerAmt * 0.12, math.sin(t * 0.9) * 0.16, 0)
			end
			if rShoulder then
				rShoulder.Transform = CFrame.Angles(0, 0, math.rad(14) + cheerAmt * math.rad(128) + math.sin(t * 2.1) * 0.06)
			end
			if lShoulder then
				lShoulder.Transform = CFrame.Angles(0, 0, -math.rad(14) - cheerAmt * math.rad(128) - math.sin(t * 2.1) * 0.06)
			end
			if rHip then
				rHip.Transform = CFrame.Angles(0, 0, math.sin(t * 1.1) * 0.03)
			end
			if lHip then
				lHip.Transform = CFrame.Angles(0, 0, -math.sin(t * 1.1) * 0.03)
			end
		elseif rank == 2 then
			-- #2 Silver: Friendly harbor wave + gentle idle sway
			local waveCycle = (t % 4.0)
			local waveActive = if waveCycle < 1.8 then math.sin((waveCycle / 1.8) * math.pi) else 0
			local waveOsc = math.sin(t * 9.0) * 0.25 * waveActive
			if rootJoint then
				rootJoint.Transform = CFrame.new(0, breathe * 0.3, 0) * CFrame.Angles(0, 0, math.sin(t * 1.3) * 0.04)
			end
			if neck then
				neck.Transform = CFrame.Angles(0, math.sin(t * 1.2) * 0.14, 0)
			end
			if rShoulder then
				rShoulder.Transform = CFrame.Angles(0, 0, math.rad(12) + waveActive * math.rad(118) + waveOsc)
			end
			if lShoulder then
				lShoulder.Transform = CFrame.Angles(0, 0, -math.rad(10) - math.sin(t * 2.0) * 0.06)
			end
		else
			-- #3 Bronze: Confident arms-akimbo / relaxed harbor stance
			if rootJoint then
				rootJoint.Transform = CFrame.new(0, breathe * 0.35, 0) * CFrame.Angles(0, 0, math.sin(t * 1.0) * 0.05)
			end
			if neck then
				neck.Transform = CFrame.Angles(0, math.sin(t * 0.85) * 0.18, 0)
			end
			if rShoulder then
				rShoulder.Transform = CFrame.Angles(math.rad(12), 0, math.rad(28) + math.sin(t * 1.8) * 0.05)
			end
			if lShoulder then
				lShoulder.Transform = CFrame.Angles(math.rad(12), 0, -math.rad(28) - math.sin(t * 1.8) * 0.05)
			end
		end
	end)
end

local function computeR6FootOffset(rig: Model): number
	local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return 3.0
	end
	local lowestY = hrp.Position.Y - 3.0
	for _, legName in ipairs({ "Left Leg", "Right Leg" }) do
		local leg = rig:FindFirstChild(legName)
		if leg and leg:IsA("BasePart") then
			lowestY = math.min(lowestY, leg.Position.Y - leg.Size.Y * 0.5)
		end
	end
	return math.max(2.6, hrp.Position.Y - lowestY)
end

local function mountStatueOnPodium(rank: number, userId: number, token: number)
	if not podiumAnchors or not pavilionModel or not pavilionModel.Parent then
		return
	end
	local anchorCF = podiumAnchors[rank]
	if not anchorCF then
		return
	end

	local existing = podiumStatues[rank]
	if existing and existing.userId == userId and existing.model.Parent then
		return
	end

	task.spawn(function()
		local rig: Model? = nil
		if userId > 0 then
			local desc = avatarDescCache[userId]
			if not desc then
				local okDesc, fetchedDesc = pcall(function()
					return Players:GetHumanoidDescriptionFromUserId(userId)
				end)
				if okDesc and fetchedDesc then
					desc = fetchedDesc
					avatarDescCache[userId] = fetchedDesc
				end
			end
			if desc then
				local cloneDesc = desc:Clone()
				normalizeR6Description(cloneDesc, rank)
				local okRig, r6Model = pcall(function()
					return Players:CreateHumanoidModelFromDescription(cloneDesc, Enum.HumanoidRigType.R6)
				end)
				cloneDesc:Destroy()
				if okRig and r6Model and r6Model:IsA("Model") then
					rig = r6Model
				end
			end
		end
		if not rig then
			rig = buildFallbackR6Rig(rank)
		end
		if not rig or token ~= podiumRefreshToken or not pavilionModel or not pavilionModel.Parent then
			if rig then
				rig:Destroy()
			end
			return
		end

		sanitizeR6StatueRig(rig, rank)
		local old = podiumStatues[rank]
		if old then
			if old.animConn then
				old.animConn:Disconnect()
			end
			if old.model.Parent then
				old.model:Destroy()
			end
		end

		local footOffset = computeR6FootOffset(rig)
		rig:PivotTo(anchorCF * CFrame.new(0, footOffset, 0))
		rig.Parent = pavilionModel
		local animConn = startR6PodiumAnimation(rig, rank)
		podiumStatues[rank] = {
			userId = userId,
			model = rig,
			animConn = animConn,
		}
	end)
end

local function refresh3DBoards()
	if not pavilionBoards or not latestData then
		return
	end
	for _, spec in ipairs(METRIC_SPECS) do
		local b = pavilionBoards[spec.id]
		if b then
			local list = (latestData.global and latestData.global[spec.id]) or {}
			for r = 1, #b.rows do
				local rowLbl = b.rows[r]
				local entry = list[r]
				if entry then
					local medal = if r == 1 then "🥇" elseif r == 2 then "🥈" elseif r == 3 then "🥉" else ("#" .. tostring(r))
					rowLbl.Text = string.format(" %s  %s — %s", medal, tostring(entry.name), formatMetricValue(spec.id, entry.value))
				else
					rowLbl.Text = string.format(" #%d  ---", r)
				end
			end
		end
	end

	-- Update Top-3 Gold/Silver/Bronze Avatar Podiums from Richest Harbors (TotalEarned)!
	if podiumLabels and podiumAnchors then
		podiumRefreshToken += 1
		local myToken = podiumRefreshToken
		local topEarned = (latestData.global and latestData.global.TotalEarned) or {}
		local medals = { "🥇", "🥈", "🥉" }
		for rank = 1, 3 do
			local entry = topEarned[rank]
			local lbl = podiumLabels[rank]
			if entry then
				if lbl then
					lbl.Text = string.format("%s %s\n%s", medals[rank], tostring(entry.name), Format.money(entry.value))
				end
				mountStatueOnPodium(rank, entry.userId, myToken)
			else
				if lbl then
					lbl.Text = string.format("%s #%d\nOpen Spot", medals[rank], rank)
				end
			end
		end
	end
end

local function refreshPodiumStage(entries: { BoardEntry }, metricLabel: string)
	if podiumBannerLbl then
		podiumBannerLbl.Text = "HARBOR TOP 3 • " .. metricLabel
	end
	local topOrder = { 1, 2, 3 }
	for _, r in ipairs(topOrder) do
		local lbl = podiumTopLabels[r]
		if lbl then
			local e = entries[r]
			if e then
				lbl.Text = string.format("#%d %s\n%s", r, e.name, formatMetricValue(activeMetric, e.value))
			else
				lbl.Text = string.format("#%d Open", r)
			end
		end
	end
end

local function refreshModal()
	if not scroll then
		return
	end
	for _, ch in ipairs(scroll:GetChildren()) do
		if ch:IsA("Frame") or ch:IsA("TextLabel") then
			ch:Destroy()
		end
	end

	for sKey, btn in pairs(scopeButtons) do
		local isAct = (sKey == activeScope)
		btn.BackgroundColor3 = if isAct then Palette.HarborModal.BrassGold else Palette.HarborModal.CardBg
		btn.TextColor3 = if isAct then Color3.fromRGB(28, 22, 12) else Palette.HarborModal.MutedSlate
	end

	local activeMetricSpec = METRIC_SPECS[1]
	for _, spec in ipairs(METRIC_SPECS) do
		local tab = metricTabs[spec.id]
		if tab then
			tab.setActive(spec.id == activeMetric)
		end
		if spec.id == activeMetric then
			activeMetricSpec = spec
		end
	end

	if panel and panel.headerBadgeLabel then
		panel.headerBadgeLabel.Text = if activeScope == "global" then "Global Top 25" else "This Server"
	end

	local bucket = if latestData then latestData[activeScope] else nil
	local entries: { BoardEntry } = if bucket and bucket[activeMetric] then bucket[activeMetric] else {}

	refreshPodiumStage(entries, activeMetricSpec.label)

	local myEntry: BoardEntry? = nil
	local nextEntry: BoardEntry? = nil
	local secondEntry: BoardEntry? = entries[2]
	for idx, entry in ipairs(entries) do
		if entry.userId == localPlayer.UserId then
			myEntry = entry
			if idx > 1 then
				nextEntry = entries[idx - 1]
			end
			break
		end
	end

	if standingTitleLbl then
		standingTitleLbl.Text = localPlayer.DisplayName .. " (You) 🏆"
	end
	if myEntry then
		local scopeWord = if activeScope == "global" then "Global Rank" else "Server Rank"
		local leaderSuffix = if myEntry.rank == 1 then " (Harbor Leader)" else ""
		if standingRankLbl then
			standingRankLbl.Text = string.format("%s: #%d%s", scopeWord, myEntry.rank, leaderSuffix)
		end
		if standingStatLbl then
			standingStatLbl.Text = string.format("%s: %s", activeMetricSpec.statTitle, formatMetricValue(activeMetric, myEntry.value))
		end
		if standingGapLbl then
			if myEntry.rank == 1 then
				if secondEntry then
					local lead = math.max(0, myEntry.value - secondEntry.value)
					standingGapLbl.Text = string.format("👑 Leading by +%s!", formatMetricValue(activeMetric, lead))
				else
					standingGapLbl.Text = "👑 Leading the Harbor!"
				end
			elseif nextEntry then
				local gap = math.max(1, nextEntry.value - myEntry.value)
				standingGapLbl.Text = string.format("▲ +%s to pass #%d", formatMetricValue(activeMetric, gap), nextEntry.rank)
			else
				standingGapLbl.Text = "Climb higher in the rankings!"
			end
		end
	else
		local scopeWord = if activeScope == "global" then "Global Rank" else "Server Rank"
		if standingRankLbl then
			standingRankLbl.Text = scopeWord .. ": Unranked yet"
		end
		if standingStatLbl then
			standingStatLbl.Text = activeMetricSpec.statTitle .. ": Keep fishing!"
		end
		if standingGapLbl then
			standingGapLbl.Text = "Catch & sell fish to enter Top 25!"
		end
	end

	if #entries == 0 then
		ChunkyUI.createLabel({
			name = "Empty",
			text = "Loading Harbor Rankings...",
			size = UDim2.new(1, -12, 0, 48),
			textColor = Palette.HarborModal.MutedSlate,
			textSize = 14,
			parent = scroll,
			zIndex = 27,
		})
		return
	end

	local shown = 0
	for idx, entry in ipairs(entries) do
		if searchQuery ~= "" and not string.find(string.lower(entry.name), searchQuery, 1, true) then
			continue
		end
		shown += 1
		local isMe = (entry.userId == localPlayer.UserId)

		local bgCol = if isMe
			then Color3.fromRGB(28, 66, 94)
			elseif entry.rank == 1 then Color3.fromRGB(58, 52, 26)
			elseif entry.rank == 2 then Color3.fromRGB(48, 56, 70)
			elseif entry.rank == 3 then Color3.fromRGB(62, 44, 32)
			else Palette.HarborModal.CardBg
		local borderCol = if isMe
			then Palette.Colors.HeaderSky
			elseif entry.rank == 1 then Palette.HarborModal.BrassGold
			elseif entry.rank == 2 then Color3.fromRGB(190, 204, 224)
			elseif entry.rank == 3 then Color3.fromRGB(214, 140, 78)
			else Palette.HarborModal.CardBorder

		local card = ChunkyUI.createModalCard({
			name = "RankRow_" .. tostring(idx),
			size = UDim2.new(1, -4, 0, 52),
			bgColor = bgCol,
			borderColor = borderCol,
			parent = scroll,
			zIndex = 27,
		})
		card.frame.LayoutOrder = idx

		local rankBadge = Instance.new("Frame")
		rankBadge.Name = "RankBadge"
		rankBadge.Size = UDim2.fromOffset(30, 30)
		rankBadge.Position = UDim2.new(0, 10, 0.5, 0)
		rankBadge.AnchorPoint = Vector2.new(0, 0.5)
		rankBadge.ZIndex = 28
		rankBadge.Parent = card.frame
		if entry.rank <= 3 then
			rankBadge.BackgroundColor3 = if entry.rank == 1
				then Palette.HarborModal.BrassGold
				elseif entry.rank == 2 then Color3.fromRGB(190, 204, 224)
				else Color3.fromRGB(214, 140, 78)
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = rankBadge
		else
			rankBadge.BackgroundTransparency = 1
		end

		ChunkyUI.createLabel({
			name = "RankText",
			text = if entry.rank <= 3 then tostring(entry.rank) else ("#" .. tostring(entry.rank)),
			size = UDim2.fromScale(1, 1),
			textColor = if entry.rank <= 3 then Color3.fromRGB(24, 20, 12) else Palette.HarborModal.MutedSlate,
			textSize = if entry.rank <= 3 then 15 else 14,
			font = Palette.Fonts.Body,
			parent = rankBadge,
			zIndex = 29,
		})

		local avatar = Instance.new("ImageLabel")
		avatar.Name = "Avatar"
		avatar.Size = UDim2.fromOffset(36, 36)
		avatar.Position = UDim2.new(0, 48, 0.5, 0)
		avatar.AnchorPoint = Vector2.new(0, 0.5)
		avatar.BackgroundColor3 = Palette.HarborModal.PanelNavy
		avatar.BorderSizePixel = 0
		avatar.ZIndex = 28
		avatar.Parent = card.frame
		ChunkyUI.addCorner(avatar, UDim.new(0, 8))
		ChunkyUI.addStroke(avatar, 1.5, borderCol)
		loadAvatarThumb(entry.userId, avatar)

		local nameLbl = ChunkyUI.createLabel({
			name = "Name",
			text = entry.name .. (if isMe then " (You)" else ""),
			size = UDim2.new(1, -196, 1, 0),
			position = UDim2.new(0, 94, 0, 0),
			textColor = if isMe then Color3.fromRGB(134, 234, 255) else Color3.new(1, 1, 1),
			textSize = 14,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = card.frame,
			zIndex = 28,
		})
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local valColor = if activeMetric == "TotalEarned"
			then Palette.Colors.Success
			elseif activeMetric == "Level" then Palette.Colors.Highlight
			else Palette.Colors.HeaderSky

		ChunkyUI.createLabel({
			name = "Value",
			text = formatMetricValue(activeMetric, entry.value),
			size = UDim2.fromOffset(96, 36),
			position = UDim2.new(1, -12, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			textColor = valColor,
			textSize = 15,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Right,
			parent = card.frame,
			zIndex = 28,
		})
	end

	if shown == 0 then
		ChunkyUI.createLabel({
			name = "NoMatches",
			text = "No anglers match \"" .. searchQuery .. "\"",
			size = UDim2.new(1, -12, 0, 48),
			textColor = Palette.HarborModal.MutedSlate,
			textSize = 14,
			parent = scroll,
			zIndex = 27,
		})
	end
end

local function requestFreshData()
	local now = os.clock()
	if now - lastRequestAt < 2.6 then
		return
	end
	lastRequestAt = now
	Net.get("RequestLeaderboard"):FireServer()
end

local function spawnHarborLeaderboardPavilion()
	local existing = workspace:FindFirstChild("HarborLeaderboardPavilion")
	if existing then
		existing:Destroy()
	end
	-- Placed cleanly on the North wing of Harbor Plaza with East Victory Stage beside it, leaving all 3 boards 100% unobstructed!
	local plazaCF = CFrame.new(20.5, 3.7, -29.0)
	local built = HarborPropBuilder.buildLeaderboardPavilion(plazaCF)
	built.model.Parent = workspace
	pavilionModel = built.model
	pavilionBoards = built.boards
	podiumAnchors = built.podiumAnchors
	podiumLabels = built.podiumLabels
	for _, st in pairs(podiumStatues) do
		if st.animConn then
			st.animConn:Disconnect()
		end
	end
	table.clear(podiumStatues)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LeaderboardPrompt"
	prompt.ObjectText = "Harbor Rankings"
	prompt.ActionText = "View Leaderboard"
	prompt.MaxActivationDistance = 16
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = built.promptPart
	prompt.Triggered:Connect(function()
		UIState.openMenu("Leaderboard")
	end)

	refresh3DBoards()
end

function LeaderboardController.mount(menusGui: ScreenGui)
	panel = SidePanel.create({
		menuId = "Leaderboard",
		title = "HARBOR LEADERBOARDS",
		theme = "WoodBrass",
		icon3D = "Ranks",
		headerBadgeText = "Global Top 25",
		searchPlaceholder = "Search players...",
		onSearchChanged = function(q: string)
			searchQuery = string.lower(string.gsub(q, "^%s*(.-)%s*$", "%1"))
			refreshModal()
		end,
		leftRailWidth = 76,
		layout = "Center",
		widthScale = 0.80,
		maxWidth = 820,
		maxHeight = 528,
		parent = menusGui,
	})

	-- Left Navigation Rail (RICHEST / CATCHES / LEVEL)
	if panel.leftRail then
		local railLayout = Instance.new("UIListLayout")
		railLayout.FillDirection = Enum.FillDirection.Vertical
		railLayout.Padding = UDim.new(0, 8)
		railLayout.SortOrder = Enum.SortOrder.LayoutOrder
		railLayout.Parent = panel.leftRail

		for idx, spec in ipairs(METRIC_SPECS) do
			local tab = ChunkyUI.createLeftNavTab({
				name = "MetricTab_" .. spec.id,
				icon3D = spec.icon3D,
				label = spec.label,
				parent = panel.leftRail,
				zIndex = 28,
				layoutOrder = idx,
				onClick = function()
					activeMetric = spec.id :: any
					refreshModal()
				end,
			})
			metricTabs[spec.id] = tab
		end
	end

	-- Top Scope Row (GLOBAL TOP 25 vs THIS SERVER)
	local scopeRow = Instance.new("Frame")
	scopeRow.Name = "ScopeRow"
	scopeRow.Size = UDim2.new(1, 0, 0, 32)
	scopeRow.BackgroundTransparency = 1
	scopeRow.ZIndex = 26
	scopeRow.Parent = panel.body

	local scopeSpecs = {
		{ id = "global", text = "GLOBAL TOP 25", x = 0, w = 132 },
		{ id = "server", text = "THIS SERVER", x = 140, w = 118 },
	}
	for _, s in ipairs(scopeSpecs) do
		local btn = Instance.new("TextButton")
		btn.Name = "Scope_" .. s.id
		btn.Size = UDim2.fromOffset(s.w, 30)
		btn.Position = UDim2.fromOffset(s.x, 0)
		btn.BackgroundColor3 = Palette.HarborModal.CardBg
		btn.FontFace = Palette.Fonts.Body
		btn.TextSize = 12
		btn.TextColor3 = Palette.HarborModal.MutedSlate
		btn.Text = s.text
		btn.AutoButtonColor = false
		btn.ZIndex = 27
		btn.Parent = scopeRow
		ChunkyUI.addCorner(btn, UDim.new(0, 6))
		ChunkyUI.addStroke(btn, 1.5, Palette.HarborModal.CardBorder)
		btn.Activated:Connect(function()
			activeScope = s.id :: any
			refreshModal()
		end)
		scopeButtons[s.id] = btn
	end

	ChunkyUI.createLabel({
		name = "SeasonTag",
		text = "Season 1 • Live Leaderboard",
		size = UDim2.fromOffset(220, 30),
		position = UDim2.new(1, 0, 0, 0),
		anchorPoint = Vector2.new(1, 0),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = scopeRow,
		zIndex = 27,
	})

	-- Two-Column Content Area
	local contentArea = Instance.new("Frame")
	contentArea.Name = "ContentArea"
	contentArea.Size = UDim2.new(1, 0, 1, -40)
	contentArea.Position = UDim2.new(0, 0, 0, 40)
	contentArea.BackgroundTransparency = 1
	contentArea.ZIndex = 26
	contentArea.Parent = panel.body

	-- Left Column: Leaderboard Rankings
	local leftCol = Instance.new("Frame")
	leftCol.Name = "RankingsCol"
	leftCol.Size = UDim2.new(0.55, -6, 1, 0)
	leftCol.BackgroundTransparency = 1
	leftCol.ZIndex = 26
	leftCol.Parent = contentArea

	ChunkyUI.createLabel({
		name = "RankingsHdr",
		text = "LEADERBOARD RANKINGS",
		size = UDim2.new(1, 0, 0, 18),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = leftCol,
		zIndex = 27,
	})

	scroll = Instance.new("ScrollingFrame")
	scroll.Name = "LeaderboardList"
	scroll.Size = UDim2.new(1, 0, 1, -22)
	scroll.Position = UDim2.new(0, 0, 0, 22)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 26
	scroll.Parent = leftCol
	ChunkyUI.styleScrollFrame(scroll)

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scroll

	-- Right Column: Champions Podium + Your Standing
	local rightCol = Instance.new("Frame")
	rightCol.Name = "PodiumStandingCol"
	rightCol.Size = UDim2.new(0.45, -6, 1, 0)
	rightCol.Position = UDim2.new(0.55, 6, 0, 0)
	rightCol.BackgroundTransparency = 1
	rightCol.ZIndex = 26
	rightCol.Parent = contentArea

	ChunkyUI.createLabel({
		name = "PodiumHdr",
		text = "CHAMPIONS PODIUM & YOUR STANDING",
		size = UDim2.new(1, 0, 0, 18),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = rightCol,
		zIndex = 27,
	})

	local podiumCard = ChunkyUI.createModalCard({
		name = "ChampionsPodiumCard",
		size = UDim2.new(1, 0, 1, -138),
		position = UDim2.new(0, 0, 0, 22),
		bgColor = Color3.fromRGB(20, 32, 48),
		borderColor = Palette.HarborModal.CardBorder,
		parent = rightCol,
		zIndex = 27,
	})

	local vp = Instance.new("ViewportFrame")
	vp.Name = "PodiumViewport"
	vp.Size = UDim2.new(1, -8, 1, -28)
	vp.Position = UDim2.fromOffset(4, 4)
	vp.BackgroundTransparency = 1
	vp.ZIndex = 28
	vp.Parent = podiumCard.frame
	podiumViewport = vp

	local podiumModel = ShopPreviewBuilder.build({ kind = "Podium", id = "TotalEarned" })
	if podiumModel then
		local center, dist, baseDir = ChunkyUI.setViewportModel(vp, podiumModel, Vector3.new(0.35, 0.28, -1), 1.28)
		ChunkyUI.bindViewportDragSpin(vp, center, dist, baseDir)
	end

	-- Top 3 Nameplate Pills overlaid above podium positions (#2 left, #1 center, #3 right)
	local labelSpecs = {
		{ rank = 2, x = 0.03, y = 0.06, w = 0.30, col = Color3.fromRGB(204, 214, 228) },
		{ rank = 1, x = 0.34, y = 0.02, w = 0.32, col = Palette.HarborModal.BrassGold },
		{ rank = 3, x = 0.67, y = 0.08, w = 0.30, col = Color3.fromRGB(224, 148, 86) },
	}
	for _, ls in ipairs(labelSpecs) do
		local pill = Instance.new("TextLabel")
		pill.Name = "PodiumTop_" .. tostring(ls.rank)
		pill.Size = UDim2.new(ls.w, 0, 0, 30)
		pill.Position = UDim2.fromScale(ls.x, ls.y)
		pill.BackgroundColor3 = Color3.fromRGB(14, 22, 34)
		pill.BackgroundTransparency = 0.15
		pill.FontFace = Palette.Fonts.Body
		pill.TextSize = 10
		pill.TextColor3 = ls.col
		pill.Text = string.format("#%d Open", ls.rank)
		pill.TextWrapped = true
		pill.ZIndex = 30
		pill.Parent = podiumCard.frame
		ChunkyUI.addCorner(pill, UDim.new(0, 6))
		ChunkyUI.addStroke(pill, 1, ls.col)
		podiumTopLabels[ls.rank] = pill
	end

	local banner = Instance.new("TextLabel")
	banner.Name = "PodiumBanner"
	banner.Size = UDim2.new(0.84, 0, 0, 22)
	banner.Position = UDim2.new(0.5, 0, 1, -6)
	banner.AnchorPoint = Vector2.new(0.5, 1)
	banner.BackgroundColor3 = Color3.fromRGB(132, 92, 34)
	banner.FontFace = Palette.Fonts.Body
	banner.TextSize = 11
	banner.TextColor3 = Color3.fromRGB(255, 236, 174)
	banner.Text = "HARBOR TOP 3 • RICHEST"
	banner.ZIndex = 30
	banner.Parent = podiumCard.frame
	ChunkyUI.addCorner(banner, UDim.new(0, 5))
	ChunkyUI.addStroke(banner, 1.5, Palette.HarborModal.BrassGold)
	podiumBannerLbl = banner

	-- Bottom Right: YOUR STANDING Gold Card (No Season Rewards button)
	local standingCard = ChunkyUI.createModalCard({
		name = "OwnStandingCard",
		size = UDim2.new(1, 0, 0, 110),
		position = UDim2.new(0, 0, 1, 0),
		anchorPoint = Vector2.new(0, 1),
		bgColor = Palette.HarborModal.CardGold,
		borderColor = Palette.HarborModal.BrassGold,
		parent = rightCol,
		zIndex = 27,
	})

	standingTitleLbl = ChunkyUI.createLabel({
		name = "StandingTitle",
		text = localPlayer.DisplayName .. " (You) 🏆",
		size = UDim2.new(1, -20, 0, 22),
		position = UDim2.new(0, 12, 0, 10),
		textColor = Color3.new(1, 1, 1),
		textSize = 14,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = standingCard.frame,
		zIndex = 28,
	})

	standingRankLbl = ChunkyUI.createLabel({
		name = "StandingRank",
		text = "Global Rank: Loading...",
		size = UDim2.new(1, -20, 0, 18),
		position = UDim2.new(0, 12, 0, 36),
		textColor = Color3.fromRGB(244, 218, 128),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = standingCard.frame,
		zIndex = 28,
	})

	standingStatLbl = ChunkyUI.createLabel({
		name = "StandingStat",
		text = "Total Wealth: $0",
		size = UDim2.new(1, -20, 0, 18),
		position = UDim2.new(0, 12, 0, 56),
		textColor = Color3.fromRGB(116, 236, 146),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = standingCard.frame,
		zIndex = 28,
	})

	standingGapLbl = ChunkyUI.createLabel({
		name = "StandingGap",
		text = "Catch & sell fish to climb!",
		size = UDim2.new(1, -20, 0, 20),
		position = UDim2.new(0, 12, 0, 78),
		textColor = Color3.fromRGB(255, 226, 134),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = standingCard.frame,
		zIndex = 28,
	})

	Net.get("LeaderboardSync").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		latestData = payload
		refresh3DBoards()
		if UIState.isMenuOpen("Leaderboard") then
			refreshModal()
		end
	end)

	local wasLbOpen = false
	UIState.onChanged(function(snap)
		local isOpenNow = (snap.activeMenu == "Leaderboard")
		if isOpenNow then
			requestFreshData()
			refreshModal()
		elseif wasLbOpen then
			searchQuery = ""
			if panel and panel.searchBox then
				panel.searchBox.Text = ""
			end
		end
		wasLbOpen = isOpenNow
	end)

	task.defer(spawnHarborLeaderboardPavilion)
	task.delay(2.0, requestFreshData)
end

return LeaderboardController
