--!strict

-- 5-Slot Flex Hotbar ([1] Equipped Fishing Rod + [2]-[5] Top 4 Caught 3D Fish):
-- • Lets players pull out & visibly flex their Fishing Rod or giant 3D caught fish right in their hand!
-- • Works smoothly with keyboard [1]-[5] on PC AND single-tap on Mobile/Tablet!
-- • Automatically swaps back to Rod when casting near water!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RodsConfig = require(Shared.Config.Rods)
local RarityConfig = require(Shared.Config.Rarity)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local SizeTiers = require(Shared.Config.SizeTiers)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)

type SlotUI = {
	btn: TextButton,
	stroke: UIStroke,
	vp: ViewportFrame,
	iconLbl: TextLabel,
	subLbl: TextLabel,
	lockLbl: TextLabel,
	fishUid: string?,
	lastFishId: string?,
}

local FlexHotbarController = {}

local hotbarGui: ScreenGui
local barFrame: Frame
local slots: { SlotUI } = {}
local activeSlotIndex: number? = 1 -- 1 = Rod, 2..5 = Fish or empty slot, nil = toggled off (empty hands)

local KEY_CODES = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
}

local function highlightActiveSlot()
	for i, s in ipairs(slots) do
		local isAct = (i == activeSlotIndex)
		s.stroke.Color = if isAct then Palette.Colors.Highlight else Palette.Colors.OutlineDark
		s.stroke.Thickness = if isAct then 3.2 else 2.2
	end
end

local function selectSlot(index: number)
	local slot = slots[index]
	if not slot then
		return
	end
	-- Pressing/clicking the already-equipped active slot toggles back to empty hands (default Roblox hotbar feel!)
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
		-- Empty slot selected -> cleanly unequip held Rod/Fish so player has empty hands!
		Net.get("EquipFlexItem"):FireServer("Empty")
	end
	highlightActiveSlot()
end

local function refreshSlots(state: any)
	if #slots < 5 then
		return
	end

	-- Slot 1: Equipped Fishing Rod + Compact Rod Upgrade Level Chip!
	local rodInfo = RodsConfig.ById[state.equippedRod] or RodsConfig.List[1]
	local rodLevels = state.rodLevels or {}
	local rodLvl = math.clamp(math.floor(tonumber(rodLevels[rodInfo.id]) or 1), 1, RodsConfig.MaxUpgradeLevel)
	local s1 = slots[1]
	s1.btn.BackgroundColor3 = Palette.Colors.DarkCardBg
	s1.iconLbl.Visible = true
	s1.iconLbl.Text = "🎣"
	s1.iconLbl.TextColor3 = rodInfo.color
	s1.vp.Visible = false
	local rodShort = rodInfo.displayName:match("^%S+") or "Rod"
	if rodLvl >= RodsConfig.MaxUpgradeLevel then
		s1.subLbl.Text = rodShort .. " ★MAX"
		s1.subLbl.TextColor3 = Palette.Colors.HeaderGold
	elseif rodLvl > 1 then
		s1.subLbl.Text = string.format("%s Lv.%d", rodShort, rodLvl)
		s1.subLbl.TextColor3 = Color3.fromRGB(118, 246, 224)
	else
		s1.subLbl.Text = rodShort
		s1.subLbl.TextColor3 = rodInfo.accentColor
	end
	s1.lockLbl.Visible = false

	-- Slots 2..5: Top 4 highest-value fish in Bag!
	local sorted = {}
	for _, f in ipairs(state.bagContents or {}) do
		if type(f) == "table" and type(f.fishId) == "string" then
			table.insert(sorted, f)
		end
	end
	table.sort(sorted, function(a, b)
		return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
	end)

	local activeStillPresent = (activeSlotIndex == 1)
	for i = 2, 5 do
		local slot = slots[i]
		local fish = sorted[i - 1]
		if fish then
			local tier = RarityConfig.Tiers[fish.rarity] or RarityConfig.Tiers.Common
			slot.fishUid = fish.uid
			slot.btn.BackgroundColor3 = Palette.Colors.DarkCardBg
			slot.iconLbl.Visible = false
			slot.vp.Visible = true
			if slot.lastFishId ~= fish.fishId then
				slot.lastFishId = fish.fishId
				ChunkyUI.setViewportFish(slot.vp, fish.fishId, false)
			end
			slot.subLbl.Text = (if SizeTiers.classify(fish.fishId, tonumber(fish.weight)) then "🐋 " else "") .. Format.weight(fish.weight or 1)
			slot.subLbl.TextColor3 = tier.color
			slot.lockLbl.Visible = (fish.locked == true)
			if i == activeSlotIndex then
				activeStillPresent = true
			end
		else
			slot.fishUid = nil
			slot.lastFishId = nil
			slot.btn.BackgroundColor3 = Palette.Colors.DarkInnerBg
			slot.vp.Visible = false
			slot.iconLbl.Visible = true
			slot.iconLbl.Text = "·"
			slot.iconLbl.TextColor3 = Color3.fromRGB(78, 86, 102)
			slot.subLbl.Text = ""
			slot.lockLbl.Visible = false
		end
	end

	-- If player was flexing a fish that left the bag, don't force-override an intentionally empty slot!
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

local function refreshLayout()
	if not barFrame then
		return
	end
	local snap = UIState.get()
	barFrame.Visible = not snap.hudDimmed and not snap.isFishing
	-- Bottom-center is 100% Flex Hotbar ONLY (no extra buttons beneath it!)
	barFrame.Position = UDim2.new(0.5, 0, 1, -14)
end

function FlexHotbarController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	hotbarGui = Instance.new("ScreenGui")
	hotbarGui.Name = "HarborFlexHotbarGui"
	hotbarGui.ResetOnSpawn = false
	hotbarGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	hotbarGui.DisplayOrder = 12
	hotbarGui.Parent = playerGui

	barFrame = Instance.new("Frame")
	barFrame.Name = "FlexHotbar"
	barFrame.Size = UDim2.fromOffset(298, 54)
	barFrame.Position = UDim2.new(0.5, 0, 1, -14)
	barFrame.AnchorPoint = Vector2.new(0.5, 1)
	barFrame.BackgroundTransparency = 1
	barFrame.Parent = hotbarGui

	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.VerticalAlignment = Enum.VerticalAlignment.Center
	lay.Padding = UDim.new(0, 6)
	lay.Parent = barFrame

	for i = 1, 5 do
		local btn = Instance.new("TextButton")
		btn.Name = "FlexSlot_" .. tostring(i)
		btn.Size = UDim2.fromOffset(54, 54)
		btn.BackgroundColor3 = Palette.Colors.DarkInnerBg
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.LayoutOrder = i
		btn.ZIndex = 12
		btn.Parent = barFrame
		ChunkyUI.addCorner(btn, UDim.new(0, 10))
		local st = ChunkyUI.addStroke(btn, 2.2, Palette.Colors.OutlineDark)

		local numTag = ChunkyUI.createLabel({
			name = "Num",
			text = tostring(i),
			size = UDim2.fromOffset(16, 15),
			position = UDim2.new(0, 3, 0, 2),
			textColor = Color3.fromRGB(228, 234, 246),
			textSize = 10,
			parent = btn,
			zIndex = 15,
			stroke = true,
		})
		numTag.TextXAlignment = Enum.TextXAlignment.Left

		local lockLbl = ChunkyUI.createLabel({
			name = "Lock",
			text = "🔒",
			size = UDim2.fromOffset(16, 16),
			position = UDim2.new(1, -2, 0, 2),
			anchorPoint = Vector2.new(1, 0),
			textColor = Palette.Colors.Highlight,
			textSize = 11,
			parent = btn,
			zIndex = 15,
		})
		lockLbl.Visible = false

		local iconLbl = ChunkyUI.createLabel({
			name = "Icon",
			text = if i == 1 then "🎣" else "·",
			size = UDim2.new(1, 0, 0, 30),
			position = UDim2.new(0, 0, 0, 5),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 22,
			parent = btn,
			zIndex = 13,
			stroke = true,
		})

		local vp = Instance.new("ViewportFrame")
		vp.Name = "FishVp"
		vp.Size = UDim2.fromScale(0.86, 0.68)
		vp.Position = UDim2.fromScale(0.5, 0.42)
		vp.AnchorPoint = Vector2.new(0.5, 0.5)
		vp.BackgroundTransparency = 1
		vp.Visible = false
		vp.ZIndex = 13
		vp.Parent = btn

		local subLbl = ChunkyUI.createLabel({
			name = "Sub",
			text = "",
			size = UDim2.new(1, -4, 0, 15),
			position = UDim2.new(0, 2, 1, -16),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 10,
			parent = btn,
			zIndex = 14,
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
			vp = vp,
			iconLbl = iconLbl,
			subLbl = subLbl,
			lockLbl = lockLbl,
			fishUid = nil,
			lastFishId = nil,
		})
	end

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

	-- Sync active highlight when player casts (server auto-swaps back to Rod!)
	local lp = Players.LocalPlayer
	local function watchChar(char: Model)
		char.ChildAdded:Connect(function(ch)
			if ch:IsA("Tool") and ch:GetAttribute("RodId") ~= nil then
				activeSlotIndex = 1
				highlightActiveSlot()
			end
		end)
	end
	if lp.Character then
		watchChar(lp.Character)
	end
	lp.CharacterAdded:Connect(watchChar)

	State.onChanged(refreshSlots)
	UIState.onChanged(refreshLayout)
	InputMode.onChanged(refreshLayout)
	refreshLayout()
end

return FlexHotbarController
