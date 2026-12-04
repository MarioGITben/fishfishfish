--!strict

-- High-Rarity Fish Sale Confirmation Modal + Coach Mark to Inventory Lock (DisplayOrder = 36):
-- Prevents accidental loss of Rare / Epic / Legendary / Mythic Fish Index progress when stocking or selling!
-- Offers:
--   1. "🔒 Lock in Inventory" -> opens Inventory -> Fish & points bouncing 2D Coach Mark Arrow at the fish's 🔒 Lock button!
--   2. "🔒 Lock Rare+ & Stock Rest" -> 1-click lock all Rare+ fish and stock/sell all remaining fish!
--   3. "Continue Anyway" -> proceeds with stocking/selling unlocked Rare+ fish.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local Palette = require(Shared.Config.Palette)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.ChunkyUI)
local UiArrowTutorial = require(script.Parent.UiArrowTutorial)

local RareSaleGuard = {}

local guardGui: ScreenGui? = nil
local backdrop: TextButton? = nil
local modal: Frame? = nil
local modalScale: UIScale? = nil
local bodyLabel: TextLabel? = nil
local lockAndRestBtn: TextButton? = nil
local continueBtn: TextButton? = nil

local pendingConfirmCb: (() -> ())? = nil
local pendingFirstRareUid: string? = nil
local openInventoryForLockCb: ((string) -> ())? = nil

function RareSaleGuard.setInventoryCoachOpener(cb: (string) -> ())
	openInventoryForLockCb = cb
end

function RareSaleGuard.findUnlockedRareFish(actionKind: "StockAll" | "StockOne" | "IslandSell", targetUid: string?): { any }
	local st = State.get()
	local bag = st.bagContents or {}
	local endangered = {}

	if actionKind == "StockOne" then
		local chosen: any = nil
		if type(targetUid) == "string" and targetUid ~= "" then
			for _, f in ipairs(bag) do
				if type(f) == "table" and f.uid == targetUid then
					chosen = f
					break
				end
			end
		else
			chosen = bag[#bag]
		end
		if type(chosen) == "table" and not chosen.locked and RarityConfig.RareOrBetter[chosen.rarity] == true then
			table.insert(endangered, chosen)
		end
	else
		for _, f in ipairs(bag) do
			if type(f) == "table" and not f.locked and RarityConfig.RareOrBetter[f.rarity] == true then
				table.insert(endangered, f)
			end
		end
	end

	return endangered
end

local function closeModal()
	if backdrop then
		backdrop.Visible = false
	end
	pendingConfirmCb = nil
	pendingFirstRareUid = nil
end

local function ensureGui()
	if guardGui and guardGui.Parent then
		return
	end
	local lp = Players.LocalPlayer
	local pg = lp and lp:FindFirstChild("PlayerGui")
	if not pg then
		return
	end

	local sg = Instance.new("ScreenGui")
	sg.Name = "HarborRareConfirmGui"
	sg.ResetOnSpawn = false
	sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	sg.DisplayOrder = 36
	sg.Parent = pg
	guardGui = sg

	local bg = Instance.new("TextButton")
	bg.Name = "RareGuardBackdrop"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
	bg.BackgroundTransparency = 0.45
	bg.BorderSizePixel = 0
	bg.Text = ""
	bg.AutoButtonColor = false
	bg.Visible = false
	bg.ZIndex = 36
	bg.Parent = sg
	backdrop = bg

	local panel = ChunkyUI.createPanel({
		name = "HighRarityConfirmModal",
		size = UDim2.fromOffset(410, 266),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.DarkPanelBg,
		parent = bg,
		zIndex = 37,
	})
	modal = panel

	local sc = Instance.new("UIScale")
	sc.Scale = 1
	sc.Parent = panel
	modalScale = sc

	ChunkyUI.createStripedHeader({
		parent = panel,
		title = "⚠ High-Rarity Fish Warning!",
		headerColor = Palette.Colors.HeaderRed,
		height = 46,
		zIndex = 38,
		onClose = closeModal,
	})

	bodyLabel = ChunkyUI.createLabel({
		name = "WarnBody",
		text = "",
		size = UDim2.new(1, -24, 0, 88),
		position = UDim2.new(0, 12, 0, 54),
		textColor = Color3.fromRGB(242, 246, 255),
		textSize = 14,
		parent = panel,
		zIndex = 38,
		stroke = true,
	})

	-- Button 1 (Recommended): Guide straight into Inventory & show Coach Mark Arrow pointing at 🔒 Lock!
	ChunkyUI.createGlossyButton({
		name = "GuideToLockBtn",
		text = "🔒 Open Inventory & Lock Fish (Guide)",
		size = UDim2.new(1, -24, 0, 42),
		position = UDim2.new(0.5, 0, 0, 148),
		anchorPoint = Vector2.new(0.5, 0),
		color = Palette.Colors.Success,
		textSize = 14,
		parent = panel,
		zIndex = 38,
		onClick = function()
			local uid = pendingFirstRareUid
			closeModal()
			if openInventoryForLockCb and uid then
				openInventoryForLockCb(uid)
			end
		end,
	})

	-- Button 2: 1-Click Lock All Rare+ & Stock/Sell Rest!
	lockAndRestBtn = ChunkyUI.createGlossyButton({
		name = "LockRareAndRestBtn",
		text = "🔒 Lock Rare+ & Continue",
		size = UDim2.new(0.47, 0, 0, 40),
		position = UDim2.new(0, 12, 1, -14),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.HeaderSky,
		textSize = 12,
		parent = panel,
		zIndex = 38,
		onClick = function()
			local cb = pendingConfirmCb
			closeModal()
			Net.get("LockAllRare"):FireServer()
			if cb then
				task.delay(0.28, cb)
			end
		end,
	})

	-- Button 3: Proceed Anyway (accepts Rare+ Index reset)
	continueBtn = ChunkyUI.createGlossyButton({
		name = "ProceedAnywayBtn",
		text = "Sell / Stock Anyway",
		size = UDim2.new(0.47, 0, 0, 40),
		position = UDim2.new(1, -12, 1, -14),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.DangerAlert,
		textSize = 12,
		parent = panel,
		zIndex = 38,
		onClick = function()
			local cb = pendingConfirmCb
			closeModal()
			if cb then
				cb()
			end
		end,
	})

	bg.MouseButton1Click:Connect(closeModal)
end

function RareSaleGuard.confirmOrExecute(
	actionKind: "StockAll" | "StockOne" | "IslandSell",
	targetUid: string?,
	onConfirm: () -> ()
)
	local endangered = RareSaleGuard.findUnlockedRareFish(actionKind, targetUid)
	if #endangered == 0 then
		onConfirm()
		return
	end

	ensureGui()
	if not backdrop or not bodyLabel or not modalScale then
		onConfirm()
		return
	end

	pendingConfirmCb = onConfirm
	pendingFirstRareUid = endangered[1].uid

	local names = {}
	for i = 1, math.min(3, #endangered) do
		local f = endangered[i]
		local info = FishConfig.ById[f.fishId]
		table.insert(names, string.format("%s (%s)", if info then info.displayName else f.fishId, tostring(f.rarity)))
	end
	local extra = if #endangered > 3 then string.format(" +%d more", #endangered - 3) else ""
	bodyLabel.Text = string.format(
		"You are about to stock/sell unlocked Rare+ fish:\n%s%s\n\nYour Fish Index stays safe forever — 🔒 Lock trophies you want to save for your Aquarium or Fusion!",
		table.concat(names, ", "),
		extra
	)

	if lockAndRestBtn then
		lockAndRestBtn.Visible = (actionKind ~= "StockOne")
	end
	if continueBtn then
		continueBtn.Size = if actionKind == "StockOne" then UDim2.new(1, -24, 0, 40) else UDim2.new(0.47, 0, 0, 40)
	end

	backdrop.Visible = true
	modalScale.Scale = 0.84
	TweenService:Create(modalScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()

	-- Also clear any competing arrow while modal is open
	UiArrowTutorial.pointAt(nil)
end

return RareSaleGuard
