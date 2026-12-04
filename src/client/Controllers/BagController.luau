--!strict

-- Bag Right-Side Slide-In Panel (design.md §9 & §10):
-- • Displays caught fish sorted by value descending with rarity borders & stacked mutation badges
-- • Reuses pooled card instances for smooth mobile performance
-- • Bottom thumb-friendly actions: STOCK ALL / STOCK SELECTED (Harbor) or SELL ALL 70% (Coral Bay)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)

type BagCard = {
	btn: TextButton,
	stroke: UIStroke,
	rarityBar: Frame,
	nameLbl: TextLabel,
	metaLbl: TextLabel,
	valLbl: TextLabel,
	uid: string?,
}

local BagController = {}

local panelHandle: SidePanel.SidePanelHandle
local scroll: ScrollingFrame
local emptyLbl: TextLabel
local primaryBtn: TextButton
local secondaryBtn: TextButton
local cardPool: { BagCard } = {}
local selectedUid: string? = nil

local function formatMutTag(item: any): string
	local names = {}
	if type(item.mutations) == "table" and #item.mutations > 0 then
		for _, m in ipairs(item.mutations) do
			local info = MutationsConfig.ById[m]
			if info then
				table.insert(names, info.displayName)
			end
		end
	elseif type(item.mutation) == "string" and MutationsConfig.ById[item.mutation] then
		table.insert(names, MutationsConfig.ById[item.mutation].displayName)
	end
	if #names == 0 then
		return ""
	end
	return "★ " .. table.concat(names, "+") .. " "
end

local function ensurePoolSize(n: number)
	while #cardPool < n do
		local idx = #cardPool + 1
		local btn = Instance.new("TextButton")
		btn.Name = "BagCard_" .. tostring(idx)
		btn.Size = UDim2.new(1, -6, 0, 62)
		btn.BackgroundColor3 = Palette.Colors.NeutralWhite
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = true
		btn.ZIndex = 27
		btn.LayoutOrder = idx
		btn.Visible = false
		btn.Parent = scroll
		ChunkyUI.addCorner(btn, UDim.new(0, 12))
		local stroke = ChunkyUI.addStroke(btn, 3, Palette.Colors.OutlineDark)

		local rarityBar = Instance.new("Frame")
		rarityBar.Name = "RarityBar"
		rarityBar.Size = UDim2.new(0, 10, 1, -12)
		rarityBar.Position = UDim2.new(0, 6, 0, 6)
		rarityBar.BackgroundColor3 = Palette.Colors.Water
		rarityBar.BorderSizePixel = 0
		rarityBar.ZIndex = 28
		rarityBar.Parent = btn
		ChunkyUI.addCorner(rarityBar, UDim.new(0, 5))

		local nameLbl = ChunkyUI.createLabel({
			name = "Name",
			text = "",
			size = UDim2.new(1, -110, 0, 26),
			position = UDim2.new(0, 22, 0, 6),
			textColor = Palette.Colors.OutlineDark,
			textSize = 16,
			xAlign = Enum.TextXAlignment.Left,
			parent = btn,
			zIndex = 28,
		})
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local metaLbl = ChunkyUI.createLabel({
			name = "Meta",
			text = "",
			size = UDim2.new(1, -110, 0, 22),
			position = UDim2.new(0, 22, 0, 34),
			textColor = Palette.Colors.PanelDark,
			textSize = 13,
			xAlign = Enum.TextXAlignment.Left,
			parent = btn,
			zIndex = 28,
		})
		metaLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local valLbl = ChunkyUI.createLabel({
			name = "Val",
			text = "$0",
			size = UDim2.fromOffset(78, 36),
			position = UDim2.new(1, -10, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			textColor = Palette.Colors.Success,
			textSize = 17,
			xAlign = Enum.TextXAlignment.Right,
			parent = btn,
			zIndex = 28,
		})

		local card: BagCard = {
			btn = btn,
			stroke = stroke,
			rarityBar = rarityBar,
			nameLbl = nameLbl,
			metaLbl = metaLbl,
			valLbl = valLbl,
			uid = nil,
		}
		btn.MouseButton1Click:Connect(function()
			if card.uid then
				selectedUid = if selectedUid == card.uid then nil else card.uid
				BagController.refresh(State.get())
			end
		end)
		table.insert(cardPool, card)
	end
end

function BagController.refresh(state: any)
	if not panelHandle then
		return
	end
	local raw = state.bagContents or {}
	local sorted = {}
	for _, item in ipairs(raw) do
		if type(item) == "table" then
			table.insert(sorted, item)
		end
	end
	table.sort(sorted, function(a, b)
		return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
	end)

	local cap = math.max(1, tonumber(state.bagCapacity) or 5)
	panelHandle.titleLabel.Text = string.format("BAG  (%d / %d)", #sorted, cap)

	ensurePoolSize(#sorted)
	local foundSelected = false
	for i, card in ipairs(cardPool) do
		local item = sorted[i]
		if item then
			card.btn.Visible = true
			card.uid = item.uid
			local fish = FishConfig.ById[item.fishId]
			local tier = RarityConfig.Tiers[item.rarity] or RarityConfig.Tiers.Common
			local isSel = (selectedUid ~= nil and item.uid == selectedUid)
			if isSel then
				foundSelected = true
			end
			card.btn.BackgroundColor3 = if isSel then Color3.fromRGB(232, 248, 255) else Palette.Colors.NeutralWhite
			card.stroke.Color = if isSel then Palette.Colors.Water else Palette.Colors.OutlineDark
			card.rarityBar.BackgroundColor3 = tier.color
			card.nameLbl.Text = if fish then fish.displayName else tostring(item.fishId)
			card.metaLbl.Text = string.format("%s%s • %s", formatMutTag(item), tier.displayName, Format.weight(item.weight or 0))
			card.valLbl.Text = Format.money(item.value or 0)
		else
			card.btn.Visible = false
			card.uid = nil
		end
	end
	if not foundSelected then
		selectedUid = nil
	end
	emptyLbl.Visible = (#sorted == 0)

	if state.onCoralBay then
		primaryBtn.Text = "SELL ALL (70%)"
		primaryBtn.BackgroundColor3 = if #sorted > 0 then Palette.Colors.Highlight else Palette.Colors.NeutralLight
		secondaryBtn.Visible = false
		primaryBtn.Size = UDim2.new(1, 0, 0, 50)
	else
		primaryBtn.Text = "STOCK ALL"
		primaryBtn.BackgroundColor3 = if #sorted > 0 then Palette.Colors.Success else Palette.Colors.NeutralLight
		secondaryBtn.Visible = true
		secondaryBtn.Text = if selectedUid then "STOCK SELECTED" else "STOCK 1"
		secondaryBtn.BackgroundColor3 = if #sorted > 0 then Palette.Colors.DockWood else Palette.Colors.NeutralLight
		primaryBtn.Size = UDim2.new(0.49, 0, 0, 50)
	end
end

function BagController.mount(menusGui: ScreenGui)
	panelHandle = SidePanel.create({
		menuId = "Bag",
		title = "BAG (0 / 5)",
		headerColor = Palette.Colors.DockWood,
		parent = menusGui,
	})

	scroll = Instance.new("ScrollingFrame")
	scroll.Name = "BagList"
	scroll.Size = UDim2.new(1, 0, 1, -66)
	scroll.Position = UDim2.new(0, 0, 0, 0)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 26
	scroll.Parent = panelHandle.body

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = scroll

	emptyLbl = ChunkyUI.createLabel({
		name = "EmptyBag",
		text = "Your bag is empty!\nCast your rod near the water to catch fish.",
		size = UDim2.new(1, -20, 0, 72),
		position = UDim2.fromScale(0.5, 0.42),
		anchorPoint = Vector2.new(0.5, 0.5),
		textColor = Palette.Colors.PanelDark,
		textSize = 16,
		parent = panelHandle.body,
		zIndex = 27,
	})

	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.Size = UDim2.new(1, 0, 0, 54)
	footer.Position = UDim2.new(0, 0, 1, -54)
	footer.BackgroundTransparency = 1
	footer.ZIndex = 26
	footer.Parent = panelHandle.body

	primaryBtn = ChunkyUI.createGlossyButton({
		name = "PrimaryBtn",
		text = "STOCK ALL",
		size = UDim2.new(0.49, 0, 0, 50),
		position = UDim2.new(0, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.Colors.Success,
		textSize = 16,
		parent = footer,
		zIndex = 27,
		onClick = function()
			if State.get().onCoralBay then
				Net.get("IslandQuickSell"):FireServer()
			else
				Net.get("StockAll"):FireServer()
			end
		end,
	})

	secondaryBtn = ChunkyUI.createGlossyButton({
		name = "SecondaryBtn",
		text = "STOCK 1",
		size = UDim2.new(0.49, 0, 0, 50),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.DockWood,
		textSize = 15,
		parent = footer,
		zIndex = 27,
		onClick = function()
			Net.get("StockHeld"):FireServer(selectedUid)
		end,
	})

	State.onChanged(function(st)
		BagController.refresh(st)
	end)
end

return BagController
