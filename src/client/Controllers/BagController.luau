--!strict

-- Sleek Dark-Slate Right-Side Bag Drawer (Reference Image 2 Right-Panel Style!):
-- • Displays caught fish sorted by value descending with 3D ViewportFrame fish thumbnails & rarity borders
-- • Shows live Total Bag Value ($X) right above vibrant green STOCK ALL & orange STOCK 1 buttons
-- • Reuses pooled card instances for smooth mobile performance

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
	thumbBg: Frame,
	viewport: ViewportFrame,
	lastFishId: string?,
	nameLbl: TextLabel,
	metaLbl: TextLabel,
	valLbl: TextLabel,
	uid: string?,
}

local BagController = {}

local panelHandle: SidePanel.SidePanelHandle
local scroll: ScrollingFrame
local emptyLbl: TextLabel
local totalValueLbl: TextLabel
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
		btn.BackgroundColor3 = Palette.Colors.DarkCardBg
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.ZIndex = 27
		btn.LayoutOrder = idx
		btn.Visible = false
		btn.Parent = scroll
		ChunkyUI.addCorner(btn, UDim.new(0, 10))
		local stroke = ChunkyUI.addStroke(btn, 2.5, Palette.Colors.OutlineDark)

		-- 3D Fish Thumbnail tile on left (just like Reference Image 2 right Pets drawer!)
		local thumbBg = Instance.new("Frame")
		thumbBg.Name = "Thumb"
		thumbBg.Size = UDim2.fromOffset(48, 48)
		thumbBg.Position = UDim2.new(0, 7, 0.5, 0)
		thumbBg.AnchorPoint = Vector2.new(0, 0.5)
		thumbBg.BackgroundColor3 = Palette.Colors.DarkInnerBg
		thumbBg.BorderSizePixel = 0
		thumbBg.ZIndex = 28
		thumbBg.Parent = btn
		ChunkyUI.addCorner(thumbBg, UDim.new(0, 8))
		ChunkyUI.addStroke(thumbBg, 2, Palette.Colors.OutlineDark)

		local vp = Instance.new("ViewportFrame")
		vp.Name = "FishThumb"
		vp.Size = UDim2.fromScale(0.92, 0.92)
		vp.Position = UDim2.fromScale(0.5, 0.5)
		vp.AnchorPoint = Vector2.new(0.5, 0.5)
		vp.BackgroundTransparency = 1
		vp.ZIndex = 29
		vp.Parent = thumbBg

		local nameLbl = ChunkyUI.createLabel({
			name = "Name",
			text = "",
			size = UDim2.new(1, -142, 0, 24),
			position = UDim2.new(0, 62, 0, 8),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 15,
			xAlign = Enum.TextXAlignment.Left,
			parent = btn,
			zIndex = 28,
			stroke = true,
		})
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local metaLbl = ChunkyUI.createLabel({
			name = "Meta",
			text = "",
			size = UDim2.new(1, -142, 0, 20),
			position = UDim2.new(0, 62, 0, 34),
			textColor = Palette.Colors.DarkMutedText,
			textSize = 12,
			xAlign = Enum.TextXAlignment.Left,
			parent = btn,
			zIndex = 28,
		})
		metaLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local valLbl = ChunkyUI.createLabel({
			name = "Val",
			text = "$0",
			size = UDim2.fromOffset(72, 34),
			position = UDim2.new(1, -10, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			textColor = Palette.Colors.Success,
			textSize = 16,
			xAlign = Enum.TextXAlignment.Right,
			parent = btn,
			zIndex = 28,
			stroke = true,
		})

		local card: BagCard = {
			btn = btn,
			stroke = stroke,
			thumbBg = thumbBg,
			viewport = vp,
			lastFishId = nil,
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
	local totalValue = 0
	for _, item in ipairs(raw) do
		if type(item) == "table" then
			table.insert(sorted, item)
			totalValue += tonumber(item.value) or 0
		end
	end
	table.sort(sorted, function(a, b)
		return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
	end)

	local cap = math.max(1, tonumber(state.bagCapacity) or 5)
	panelHandle.titleLabel.Text = string.format("FISH BAG  (%d/%d)", #sorted, cap)
	totalValueLbl.Text = string.format("Bag Value: %s", Format.money(totalValue))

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
			card.btn.BackgroundColor3 = if isSel then Color3.fromRGB(52, 68, 92) else Palette.Colors.DarkCardBg
			card.stroke.Color = if isSel then Palette.Colors.HeaderSky else Palette.Colors.OutlineDark
			card.thumbBg.BackgroundColor3 = tier.color
			if card.lastFishId ~= item.fishId then
				card.lastFishId = item.fishId
				ChunkyUI.setViewportFish(card.viewport, item.fishId, false)
			end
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
		primaryBtn.BackgroundColor3 = if #sorted > 0 then Palette.Colors.HeaderGold else Color3.fromRGB(72, 80, 96)
		secondaryBtn.Visible = false
		primaryBtn.Size = UDim2.new(1, 0, 0, 46)
	else
		primaryBtn.Text = "STOCK ALL"
		primaryBtn.BackgroundColor3 = if #sorted > 0 then Palette.Colors.Success else Color3.fromRGB(72, 80, 96)
		secondaryBtn.Visible = true
		secondaryBtn.Text = if selectedUid then "STOCK 1" else "STOCK TOP"
		secondaryBtn.BackgroundColor3 = if #sorted > 0 then Palette.Colors.DockWood else Color3.fromRGB(72, 80, 96)
		primaryBtn.Size = UDim2.new(0.49, 0, 0, 46)
	end
end

function BagController.mount(menusGui: ScreenGui)
	panelHandle = SidePanel.create({
		menuId = "Bag",
		title = "FISH BAG (0/5)",
		headerColor = Palette.Colors.DockWood,
		parent = menusGui,
		layout = "Right",
		widthScale = 0.36,
		maxWidth = 390,
	})

	scroll = Instance.new("ScrollingFrame")
	scroll.Name = "BagList"
	scroll.Size = UDim2.new(1, 0, 1, -86)
	scroll.Position = UDim2.new(0, 0, 0, 0)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 26
	scroll.Parent = panelHandle.body

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = scroll

	emptyLbl = ChunkyUI.createLabel({
		name = "EmptyBag",
		text = "Your bag is empty!\nFace the water at your pier & cast your rod.",
		size = UDim2.new(1, -20, 0, 72),
		position = UDim2.fromScale(0.5, 0.42),
		anchorPoint = Vector2.new(0.5, 0.5),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 15,
		parent = panelHandle.body,
		zIndex = 27,
	})

	-- Live Total Bag Value Strip (matching Reference Image 2's green "$25.5K/s" right-panel summary!)
	totalValueLbl = ChunkyUI.createLabel({
		name = "TotalBagValue",
		text = "Bag Value: $0",
		size = UDim2.new(1, 0, 0, 24),
		position = UDim2.new(0, 0, 1, -78),
		textColor = Palette.Colors.Success,
		textSize = 17,
		parent = panelHandle.body,
		zIndex = 27,
		stroke = true,
	})

	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.Size = UDim2.new(1, 0, 0, 50)
	footer.Position = UDim2.new(0, 0, 1, -50)
	footer.BackgroundTransparency = 1
	footer.ZIndex = 26
	footer.Parent = panelHandle.body

	primaryBtn = ChunkyUI.createGlossyButton({
		name = "PrimaryBtn",
		text = "STOCK ALL",
		size = UDim2.new(0.49, 0, 0, 46),
		position = UDim2.new(0, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.Colors.Success,
		textSize = 15,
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
		size = UDim2.new(0.49, 0, 0, 46),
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
