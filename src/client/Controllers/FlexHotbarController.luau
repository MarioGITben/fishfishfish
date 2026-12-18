--!strict

-- MagicaVoxel 5-Slot Square Pixel Flex Hotbar ([1] Equipped Fishing Rod + [2]-[5] Top 4 Caught 3D Fish):
-- • Docked inside a crisp 0px double-bordered charcoal voxel tray at bottom-center
-- • Gold pixel active frame + rarity inner pixel rim + mutated 3D fish thumbnails
-- • Auto-scales synchronously with PcHotbarController's flanking wings on narrow viewports!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local RodsConfig = require(Shared.Config.Rods)
local ItemsConfig = require(Shared.Config.Items)
local RarityConfig = require(Shared.Config.Rarity)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)
local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)
local SizeTiers = require(Shared.Config.SizeTiers)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)

type SlotUI = {
	btn: TextButton,
	stroke: UIStroke,
	activeGrad: UIGradient,
	numTag: TextLabel,
	vp: ViewportFrame,
	emptyDot: Frame,
	subLbl: TextLabel,
	lockBadge: ViewportFrame,
	fishUid: string?,
	itemId: string?,
	lastFishKey: string?,
	lastStyleSig: string?,
	isActiveHighlighted: boolean?,
	baseBorderColor: Color3?,
	mutSource: any?,
}

local SHORT_ROD_NAMES: { [string]: string } = {
	StarterRod = "Wooden",
	TealSpinner = "Teal",
	CoralStriker = "Coral",
	CaptainRod = "Harbor",
	GoldenBrickRod = "Golden",
	PrismaticIndexRod = "Prism",
	AquaRod = "Aqua",
	PoseidonRod = "Poseidon",
}

local FlexHotbarController = {}

local hotbarGui: ScreenGui
local barFrame: Frame
local barScale: UIScale
local slots: { SlotUI } = {}
local activeSlotIndex: number? = 1

local KEY_CODES = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
}

local function updateResponsiveScale()
	if not barScale then
		return
	end
	local cam = workspace.CurrentCamera
	local vpW = if cam then cam.ViewportSize.X else 1280
	local vpH = if cam then cam.ViewportSize.Y else 720
	if InputMode.isPC() then
		barScale.Scale = math.clamp(vpW / 920, 0.70, 1.0)
	else
		-- Sleek compact mobile scale tucked tightly right above the slim mobile XP bar!
		barScale.Scale = math.clamp(math.min(vpW / 1020, vpH / 520), 0.58, 0.78)
	end
end

local function applySlotBorder(s: SlotUI, isAct: boolean)
	local G = Palette.HudGlass
	if isAct then
		s.stroke.Thickness = 2.6
		s.stroke.Transparency = 0.0
		if s.mutSource then
			s.stroke.Color = Color3.new(1, 1, 1)
			ChunkyUI.applyMutationGradient(s.stroke, s.mutSource, { rotation = 22, speed = 1.4 })
		else
			ChunkyUI.clearMutationGradient(s.stroke)
			s.stroke.Color = G.HotbarActiveStroke
		end
	elseif s.mutSource then
		s.stroke.Thickness = 1.8
		s.stroke.Transparency = 0.08
		s.stroke.Color = Color3.new(1, 1, 1)
		ChunkyUI.applyMutationGradient(s.stroke, s.mutSource, { rotation = 22, speed = 1.4 })
	elseif s.baseBorderColor then
		ChunkyUI.clearMutationGradient(s.stroke)
		s.stroke.Thickness = 1.8
		s.stroke.Transparency = 0.12
		s.stroke.Color = s.baseBorderColor
	else
		ChunkyUI.clearMutationGradient(s.stroke)
		s.stroke.Thickness = 1.4
		s.stroke.Transparency = 0.25
		s.stroke.Color = G.HotbarSlotBorder
	end
end

local function highlightActiveSlot()
	local G = Palette.HudGlass
	for i, s in ipairs(slots) do
		local isAct = (i == activeSlotIndex)
		s.isActiveHighlighted = isAct
		applySlotBorder(s, isAct)
		s.btn.BackgroundColor3 = if isAct then Color3.fromRGB(22, 42, 66) else G.HotbarSlotBg
		s.activeGrad.Enabled = false
		s.numTag.TextColor3 = Color3.fromRGB(246, 250, 255)
	end
end

local function isDrivingBoat(): boolean
	local char = Players.LocalPlayer.Character
	if not char then
		return false
	end
	if char:GetAttribute("DrivingBoat") == true then
		return true
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.SeatPart ~= nil and hum.SeatPart:IsA("VehicleSeat")
end

local function selectSlot(index: number)
	if isDrivingBoat() then
		return
	end
	local slot = slots[index]
	if not slot then
		return
	end
	if activeSlotIndex == index and (index == 1 or slot.fishUid ~= nil or slot.itemId ~= nil) then
		activeSlotIndex = nil
		Net.get("EquipFlexItem"):FireServer("Empty")
		highlightActiveSlot()
		return
	end

	activeSlotIndex = index
	if index == 1 then
		Net.get("EquipFlexItem"):FireServer("Rod")
	elseif slot.itemId then
		Net.get("EquipFlexItem"):FireServer("Item", slot.itemId)
	elseif slot.fishUid then
		Net.get("EquipFlexItem"):FireServer("Fish", slot.fishUid)
	else
		Net.get("EquipFlexItem"):FireServer("Empty")
	end
	highlightActiveSlot()
end

local function refreshSlots(state: any)
	if #slots < 5 then
		return
	end

	-- Slot 1: Real Equipped 3D Fishing Rod Model + Tier-Tinted Pixel Rim (cached by rodId + rodLvl!)
	local rodInfo = RodsConfig.ById[state.equippedRod] or RodsConfig.List[1]
	local rodLevels = state.rodLevels or {}
	local rodLvl = math.clamp(math.floor(tonumber(rodLevels[rodInfo.id]) or 1), 1, RodsConfig.MaxUpgradeLevel)
	local s1 = slots[1]
	local rodKey = "Rod::" .. rodInfo.id .. "::" .. tostring(rodLvl)
	if s1.lastStyleSig ~= rodKey then
		s1.lastStyleSig = rodKey
		if rodInfo.id == "PrismaticIndexRod" then
			s1.mutSource = "Rainbow"
			s1.baseBorderColor = nil
		elseif rodInfo.id == "AquaRod" then
			s1.mutSource = nil
			s1.baseBorderColor = Color3.fromRGB(48, 246, 220)
		elseif rodInfo.id == "PoseidonRod" then
			s1.mutSource = nil
			s1.baseBorderColor = Color3.fromRGB(58, 232, 255)
		else
			s1.mutSource = nil
			s1.baseBorderColor = nil
		end
		applySlotBorder(s1, activeSlotIndex == 1)
		s1.emptyDot.Visible = false
		s1.vp.Visible = true
		if s1.lastFishKey ~= rodKey then
			s1.lastFishKey = rodKey
			local rodModel = RodModelBuilder.buildShowcaseModel(rodInfo.id, rodLvl, false)
			rodModel:PivotTo(rodModel:GetPivot() * CFrame.Angles(math.rad(-32), 0, 0))
			ChunkyUI.setViewportModel(s1.vp, rodModel, Vector3.new(0.84, 0.26, -0.48).Unit, 0.96)
		end
		local rodShort = SHORT_ROD_NAMES[rodInfo.id] or (rodInfo.displayName:match("^%S+") or "Rod")
		if rodLvl >= RodsConfig.MaxUpgradeLevel then
			s1.subLbl.Text = rodShort
			s1.subLbl.TextColor3 = Palette.HudGlass.HotbarRodLabel
		elseif rodLvl > 1 then
			s1.subLbl.Text = string.format("%s Lv.%d", rodShort, rodLvl)
			s1.subLbl.TextColor3 = Palette.HudGlass.HotbarRodLabel
		else
			s1.subLbl.Text = rodShort
			s1.subLbl.TextColor3 = Palette.HudGlass.HotbarRodLabel
		end
		-- Permanent LockPadlock badge on Slot 1 (Reference Image 2: rod stays pinned to Slot 1!)
		s1.lockBadge.Visible = true
	end

	-- Slots 2..5: Player-assigned persistent Minecraft-style Hotbar slots (state.hotbarSlots["2".."5"] -> fish.uid)
	local fishByUid: { [string]: any } = {}
	for _, f in ipairs(state.bagContents or {}) do
		if type(f) == "table" and type(f.uid) == "string" and type(f.fishId) == "string" then
			fishByUid[f.uid] = f
		end
	end
	local assignedSlots: { [string]: any } = if type(state.hotbarSlots) == "table" then state.hotbarSlots else {}

	local activeStillPresent = (activeSlotIndex == 1)
	for i = 2, 5 do
		local slot = slots[i]
		local assignedUid = assignedSlots[tostring(i)]
		local parsedItemId = ItemsConfig.parseHotbarToken(assignedUid)
		local itemInfo = if parsedItemId and type(state.items) == "table" and state.items[parsedItemId] == true
			then ItemsConfig.ById[parsedItemId]
			else nil
		local fish = if not itemInfo and type(assignedUid) == "string" then fishByUid[assignedUid] else nil
		if itemInfo then
			local itemKey = "Item::" .. itemInfo.id
			local styleSig = "ITEM::" .. itemInfo.id
			slot.itemId = itemInfo.id
			slot.fishUid = nil
			if slot.lastStyleSig ~= styleSig then
				slot.lastStyleSig = styleSig
				slot.mutSource = nil
				slot.baseBorderColor = itemInfo.accentColor
				ChunkyUI.clearMutationGradient(slot.subLbl)
				slot.subLbl.TextColor3 = itemInfo.accentColor
				applySlotBorder(slot, activeSlotIndex == i)
				slot.emptyDot.Visible = false
				slot.vp.Visible = true
				if slot.lastFishKey ~= itemKey then
					slot.lastFishKey = itemKey
					local model, viewDir, zoomMult = ShopPreviewBuilder.build({ kind = "Item", id = itemInfo.id })
					ChunkyUI.setViewportModel(slot.vp, model, viewDir, zoomMult * 0.96)
				end
			end
			if slot.subLbl.Text ~= itemInfo.shortName then
				slot.subLbl.Text = itemInfo.shortName
			end
			if slot.lockBadge.Visible then
				slot.lockBadge.Visible = false
			end
			if i == activeSlotIndex then
				activeStillPresent = true
			end
		elseif fish then
			slot.itemId = nil
			local tier = RarityConfig.Tiers[fish.rarity] or RarityConfig.Tiers.Common
			local mutId: string? = if type(fish.mutations) == "table" and type(fish.mutations[1]) == "string"
				then fish.mutations[1]
				elseif type(fish.mutation) == "string" and fish.mutation ~= "" then fish.mutation
				else nil
			local mutSource: any = if type(fish.mutations) == "table" and #fish.mutations > 0 then fish.mutations else mutId
			local mutListStr = if type(fish.mutations) == "table" and #fish.mutations > 0
				then table.concat(fish.mutations, ",")
				else tostring(mutId or "")
			local fishKey = fish.fishId .. "::" .. tostring(mutId or "")
			local styleSig = string.format("%s::%s::%s::%s", fish.uid, fishKey, tostring(fish.rarity or ""), mutListStr)

			slot.fishUid = fish.uid
			if slot.lastStyleSig ~= styleSig then
				slot.lastStyleSig = styleSig
				if mutId then
					slot.mutSource = mutSource
					slot.baseBorderColor = nil
					slot.subLbl.TextColor3 = Color3.new(1, 1, 1)
					ChunkyUI.applyMutationGradient(slot.subLbl, mutSource, { rotation = 10, speed = 1.45 })
				else
					slot.mutSource = nil
					slot.baseBorderColor = tier.color
					ChunkyUI.clearMutationGradient(slot.subLbl)
					slot.subLbl.TextColor3 = tier.color
				end
				applySlotBorder(slot, activeSlotIndex == i)
				slot.emptyDot.Visible = false
				slot.vp.Visible = true
				if slot.lastFishKey ~= fishKey then
					slot.lastFishKey = fishKey
					ChunkyUI.setViewportFish(slot.vp, fish.fishId, false, mutId)
				end
			end
			local weightTxt = (if SizeTiers.classify(fish.fishId, tonumber(fish.weight)) then "🐋 " else "") .. Format.weight(fish.weight or 1)
			if slot.subLbl.Text ~= weightTxt then
				slot.subLbl.Text = weightTxt
			end
			local isLocked = (fish.locked == true)
			if slot.lockBadge.Visible ~= isLocked then
				slot.lockBadge.Visible = isLocked
			end
			if i == activeSlotIndex then
				activeStillPresent = true
			end
		else
			slot.itemId = nil
			slot.fishUid = nil
			slot.lastFishKey = nil
			if slot.lastStyleSig ~= "EMPTY" then
				slot.lastStyleSig = "EMPTY"
				slot.mutSource = nil
				slot.baseBorderColor = nil
				ChunkyUI.clearMutationGradient(slot.subLbl)
				applySlotBorder(slot, activeSlotIndex == i)
				slot.vp.Visible = false
				slot.emptyDot.Visible = true
				slot.subLbl.Text = ""
				slot.lockBadge.Visible = false
			end
		end
	end

	if not activeStillPresent and activeSlotIndex ~= nil then
		local curSlot = slots[activeSlotIndex]
		if curSlot and curSlot.fishUid == nil and curSlot.itemId == nil and activeSlotIndex ~= 1 then
			-- Stay highlighted on empty slot cleanly
		else
			activeSlotIndex = 1
		end
	end
	highlightActiveSlot()
end

local lastHiddenByDrive = false

local function refreshLayout()
	if not barFrame then
		return
	end
	local snap = UIState.get()
	local driving = isDrivingBoat()
	local drivingHidden = Players.LocalPlayer:GetAttribute("_DrivingHudHidden") == true
	local shouldShow = (not snap.hudDimmed) and (not snap.hudHidden) and (not snap.isFishing) and (not driving) and (not drivingHidden)
	updateResponsiveScale()
	if driving ~= lastHiddenByDrive then
		lastHiddenByDrive = driving
		local targetY = if InputMode.isPC() then -24 else -18
		if driving then
			TweenService:Create(barFrame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.new(0.5, 0, 1, 96),
			}):Play()
			task.delay(0.23, function()
				if isDrivingBoat() and barFrame then
					barFrame.Visible = false
				end
			end)
		else
			barFrame.Visible = shouldShow
			if shouldShow then
				barFrame.Position = UDim2.new(0.5, 0, 1, 96)
				TweenService:Create(barFrame, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					Position = UDim2.new(0.5, 0, 1, targetY),
				}):Play()
			end
		end
	else
		barFrame.Visible = shouldShow
		if shouldShow then
			barFrame.Position = UDim2.new(0.5, 0, 1, if InputMode.isPC() then -24 else -18)
		end
	end
end

function FlexHotbarController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local G = Palette.HudGlass

	hotbarGui = Instance.new("ScreenGui")
	hotbarGui.Name = "HarborFlexHotbarGui"
	hotbarGui.ResetOnSpawn = false
	hotbarGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	hotbarGui.DisplayOrder = 12
	hotbarGui.Parent = playerGui

	-- Beveled Metallic-Slate Riveted 5-Slot Hotbar Tray (Reference Image 2: 308 x 66)
	barFrame = Instance.new("Frame")
	barFrame.Name = "FlexHotbar"
	barFrame.Size = UDim2.fromOffset(308, 66)
	barFrame.Position = UDim2.new(0.5, 0, 1, -24)
	barFrame.AnchorPoint = Vector2.new(0.5, 1)
	barFrame.BackgroundColor3 = G.HotbarFrame
	barFrame.BackgroundTransparency = 0.04
	barFrame.BorderSizePixel = 0
	barFrame.ZIndex = 12
	barFrame.Parent = hotbarGui

	ChunkyUI.applyPixelChrome(barFrame, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = G.HotbarFrame,
		borderColor = G.BorderDark,
		topInnerHighlight = true,
	})

	local barBevel = Instance.new("Frame")
	barBevel.Name = "BevelRim"
	barBevel.Size = UDim2.new(1, -6, 1, -6)
	barBevel.Position = UDim2.fromOffset(3, 3)
	barBevel.BackgroundTransparency = 1
	barBevel.ZIndex = 12
	barBevel.Parent = barFrame
	local bvStroke = Instance.new("UIStroke")
	bvStroke.Thickness = 1.4
	bvStroke.Color = G.HotbarFrameInner
	bvStroke.Transparency = 0.22
	bvStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bvStroke.LineJoinMode = Enum.LineJoinMode.Miter
	bvStroke.Parent = barBevel

	-- 4 subtle metallic corner rivets matching Reference Image 2
	for rIdx, rCfg in ipairs({
		{ pos = UDim2.fromOffset(4, 4), anc = Vector2.new(0, 0) },
		{ pos = UDim2.new(1, -4, 0, 4), anc = Vector2.new(1, 0) },
		{ pos = UDim2.new(0, 4, 1, -4), anc = Vector2.new(0, 1) },
		{ pos = UDim2.new(1, -4, 1, -4), anc = Vector2.new(1, 1) },
	}) do
		local rivet = Instance.new("Frame")
		rivet.Name = "CornerRivet_" .. tostring(rIdx)
		rivet.Size = UDim2.fromOffset(3, 3)
		rivet.Position = rCfg.pos
		rivet.AnchorPoint = rCfg.anc
		rivet.BackgroundColor3 = G.HotbarRivet
		rivet.BackgroundTransparency = 0.22
		rivet.BorderSizePixel = 0
		rivet.ZIndex = 13
		rivet.Parent = barFrame
	end

	barScale = Instance.new("UIScale")
	barScale.Scale = 1
	barScale.Parent = barFrame

	local slotRow = Instance.new("Frame")
	slotRow.Name = "SlotRow"
	slotRow.Size = UDim2.fromScale(1, 1)
	slotRow.BackgroundTransparency = 1
	slotRow.ZIndex = 13
	slotRow.Parent = barFrame

	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.VerticalAlignment = Enum.VerticalAlignment.Center
	lay.Padding = UDim.new(0, 5)
	lay.Parent = slotRow

	for i = 1, 5 do
		local btn = Instance.new("TextButton")
		btn.Name = "FlexSlot_" .. tostring(i)
		btn.Size = UDim2.fromOffset(54, 54)
		btn.BackgroundColor3 = G.HotbarSlotBg
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.LayoutOrder = i
		btn.ZIndex = 13
		btn.Parent = slotRow

		local activeGrad = Instance.new("UIGradient")
		activeGrad.Name = "ActiveBlueGlow"
		activeGrad.Rotation = 90
		activeGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, G.HotbarActiveTop),
			ColorSequenceKeypoint.new(1, G.HotbarActiveBot),
		})
		activeGrad.Enabled = false
		activeGrad.Parent = btn

		local st = ChunkyUI.applyPixelChrome(btn, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = G.HotbarSlotBg,
			borderColor = G.HotbarSlotBorder,
			borderTransparency = 0.25,
		})

		local numTag = ChunkyUI.createLabel({
			name = "Num",
			text = tostring(i),
			size = UDim2.fromOffset(16, 16),
			position = UDim2.new(0, 5, 0, 3),
			textColor = Color3.fromRGB(246, 250, 255),
			textSize = 11,
			font = Palette.Fonts.Body,
			parent = btn,
			zIndex = 16,
			stroke = true,
		})
		numTag.TextXAlignment = Enum.TextXAlignment.Left

		-- Modular 3D LockPadlock badge in top-right (visible permanently on Slot 1 & on locked fish!)
		local lockBadge = ChunkyUI.attachHudIcon3D(
			btn,
			"LockPadlock",
			UDim2.fromOffset(14, 14),
			UDim2.new(1, -4, 0, 3),
			Vector2.new(1, 0),
			16
		)
		lockBadge.Name = "LockBadge3D"
		lockBadge.Visible = (i == 1)

		-- Subtle centered circular dot in empty slots 2..5 (Reference Image 2!)
		local emptyDot = Instance.new("Frame")
		emptyDot.Name = "EmptySlotDot"
		emptyDot.Size = UDim2.fromOffset(6, 6)
		emptyDot.Position = UDim2.fromScale(0.5, 0.5)
		emptyDot.AnchorPoint = Vector2.new(0.5, 0.5)
		emptyDot.BackgroundColor3 = G.HotbarDot
		emptyDot.BackgroundTransparency = 0.15
		emptyDot.BorderSizePixel = 0
		emptyDot.Visible = (i > 1)
		emptyDot.ZIndex = 14
		emptyDot.Parent = btn
		local dotCorner = Instance.new("UICorner")
		dotCorner.CornerRadius = UDim.new(1, 0)
		dotCorner.Parent = emptyDot

		local vp = Instance.new("ViewportFrame")
		vp.Name = "FishVp"
		vp.Size = UDim2.fromScale(0.86, 0.66)
		vp.Position = UDim2.fromScale(0.5, 0.42)
		vp.AnchorPoint = Vector2.new(0.5, 0.5)
		vp.BackgroundTransparency = 1
		vp.Visible = false
		vp.ZIndex = 14
		vp.Parent = btn

		local subLbl = ChunkyUI.createLabel({
			name = "Sub",
			text = "",
			size = UDim2.new(1, -4, 0, 14),
			position = UDim2.new(0, 2, 1, -15),
			textColor = G.HotbarRodLabel,
			textSize = 10,
			font = Palette.Fonts.Body,
			parent = btn,
			zIndex = 15,
			stroke = true,
		})
		subLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local slotIndex = i
		btn.Activated:Connect(function()
			selectSlot(slotIndex)
		end)

		table.insert(slots, {
			btn = btn,
			stroke = st,
			activeGrad = activeGrad,
			numTag = numTag,
			vp = vp,
			emptyDot = emptyDot,
			subLbl = subLbl,
			lockBadge = lockBadge,
			fishUid = nil,
			lastFishKey = nil,
		})
	end

	local function hookCam()
		local cam = workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
		end
		updateResponsiveScale()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCam)
	hookCam()

	-- Keys [1]..[5] on PC/Laptop
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil or UIState.get().hudDimmed then
			return
		end
		for idx, kc in ipairs(KEY_CODES) do
			if input.KeyCode == kc then
				selectSlot(idx)
				return
			end
		end
	end)

	-- Sync active highlight when player casts & auto-hide hotbar cleanly while driving a boat!
	local lp = Players.LocalPlayer
	local function watchChar(char: Model)
		char.ChildAdded:Connect(function(ch)
			if ch:IsA("Tool") then
				if ch:GetAttribute("RodId") ~= nil then
					activeSlotIndex = 1
					highlightActiveSlot()
				else
					local heldItemId = ch:GetAttribute("ItemId")
					if type(heldItemId) == "string" then
						for idx = 2, 5 do
							if slots[idx] and slots[idx].itemId == heldItemId then
								activeSlotIndex = idx
								highlightActiveSlot()
								break
							end
						end
					end
				end
			end
		end)
		char:GetAttributeChangedSignal("DrivingBoat"):Connect(refreshLayout)
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
		if hum and hum:IsA("Humanoid") then
			hum:GetPropertyChangedSignal("SeatPart"):Connect(refreshLayout)
		end
		refreshLayout()
	end
	if lp.Character then
		watchChar(lp.Character)
	end
	lp.CharacterAdded:Connect(watchChar)

	State.onChanged(refreshSlots)
	UIState.onChanged(refreshLayout)
	Players.LocalPlayer:GetAttributeChangedSignal("_DrivingHudHidden"):Connect(refreshLayout)
	InputMode.onChanged(refreshLayout)
	refreshLayout()
end

return FlexHotbarController
