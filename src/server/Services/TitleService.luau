--!strict

-- Unlockable & Equippable Overhead Player Titles ("Pro Fisher", "Harbor Captain", "Mythic Champion", etc.):
-- Renders a crisp colored overhead pill above every player's head, detects new unlocks live,
-- and handles EquipTitle requests securely on the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local TitlesConfig = require(Shared.Config.Titles)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)

local TitleService = {}

local knownUnlocked: { [Player]: { [string]: boolean } } = {}

local function resolveActiveTitle(data: DataService.PlayerData): TitlesConfig.TitleDef
	local id = data.equippedTitle
	if type(id) == "string" and TitlesConfig.ById[id] and TitlesConfig.isUnlocked(id, data) then
		return TitlesConfig.ById[id]
	end
	data.equippedTitle = "NoviceAngler"
	return TitlesConfig.ById.NoviceAngler
end

function TitleService.applyOverheadTitle(player: Player, data: DataService.PlayerData?)
	local liveData = data or DataService.get(player)
	if not liveData then
		return
	end
	local def = resolveActiveTitle(liveData)
	player:SetAttribute("EquippedTitle", def.id)

	local character = player.Character
	if not character then
		return
	end
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end

	local existing = head:FindFirstChild("HarborPlayerTitle") :: BillboardGui?
	if existing then
		existing:Destroy()
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "HarborPlayerTitle"
	bb.Adornee = head
	bb.AlwaysOnTop = false -- CRITICAL: world BillboardGuis must keep AlwaysOnTop = false for crisp occlusion & Studio rendering
	bb.MaxDistance = 58
	bb.StudsOffset = Vector3.new(0, 2.55, 0)
	bb.Size = UDim2.fromOffset(204, 30)
	bb.LightInfluence = 0
	bb.Parent = head

	local pill = Instance.new("Frame")
	pill.Name = "TitlePill"
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromScale(0.96, 0.92)
	pill.BackgroundColor3 = Color3.fromRGB(12, 22, 42)
	pill.BackgroundTransparency = 0.14
	pill.BorderSizePixel = 0
	pill.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = pill

	local stroke = Instance.new("UIStroke")
	stroke.Color = def.color
	stroke.Thickness = 2
	stroke.Transparency = 0.12
	stroke.Parent = pill

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 44, 78)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 18, 36)),
	})
	grad.Parent = pill

	local label = Instance.new("TextLabel")
	label.Name = "TitleText"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = string.format("%s %s", def.icon, def.displayName)
	label.TextColor3 = def.color
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Parent = pill

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 3)
	pad.PaddingBottom = UDim.new(0, 3)
	pad.Parent = label

	local textStroke = Instance.new("UIStroke")
	textStroke.Color = Color3.fromRGB(6, 12, 24)
	textStroke.Thickness = 1.6
	textStroke.Parent = label
end

local function seedKnownUnlocks(player: Player, data: DataService.PlayerData)
	local map: { [string]: boolean } = {}
	for _, def in ipairs(TitlesConfig.List) do
		if TitlesConfig.isUnlocked(def.id, data) then
			map[def.id] = true
		end
	end
	knownUnlocked[player] = map
end

local function checkNewUnlocks(player: Player, data: DataService.PlayerData)
	local known = knownUnlocked[player]
	if not known then
		seedKnownUnlocks(player, data)
		return
	end

	for _, def in ipairs(TitlesConfig.List) do
		if not known[def.id] and TitlesConfig.isUnlocked(def.id, data) then
			known[def.id] = true
			player:SetAttribute("HasNewTitle", true)
			Net.get("UpgradeFeedback"):FireClient(player, {
				category = "Title",
				itemId = def.id,
				displayName = string.format("🏅 Title Unlocked: %s %s!", def.icon, def.displayName),
			})
		end
	end
end

local function hookPlayer(player: Player)
	player.CharacterAdded:Connect(function()
		task.defer(function()
			task.wait(0.25)
			if player.Parent then
				TitleService.applyOverheadTitle(player)
			end
		end)
	end)
end

function TitleService.Init()
	for _, player in ipairs(Players:GetPlayers()) do
		hookPlayer(player)
	end
	Players.PlayerAdded:Connect(hookPlayer)

	Players.PlayerRemoving:Connect(function(player)
		knownUnlocked[player] = nil
	end)

	DataService.onProfileLoaded(function(player, data)
		seedKnownUnlocks(player, data)
		TitleService.applyOverheadTitle(player, data)
	end)

	DataService.onStateSynced(function(player, data)
		checkNewUnlocks(player, data)
	end)

	Net.get("EquipTitle").OnServerEvent:Connect(function(player, titleId)
		if not RateLimiter.allow(player, "EquipTitle", 0.25) then
			return
		end
		if type(titleId) ~= "string" then
			return
		end
		local data = DataService.get(player)
		local def = TitlesConfig.ById[titleId]
		if not data or not def then
			return
		end
		if not TitlesConfig.isUnlocked(titleId, data) then
			Net.get("ActionError"):FireClient(player, {
				code = "TitleLocked",
				message = "Unlock this title first: " .. def.requirementText,
			})
			return
		end

		data.equippedTitle = def.id
		player:SetAttribute("HasNewTitle", false)
		TitleService.applyOverheadTitle(player, data)
		DataService.syncClient(player)
		DataService.saveNow(player)

		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Title",
			itemId = def.id,
			displayName = string.format("Equipped Title: %s %s!", def.icon, def.displayName),
		})
	end)
end

function TitleService.Start() end

return TitleService
