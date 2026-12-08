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
local RarityConfig = require(Shared.Config.Rarity)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)
local SizeTiers = require(Shared.Config.SizeTiers)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)

type SlotUI = {
	btn: TextButton,
	stroke: UIStroke,
	innerRimStroke: UIStroke,
	numTag: TextLabel,
	vp: ViewportFrame,
	iconLbl: TextLabel,
	subLbl: TextLabel,
	lockLbl: TextLabel,
	fishUid: string?,
	lastFishKey: string?,
	lastStyleSig: string?,
	isActiveHighlighted: boolean?,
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
		barScale.Scale = math.clamp(vpW / 880, 0.72, 1.0)
	else
		-- Sleek compact mobile scale tucked tightly right above the 16px mobile XP bar!
		barScale.Scale = math.clamp(math.min(vpW / 1020, vpH / 520), 0.58, 0.78)
	end
end

local function highlightActiveSlot()
	for i, s in ipairs(slots) do
		local isAct = (i == activeSlotIndex)
		if s.isActiveHighlighted ~= isAct then
			s.isActiveHighlighted = isAct
			s.stroke.Color = if isAct then Palette.Colors.HarborBrass else Palette.Colors.OutlineDark
			s.stroke.Thickness = if isAct then 3.0 else 2.2
			s.numTag.TextColor3 = if isAct then Palette.Colors.HarborBrass else Palette.Colors.SailCream
		end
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
	if activeSlotIndex == index and (index == 1 or slot.fishUid ~= nil) then
		activeSlotIndex = nil
		Net.get("EquipFlexItem"):FireServer("Empty")
		highlightActiveSlot()
		return
	end

	activeSlotIndex = index
	if index == 1 then
		Net.get("EquipFlexItem"):FireServer("Rod")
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
		s1.btn.BackgroundColor3 = Palette.Colors.DarkCardBg
		if rodInfo.id == "PrismaticIndexRod" then
			s1.innerRimStroke.Color = Color3.new(1, 1, 1)
			s1.innerRimStroke.Thickness = 2.0
			s1.innerRimStroke.Transparency = 0.05
			ChunkyUI.applyMutationGradient(s1.innerRimStroke, "Rainbow", { rotation = 22, speed = 1.4 })
		else
			ChunkyUI.clearMutationGradient(s1.innerRimStroke)
			if rodInfo.id == "GoldenBrickRod" or rodLvl >= RodsConfig.MaxUpgradeLevel then
				s1.innerRimStroke.Color = Palette.Colors.HeaderGold
				s1.innerRimStroke.Thickness = 1.8
				s1.innerRimStroke.Transparency = 0.10
			else
				s1.innerRimStroke.Color = rodInfo.color or Palette.Colors.PixelBorder
				s1.innerRimStroke.Thickness = 1.5
				s1.innerRimStroke.Transparency = 0.18
			end
		end
		s1.iconLbl.Visible = false
		s1.vp.Visible = true
		if s1.lastFishKey ~= rodKey then
			s1.lastFishKey = rodKey
			local rodModel = RodModelBuilder.buildShowcaseModel(rodInfo.id, rodLvl, false)
			ChunkyUI.setViewportModel(s1.vp, rodModel, Vector3.new(0.86, 0.34, -0.38).Unit, 1.24)
		end
		local rodShort = rodInfo.displayName:match("^%S+") or "Rod"
		if rodLvl >= RodsConfig.MaxUpgradeLevel then
			s1.subLbl.Text = rodShort .. " ★MAX"
			s1.subLbl.TextColor3 = Palette.Colors.HarborBrass
		elseif rodLvl > 1 then
			s1.subLbl.Text = string.format("%s Lv.%d", rodShort, rodLvl)
			s1.subLbl.TextColor3 = Palette.Colors.SeafoamRim
		else
			s1.subLbl.Text = rodShort
			s1.subLbl.TextColor3 = rodInfo.accentColor
		end
		s1.lockLbl.Visible = false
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
		local fish = if type(assignedUid) == "string" then fishByUid[assignedUid] else nil
		if fish then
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
				slot.btn.BackgroundColor3 = Palette.Colors.DarkCardBg
				if mutId then
					slot.innerRimStroke.Color = Color3.new(1, 1, 1)
					slot.innerRimStroke.Thickness = 2.0
					slot.innerRimStroke.Transparency = 0.05
					ChunkyUI.applyMutationGradient(slot.innerRimStroke, mutSource, { rotation = 22, speed = 1.4 })
					slot.subLbl.TextColor3 = Color3.new(1, 1, 1)
					ChunkyUI.applyMutationGradient(slot.subLbl, mutSource, { rotation = 10, speed = 1.45 })
				else
					ChunkyUI.clearMutationGradient(slot.innerRimStroke)
					ChunkyUI.clearMutationGradient(slot.subLbl)
					slot.innerRimStroke.Color = tier.color
					slot.innerRimStroke.Thickness = 1.4
					slot.innerRimStroke.Transparency = 0.22
					slot.subLbl.TextColor3 = tier.color
				end
				slot.iconLbl.Visible = false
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
			if slot.lockLbl.Visible ~= isLocked then
				slot.lockLbl.Visible = isLocked
			end
			if i == activeSlotIndex then
				activeStillPresent = true
			end
		else
			slot.fishUid = nil
			slot.lastFishKey = nil
			if slot.lastStyleSig ~= "EMPTY" then
				slot.lastStyleSig = "EMPTY"
				slot.btn.BackgroundColor3 = Palette.Colors.DarkInnerBg
				ChunkyUI.clearMutationGradient(slot.innerRimStroke)
				ChunkyUI.clearMutationGradient(slot.subLbl)
				slot.innerRimStroke.Color = Palette.Colors.PixelBorder
				slot.innerRimStroke.Thickness = 1.4
				slot.innerRimStroke.Transparency = 0.55
				slot.vp.Visible = false
				slot.iconLbl.Visible = true
				slot.iconLbl.Text = "·"
				slot.iconLbl.TextColor3 = Palette.Colors.PixelBorder
				slot.subLbl.Text = ""
				slot.lockLbl.Visible = false
			end
		end
	end

	if not activeStillPresent and activeSlotIndex ~= nil then
		local curSlot = slots[activeSlotIndex]
		if curSlot and curSlot.fishUid == nil and activeSlotIndex ~= 1 then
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
	local shouldShow = (not snap.hudDimmed) and (not snap.isFishing) and (not driving) and (not drivingHidden)
	updateResponsiveScale()
	if driving ~= lastHiddenByDrive then
		lastHiddenByDrive = driving
		local targetY = if InputMode.isPC() then -34 else -20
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
			barFrame.Position = UDim2.new(0.5, 0, 1, if InputMode.isPC() then -34 else -20)
		end
	end
end

function FlexHotbarController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	hotbarGui = Instance.new("ScreenGui")
	hotbarGui.Name = "HarborFlexHotbarGui"
	hotbarGui.ResetOnSpawn = false
	hotbarGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	hotbarGui.DisplayOrder = 12
	hotbarGui.Parent = playerGui

	-- Crisp 0px Double-Bordered Voxel Hotbar Tray (312 x 64)
	barFrame = ChunkyUI.createPanel({
		name = "FlexHotbar",
		size = UDim2.fromOffset(312, 64),
		position = UDim2.new(0.5, 0, 1, -34),
		anchorPoint = Vector2.new(0.5, 1),
		bgColor = Palette.Colors.DarkPanelBg,
		cornerDots = true,
		parent = hotbarGui,
		zIndex = 12,
	})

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
		btn.Size = UDim2.fromOffset(54, 52)
		btn.BackgroundColor3 = Palette.Colors.DarkInnerBg
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.LayoutOrder = i
		btn.ZIndex = 13
		btn.Parent = slotRow
		local st = ChunkyUI.addStroke(btn, 2.2, Palette.Colors.OutlineDark)

		local innerRim = Instance.new("Frame")
		innerRim.Name = "InnerRim"
		innerRim.Size = UDim2.new(1, -6, 1, -6)
		innerRim.Position = UDim2.fromOffset(3, 3)
		innerRim.BackgroundTransparency = 1
		innerRim.ZIndex = 14
		innerRim.Parent = btn
		local innerStroke = Instance.new("UIStroke")
		innerStroke.Thickness = 1.4
		innerStroke.Color = Palette.Colors.PixelBorder
		innerStroke.Transparency = 0.55
		innerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		innerStroke.LineJoinMode = Enum.LineJoinMode.Miter
		innerStroke.Parent = innerRim

		local numTag = ChunkyUI.createLabel({
			name = "Num",
			text = tostring(i),
			size = UDim2.fromOffset(15, 14),
			position = UDim2.new(0, 3, 0, 2),
			textColor = Palette.Colors.SailCream,
			textSize = 9,
			font = Palette.Fonts.Heading,
			parent = btn,
			zIndex = 16,
			stroke = true,
		})
		numTag.TextXAlignment = Enum.TextXAlignment.Left

		local lockLbl = ChunkyUI.createLabel({
			name = "Lock",
			text = "🔒",
			size = UDim2.fromOffset(14, 14),
			position = UDim2.new(1, -2, 0, 2),
			anchorPoint = Vector2.new(1, 0),
			textColor = Palette.Colors.HarborBrass,
			textSize = 10,
			parent = btn,
			zIndex = 16,
		})
		lockLbl.Visible = false

		local iconLbl = ChunkyUI.createLabel({
			name = "Icon",
			text = if i == 1 then "🎣" else "·",
			size = UDim2.new(1, 0, 0, 28),
			position = UDim2.new(0, 0, 0, 5),
			textColor = Palette.Colors.SailCream,
			textSize = 20,
			parent = btn,
			zIndex = 14,
			stroke = true,
		})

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
			textColor = Palette.Colors.SailCream,
			textSize = 9,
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
			innerRimStroke = innerStroke,
			numTag = numTag,
			vp = vp,
			iconLbl = iconLbl,
			subLbl = subLbl,
			lockLbl = lockLbl,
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
		if gameProcessed or UIState.get().hudDimmed then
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
			if ch:IsA("Tool") and ch:GetAttribute("RodId") ~= nil then
				activeSlotIndex = 1
				highlightActiveSlot()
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
