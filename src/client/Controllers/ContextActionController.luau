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
local actionCdFill: Frame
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

	-- Note: Anchor button removed — seated players simply release controls to stop and fall through to CAST below!

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not char or not hrp then
		return nil
	end
	-- Hide ALL world interactive action buttons while driving any boat model!
	local hum = char:FindFirstChildOfClass("Humanoid")
	if char:GetAttribute("DrivingBoat") == true or (hum ~= nil and hum.SeatPart ~= nil and hum.SeatPart:IsA("VehicleSeat")) then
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

	-- 4. Own Harbor Plot Stations (strictly tight client proximity radii so shoreline fishing NEVER gets hijacked by STOCK!)
	local ownPlot = State.getOwnPlotModel()
	if ownPlot then
		local cLvl = math.clamp(math.floor(tonumber(st.customerLevel) or 1), 1, #HarborConfig.Market.customerLevels)
		local tightMarketRadius = HarborConfig.Interaction.marketClientRadius + math.max(0, cLvl - 1) * 0.65
		local tightBucketRadius = HarborConfig.Interaction.bucketClientRadius or 8.5
		local tightCashRadius = 11.0

		local regPos = getPartPos(ownPlot:FindFirstChild("CashRegister", true))
		if regPos and regCash > 0 and (pos - regPos).Magnitude <= tightCashRadius then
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
		local marketDist = if marketPos then (pos - marketPos).Magnitude else 999
		if marketPos and bagCount > 0 and marketDist <= tightMarketRadius then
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
		if bucketPos and bucketCount > 0 and (pos - bucketPos).Magnitude <= tightBucketRadius then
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
			if berthPos and (pos - berthPos).Magnitude <= 14 then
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
		local cdRem = FishingController.getCastCooldownRemaining()
		if cdRem > 0.05 then
			return {
				key = "CastCooldown",
				label = string.format("🪱\n%.1fs", cdRem),
				color = Palette.Colors.PanelDark,
				showBait = false,
				execute = function() end,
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

local actionBaseScale = 1.0

local function updateActionResponsiveLayout()
	if not actionBtn or not actionScale then
		return
	end
	local cam = workspace.CurrentCamera
	local vpW = if cam then cam.ViewportSize.X else 844
	local vpH = if cam then cam.ViewportSize.Y else 390
	actionBaseScale = math.clamp(math.min(vpW / 920, vpH / 480), 0.72, 0.94)
	-- Compact ergonomic lower-right thumb zone right next to Roblox's Jump button (clear of slim XP bar & FlexHotbar!)
	local rightInset = math.clamp(math.floor(vpW * 0.125), 86, 114)
	actionBtn.Position = UDim2.new(1, -rightInset, 1, -24)
	if actionBtn.Visible then
		actionScale.Scale = actionBaseScale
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

	-- On PC/Laptop or while global Hide HUD is active, hide the mobile touch action button!
	if InputMode.isPC() or UIState.get().hudHidden or not spec then
		actionBtn.Visible = false
		return
	end

	actionBtn.Text = spec.label
	actionBtn.BackgroundColor3 = spec.color
	if actionCdFill then
		if spec.key == "CastCooldown" then
			actionCdFill.Visible = true
			actionCdFill.Size = UDim2.fromScale(FishingController.getCastCooldownFraction(), 1)
		else
			actionCdFill.Visible = false
		end
	end
	if not actionBtn.Visible or prevKey ~= nextKey then
		actionBtn.Visible = true
		actionScale.Scale = actionBaseScale * 0.84
		TweenService:Create(actionScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = actionBaseScale,
		}):Play()
	end
end

function ContextActionController.Init()
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	actionGui = Instance.new("ScreenGui")
	actionGui.Name = "HarborContextActionGui"
	actionGui.ResetOnSpawn = false
	actionGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	actionGui.DisplayOrder = 13
	actionGui.Parent = playerGui

	-- Ergonomic lower-right thumb ACTION button beside Roblox's Jump button (zero overlap with Quests!)
	actionBtn = ChunkyUI.createGlossyButton({
		name = "ContextActionBtn",
		text = "🎣\nCAST",
		size = UDim2.fromOffset(72, 66),
		position = UDim2.new(1, -108, 1, -38),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.Water,
		textSize = 14,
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

	local function hookActionCam()
		local cam = workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateActionResponsiveLayout)
		end
		updateActionResponsiveLayout()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookActionCam)
	hookActionCam()

	-- Smooth cooldown fill overlay inside the mobile Cast button during re-baiting
	local cdClip = Instance.new("Frame")
	cdClip.Name = "CooldownOverlay"
	cdClip.Size = UDim2.fromScale(1, 1)
	cdClip.BackgroundTransparency = 1
	cdClip.ClipsDescendants = true
	cdClip.ZIndex = 10
	cdClip.Parent = actionBtn
	ChunkyUI.addCorner(cdClip, UDim.new(0, 14))

	actionCdFill = Instance.new("Frame")
	actionCdFill.Name = "Fill"
	actionCdFill.Size = UDim2.fromScale(0, 1)
	actionCdFill.BackgroundColor3 = Palette.Colors.HeaderSky
	actionCdFill.BackgroundTransparency = 0.55
	actionCdFill.BorderSizePixel = 0
	actionCdFill.Visible = false
	actionCdFill.ZIndex = 10
	actionCdFill.Parent = cdClip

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

	-- Controller A / PC E quick-trigger when context button is active
	ContextActionService:BindAction("HarborContextPrimary", function(_, inputState)
		if inputState == Enum.UserInputState.Begin and currentSpec and not UIState.get().hudDimmed then
			-- Avoid stealing E from ProximityPrompt when a world prompt is already handling Shop/Chest
			if currentSpec.key == "Cast" or currentSpec.key == "Reel" or currentSpec.key == "SailBay" or currentSpec.key == "SailHome" or currentSpec.key == "BoardBoat" then
				currentSpec.execute()
			end
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.ButtonA)

	-- Wire Shipwright Dock Booth prompt ("⚓ Shipwright" -> Harbor Shop / Boats)
	local function wireShipwrightPrompt(anchor: Instance)
		if anchor:IsA("BasePart") and not anchor:FindFirstChild("ShipwrightPrompt") then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "ShipwrightPrompt"
			prompt.ObjectText = "Harbor Shipwright"
			prompt.ActionText = "Browse Boats & Gear"
			prompt.MaxActivationDistance = 12
			prompt.HoldDuration = 0
			prompt.RequiresLineOfSight = false
			prompt.Style = Enum.ProximityPromptStyle.Custom
			prompt.Parent = anchor
			prompt.Triggered:Connect(function()
				UIState.openMenu("Shop")
			end)
		end
	end
	for _, anchor in ipairs(CollectionService:GetTagged("ShipwrightBoothPrompt")) do
		wireShipwrightPrompt(anchor)
	end
	CollectionService:GetInstanceAddedSignal("ShipwrightBoothPrompt"):Connect(wireShipwrightPrompt)

	task.spawn(function()
		while true do
			task.wait(0.14)
			applySpec(evaluateContext())
		end
	end)
end

return ContextActionController
