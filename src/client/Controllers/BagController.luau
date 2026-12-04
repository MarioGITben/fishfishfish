--!strict

-- Full Multi-Tab Harbor Inventory Drawer (Fish / Rods / Boats / Bait / Gear):
-- • Tab 1 (🐟 Fish): 3D fish thumbnails, per-fish 🔒 Lock button, "⚠ Drops Index" tag on unlocked Rare+,
--   1-tap "🔒 Lock Rare+" button, live Total Bag Value, and STOCK ALL / STOCK 1 (or SELL ALL 70%)
-- • Tab 2 (🎣 Rods): Equip any owned Fishing Rod anywhere + Rod-Gated Auto Rod Tier Upgrade card!
-- • Tab 3 (⛵ Boats): Equip any owned Boat anywhere
-- • Tab 4 (🪱 Bait): Equip / Unequip owned Bait packs
-- • Tab 5 (🎒 Gear): Snapshot of Bag, Market Stall Tier (5/10/15/25), Bucket, Auto Rods & Nets!

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local RodsConfig = require(Shared.Config.Rods)
local BagsConfig = require(Shared.Config.Bags)
local BoatsConfig = require(Shared.Config.Boats)
local BaitConfig = require(Shared.Config.Bait)
local NetsConfig = require(Shared.Config.Nets)
local HarborConfig = require(Shared.Config.Harbor)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local UiArrowTutorial = require(script.Parent.Parent.UI.UiArrowTutorial)
local RareSaleGuard = require(script.Parent.Parent.UI.RareSaleGuard)

type InvTab = "Fish" | "Rods" | "Boats" | "Bait" | "Gear"

local BagController = {}

local panelHandle: SidePanel.SidePanelHandle
local tabButtons: { [InvTab]: TextButton } = {}
local activeTab: InvTab = "Fish"
local selectedAutoSpot = 1
local pendingCoachLockUid: string? = nil
local scroll: ScrollingFrame
local emptyLbl: TextLabel
local fishFooterHolder: Frame
local totalValueLbl: TextLabel
local primaryBtn: TextButton
local secondaryBtn: TextButton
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

local function clearScroll()
	for _, ch in ipairs(scroll:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
end

local function makeActionRow(
	order: number,
	title: string,
	subtitle: string,
	btnText: string,
	btnColor: Color3,
	accentColor: Color3?,
	onClick: (() -> ())?
)
	local row = ChunkyUI.createPanel({
		name = "InvRow_" .. tostring(order),
		size = UDim2.new(1, -6, 0, 68),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.DarkCardBg,
		parent = scroll,
		zIndex = 27,
	})
	row.LayoutOrder = order
	if accentColor then
		ChunkyUI.addStroke(row, 2.4, accentColor)
	end

	local tLbl = ChunkyUI.createLabel({
		name = "Title",
		text = title,
		size = UDim2.new(1, -124, 0, 22),
		position = UDim2.new(0, 10, 0, 8),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 15,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
		stroke = true,
	})
	tLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local sLbl = ChunkyUI.createLabel({
		name = "Sub",
		text = subtitle,
		size = UDim2.new(1, -124, 0, 32),
		position = UDim2.new(0, 10, 0, 31),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 11,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
	})
	sLbl.TextWrapped = true

	if btnText ~= "" then
		ChunkyUI.createGlossyButton({
			name = "ActBtn",
			text = btnText,
			size = UDim2.fromOffset(102, 42),
			position = UDim2.new(1, -8, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			color = btnColor,
			textSize = 13,
			parent = row,
			zIndex = 28,
			onClick = onClick,
		})
	end
end

function BagController.refresh(state: any)
	if not panelHandle or not scroll then
		return
	end

	-- Highlight active tab stroke
	for tId, btn in pairs(tabButtons) do
		local st = btn:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = if tId == activeTab then Color3.fromRGB(255, 255, 255) else Palette.Colors.OutlineDark
			st.Thickness = if tId == activeTab then 3.0 else 2.2
		end
	end

	local cap = math.max(1, tonumber(state.bagCapacity) or 5)
	local bagCount = tonumber(state.bagCount) or 0
	panelHandle.titleLabel.Text = string.format("Inventory  (%d/%d)", bagCount, cap)

	local isFishTab = (activeTab == "Fish")
	fishFooterHolder.Visible = isFishTab
	scroll.Size = if isFishTab then UDim2.new(1, 0, 1, -126) else UDim2.new(1, 0, 1, -44)

	clearScroll()
	local disabledCol = Color3.fromRGB(74, 82, 98)

	if activeTab == "Fish" then
		local raw = state.bagContents or {}
		local sorted = {}
		local totalValue = 0
		for _, item in ipairs(raw) do
			if type(item) == "table" and type(item.fishId) == "string" then
				table.insert(sorted, item)
				totalValue += tonumber(item.value) or 0
			end
		end
		table.sort(sorted, function(a, b)
			return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
		end)

		totalValueLbl.Text = string.format("Bag Value: %s", Format.money(totalValue))
		emptyLbl.Visible = (#sorted == 0)
		emptyLbl.Text = "Your Fish Bag is empty!\nFace open water at your pier & cast your rod."

		local foundSelected = false
		for i, item in ipairs(sorted) do
			local fish = FishConfig.ById[item.fishId]
			local tier = RarityConfig.Tiers[item.rarity] or RarityConfig.Tiers.Common
			local isRarePlus = RarityConfig.RareOrBetter[item.rarity] == true
			local isLocked = item.locked == true
			local isSel = (selectedUid ~= nil and item.uid == selectedUid)
			if isSel then
				foundSelected = true
			end

			local btn = Instance.new("TextButton")
			btn.Name = "FishRow_" .. tostring(i)
			btn.Size = UDim2.new(1, -6, 0, 66)
			btn.BackgroundColor3 = if isSel then Color3.fromRGB(52, 68, 92) else Palette.Colors.DarkCardBg
			btn.BorderSizePixel = 0
			btn.Text = ""
			btn.AutoButtonColor = false
			btn.LayoutOrder = i
			btn.ZIndex = 27
			btn.Parent = scroll
			ChunkyUI.addCorner(btn, UDim.new(0, 10))
			ChunkyUI.addStroke(btn, 2.5, if isSel then Palette.Colors.HeaderSky elseif isLocked then Palette.Colors.Highlight else Palette.Colors.OutlineDark)

			local thumbBg = Instance.new("Frame")
			thumbBg.Size = UDim2.fromOffset(48, 48)
			thumbBg.Position = UDim2.new(0, 7, 0.5, 0)
			thumbBg.AnchorPoint = Vector2.new(0, 0.5)
			thumbBg.BackgroundColor3 = tier.color
			thumbBg.BorderSizePixel = 0
			thumbBg.ZIndex = 28
			thumbBg.Parent = btn
			ChunkyUI.addCorner(thumbBg, UDim.new(0, 8))
			ChunkyUI.addStroke(thumbBg, 2, Palette.Colors.OutlineDark)

			ChunkyUI.createFishViewport({
				parent = thumbBg,
				fishId = item.fishId,
				size = UDim2.fromScale(0.92, 0.92),
				silhouette = false,
				zIndex = 29,
			})

			local displayTitle = (if isLocked then "🔒 " else "") .. (if fish then fish.displayName else tostring(item.fishId))
			local nameLbl = ChunkyUI.createLabel({
				name = "Name",
				text = displayTitle,
				size = UDim2.new(1, -172, 0, 22),
				position = UDim2.new(0, 62, 0, 6),
				textColor = Color3.fromRGB(255, 255, 255),
				textSize = 14,
				xAlign = Enum.TextXAlignment.Left,
				parent = btn,
				zIndex = 28,
				stroke = true,
			})
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local warnTag = if isRarePlus and not isLocked then " • ⚠ Drops Index" else ""
			local metaLbl = ChunkyUI.createLabel({
				name = "Meta",
				text = string.format("%s%s • %s%s", formatMutTag(item), tier.displayName, Format.weight(item.weight or 0), warnTag),
				size = UDim2.new(1, -172, 0, 28),
				position = UDim2.new(0, 62, 0, 28),
				textColor = if isRarePlus and not isLocked then Color3.fromRGB(255, 206, 98) else Palette.Colors.DarkMutedText,
				textSize = 11,
				xAlign = Enum.TextXAlignment.Left,
				parent = btn,
				zIndex = 28,
			})
			metaLbl.TextWrapped = true

			ChunkyUI.createLabel({
				name = "Val",
				text = Format.money(item.value or 0),
				size = UDim2.fromOffset(62, 24),
				position = UDim2.new(1, -46, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				textColor = Palette.Colors.Success,
				textSize = 15,
				xAlign = Enum.TextXAlignment.Right,
				parent = btn,
				zIndex = 28,
				stroke = true,
			})

			-- Per-fish 🔒 Lock toggle button (registered for RareSaleGuard Coach Mark arrow!)
			local lockBtn = ChunkyUI.createGlossyButton({
				name = "LockBtn",
				text = if isLocked then "🔒" else "🔓",
				size = UDim2.fromOffset(34, 34),
				position = UDim2.new(1, -8, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				color = if isLocked then Palette.Colors.HeaderGold else Palette.Colors.PanelDark,
				textSize = 15,
				parent = btn,
				zIndex = 29,
				onClick = function()
					if pendingCoachLockUid == item.uid then
						pendingCoachLockUid = nil
						UiArrowTutorial.pointAt(nil)
					end
					Net.get("ToggleFishLock"):FireServer(item.uid)
				end,
			})
			UiArrowTutorial.registerTarget("FishLockBtn_" .. tostring(item.uid), lockBtn, "Left", "LOCK!")
			if pendingCoachLockUid == item.uid then
				if isLocked then
					pendingCoachLockUid = nil
					UiArrowTutorial.pointAt(nil)
				else
					UiArrowTutorial.pointAt("FishLockBtn_" .. tostring(item.uid), "LOCK!")
				end
			end

			btn.Activated:Connect(function()
				selectedUid = if selectedUid == item.uid then nil else item.uid
				BagController.refresh(State.get())
			end)
		end

		if not foundSelected then
			selectedUid = nil
		end

		if state.onCoralBay then
			primaryBtn.Text = "SELL ALL (70%)"
			primaryBtn.BackgroundColor3 = if #sorted > 0 then Palette.Colors.HeaderGold else disabledCol
			secondaryBtn.Visible = false
			primaryBtn.Size = UDim2.new(0.64, 0, 0, 42)
		else
			primaryBtn.Text = "STOCK ALL"
			primaryBtn.BackgroundColor3 = if #sorted > 0 then Palette.Colors.Success else disabledCol
			secondaryBtn.Visible = true
			secondaryBtn.Text = if selectedUid then "STOCK 1" else "STOCK TOP"
			secondaryBtn.BackgroundColor3 = if #sorted > 0 then Palette.Colors.DockWood else disabledCol
			primaryBtn.Size = UDim2.new(0.35, 0, 0, 42)
		end
	elseif activeTab == "Rods" then
		emptyLbl.Visible = false
		local order = 0
		local money = tonumber(state.money) or 0
		local autoRods = tonumber(state.autoRods) or 0
		local spotRods = if type(state.autoRodRods) == "table" then state.autoRodRods else {}
		selectedAutoSpot = math.clamp(selectedAutoSpot, 1, HarborConfig.AutoRod.maxSpots)

		-- Per-Spot Auto Rod Selector Bar (pick Spot #1, #2, or #3 individually — upgrade to ANY owned rod in ANY order!)
		order += 1
		local spotPanel = ChunkyUI.createPanel({
			name = "AutoSpotSelector",
			size = UDim2.new(1, -6, 0, 74),
			position = UDim2.new(0, 0, 0, 0),
			bgColor = Palette.Colors.DarkInnerBg,
			parent = scroll,
			zIndex = 27,
		})
		spotPanel.LayoutOrder = order
		ChunkyUI.addStroke(spotPanel, 2.2, Palette.Colors.Highlight)

		ChunkyUI.createLabel({
			name = "SpotHeader",
			text = "⚡ Pick an Auto Rod Spot to upgrade individually (uses Bucket):",
			size = UDim2.new(1, -12, 0, 20),
			position = UDim2.new(0, 6, 0, 4),
			textColor = Palette.Colors.Highlight,
			textSize = 11,
			xAlign = Enum.TextXAlignment.Left,
			parent = spotPanel,
			zIndex = 28,
			stroke = true,
		})

		local spotRow = Instance.new("Frame")
		spotRow.Size = UDim2.new(1, -12, 0, 40)
		spotRow.Position = UDim2.new(0, 6, 0, 28)
		spotRow.BackgroundTransparency = 1
		spotRow.ZIndex = 28
		spotRow.Parent = spotPanel
		local sLay = Instance.new("UIListLayout")
		sLay.FillDirection = Enum.FillDirection.Horizontal
		sLay.Padding = UDim.new(0, 6)
		sLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		sLay.Parent = spotRow

		for sIdx = 1, HarborConfig.AutoRod.maxSpots do
			local planted = sIdx <= autoRods
			local assignedId = tostring(spotRods[sIdx] or "StarterRod")
			local aRod = RodsConfig.ById[assignedId] or RodsConfig.List[1]
			local shortName = aRod.displayName:match("^%S+") or "Wood"
			local isSel = (sIdx == selectedAutoSpot)
			local sBtn = ChunkyUI.createGlossyButton({
				name = "SpotBtn_" .. tostring(sIdx),
				text = if planted then string.format("#%d: %s", sIdx, shortName) else string.format("#%d: Empty", sIdx),
				size = UDim2.new(0.315, 0, 0, 36),
				color = if isSel then Palette.Colors.HeaderSky elseif planted then Palette.Colors.DarkCardBg else Color3.fromRGB(48, 52, 64),
				textSize = 11,
				parent = spotRow,
				zIndex = 29,
				onClick = function()
					selectedAutoSpot = sIdx
					BagController.refresh(State.get())
				end,
			})
			local st = sBtn:FindFirstChildOfClass("UIStroke")
			if st and isSel then
				st.Color = Color3.fromRGB(255, 255, 255)
				st.Thickness = 3
			end
		end

		-- Owned Fishing Rods: Equip in hand OR apply directly to the selected Auto Rod Spot (in ANY order!)
		local spotPlanted = selectedAutoSpot <= autoRods
		local curSpotRodId = tostring(spotRods[selectedAutoSpot] or "StarterRod")
		for _, rod in ipairs(RodsConfig.List) do
			if state.rods and state.rods[rod.id] then
				order += 1
				local eq = state.equippedRod == rod.id
				local autoInfo = HarborConfig.AutoRod.byRodId[rod.id]
				local alreadyOnSpot = spotPlanted and (curSpotRodId == rod.id)
				local upgPrice = if autoInfo then autoInfo.price else 0

				local row = ChunkyUI.createPanel({
					name = "RodRow_" .. rod.id,
					size = UDim2.new(1, -6, 0, 74),
					position = UDim2.new(0, 0, 0, 0),
					bgColor = Palette.Colors.DarkCardBg,
					parent = scroll,
					zIndex = 27,
				})
				row.LayoutOrder = order
				if eq then
					ChunkyUI.addStroke(row, 2.4, Palette.Colors.HeaderSky)
				end

				ChunkyUI.createLabel({
					name = "Title",
					text = "🎣 " .. rod.displayName,
					size = UDim2.new(1, -186, 0, 22),
					position = UDim2.new(0, 10, 0, 7),
					textColor = Color3.fromRGB(255, 255, 255),
					textSize = 14,
					xAlign = Enum.TextXAlignment.Left,
					parent = row,
					zIndex = 28,
					stroke = true,
				})

				local autoSub = if autoInfo
					then string.format("Hand x%.2f • Auto #%d: %.1fs", rod.luck, selectedAutoSpot, autoInfo.interval)
					else string.format("Luck x%.2f • Bite %.1f-%.1fs", rod.luck, rod.biteMin, rod.biteMax)
				ChunkyUI.createLabel({
					name = "Sub",
					text = autoSub,
					size = UDim2.new(1, -186, 0, 32),
					position = UDim2.new(0, 10, 0, 32),
					textColor = Palette.Colors.DarkMutedText,
					textSize = 11,
					xAlign = Enum.TextXAlignment.Left,
					parent = row,
					zIndex = 28,
				})

				-- Equip in hand button
				ChunkyUI.createGlossyButton({
					name = "EquipHandBtn",
					text = if eq then "IN HAND" else "EQUIP",
					size = UDim2.fromOffset(76, 40),
					position = UDim2.new(1, -96, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = if eq then disabledCol else Palette.Colors.HeaderSky,
					textSize = 11,
					parent = row,
					zIndex = 28,
					onClick = if eq then nil else function()
						Net.get("EquipRod"):FireServer(rod.id)
					end,
				})

				-- Per-Spot Auto Rod Upgrade button (any owned rod, no forced order!)
				local autoBtnTxt: string
				local autoBtnCol: Color3
				if not spotPlanted then
					autoBtnTxt = "PLANT #" .. tostring(selectedAutoSpot)
					autoBtnCol = disabledCol
				elseif alreadyOnSpot then
					autoBtnTxt = "ON #" .. tostring(selectedAutoSpot)
					autoBtnCol = Palette.Colors.Success
				elseif upgPrice <= 0 then
					autoBtnTxt = "SET #" .. tostring(selectedAutoSpot)
					autoBtnCol = Palette.Colors.DockWood
				else
					autoBtnTxt = string.format("#%d %s", selectedAutoSpot, Format.money(upgPrice))
					autoBtnCol = if money >= upgPrice then Palette.Colors.HeaderGold else disabledCol
				end
				ChunkyUI.createGlossyButton({
					name = "SetAutoBtn",
					text = autoBtnTxt,
					size = UDim2.fromOffset(82, 40),
					position = UDim2.new(1, -8, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = autoBtnCol,
					textSize = 11,
					parent = row,
					zIndex = 28,
					onClick = function()
						Net.get("BuyItem"):FireServer("AutoRodSpotUpgrade", {
							spotIndex = selectedAutoSpot,
							rodId = rod.id,
						})
					end,
				})
			end
		end
	elseif activeTab == "Boats" then
		local order = 0
		for _, boat in ipairs(BoatsConfig.List) do
			if state.boats and state.boats[boat.id] then
				order += 1
				local eq = state.equippedBoat == boat.id
				makeActionRow(
					order,
					"⛵ " .. boat.displayName,
					string.format("+%d Cooler Slots • %s", boat.coolerBonus or 0, boat.description),
					if eq then "DOCKED" else "EQUIP",
					if eq then disabledCol else Palette.Colors.HeaderSky,
					if eq then Palette.Colors.Success else nil,
					if eq then nil else function()
						Net.get("EquipBoat"):FireServer(boat.id)
					end
				)
			end
		end
		emptyLbl.Visible = (order == 0)
		emptyLbl.Text = "No boats owned yet!\nVisit the Harbor Shop to buy your first Rowboat."
	elseif activeTab == "Bait" then
		local order = 0
		local ownedBait = state.bait or {}
		for _, bait in ipairs(BaitConfig.List) do
			local qty = tonumber(ownedBait[bait.id]) or 0
			if qty > 0 then
				order += 1
				local eq = state.equippedBait == bait.id
				makeActionRow(
					order,
					string.format("🪱 %s (x%d)", bait.displayName, qty),
					bait.description,
					if eq then "UNEQUIP" else "EQUIP",
					if eq then Palette.Colors.DangerAlert else Palette.Colors.Success,
					if eq then bait.color else nil,
					function()
						Net.get("EquipBait"):FireServer(if eq then "" else bait.id)
					end
				)
			end
		end
		emptyLbl.Visible = (order == 0)
		emptyLbl.Text = "No bait in your tackle box!\nBuy Bait packs at the physical Harbor Shop."
	elseif activeTab == "Gear" then
		emptyLbl.Visible = false
		local order = 0
		local bagInfo = BagsConfig.ById[state.bag] or BagsConfig.List[1]
		order += 1
		makeActionRow(order, "🎒 " .. bagInfo.displayName, string.format("Holds up to %d fish in your bag.", cap), "ACTIVE", disabledCol, nil, nil)

		local sLvl = math.clamp(tonumber(state.customerLevel) or 1, 1, #HarborConfig.Market.customerLevels)
		local stallInfo = HarborConfig.Market.customerLevels[sLvl]
		order += 1
		makeActionRow(
			order,
			string.format("🏪 Stall Lv.%d: %s", sLvl, stallInfo.label),
			string.format("Stacks %d/%d fish • Customers every %.1fs!", tonumber(state.stockCount) or 0, stallInfo.stockCapacity or 5, stallInfo.interval),
			"LV." .. tostring(sLvl),
			Palette.Colors.HeaderGold,
			nil,
			nil
		)

		local bLvl = math.clamp(tonumber(state.bucketLevel) or 1, 1, #HarborConfig.Bucket.levels)
		local bInfo = HarborConfig.Bucket.levels[bLvl]
		order += 1
		makeActionRow(
			order,
			"🪣 " .. bInfo.label,
			string.format("Stores %d/%d passive fish from Auto Rods & Nets.", tonumber(state.bucketCount) or 0, bInfo.capacity),
			"LV." .. tostring(bLvl),
			Palette.Colors.HeaderSky,
			nil,
			nil
		)

		local ownedNets = {}
		for _, n in ipairs(NetsConfig.List) do
			if state.nets and state.nets[n.id] then
				table.insert(ownedNets, n.displayName)
			end
		end
		order += 1
		makeActionRow(
			order,
			string.format("🕸 Nets & Offline (%dh Cap)", tonumber(state.offlineCapHours) or 2),
			if #ownedNets > 0 then table.concat(ownedNets, ", ") else "No Fishing Nets owned yet — visit Harbor Shop!",
			tostring(#ownedNets) .. " NETS",
			disabledCol,
			nil,
			nil
		)
	end
end

function BagController.mount(menusGui: ScreenGui)
	panelHandle = SidePanel.create({
		menuId = "Bag",
		title = "Inventory (0/5)",
		headerColor = Palette.Colors.DockWood,
		parent = menusGui,
		layout = "Right",
		widthScale = 0.41,
		maxWidth = 436,
	})

	-- Top 5-Tab Bar (Fish | Rods | Boats | Bait | Gear)
	local tabBar = Instance.new("Frame")
	tabBar.Name = "InventoryTabs"
	tabBar.Size = UDim2.new(1, 0, 0, 36)
	tabBar.Position = UDim2.new(0, 0, 0, 0)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 26
	tabBar.Parent = panelHandle.body

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 4)
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.Parent = tabBar

	local tabDefs: { { id: InvTab, label: string, color: Color3 } } = {
		{ id = "Fish", label = "🐟 Fish", color = Palette.Colors.HeaderSky },
		{ id = "Rods", label = "🎣 Rods", color = Palette.Colors.DockWood },
		{ id = "Boats", label = "⛵ Boats", color = Palette.Colors.Success },
		{ id = "Bait", label = "🪱 Bait", color = Color3.fromRGB(224, 96, 152) },
		{ id = "Gear", label = "🎒 Gear", color = Palette.Colors.HeaderPurple },
	}
	for _, t in ipairs(tabDefs) do
		local b = ChunkyUI.createGlossyButton({
			name = "InvTab_" .. t.id,
			text = t.label,
			size = UDim2.new(0.19, 0, 0, 34),
			color = t.color,
			textSize = 11,
			parent = tabBar,
			zIndex = 27,
			onClick = function()
				activeTab = t.id
				BagController.refresh(State.get())
			end,
		})
		tabButtons[t.id] = b
	end

	scroll = Instance.new("ScrollingFrame")
	scroll.Name = "InventoryList"
	scroll.Size = UDim2.new(1, 0, 1, -126)
	scroll.Position = UDim2.new(0, 0, 0, 42)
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
		text = "Your Fish Bag is empty!",
		size = UDim2.new(1, -20, 0, 72),
		position = UDim2.fromScale(0.5, 0.48),
		anchorPoint = Vector2.new(0.5, 0.5),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 14,
		parent = panelHandle.body,
		zIndex = 27,
	})

	fishFooterHolder = Instance.new("Frame")
	fishFooterHolder.Name = "FishFooter"
	fishFooterHolder.Size = UDim2.new(1, 0, 0, 76)
	fishFooterHolder.Position = UDim2.new(0, 0, 1, -76)
	fishFooterHolder.BackgroundTransparency = 1
	fishFooterHolder.ZIndex = 26
	fishFooterHolder.Parent = panelHandle.body

	totalValueLbl = ChunkyUI.createLabel({
		name = "TotalBagValue",
		text = "Bag Value: $0",
		size = UDim2.new(1, 0, 0, 24),
		position = UDim2.new(0, 0, 0, 0),
		textColor = Palette.Colors.Success,
		textSize = 16,
		parent = fishFooterHolder,
		zIndex = 27,
		stroke = true,
	})

	local btnRow = Instance.new("Frame")
	btnRow.Size = UDim2.new(1, 0, 0, 46)
	btnRow.Position = UDim2.new(0, 0, 1, -46)
	btnRow.BackgroundTransparency = 1
	btnRow.ZIndex = 26
	btnRow.Parent = fishFooterHolder

	-- 1-tap "🔒 Lock Rare+" safety button!
	ChunkyUI.createGlossyButton({
		name = "LockRareBtn",
		text = "🔒 Rare+",
		size = UDim2.new(0.28, 0, 0, 42),
		position = UDim2.new(0, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.Colors.HeaderGold,
		textSize = 12,
		parent = btnRow,
		zIndex = 27,
		onClick = function()
			Net.get("LockAllRare"):FireServer()
		end,
	})

	primaryBtn = ChunkyUI.createGlossyButton({
		name = "PrimaryBtn",
		text = "STOCK ALL",
		size = UDim2.new(0.35, 0, 0, 42),
		position = UDim2.new(0.30, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.Colors.Success,
		textSize = 13,
		parent = btnRow,
		zIndex = 27,
		onClick = function()
			if State.get().onCoralBay then
				RareSaleGuard.confirmOrExecute("IslandSell", nil, function()
					Net.get("IslandQuickSell"):FireServer()
				end)
			else
				RareSaleGuard.confirmOrExecute("StockAll", nil, function()
					Net.get("StockAll"):FireServer()
				end)
			end
		end,
	})

	secondaryBtn = ChunkyUI.createGlossyButton({
		name = "SecondaryBtn",
		text = "STOCK 1",
		size = UDim2.new(0.33, 0, 0, 42),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.DockWood,
		textSize = 13,
		parent = btnRow,
		zIndex = 27,
		onClick = function()
			local uid = selectedUid
			RareSaleGuard.confirmOrExecute("StockOne", uid, function()
				Net.get("StockHeld"):FireServer(uid)
			end)
		end,
	})

	RareSaleGuard.setInventoryCoachOpener(function(fishUid)
		BagController.openToTab("Fish", nil, fishUid)
	end)

	UIState.onChanged(function(snap)
		if snap.activeMenu == "Bag" then
			BagController.refresh(State.get())
		else
			if pendingCoachLockUid then
				pendingCoachLockUid = nil
				UiArrowTutorial.pointAt(nil)
			end
		end
	end)
	State.onChanged(function(st)
		if UIState.isMenuOpen("Bag") then
			BagController.refresh(st)
		end
	end)
end

function BagController.openToTab(tab: InvTab, spotIndex: number?, coachLockUid: string?)
	activeTab = tab
	if spotIndex then
		selectedAutoSpot = math.clamp(spotIndex, 1, HarborConfig.AutoRod.maxSpots)
	end
	pendingCoachLockUid = coachLockUid
	UIState.openMenu("Bag")
	BagController.refresh(State.get())
end

return BagController
