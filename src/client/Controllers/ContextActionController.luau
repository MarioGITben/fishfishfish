--!strict

-- Single Context-Aware Action Button (design.md §4, §5, §10):
-- • Lives in the lower-right thumb zone, positioned cleanly ABOVE Roblox's mobile Jump button
-- • Dynamically switches between CAST / REEL / SAIL / CASHOUT / STOCK / COLLECT / SHOP / FUSE / SELL 70% / CHEST / BOARD
-- • Hides cleanly when nothing is actionable so the screen stays uncluttered!
-- • Includes a compact Bait quick-cycler pill ONLY while near fishing water

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local BaitConfig = require(Shared.Config.Bait)
local HarborConfig = require(Shared.Config.Harbor)
local RetentionConfig = require(Shared.Config.Retention)
local Format = require(Shared.Util.Format)
local WaterCheck = require(Shared.Util.WaterCheck)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)
local RareSaleGuard = require(script.Parent.Parent.UI.RareSaleGuard)
local FishingController = require(script.Parent.FishingController)

export type ActionSpec = {
	key: string,
	label: string,
	pcHint: string?,
	color: Color3,
	showBait: boolean?,
	execute: () -> (),
}

local localPlayer = Players.LocalPlayer

local ContextActionController = {}

local actionGui: ScreenGui
local actionBtn: TextButton
local actionScale: UIScale
local baitPillBtn: TextButton
local currentSpec: ActionSpec? = nil
local actionListeners: { (ActionSpec?) -> () } = {}
local boatState = { seated = false, isDriver = false, location = "Home" }

function ContextActionController.getCurrentAction(): ActionSpec?
	return currentSpec
end

function ContextActionController.onActionChanged(cb: (ActionSpec?) -> ())
	table.insert(actionListeners, cb)
	task.defer(cb, currentSpec)
end

function ContextActionController.triggerCurrent()
	if currentSpec then
		currentSpec.execute()
	end
end

local function getPartPos(inst: Instance?): Vector3?
	if not inst then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		local p = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
		return if p then p.Position else nil
	end
	return nil
end

local function isNearFishingWater(rootPos: Vector3): boolean
	for _, inst in ipairs(CollectionService:GetTagged("FishingArea")) do
		if inst:IsA("BasePart") then
			local localPos = inst.CFrame:PointToObjectSpace(rootPos)
			local half = inst.Size * 0.5
			local clamped = Vector3.new(
				math.clamp(localPos.X, -half.X, half.X),
				math.clamp(localPos.Y, -half.Y, half.Y),
				math.clamp(localPos.Z, -half.Z, half.Z)
			)
			local worldPt = inst.CFrame:PointToWorldSpace(clamped)
			if (worldPt - rootPos).Magnitude <= 30 then
				return true
			end
		end
	end
	return false
end

local function evaluateContext(): ActionSpec?
	if UIState.get().hudDimmed then
		return nil
	end

	-- 1. Active Fishing takes top priority (Biting -> REEL!, Casting -> WAIT)
	local phase = FishingController.getPhase()
	if phase == "Biting" then
		return {
			key = "Reel",
			label = "🎣\nREEL!",
			color = Palette.Colors.Highlight,
			showBait = false,
			execute = function()
				FishingController.triggerAction()
			end,
		}
	elseif phase == "Casting" then
		return {
			key = "Wait",
			label = "⏳\nWAIT...",
			color = Palette.Colors.PanelDark,
			showBait = false,
			execute = function()
				FishingController.triggerAction()
			end,
		}
	end

	-- 2. Seated in Boat -> Big thumb-friendly Auto-Sail button!
	if boatState.seated and boatState.isDriver then
		if boatState.location == "Home" then
			return {
				key = "SailBay",
				label = "⛵\nSAIL BAY",
				color = Palette.Colors.Success,
				execute = function()
					Net.get("SailBoat"):FireServer("CoralBay")
				end,
			}
		elseif boatState.location == "CoralBay" then
			return {
				key = "SailHome",
				label = "🏠\nSAIL HOME",
				color = Palette.Colors.Water,
				execute = function()
					Net.get("SailBoat"):FireServer("Home")
				end,
			}
		end
	end

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return nil
	end
	local pos = hrp.Position
	local st = State.get()
	local bagCount = tonumber(st.bagCount) or 0
	local bucketCount = tonumber(st.bucketCount) or 0
	local regCash = tonumber(st.registerCash) or 0

	-- 3. Physical Harbor Shop (no remote shop!)
	local shopPos = getPartPos(workspace:FindFirstChild("ShopStall", true))
	if shopPos and (pos - shopPos).Magnitude <= HarborConfig.Interaction.harborShopRange then
		return {
			key = "Shop",
			label = "🛒\nSHOP",
			color = Palette.Colors.Success,
			execute = function()
				UIState.openMenu("Shop")
			end,
		}
	end

	-- 4. Physical Fish Fusion Station
	local fusionPos = getPartPos(workspace:FindFirstChild("FusionStation", true))
	if fusionPos and (pos - fusionPos).Magnitude <= RetentionConfig.Fusion.stationRange then
		return {
			key = "Fusion",
			label = "⚡\nFUSE",
			color = Color3.fromRGB(152, 66, 232),
			execute = function()
				UIState.openMenu("Fusion")
			end,
		}
	end

	-- 5. Own Harbor Plot Stations (Cashout -> Stock -> Collect -> Board Boat)
	local ownPlot = State.getOwnPlotModel()
	if ownPlot then
		local regPos = getPartPos(ownPlot:FindFirstChild("CashRegister", true))
		if regPos and regCash > 0 and (pos - regPos).Magnitude <= HarborConfig.Interaction.cashRange then
			return {
				key = "Cashout",
				label = "💵\n" .. Format.money(regCash),
				color = Palette.Colors.Success,
				execute = function()
					Net.get("CollectCash"):FireServer()
				end,
			}
		end

		local marketPos = getPartPos(ownPlot:FindFirstChild("MarketCounter", true))
		if marketPos and bagCount > 0 and (pos - marketPos).Magnitude <= HarborConfig.Interaction.marketRange then
			return {
				key = "Stock",
				label = "🐟\nSTOCK",
				color = Palette.Colors.Success,
				execute = function()
					RareSaleGuard.confirmOrExecute("StockAll", nil, function()
						Net.get("StockAll"):FireServer()
					end)
				end,
			}
		end

		local bucketPos = getPartPos(ownPlot:FindFirstChild("BucketPad", true))
		if bucketPos and bucketCount > 0 and (pos - bucketPos).Magnitude <= HarborConfig.Interaction.bucketRange then
			return {
				key = "Collect",
				label = "🪣\nCOLLECT",
				color = Palette.Colors.Water,
				execute = function()
					Net.get("CollectBucket"):FireServer()
				end,
			}
		end

		if st.equippedBoat then
			local berthPos = getPartPos(ownPlot:FindFirstChild("BoatBerth", true))
			if berthPos and (pos - berthPos).Magnitude <= 16 then
				return {
					key = "BoardBoat",
					label = "⛵\nBOARD",
					color = Palette.Colors.Water,
					execute = function()
						Net.get("BoardBoat"):FireServer()
					end,
				}
			end
		end
	end

	-- 6. Coral Bay Interactables (Quick-Sell, Treasure Chest, Return Home)
	local island = workspace:FindFirstChild("CoralBayIsland")
	if island then
		local sellPos = getPartPos(island:FindFirstChild("IslandSellStall", true))
		if sellPos and bagCount > 0 and (pos - sellPos).Magnitude <= 14 then
			return {
				key = "QuickSell",
				label = "💰\nSELL 70%",
				color = Palette.Colors.Highlight,
				execute = function()
					RareSaleGuard.confirmOrExecute("IslandSell", nil, function()
						Net.get("IslandQuickSell"):FireServer()
					end)
				end,
			}
		end

		local chestPos = getPartPos(island:FindFirstChild("TreasureChest", true))
		if chestPos and (pos - chestPos).Magnitude <= 13 then
			return {
				key = "Treasure",
				label = "💎\nCHEST",
				color = Palette.Colors.Highlight,
				execute = function()
					Net.get("ClaimTreasure"):FireServer()
				end,
			}
		end

		local retPos = getPartPos(island:FindFirstChild("ReturnBoatPost", true))
		if retPos and (pos - retPos).Magnitude <= 13 then
			return {
				key = "ReturnHome",
				label = "🏠\nHOME",
				color = Palette.Colors.Water,
				execute = function()
					Net.get("TeleportHome"):FireServer()
				end,
			}
		end
	end

	-- 7. Strictly Near & Facing Verified Open Fishing Water -> CAST (or Bag Full hint to Stock!)
	local waterCheck = WaterCheck.validateCast(char, nil)
	if waterCheck.ok then
		local bagCap = math.max(1, tonumber(st.bagCapacity) or 5)
		if bagCount >= bagCap then
			return {
				key = "BagFullHint",
				label = if st.onCoralBay then "💰\nBAG FULL" else "🐟\nSTOCK!",
				color = Palette.Colors.DangerAlert,
				showBait = false,
				execute = function()
					UIState.openMenu("Bag")
				end,
			}
		end
		return {
			key = "Cast",
			label = "🎣\nCAST",
			color = Palette.Colors.Water,
			showBait = true,
			execute = function()
				FishingController.triggerAction()
			end,
		}
	end

	return nil
end

local function refreshBaitPill()
	if not baitPillBtn then
		return
	end
	local st = State.get()
	local owned = st.bait or {}
	local eq = st.equippedBait
	local hasAny = false
	for _, b in ipairs(BaitConfig.List) do
		if (tonumber(owned[b.id]) or 0) > 0 then
			hasAny = true
			break
		end
	end
	local show = (currentSpec ~= nil and currentSpec.showBait == true and hasAny)
	baitPillBtn.Visible = show
	if not show then
		return
	end
	if eq and BaitConfig.ById[eq] and (tonumber(owned[eq]) or 0) > 0 then
		baitPillBtn.Text = string.format("🪱 %s (%d)", BaitConfig.ById[eq].displayName:match("^%S+") or "Bait", tonumber(owned[eq]) or 0)
		baitPillBtn.BackgroundColor3 = BaitConfig.ById[eq].color
	else
		baitPillBtn.Text = "🪱 BAIT: OFF"
		baitPillBtn.BackgroundColor3 = Palette.Colors.PanelDark
	end
end

local function applySpec(spec: ActionSpec?)
	local prevKey = if currentSpec then currentSpec.key else nil
	local nextKey = if spec then spec.key else nil
	local prevLabel = if currentSpec then currentSpec.label else nil
	local nextLabel = if spec then spec.label else nil
	currentSpec = spec

	if prevKey ~= nextKey or prevLabel ~= nextLabel then
		for _, cb in ipairs(actionListeners) do
			task.spawn(cb, currentSpec)
		end
	end

	-- On PC/Laptop, hide the big round mobile touch button (PcHotbarController displays crisp keyboard hints!)
	if InputMode.isPC() or not spec then
		actionBtn.Visible = false
		baitPillBtn.Visible = false
		return
	end

	actionBtn.Text = spec.label
	actionBtn.BackgroundColor3 = spec.color
	if not actionBtn.Visible or prevKey ~= nextKey then
		actionBtn.Visible = true
		actionScale.Scale = 0.82
		TweenService:Create(actionScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1.0,
		}):Play()
	end
	refreshBaitPill()
end

function ContextActionController.Init()
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	actionGui = Instance.new("ScreenGui")
	actionGui.Name = "HarborContextActionGui"
	actionGui.ResetOnSpawn = false
	actionGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	actionGui.DisplayOrder = 13
	actionGui.Parent = playerGui

	-- Sleek thumb-friendly lower-right ACTION button positioned cleanly ABOVE Roblox's Jump button!
	actionBtn = ChunkyUI.createGlossyButton({
		name = "ContextActionBtn",
		text = "🎣\nCAST",
		size = UDim2.fromOffset(78, 72),
		position = UDim2.new(1, -18, 1, -126),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.Water,
		textSize = 15,
		parent = actionGui,
		zIndex = 11,
		onClick = function()
			if currentSpec then
				currentSpec.execute()
			end
		end,
	})
	actionBtn.Visible = false

	actionScale = Instance.new("UIScale")
	actionScale.Scale = 1
	actionScale.Parent = actionBtn

	-- Compact Bait quick-cycler pill (visible ONLY beside CAST when player owns bait!)
	baitPillBtn = ChunkyUI.createGlossyButton({
		name = "ContextualBaitPill",
		text = "🪱 BAIT",
		size = UDim2.fromOffset(96, 36),
		position = UDim2.new(1, -104, 1, -142),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.PanelDark,
		textSize = 12,
		parent = actionGui,
		zIndex = 11,
		onClick = function()
			local st = State.get()
			local owned = st.bait or {}
			local available = {}
			for _, b in ipairs(BaitConfig.List) do
				if (tonumber(owned[b.id]) or 0) > 0 then
					table.insert(available, b.id)
				end
			end
			if #available == 0 then
				return
			end
			local curIdx = table.find(available, st.equippedBait)
			local nextBait = if not curIdx then available[1] elseif curIdx < #available then available[curIdx + 1] else ""
			Net.get("EquipBait"):FireServer(nextBait)
		end,
	})
	baitPillBtn.Visible = false

	Net.get("BoatStateSync").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" or not payload.seated then
			boatState.seated = false
			boatState.isDriver = false
			boatState.location = "Home"
			UIState.setInBoat(false)
		else
			boatState.seated = true
			boatState.isDriver = payload.isDriver == true
			boatState.location = tostring(payload.location or "Home")
			UIState.setInBoat(true)
		end
		applySpec(evaluateContext())
	end)

	FishingController.onPhaseChanged(function()
		applySpec(evaluateContext())
	end)

	UIState.onChanged(function()
		applySpec(evaluateContext())
	end)

	InputMode.onChanged(function()
		applySpec(evaluateContext())
	end)

	State.onChanged(function()
		refreshBaitPill()
	end)

	-- Controller A / PC E quick-trigger when context button is active
	ContextActionService:BindAction("HarborContextPrimary", function(_, inputState)
		if inputState == Enum.UserInputState.Begin and currentSpec and not UIState.get().hudDimmed then
			-- Avoid stealing E from ProximityPrompt when a world prompt is already handling Shop/Fusion/Chest
			if currentSpec.key == "Cast" or currentSpec.key == "Reel" or currentSpec.key == "SailBay" or currentSpec.key == "SailHome" or currentSpec.key == "BoardBoat" then
				currentSpec.execute()
			end
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.ButtonA)

	task.spawn(function()
		while true do
			task.wait(0.14)
			applySpec(evaluateContext())
		end
	end)
end

return ContextActionController
