--!strict

-- Messina Island Shipwright Dockyard Controller:
-- • Triggered via "ShipwrightDockPrompt" on Capo Peloro, Aeolian Island, and Calabria Cliffs.
-- • Opens a Wood-and-Brass Dockyard modal (UIState "Shipwright") showing owned boats to launch at
--   that island's pier or dock/store the player's currently deployed boat.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local BoatsConfig = require(Shared.Config.Boats)
local ShipwrightsConfig = require(Shared.Config.Shipwrights)
local Progression = require(Shared.Config.Progression)
local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)
local UIState = require(script.Parent.Parent.UI.UIState)
local EffectsController = require(script.Parent.EffectsController)

local localPlayer = Players.LocalPlayer

local ShipwrightController = {}

local panel: SidePanel.SidePanelHandle
local activeDockId: string = "CapoPeloro"
local statusLbl: TextLabel
local dockBtn: TextButton
local dockBtnLbl: TextLabel
local boatScroll: ScrollingFrame

type BoatRowRefs = {
	frame: Frame,
	actionBtn: TextButton,
	actionLbl: TextLabel,
	statusTag: TextLabel,
}
local boatRows: { [string]: BoatRowRefs } = {}
local activeBeaconPart: Part? = nil
local beaconToken = 0

local function clearPierBeacon()
	beaconToken += 1
	if activeBeaconPart and activeBeaconPart.Parent then
		activeBeaconPart:Destroy()
	end
	activeBeaconPart = nil
end

local function showPierBoatBeacon(pos: Vector3, boatName: string)
	clearPierBeacon()
	local myTok = beaconToken
	local anchor = Instance.new("Part")
	anchor.Name = "ShipwrightBoatBeacon"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Position = pos + Vector3.new(0, 8, 0)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Parent = workspace
	activeBeaconPart = anchor

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(170, 42)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 260
	bb.Parent = anchor

	local lbl = ChunkyUI.createLabel({
		name = "BeaconText",
		text = "⚓ " .. boatName .. " Ready!",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 228, 128),
		textSize = 13,
		font = Palette.Fonts.Body,
		parent = bb,
		stroke = true,
	})
	lbl.BackgroundColor3 = Palette.HarborModal.FrameBg
	lbl.BackgroundTransparency = 0.15
	ChunkyUI.addCorner(lbl, UDim.new(0, 6))
	ChunkyUI.addStroke(lbl, 1.5, Palette.HarborModal.BrassGold)

	task.delay(8.0, function()
		if beaconToken == myTok then
			clearPierBeacon()
		end
	end)
end

local function refreshDockyardUI()
	if not panel then
		return
	end
	local dock = ShipwrightsConfig.ById[activeDockId] or ShipwrightsConfig.List[1]
	if dock then
		panel.titleLabel.Text = string.upper(dock.islandName) .. " DOCKYARD"
		if panel.headerBadgeLabel then
			panel.headerBadgeLabel.Text = dock.npcName
		end
	end

	local st = State.get()
	local ownedMap = (st and st.boats) or {}
	local activeBoatId = tostring(localPlayer:GetAttribute("ActiveBoatId") or "")
	local activeInfo = if activeBoatId ~= "" then BoatsConfig.ById[activeBoatId] else nil

	if activeInfo then
		statusLbl.Text = string.format("⚓ Deployed: %s", activeInfo.displayName)
		statusLbl.TextColor3 = Color3.fromRGB(118, 238, 152)
		dockBtn.Active = true
		dockBtn.BackgroundColor3 = Palette.Colors.DangerAlert
		dockBtnLbl.Text = "⚓ DOCK BOAT"
	else
		statusLbl.Text = "⚓ No Boat Deployed at Sea"
		statusLbl.TextColor3 = Palette.HarborModal.MutedSlate
		dockBtn.Active = false
		dockBtn.BackgroundColor3 = Palette.HarborModal.CardDark
		dockBtnLbl.Text = "NO BOAT AT SEA"
	end

	local pLvl = if st then math.max(1, math.floor(tonumber(st.level) or 1)) else 1
	for _, b in ipairs(BoatsConfig.List) do
		local row = boatRows[b.id]
		if row then
			local owned = ownedMap[b.id] == true
			local isDeployed = (activeBoatId == b.id)
			if owned then
				row.statusTag.Text = if isDeployed then "AT SEA" else "OWNED"
				row.statusTag.TextColor3 = if isDeployed then Color3.fromRGB(118, 238, 152) else Color3.fromRGB(255, 224, 136)
				row.actionBtn.Active = true
				row.actionBtn.BackgroundColor3 = if isDeployed then Palette.HarborModal.CardBlue else Palette.Colors.Success
				row.actionLbl.Text = if isDeployed then "RE-LAUNCH" else "LAUNCH BOAT"
			else
				local reqLvl = Progression.getRequiredLevel("Boats", b.id)
				row.statusTag.Text = if pLvl < reqLvl then string.format("LV. %d", reqLvl) else "SHOP"
				row.statusTag.TextColor3 = Color3.fromRGB(255, 168, 132)
				row.actionBtn.Active = false
				row.actionBtn.BackgroundColor3 = Palette.HarborModal.CardDark
				row.actionLbl.Text = "HARBOR SHOP"
			end
		end
	end
end

function ShipwrightController.openDock(dockId: string)
	if ShipwrightsConfig.ById[dockId] then
		activeDockId = dockId
	end
	refreshDockyardUI()
	if UIState.get().activeMenu ~= "Shipwright" then
		UIState.openMenu("Shipwright")
	end
end

function ShipwrightController.mount(menusGui: ScreenGui)
	panel = SidePanel.create({
		menuId = "Shipwright",
		title = "ISLAND DOCKYARD",
		theme = "WoodBrass",
		headerColor = Palette.HarborModal.WoodMid,
		icon3D = "Boat",
		headerBadgeText = "Shipwright",
		layout = "Center",
		widthScale = 0.74,
		maxWidth = 720,
		maxHeight = 500,
		parent = menusGui,
	})

	local topBar = ChunkyUI.createModalCard({
		name = "DockTopBar",
		size = UDim2.new(1, 0, 0, 50),
		bgColor = Palette.HarborModal.CardDark,
		borderColor = Palette.HarborModal.BrassGold,
		parent = panel.body,
		zIndex = 27,
	})

	statusLbl = ChunkyUI.createLabel({
		name = "ActiveBoatStatus",
		text = "⚓ No Boat Deployed at Sea",
		size = UDim2.new(1, -180, 1, 0),
		position = UDim2.fromOffset(14, 0),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 13,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = topBar.frame,
		zIndex = 28,
		stroke = true,
	})

	local dBtn, dLbl = ChunkyUI.createActionButton({
		name = "DockBoatBtn",
		text = "⚓ DOCK BOAT",
		variant = "Danger",
		size = UDim2.fromOffset(154, 36),
		position = UDim2.new(1, -10, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		parent = topBar.frame,
		zIndex = 29,
		onClick = function()
			if tostring(localPlayer:GetAttribute("ActiveBoatId") or "") == "" then
				EffectsController.playSound("UiError")
				return
			end
			Net.get("ShipwrightBoatAction"):FireServer({
				action = "Dock",
				dockId = activeDockId,
			})
		end,
	})
	dockBtn = dBtn
	dockBtnLbl = dLbl

	boatScroll = Instance.new("ScrollingFrame")
	boatScroll.Name = "ShipwrightBoatList"
	boatScroll.Size = UDim2.new(1, 0, 1, -58)
	boatScroll.Position = UDim2.fromOffset(0, 58)
	boatScroll.BackgroundTransparency = 1
	boatScroll.BorderSizePixel = 0
	boatScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	boatScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	boatScroll.ZIndex = 26
	boatScroll.Parent = panel.body
	ChunkyUI.styleScrollFrame(boatScroll)

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = boatScroll

	for idx, boat in ipairs(BoatsConfig.List) do
		local boatId = boat.id
		local card = ChunkyUI.createModalCard({
			name = "BoatRow_" .. boatId,
			size = UDim2.new(1, -6, 0, 86),
			bgColor = Palette.HarborModal.CardDark,
			borderColor = Palette.HarborModal.CardBorder,
			parent = boatScroll,
			zIndex = 27,
		})
		card.frame.LayoutOrder = idx

		local thumbFrame = Instance.new("Frame")
		thumbFrame.Size = UDim2.fromOffset(68, 68)
		thumbFrame.Position = UDim2.new(0, 10, 0.5, 0)
		thumbFrame.AnchorPoint = Vector2.new(0, 0.5)
		thumbFrame.BackgroundColor3 = Color3.fromRGB(16, 26, 40)
		thumbFrame.ZIndex = 28
		thumbFrame.Parent = card.frame
		ChunkyUI.addCorner(thumbFrame, UDim.new(0, 8))
		ChunkyUI.addStroke(thumbFrame, 1.5, Palette.HarborModal.CardBorder)

		local vp = Instance.new("ViewportFrame")
		vp.Size = UDim2.fromScale(1, 1)
		vp.BackgroundTransparency = 1
		vp.Ambient = Color3.fromRGB(168, 178, 194)
		vp.LightColor = Color3.fromRGB(255, 240, 210)
		vp.LightDirection = Vector3.new(-0.55, -0.82, 0.45)
		vp.ZIndex = 29
		vp.Parent = thumbFrame
		local previewModel, viewDir, zoomMult = ShopPreviewBuilder.build({ kind = "Boat", id = boatId })
		if previewModel then
			ChunkyUI.setViewportModel(vp, previewModel, viewDir or Vector3.new(0.7, 0.45, -0.7), zoomMult or 1.2)
		end

		local statusTag = ChunkyUI.createLabel({
			name = "StatusTag",
			text = "OWNED",
			size = UDim2.fromOffset(74, 18),
			position = UDim2.fromOffset(88, 10),
			textColor = Color3.fromRGB(255, 224, 136),
			textSize = 10,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = card.frame,
			zIndex = 28,
		})

		ChunkyUI.createLabel({
			name = "Title",
			text = boat.displayName,
			size = UDim2.new(1, -240, 0, 22),
			position = UDim2.fromOffset(88, 28),
			textColor = Color3.new(1, 1, 1),
			textSize = 15,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = card.frame,
			zIndex = 28,
			stroke = true,
		})

		local resPct = math.round((boat.currentResistance or 0) * 100)
		ChunkyUI.createLabel({
			name = "Stats",
			text = string.format("⚡ %d kts  •  🌀 %d%% Res  •  💺 %d Seat%s", boat.speed, resPct, boat.seats, if boat.seats > 1 then "s" else ""),
			size = UDim2.new(1, -240, 0, 18),
			position = UDim2.fromOffset(88, 52),
			textColor = Palette.HarborModal.MutedSlate,
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = card.frame,
			zIndex = 28,
		})

		local actBtn, actLbl = ChunkyUI.createActionButton({
			name = "LaunchBtn",
			text = "LAUNCH BOAT",
			variant = "Primary",
			size = UDim2.fromOffset(124, 38),
			position = UDim2.new(1, -12, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			parent = card.frame,
			zIndex = 29,
			onClick = function()
				local stNow = State.get()
				if not (stNow and stNow.boats and stNow.boats[boatId] == true) then
					EffectsController.playSound("UiError")
					ToastQueue.push({
						text = "Purchase this boat at the Harbor Boat Shop first!",
						color = Palette.Colors.DangerAlert,
						duration = 2.6,
						channel = "Center",
					})
					return
				end
				Net.get("ShipwrightBoatAction"):FireServer({
					action = "Spawn",
					dockId = activeDockId,
					boatId = boatId,
				})
			end,
		})
		actLbl.TextSize = 12

		boatRows[boatId] = {
			frame = card.frame,
			actionBtn = actBtn,
			actionLbl = actLbl,
			statusTag = statusTag,
		}
	end

	ProximityPromptService.PromptTriggered:Connect(function(prompt, plr)
		if plr ~= localPlayer then
			return
		end
		if prompt.Name == "ShipwrightDockPrompt" then
			local dId = tostring(prompt:GetAttribute("DockId") or "CapoPeloro")
			ShipwrightController.openDock(dId)
		end
	end)

	Net.get("ShipwrightBoatResult").OnClientEvent:Connect(function(res)
		if type(res) ~= "table" then
			return
		end
		refreshDockyardUI()
		if res.ok then
			EffectsController.playSound("Upgrade")
			if res.action == "Spawn" then
				UIState.closeMenu()
				if typeof(res.spawnPos) == "Vector3" then
					showPierBoatBeacon(res.spawnPos, tostring(res.boatName or "Boat"))
				end
			end
			if type(res.message) == "string" and res.message ~= "" then
				ToastQueue.push({
					text = res.message,
					color = Palette.Colors.Success,
					duration = 3.2,
					channel = "Center",
				})
			end
		else
			EffectsController.playSound("UiError")
			if type(res.message) == "string" and res.message ~= "" then
				ToastQueue.push({
					text = res.message,
					color = Palette.Colors.DangerAlert,
					duration = 3.0,
					channel = "Center",
				})
			end
		end
	end)

	localPlayer:GetAttributeChangedSignal("ActiveBoatId"):Connect(function()
		if UIState.get().activeMenu == "Shipwright" then
			refreshDockyardUI()
		end
	end)

	State.onChanged(function()
		if UIState.get().activeMenu == "Shipwright" then
			refreshDockyardUI()
		end
	end)

	-- Auto-close if player walks > 26 studs away from the Shipwright NPC
	local distAccum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		if UIState.get().activeMenu ~= "Shipwright" then
			return
		end
		distAccum += dt
		if distAccum < 0.2 then
			return
		end
		distAccum = 0
		local dock = ShipwrightsConfig.ById[activeDockId]
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not dock or not hrp or (hrp.Position - dock.npcPosition).Magnitude > 26 then
			UIState.closeMenu()
		end
	end)
end

return ShipwrightController
