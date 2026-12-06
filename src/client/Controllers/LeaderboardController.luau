--!strict

-- Global & Server Leaderboards Controller:
-- • Spawns the physical 3D Harbor Leaderboard Pavilion in Harbor Plaza with 3 live SurfaceGui boards
-- • Mounts the dark-slate Leaderboard SidePanel modal (Global Top 25 vs This Server, Richest / Catches / Level)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local HarborPropBuilder = require(Shared.Util.HarborPropBuilder)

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
local footerLabel: TextLabel
local scopeButtons: { [string]: TextButton } = {}
local metricButtons: { [string]: TextButton } = {}

local activeScope: "global" | "server" = "global"
local activeMetric: "TotalEarned" | "TotalCatches" | "Level" = "TotalEarned"
local latestData: SyncPayload? = nil
local avatarCache: { [number]: string } = {}
local lastRequestAt = 0

local pavilionModel: Model? = nil
local pavilionBoards: { [string]: { rows: { TextLabel }, titleLabel: TextLabel } }? = nil
local podiumAnchors: { CFrame }? = nil
local podiumLabels: { TextLabel }? = nil
local podiumStatues: { [number]: { userId: number, model: Model } } = {}
local avatarRigCache: { [number]: Model } = {}
local podiumRefreshToken = 0

local METRIC_SPECS = {
	{ id = "TotalEarned", label = "💰 Richest", color = Palette.Colors.Success },
	{ id = "TotalCatches", label = "🐟 Catches", color = Palette.Colors.HeaderSky },
	{ id = "Level", label = "⭐ Level", color = Palette.Colors.HeaderGold },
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

local function sanitizeStatueRig(rig: Model, rank: number)
	rig.Name = "PodiumStatue_" .. tostring(rank)
	for _, desc in ipairs(rig:GetDescendants()) do
		if desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("Sound") then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
		end
	end
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	if rank == 1 then
		local head = rig:FindFirstChild("Head")
		if head and head:IsA("BasePart") and not rig:FindFirstChild("ChampionCrown") then
			local crown = Instance.new("Part")
			crown.Name = "ChampionCrown"
			crown.Size = Vector3.new(1.35, 0.48, 1.35)
			crown.Color = Color3.fromRGB(255, 214, 52)
			crown.Material = Enum.Material.Neon
			crown.TopSurface = Enum.SurfaceType.Smooth
			crown.BottomSurface = Enum.SurfaceType.Smooth
			crown.Anchored = true
			crown.CanCollide = false
			crown.CanQuery = false
			crown.CFrame = head.CFrame * CFrame.new(0, 0.78, 0)
			crown.Parent = rig
		end
	end
end

local function buildFallbackStatueRig(rank: number): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local rigs = if assets then assets:FindFirstChild("CustomerRigs") else nil
	if rigs then
		local tpl = rigs:FindFirstChild("Rig_" .. tostring(rank)) or rigs:FindFirstChild("Rig_VIP") or rigs:GetChildren()[1]
		if tpl and tpl:IsA("Model") then
			local clone = tpl:Clone()
			sanitizeStatueRig(clone, rank)
			return clone
		end
	end
	return nil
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
		if avatarRigCache[userId] then
			rig = avatarRigCache[userId]:Clone()
		elseif userId > 0 then
			local ok, fetched = pcall(function()
				return Players:CreateHumanoidModelFromUserId(userId)
			end)
			if ok and fetched and fetched:IsA("Model") then
				sanitizeStatueRig(fetched, rank)
				avatarRigCache[userId] = fetched:Clone()
				rig = fetched
			end
		end
		if not rig then
			rig = buildFallbackStatueRig(rank)
		end
		if not rig or token ~= podiumRefreshToken or not pavilionModel or not pavilionModel.Parent then
			if rig then
				rig:Destroy()
			end
			return
		end

		sanitizeStatueRig(rig, rank)
		local old = podiumStatues[rank]
		if old and old.model.Parent then
			old.model:Destroy()
		end

		local hum = rig:FindFirstChildOfClass("Humanoid")
		local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hipOffset = if hum and hrp then (hum.HipHeight + hrp.Size.Y * 0.5) else 2.95
		rig:PivotTo(anchorCF * CFrame.new(0, hipOffset, 0))
		rig.Parent = pavilionModel
		podiumStatues[rank] = {
			userId = userId,
			model = rig,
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
		ChunkyUI.styleTabButton(btn, isAct, if sKey == "global" then Palette.Colors.HeaderSky else Palette.Colors.Success, "Top")
	end
	for _, spec in ipairs(METRIC_SPECS) do
		local btn = metricButtons[spec.id]
		if btn then
			ChunkyUI.styleTabButton(btn, spec.id == activeMetric, spec.color, "Top")
		end
	end

	local bucket = if latestData then latestData[activeScope] else nil
	local entries: { BoardEntry } = if bucket and bucket[activeMetric] then bucket[activeMetric] else {}

	local myRankText = "Your Standing: Unranked yet — keep fishing!"
	if #entries == 0 then
		ChunkyUI.createLabel({
			name = "Empty",
			text = "Loading Harbor Rankings...",
			size = UDim2.new(1, -12, 0, 48),
			textColor = Palette.Colors.DarkMutedText,
			textSize = 15,
			parent = scroll,
			zIndex = 27,
		})
	else
		for idx, entry in ipairs(entries) do
			local isMe = (entry.userId == localPlayer.UserId)
			if isMe then
				myRankText = string.format(
					"Your Standing (%s): #%d  •  %s",
					if activeScope == "global" then "Global" else "Server",
					entry.rank,
					formatMetricValue(activeMetric, entry.value)
				)
			end

			local bgCol = if isMe
				then Color3.fromRGB(32, 64, 96)
				elseif entry.rank == 1 then Color3.fromRGB(68, 56, 22)
				elseif entry.rank == 2 then Color3.fromRGB(52, 58, 70)
				elseif entry.rank == 3 then Color3.fromRGB(62, 44, 30)
				else Palette.Colors.DarkCardBg

			local row = ChunkyUI.createPanel({
				name = "RankRow_" .. tostring(idx),
				size = UDim2.new(1, -6, 0, 50),
				position = UDim2.new(0, 0, 0, 0),
				bgColor = bgCol,
				parent = scroll,
				zIndex = 27,
			})
			row.LayoutOrder = idx
			if isMe then
				ChunkyUI.addStroke(row, 2.4, Palette.Colors.HeaderSky)
			elseif entry.rank <= 3 then
				local medalCol = if entry.rank == 1
					then Color3.fromRGB(255, 214, 58)
					elseif entry.rank == 2 then Color3.fromRGB(204, 214, 228)
					else Color3.fromRGB(224, 148, 86)
				ChunkyUI.addStroke(row, 2.2, medalCol)
			end

			local medalTxt = if entry.rank == 1
				then "🥇"
				elseif entry.rank == 2 then "🥈"
				elseif entry.rank == 3 then "🥉"
				else ("#" .. tostring(entry.rank))

			ChunkyUI.createLabel({
				name = "Rank",
				text = medalTxt,
				size = UDim2.fromOffset(44, 42),
				position = UDim2.new(0, 6, 0.5, 0),
				anchorPoint = Vector2.new(0, 0.5),
				textColor = if entry.rank == 1 then Palette.Colors.Highlight else Color3.fromRGB(255, 255, 255),
				textSize = if entry.rank <= 3 then 22 else 16,
				font = Palette.Fonts.Banner,
				parent = row,
				zIndex = 28,
				stroke = true,
			})

			local avatar = Instance.new("ImageLabel")
			avatar.Name = "Avatar"
			avatar.Size = UDim2.fromOffset(36, 36)
			avatar.Position = UDim2.new(0, 54, 0.5, 0)
			avatar.AnchorPoint = Vector2.new(0, 0.5)
			avatar.BackgroundColor3 = Palette.Colors.DarkInnerBg
			avatar.BorderSizePixel = 0
			avatar.ZIndex = 28
			avatar.Parent = row
			ChunkyUI.addCorner(avatar, UDim.new(1, 0))
			ChunkyUI.addStroke(avatar, 1.8, Palette.Colors.OutlineDark)
			loadAvatarThumb(entry.userId, avatar)

			local nameLbl = ChunkyUI.createLabel({
				name = "Name",
				text = entry.name .. (if isMe then " (You)" else ""),
				size = UDim2.new(1, -220, 1, 0),
				position = UDim2.new(0, 100, 0, 0),
				textColor = if isMe then Color3.fromRGB(134, 234, 255) else Color3.fromRGB(255, 255, 255),
				textSize = 15,
				xAlign = Enum.TextXAlignment.Left,
				parent = row,
				zIndex = 28,
				stroke = true,
			})
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local valColor = if activeMetric == "TotalEarned"
				then Palette.Colors.Success
				elseif activeMetric == "Level" then Palette.Colors.Highlight
				else Palette.Colors.HeaderSky

			ChunkyUI.createLabel({
				name = "Value",
				text = formatMetricValue(activeMetric, entry.value),
				size = UDim2.fromOffset(112, 36),
				position = UDim2.new(1, -12, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				textColor = valColor,
				textSize = 16,
				font = Palette.Fonts.Banner,
				xAlign = Enum.TextXAlignment.Right,
				parent = row,
				zIndex = 28,
				stroke = true,
			})
		end
	end

	if footerLabel then
		footerLabel.Text = myRankText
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
	-- Placed cleanly on the North side of Harbor Shop Plaza (clear east of Plot4's widened Lv.4 Aquarium & deck!), facing +Z toward Boulevard!
	local plazaCF = CFrame.new(18, 3.55, -26)
	local built = HarborPropBuilder.buildLeaderboardPavilion(plazaCF)
	built.model.Parent = workspace
	pavilionModel = built.model
	pavilionBoards = built.boards
	podiumAnchors = built.podiumAnchors
	podiumLabels = built.podiumLabels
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
		title = "Harbor Leaderboards",
		icon = "🏆",
		layout = "Center",
		maxWidth = 560,
		maxHeight = 472,
		headerColor = Palette.Colors.HeaderGold,
		parent = menusGui,
	})

	-- Row 1: Scope Selector (Global Top 25 vs This Server)
	local scopeRow = Instance.new("Frame")
	scopeRow.Name = "ScopeRow"
	scopeRow.Size = UDim2.new(1, 0, 0, 36)
	scopeRow.BackgroundTransparency = 1
	scopeRow.ZIndex = 26
	scopeRow.Parent = panel.body

	local scopeSpecs = {
		{ id = "global", text = "🌍 GLOBAL TOP 25", x = 0, color = Palette.Colors.HeaderSky },
		{ id = "server", text = "⚓ THIS SERVER", x = 0.51, color = Palette.Colors.Success },
	}
	for _, s in ipairs(scopeSpecs) do
		local btn = ChunkyUI.createGlossyButton({
			name = "Scope_" .. s.id,
			text = s.text,
			size = UDim2.new(0.49, 0, 1, 0),
			position = UDim2.fromScale(s.x, 0),
			color = s.color,
			textSize = 13,
			parent = scopeRow,
			zIndex = 27,
			onClick = function()
				activeScope = s.id :: any
				refreshModal()
			end,
		})
		scopeButtons[s.id] = btn
	end

	-- Row 2: Category Tabs (Richest / Catches / Level)
	local catRow = Instance.new("Frame")
	catRow.Name = "CategoryRow"
	catRow.Size = UDim2.new(1, 0, 0, 34)
	catRow.Position = UDim2.new(0, 0, 0, 42)
	catRow.BackgroundTransparency = 1
	catRow.ZIndex = 26
	catRow.Parent = panel.body

	for idx, spec in ipairs(METRIC_SPECS) do
		local btn = ChunkyUI.createGlossyButton({
			name = "Metric_" .. spec.id,
			text = spec.label,
			size = UDim2.new(0.32, 0, 1, 0),
			position = UDim2.fromScale((idx - 1) * 0.34, 0),
			color = spec.color,
			textSize = 13,
			parent = catRow,
			zIndex = 27,
			onClick = function()
				activeMetric = spec.id :: any
				refreshModal()
			end,
		})
		metricButtons[spec.id] = btn
	end

	-- Scrolling Rankings List
	scroll = Instance.new("ScrollingFrame")
	scroll.Name = "LeaderboardList"
	scroll.Size = UDim2.new(1, 0, 1, -124)
	scroll.Position = UDim2.new(0, 0, 0, 82)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 26
	scroll.Parent = panel.body

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scroll

	-- Sticky Footer showing local player's own rank
	local footer = ChunkyUI.createPanel({
		name = "OwnStandingFooter",
		size = UDim2.new(1, 0, 0, 34),
		position = UDim2.new(0, 0, 1, 0),
		anchorPoint = Vector2.new(0, 1),
		bgColor = Palette.Colors.DarkInnerBg,
		parent = panel.body,
		zIndex = 27,
	})
	ChunkyUI.addStroke(footer, 2, Palette.Colors.HeaderGold)

	footerLabel = ChunkyUI.createLabel({
		name = "Text",
		text = "Your Standing: Loading...",
		size = UDim2.new(1, -16, 1, 0),
		position = UDim2.new(0, 8, 0, 0),
		textColor = Palette.Colors.Highlight,
		textSize = 13,
		parent = footer,
		zIndex = 28,
		stroke = true,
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

	UIState.onChanged(function(snap)
		if snap.activeMenu == "Leaderboard" then
			requestFreshData()
			refreshModal()
		end
	end)

	task.defer(spawnHarborLeaderboardPavilion)
	task.delay(2.0, requestFreshData)
end

return LeaderboardController
