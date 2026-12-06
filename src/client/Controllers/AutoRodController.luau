--!strict

-- Dedicated Automated Rod Manager Modal (separate from Inventory!):
-- Pick Spot #1 / #2 / #3 individually and assign ANY owned rod (inherits its permanent Rod Level & speed!).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local RodsConfig = require(Shared.Config.Rods)
local HarborConfig = require(Shared.Config.Harbor)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)

local AutoRodController = {}

local panelHandle: SidePanel.SidePanelHandle
local spotRow: Frame
local rodScroll: ScrollingFrame
local infoBannerLbl: TextLabel
local selectedSpot = 1

local function clearChildren(frame: Instance)
	for _, ch in ipairs(frame:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
end

function AutoRodController.refresh(state: any)
	if not panelHandle or not spotRow or not rodScroll then
		return
	end

	clearChildren(spotRow)
	clearChildren(rodScroll)

	local money = tonumber(state.money) or 0
	local autoRods = tonumber(state.autoRods) or 0
	local spotRods = if type(state.autoRodRods) == "table" then state.autoRodRods else {}
	local rodLevels = if type(state.rodLevels) == "table" then state.rodLevels else {}
	selectedSpot = math.clamp(selectedSpot, 1, HarborConfig.AutoRod.maxSpots)

	if autoRods == 0 then
		infoBannerLbl.Text = "Stand on your orange Rod Spot #1 on the pier shore to plant your first Auto Rod!"
		infoBannerLbl.TextColor3 = Palette.Colors.Highlight
	else
		infoBannerLbl.Text = string.format("Select Spot #1–#%d to assign a rod (catches Common–Epic • Legendary+ require casting your Rod offshore!)", HarborConfig.AutoRod.maxSpots)
		infoBannerLbl.TextColor3 = Color3.fromRGB(182, 224, 255)
	end

	-- 3 Spot Selector Cards
	for sIdx = 1, HarborConfig.AutoRod.maxSpots do
		local planted = sIdx <= autoRods
		local assignedId = tostring(spotRods[sIdx] or "StarterRod")
		local aRod = RodsConfig.ById[assignedId] or RodsConfig.List[1]
		local aLvl = math.clamp(math.floor(tonumber(rodLevels[assignedId]) or 1), 1, RodsConfig.MaxUpgradeLevel)
		local aStats = RodsConfig.getRodStats(assignedId, aLvl)
		local aInfo = HarborConfig.AutoRod.byRodId[assignedId]
		local effSec = if aInfo then math.max(1.2, math.floor(aInfo.interval * aStats.biteSpeedMult * 10 + 0.5) / 10) else 6.0
		local isSel = (sIdx == selectedSpot)
		local plantCost = HarborConfig.AutoRod.spotPrices[sIdx] or 0

		local btn = Instance.new("TextButton")
		btn.Name = "AutoSpot_" .. tostring(sIdx)
		btn.Size = UDim2.new(0.32, 0, 1, 0)
		btn.Position = UDim2.new((sIdx - 1) * 0.34, 0, 0, 0)
		btn.BackgroundColor3 = if isSel then Color3.fromRGB(36, 62, 92) elseif planted then Palette.Colors.DarkCardBg else Color3.fromRGB(34, 38, 48)
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.ZIndex = 27
		btn.Parent = spotRow
		ChunkyUI.addCorner(btn, UDim.new(0, 10))
		ChunkyUI.styleTabButton(btn, isSel, if planted then Palette.Colors.HeaderSky else Palette.Colors.Highlight, "Bottom")

		local shortName = aRod.displayName:gsub(" Rod$", "")
		local lvlTag = if aLvl >= RodsConfig.MaxUpgradeLevel then " ★MAX" elseif aLvl > 1 then (" Lv." .. tostring(aLvl)) else ""
		ChunkyUI.createLabel({
			name = "SpotTitle",
			text = string.format("SPOT #%d", sIdx),
			size = UDim2.new(1, -8, 0, 18),
			position = UDim2.new(0, 4, 0, 5),
			textColor = if planted then Palette.Colors.HeaderSky else Palette.Colors.Highlight,
			textSize = 11,
			parent = btn,
			zIndex = 28,
			stroke = true,
		})
		local rodLbl = ChunkyUI.createLabel({
			name = "SpotRod",
			text = if planted then (shortName .. lvlTag) else ("Unplanted (" .. Format.money(plantCost) .. ")"),
			size = UDim2.new(1, -10, 0, 20),
			position = UDim2.new(0, 5, 0, 23),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 12,
			parent = btn,
			zIndex = 28,
			stroke = true,
		})
		rodLbl.TextTruncate = Enum.TextTruncate.AtEnd

		ChunkyUI.createLabel({
			name = "SpotSpeed",
			text = if planted then string.format("⏱ Catch every %.1fs", effSec) else "Walk to orange pad",
			size = UDim2.new(1, -8, 0, 16),
			position = UDim2.new(0, 4, 1, -20),
			textColor = if planted then Palette.Colors.Success else Palette.Colors.DarkMutedText,
			textSize = 10,
			parent = btn,
			zIndex = 28,
		})

		btn.Activated:Connect(function()
			selectedSpot = sIdx
			AutoRodController.refresh(State.get())
		end)
	end

	-- Owned Rods assignable to the selected Auto Rod Spot
	local spotPlanted = selectedSpot <= autoRods
	local curSpotRodId = tostring(spotRods[selectedSpot] or "StarterRod")
	local disabledCol = Color3.fromRGB(68, 76, 92)
	local order = 0

	for _, rod in ipairs(RodsConfig.List) do
		if state.rods and state.rods[rod.id] then
			order += 1
			local rLvl = math.clamp(math.floor(tonumber(rodLevels[rod.id]) or 1), 1, RodsConfig.MaxUpgradeLevel)
			local rStats = RodsConfig.getRodStats(rod.id, rLvl)
			local autoInfo = HarborConfig.AutoRod.byRodId[rod.id]
			local alreadyOnSpot = spotPlanted and (curSpotRodId == rod.id)
			local upgPrice = if autoInfo then autoInfo.price else 0
			local effInterval = if autoInfo then math.max(1.2, math.floor(autoInfo.interval * rStats.biteSpeedMult * 10 + 0.5) / 10) else 6.0
			local lvlBadge = if rLvl >= RodsConfig.MaxUpgradeLevel then " ★MAX" elseif rLvl > 1 then string.format(" Lv.%d", rLvl) else ""

			local row = ChunkyUI.createPanel({
				name = "AutoRodRow_" .. rod.id,
				size = UDim2.new(1, -6, 0, 68),
				position = UDim2.new(0, 0, 0, 0),
				bgColor = Palette.Colors.DarkCardBg,
				parent = rodScroll,
				zIndex = 27,
			})
			row.LayoutOrder = order
			if alreadyOnSpot then
				ChunkyUI.addStroke(row, 2.4, Palette.Colors.Success)
			end

			ChunkyUI.createLabel({
				name = "Title",
				text = "⚡ " .. rod.displayName .. lvlBadge,
				size = UDim2.new(1, -134, 0, 22),
				position = UDim2.new(0, 12, 0, 8),
				textColor = if rLvl >= RodsConfig.MaxUpgradeLevel then Palette.Colors.HeaderGold else Color3.fromRGB(255, 255, 255),
				textSize = 15,
				xAlign = Enum.TextXAlignment.Left,
				parent = row,
				zIndex = 28,
				stroke = true,
			})

			ChunkyUI.createLabel({
				name = "Sub",
				text = string.format("Auto Catch: %.1fs • Luck x%.2f • Mut %.2fx (feeds Bucket)", effInterval, rStats.luck, rStats.mutationMultiplier),
				size = UDim2.new(1, -134, 0, 28),
				position = UDim2.new(0, 12, 0, 32),
				textColor = Palette.Colors.DarkMutedText,
				textSize = 11,
				xAlign = Enum.TextXAlignment.Left,
				parent = row,
				zIndex = 28,
			})

			local btnTxt: string
			local btnCol: Color3
			if not spotPlanted then
				btnTxt = "PLANT #" .. tostring(selectedSpot)
				btnCol = disabledCol
			elseif alreadyOnSpot then
				btnTxt = "ACTIVE #" .. tostring(selectedSpot)
				btnCol = Palette.Colors.Success
			elseif upgPrice <= 0 then
				btnTxt = "SET #" .. tostring(selectedSpot)
				btnCol = Palette.Colors.HeaderSky
			else
				btnTxt = string.format("SET %s", Format.money(upgPrice))
				btnCol = if money >= upgPrice then Palette.Colors.HeaderGold else disabledCol
			end

			ChunkyUI.createGlossyButton({
				name = "AssignBtn",
				text = btnTxt,
				size = UDim2.fromOffset(112, 42),
				position = UDim2.new(1, -10, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				color = btnCol,
				textSize = 12,
				parent = row,
				zIndex = 28,
				onClick = if alreadyOnSpot then nil else function()
					Net.get("BuyItem"):FireServer("AutoRodSpotUpgrade", {
						spotIndex = selectedSpot,
						rodId = rod.id,
					})
				end,
			})
		end
	end
end

function AutoRodController.openToSpot(spotIndex: number?)
	if spotIndex then
		selectedSpot = math.clamp(spotIndex, 1, HarborConfig.AutoRod.maxSpots)
	end
	if not UIState.isMenuOpen("AutoRods") then
		UIState.openMenu("AutoRods")
	end
	AutoRodController.refresh(State.get())
end

function AutoRodController.mount(menusGui: ScreenGui)
	panelHandle = SidePanel.create({
		menuId = "AutoRods",
		title = "Auto Rods Manager",
		icon = "⚡",
		headerColor = Palette.Colors.DockWood,
		parent = menusGui,
		layout = "Center",
		widthScale = 0.62,
		heightScale = 0.78,
		maxWidth = 600,
		maxHeight = 450,
	})

	infoBannerLbl = ChunkyUI.createLabel({
		name = "AutoInfo",
		text = "Select a planted Auto Rod spot to assign any owned rod!",
		size = UDim2.new(1, -8, 0, 22),
		position = UDim2.new(0, 4, 0, 2),
		textColor = Color3.fromRGB(182, 224, 255),
		textSize = 12,
		parent = panelHandle.body,
		zIndex = 27,
		stroke = true,
	})

	spotRow = Instance.new("Frame")
	spotRow.Name = "SpotSelectorRow"
	spotRow.Size = UDim2.new(1, 0, 0, 68)
	spotRow.Position = UDim2.new(0, 0, 0, 28)
	spotRow.BackgroundTransparency = 1
	spotRow.ZIndex = 26
	spotRow.Parent = panelHandle.body

	rodScroll = Instance.new("ScrollingFrame")
	rodScroll.Name = "AutoRodList"
	rodScroll.Size = UDim2.new(1, 0, 1, -104)
	rodScroll.Position = UDim2.new(0, 0, 0, 102)
	rodScroll.BackgroundTransparency = 1
	rodScroll.BorderSizePixel = 0
	rodScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rodScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	rodScroll.ZIndex = 26
	rodScroll.Parent = panelHandle.body
	ChunkyUI.styleScrollFrame(rodScroll)

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 7)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = rodScroll

	UIState.onChanged(function(snap)
		if snap.activeMenu == "AutoRods" then
			AutoRodController.refresh(State.get())
		end
	end)
	State.onChanged(function(st)
		if UIState.isMenuOpen("AutoRods") then
			AutoRodController.refresh(st)
		end
	end)
end

return AutoRodController
