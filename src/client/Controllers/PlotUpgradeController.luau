--!strict

-- On-Plot Radius Upgrade Controller:
-- 1. Draws color-coded glowing radius rings on the player's own plot pads
--    (Green = affordable, Soft Yellow/Grey = saving up).
-- 2. When the player stands inside a pad's radius (RodSpot, BucketPad, MarketCounter),
--    bounces in a thumb-friendly Contextual Upgrade Card right above the bottom bar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)
local FishConfig = require(Shared.Config.Fish)
local Progression = require(Shared.Config.Progression)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local HarborPropBuilder = require(Shared.Util.HarborPropBuilder)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local UIState = require(script.Parent.Parent.UI.UIState)

type ActiveOffer = {
	key: string,
	category: string,
	itemId: string,
	title: string,
	subtitle: string,
	price: number,
	pearlCost: number?,
	buttonVerb: string,
	requiredLevel: number?,
	lockMsg: string?,
	lockBadge: string?,
}

local localPlayer = Players.LocalPlayer

local PlotUpgradeController = {}

local ringsFolder: Folder
local rodRing: any = nil
local rodRingSpotIndex = 0
local rodPrompt: ProximityPrompt? = nil
local boatPrompt: ProximityPrompt? = nil
local bucketRing: any = nil
local marketRing: any = nil
local marketRingRadius = 0

local cardFrame: Frame
local cardScale: UIScale
local targetCardScale = 1.0
local titleLabel: TextLabel
local subLabel: TextLabel
local buyBtn: TextButton
local currentOffer: ActiveOffer? = nil

local C_AFFORD = Color3.fromRGB(68, 224, 96)
local C_SAVING = Color3.fromRGB(238, 198, 72)

local function clearRings()
	if rodPrompt then
		rodPrompt:Destroy()
		rodPrompt = nil
	end
	if boatPrompt then
		boatPrompt:Destroy()
		boatPrompt = nil
	end
	if rodRing then
		rodRing.model:Destroy()
		rodRing = nil
		rodRingSpotIndex = 0
	end
	if bucketRing then
		bucketRing.model:Destroy()
		bucketRing = nil
	end
	if marketRing then
		marketRing.model:Destroy()
		marketRing = nil
		marketRingRadius = 0
	end
end

local function styleRing(ringObj: any, affordable: boolean, tagText: string?)
	if not ringObj then
		return
	end
	local col = if affordable then C_AFFORD else C_SAVING
	ringObj.ringPart.Color = col
	ringObj.ringPart.Transparency = if affordable then 0.45 else 0.72
	if ringObj.billboardBg then
		local inner = ringObj.billboardBg:FindFirstChild("PixelInner")
		local st = if inner then inner:FindFirstChildOfClass("UIStroke") else nil
		if st then
			st.Color = if affordable then Palette.Colors.Success else Palette.HarborModal.BrassGold
		end
	end
	if ringObj.billboardLabel then
		ringObj.billboardLabel.TextColor3 = if affordable then Color3.fromRGB(142, 246, 178) else Palette.HarborModal.BrassGold
		if tagText then
			ringObj.billboardLabel.Text = tagText
		end
	end
end

local function refreshRings()
	local plot = State.getOwnPlotModel()
	if not plot then
		clearRings()
		return
	end

	local state = State.get()
	local money = tonumber(state.money) or 0

	-- 1. Next empty Spring Auto Rod spot ring (RodSpot1..3)
	local planted = tonumber(state.autoRods) or 0
	local nextSpot = planted + 1
	local rodPrice = HarborConfig.AutoRod.spotPrices[nextSpot]
	if rodPrice and nextSpot <= HarborConfig.AutoRod.maxSpots then
		local spotPart = plot:FindFirstChild("RodSpot" .. tostring(nextSpot), true)
		if spotPart and spotPart:IsA("BasePart") then
			if not rodRing or rodRingSpotIndex ~= nextSpot then
				if rodRing then
					rodRing.model:Destroy()
				end
				rodRing = HarborPropBuilder.buildRadiusRing(
					CFrame.new(spotPart.Position + Vector3.new(0, spotPart.Size.Y * 0.5, 0)),
					4.0,
					true
				)
				rodRing.model.Parent = ringsFolder
				rodRingSpotIndex = nextSpot
			end
			local pLvl = math.max(1, math.floor(tonumber(state.level) or 1))
			local rodReq = Progression.getRequiredLevel("AutoRod", nextSpot)
			local rodUnlocked = Progression.isUnlocked("AutoRod", nextSpot, pLvl)
			local rodRingTxt = if rodUnlocked
				then string.format("AUTO ROD #%d\n%s", nextSpot, Format.money(rodPrice))
				else string.format("AUTO ROD #%d\n🔒 LV.%d", nextSpot, rodReq)
			local rodActionTxt = if rodUnlocked
				then ("Plant " .. Format.money(rodPrice))
				else string.format("Locked (Lv.%d)", rodReq)
			styleRing(
				rodRing,
				money >= rodPrice and rodUnlocked,
				rodRingTxt
			)
			-- Wire sleek [E] interaction prompt directly on the next Auto Rod pad!
			if not rodPrompt or rodPrompt.Parent ~= spotPart then
				if rodPrompt then
					rodPrompt:Destroy()
				end
				local pr = Instance.new("ProximityPrompt")
				pr.Name = "PlantAutoRodPrompt"
				pr.ObjectText = string.format("Auto Rod #%d", nextSpot)
				pr.ActionText = rodActionTxt
				pr.MaxActivationDistance = 10
				pr.HoldDuration = 0
				pr.RequiresLineOfSight = false
				pr.Style = Enum.ProximityPromptStyle.Custom
				pr.Parent = spotPart
				pr.Triggered:Connect(function()
					Net.get("BuyItem"):FireServer("AutoRod", "Spot_" .. tostring(nextSpot))
				end)
				rodPrompt = pr
			else
				rodPrompt.ObjectText = string.format("Auto Rod #%d", nextSpot)
				rodPrompt.ActionText = rodActionTxt
			end
		end
	else
		if rodPrompt then
			rodPrompt:Destroy()
			rodPrompt = nil
		end
		if rodRing then
			rodRing.model:Destroy()
			rodRing = nil
			rodRingSpotIndex = 0
		end
	end

	-- 1B. Wire sleek [E] interaction prompt on BoatBerth when player owns a boat!
	if state.equippedBoat then
		local berth = plot:FindFirstChild("BoatBerth", true)
		if berth and berth:IsA("BasePart") then
			if not boatPrompt or boatPrompt.Parent ~= berth then
				if boatPrompt then
					boatPrompt:Destroy()
				end
				local bp = Instance.new("ProximityPrompt")
				bp.Name = "BoardBoatPrompt"
				bp.ObjectText = "Fishing Boat"
				bp.ActionText = "Board Boat"
				bp.MaxActivationDistance = 13
				bp.HoldDuration = 0
				bp.RequiresLineOfSight = false
				bp.Style = Enum.ProximityPromptStyle.Custom
				bp.Parent = berth
				bp.Triggered:Connect(function()
					Net.get("BoardBoat"):FireServer()
				end)
				boatPrompt = bp
			end
		end
	elseif boatPrompt then
		boatPrompt:Destroy()
		boatPrompt = nil
	end

	-- 2. Bucket upgrade ring (while bucketLevel < 3)
	local bLvl = tonumber(state.bucketLevel) or 1
	local nextBucket = HarborConfig.Bucket.levels[bLvl + 1]
	if nextBucket then
		local pad = plot:FindFirstChild("BucketPad", true)
		if pad and pad:IsA("BasePart") then
			if not bucketRing then
				bucketRing = HarborPropBuilder.buildRadiusRing(
					CFrame.new(pad.Position + Vector3.new(0, pad.Size.Y * 0.5, 0)),
					5.0,
					false
				)
				bucketRing.model.Parent = ringsFolder
			end
			local pLvl = math.max(1, math.floor(tonumber(state.level) or 1))
			styleRing(bucketRing, money >= nextBucket.price and Progression.isUnlocked("BucketUpgrade", nextBucket.level, pLvl), nil)
		end
	elseif bucketRing then
		bucketRing.model:Destroy()
		bucketRing = nil
	end

	-- 3. Market Customer upgrade ring (while customerLevel < max; keep sleek & strictly flat on the boardwalk!)
	local cLvl = tonumber(state.customerLevel) or 1
	local nextCust = HarborConfig.Market.customerLevels[cLvl + 1]
	if nextCust then
		local npcSpot = plot:FindFirstChild("NpcCounter", true)
		if npcSpot and npcSpot:IsA("BasePart") then
			local desiredRadius = if cLvl >= 7 then 3.6 else 5.2
			local targetPos = if cLvl >= 7
				then (npcSpot.CFrame * CFrame.new(0, 0, 2.2)).Position
				else npcSpot.Position
			targetPos = Vector3.new(targetPos.X, npcSpot.Position.Y, targetPos.Z)
			if not marketRing or math.abs(marketRingRadius - desiredRadius) > 0.05 then
				if marketRing then
					marketRing.model:Destroy()
				end
				marketRing = HarborPropBuilder.buildRadiusRing(
					CFrame.new(targetPos),
					desiredRadius,
					false
				)
				marketRing.model.Parent = ringsFolder
				marketRingRadius = desiredRadius
			elseif (marketRing.model:GetPivot().Position - (targetPos + Vector3.new(0, 0.16, 0))).Magnitude > 0.2 then
				-- Preserve 90-deg Z rotation so the Cylinder disc ALWAYS stays flat on the ground (never stands upright!)
				marketRing.model:PivotTo(CFrame.new(targetPos + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, 0, math.rad(90)))
			end
			local pLvl = math.max(1, math.floor(tonumber(state.level) or 1))
			local pearls = tonumber(state.pearls) or 0
			local reqPearls = tonumber((nextCust :: any).pearlCost) or 0
			local reqFishId = (nextCust :: any).requiredFishId
			local hasReqFish = if type(reqFishId) == "string" and reqFishId ~= ""
				then (type(state.fishIndex) == "table" and state.fishIndex[reqFishId] ~= nil)
				else true
			styleRing(
				marketRing,
				money >= nextCust.price and pearls >= reqPearls and hasReqFish and Progression.isUnlocked("CustomerUpgrade", nextCust.level, pLvl),
				nil
			)
		end
	elseif marketRing then
		marketRing.model:Destroy()
		marketRing = nil
		marketRingRadius = 0
	end
end

local function updateCard(offer: ActiveOffer?)
	local prevKey = if currentOffer then currentOffer.key else nil
	local nextKey = if offer then offer.key else nil
	currentOffer = offer

	if not offer then
		if cardFrame.Visible then
			cardFrame.Visible = false
		end
		localPlayer:SetAttribute("_RadiusUpgradeVisible", false)
		return
	end

	local money = tonumber(State.get().money) or 0
	local pearls = tonumber(State.get().pearls) or 0
	local pCost = tonumber(offer.pearlCost) or 0
	local canAfford = (money >= offer.price) and (pearls >= pCost)
	local costTxt = Format.money(offer.price) .. (if pCost > 0 then string.format(" +%d🦪", pCost) else "")

	titleLabel.Text = offer.title
	if offer.lockMsg then
		local compactLock = if offer.lockBadge
			then offer.lockMsg
			else string.format("Lv.%d Required", offer.requiredLevel or 1)
		subLabel.Text = "🔒 " .. compactLock .. " • " .. costTxt
		buyBtn.Text = offer.lockBadge or string.format("🔒 LV.%d", offer.requiredLevel or 1)
		buyBtn.BackgroundColor3 = Palette.Colors.PanelDark
	else
		subLabel.Text = offer.subtitle
		buyBtn.Text = string.format("%s\n%s", offer.buttonVerb, costTxt)
		buyBtn.BackgroundColor3 = if canAfford then Palette.Colors.Success else Palette.Colors.PanelDark
	end

	localPlayer:SetAttribute("_RadiusUpgradeVisible", true)
	if not cardFrame.Visible or prevKey ~= nextKey then
		cardFrame.Visible = true
		cardScale.Scale = targetCardScale * 0.80
		TweenService:Create(cardScale, TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = targetCardScale,
		}):Play()
	end
end

local function evaluateProximity(): ActiveOffer?
	local snap = UIState.get()
	if snap.hudDimmed or snap.hudHidden then
		return nil
	end
	local plot = State.getOwnPlotModel()
	if not plot then
		return nil
	end

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return nil
	end

	local state = State.get()
	local playerLevel = math.max(1, math.floor(tonumber(state.level) or 1))
	local bestDist = math.huge
	local bestOffer: ActiveOffer? = nil

	-- Check next empty Spring Auto Rod spot
	local planted = tonumber(state.autoRods) or 0
	local nextSpot = planted + 1
	local rodPrice = HarborConfig.AutoRod.spotPrices[nextSpot]
	if rodPrice and nextSpot <= HarborConfig.AutoRod.maxSpots then
		local spotPart = plot:FindFirstChild("RodSpot" .. tostring(nextSpot), true)
		if spotPart and spotPart:IsA("BasePart") then
			local dist = (hrp.Position - spotPart.Position).Magnitude
			if dist <= HarborConfig.Interaction.rodSpotClientRadius and dist < bestDist then
				bestDist = dist
				bestOffer = {
					key = "AutoRod_" .. tostring(nextSpot),
					category = "AutoRod",
					itemId = "Spot_" .. tostring(nextSpot),
					title = string.format("SPRING AUTO ROD #%d", nextSpot),
					subtitle = "Fishes automatically into your Harbor Bucket!",
					price = rodPrice,
					buttonVerb = "PLANT",
					requiredLevel = Progression.getRequiredLevel("AutoRod", nextSpot),
					lockMsg = Progression.describeLock("AutoRod", nextSpot, playerLevel),
				}
			end
		end
	end

	-- Check Bucket Upgrade
	local bLvl = tonumber(state.bucketLevel) or 1
	local nextBucket = HarborConfig.Bucket.levels[bLvl + 1]
	if nextBucket then
		local pad = plot:FindFirstChild("BucketPad", true)
		if pad and pad:IsA("BasePart") then
			local dist = (hrp.Position - pad.Position).Magnitude
			if dist <= HarborConfig.Interaction.bucketClientRadius and dist < bestDist then
				bestDist = dist
				bestOffer = {
					key = "Bucket_" .. tostring(nextBucket.level),
					category = "BucketUpgrade",
					itemId = tostring(nextBucket.level),
					title = string.upper(nextBucket.label),
					subtitle = string.format("Upgrade Bucket capacity to %d fish!", nextBucket.capacity),
					price = nextBucket.price,
					buttonVerb = "UPGRADE",
					requiredLevel = Progression.getRequiredLevel("BucketUpgrade", nextBucket.level),
					lockMsg = Progression.describeLock("BucketUpgrade", nextBucket.level, playerLevel),
				}
			end
		end
	end

	-- Check Market Stall Upgrade (New 3D design + bigger fish stack capacity + faster customers!)
	local cLvl = tonumber(state.customerLevel) or 1
	local nextCust = HarborConfig.Market.customerLevels[cLvl + 1]
	if nextCust then
		local counter = plot:FindFirstChild("MarketCounter", true)
		if counter and counter:IsA("BasePart") then
			local dist = (hrp.Position - counter.Position).Magnitude
			local dynamicRadius = HarborConfig.Interaction.marketClientRadius + math.max(0, cLvl - 1) * 0.75
			if dist <= dynamicRadius and dist < bestDist then
				bestDist = dist
				local reqFishId = (nextCust :: any).requiredFishId
				local fishLockMsg: string? = nil
				local lockBadge: string? = nil
				if type(reqFishId) == "string" and reqFishId ~= "" then
					if not (type(state.fishIndex) == "table" and state.fishIndex[reqFishId]) then
						local fInfo = FishConfig.ById[reqFishId]
						local fName = if fInfo then fInfo.displayName else reqFishId
						fishLockMsg = "Catch Mythic " .. fName
						lockBadge = "🔒 WHALE"
					end
				end
				local levelLock = Progression.describeLock("CustomerUpgrade", nextCust.level, playerLevel)
				bestOffer = {
					key = "Market_" .. tostring(nextCust.level),
					category = "CustomerUpgrade",
					itemId = tostring(nextCust.level),
					title = string.format("STALL LV.%d: %s", nextCust.level, string.upper(nextCust.label)),
					subtitle = nextCust.designDesc or string.format("Stack %d fish • Customers every %.1fs!", nextCust.stockCapacity or 10, nextCust.interval),
					price = nextCust.price,
					pearlCost = tonumber((nextCust :: any).pearlCost) or 0,
					buttonVerb = "UPGRADE",
					requiredLevel = Progression.getRequiredLevel("CustomerUpgrade", nextCust.level),
					lockMsg = fishLockMsg or levelLock,
					lockBadge = if fishLockMsg then lockBadge else nil,
				}
			end
		end
	end

	return bestOffer
end

function PlotUpgradeController.Init()
	ringsFolder = Instance.new("Folder")
	ringsFolder.Name = "ClientUpgradeRings"
	ringsFolder.Parent = workspace

	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "HarborRadiusUpgradeGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 15
	gui.Parent = playerGui

	cardFrame = ChunkyUI.createPanel({
		name = "RadiusUpgradeCard",
		size = UDim2.fromOffset(384, 68),
		position = UDim2.new(0.5, 0, 1, -138),
		anchorPoint = Vector2.new(0.5, 1),
		bgColor = Palette.HarborModal.CardDark,
		rimColor = Palette.HarborModal.BrassGold,
		parent = gui,
		zIndex = 12,
	})
	ChunkyUI.applyPixelChrome(cardFrame, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.HarborModal.CardDark,
		borderColor = Palette.HarborModal.BrassGold,
		topInnerHighlight = true,
	})
	ChunkyUI.addBrassCornerBrackets(cardFrame, 16)
	cardFrame.Visible = false
	localPlayer:SetAttribute("_RadiusUpgradeVisible", false)

	cardScale = Instance.new("UIScale")
	cardScale.Scale = 1
	cardScale.Parent = cardFrame

	local function updateCardFit()
		local cam = workspace.CurrentCamera
		local vpW = if cam then cam.ViewportSize.X else 1280
		local vpH = if cam then cam.ViewportSize.Y else 720
		local isCompact = vpH <= 500
		targetCardScale = if isCompact
			then math.clamp(math.min(vpW / 1040, vpH / 520), 0.62, 0.76)
			else math.clamp(math.min(vpW / 960, vpH / 560), 0.78, 0.96)
		cardScale.Scale = targetCardScale
		cardFrame.Position = UDim2.new(0.5, 0, 1, if isCompact then -106 else -138)
	end
	local function hookUpgradeCam()
		local cam = workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateCardFit)
		end
		updateCardFit()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookUpgradeCam)
	hookUpgradeCam()

	titleLabel = ChunkyUI.createLabel({
		name = "Title",
		text = "SPRING AUTO ROD #1",
		size = UDim2.new(1, -156, 0, 22),
		position = UDim2.new(0, 10, 0, 7),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 14,
		xAlign = Enum.TextXAlignment.Left,
		parent = cardFrame,
		zIndex = 13,
		stroke = true,
	})
	titleLabel.TextWrapped = false
	titleLabel.TextScaled = true
	titleLabel.TextTruncate = Enum.TextTruncate.None
	local titleSizeCap = Instance.new("UITextSizeConstraint")
	titleSizeCap.MinTextSize = 8
	titleSizeCap.MaxTextSize = 14
	titleSizeCap.Parent = titleLabel

	subLabel = ChunkyUI.createLabel({
		name = "Subtitle",
		text = "Fishes automatically into your Bucket!",
		size = UDim2.new(1, -156, 0, 32),
		position = UDim2.new(0, 10, 0, 30),
		textColor = Color3.fromRGB(186, 194, 210),
		textSize = 11,
		xAlign = Enum.TextXAlignment.Left,
		parent = cardFrame,
		zIndex = 13,
	})
	subLabel.TextWrapped = true
	subLabel.TextTruncate = Enum.TextTruncate.AtEnd

	buyBtn = ChunkyUI.createGlossyButton({
		name = "BuyBtn",
		text = "PLANT\n$75",
		size = UDim2.fromOffset(136, 46),
		position = UDim2.new(1, -10, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.Success,
		font = Palette.Fonts.Body,
		textSize = 12,
		parent = cardFrame,
		zIndex = 14,
		onClick = function()
			if currentOffer then
				Net.get("BuyItem"):FireServer(currentOffer.category, currentOffer.itemId)
			end
		end,
	})
	buyBtn.TextWrapped = true
	buyBtn.TextScaled = true
	buyBtn.TextTruncate = Enum.TextTruncate.None
	local buyBtnPad = Instance.new("UIPadding")
	buyBtnPad.PaddingLeft = UDim.new(0, 6)
	buyBtnPad.PaddingRight = UDim.new(0, 6)
	buyBtnPad.PaddingTop = UDim.new(0, 3)
	buyBtnPad.PaddingBottom = UDim.new(0, 3)
	buyBtnPad.Parent = buyBtn
	local buyBtnCap = Instance.new("UITextSizeConstraint")
	buyBtnCap.MinTextSize = 9
	buyBtnCap.MaxTextSize = 13
	buyBtnCap.Parent = buyBtn

	UIState.onChanged(function()
		updateCard(evaluateProximity())
	end)

	State.onChanged(function()
		refreshRings()
		if currentOffer then
			updateCard(evaluateProximity())
		end
	end)

	State.onPlotAssigned(function()
		clearRings()
		task.defer(refreshRings)
	end)

	-- Lightweight proximity polling loop (every 0.15s)
	task.spawn(function()
		while true do
			task.wait(0.15)
			updateCard(evaluateProximity())
		end
	end)
end

return PlotUpgradeController
