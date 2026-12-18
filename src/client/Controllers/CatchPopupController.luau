--!strict

-- Center bounce-in Catch Result popup (High-Contrast Dark-Slate + 3D Fish ViewportFrame!):
-- Shows 3D fish model, crisp white outlined fish name, rarity badge, mutation, weight & value.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local SizeTiers = require(Shared.Config.SizeTiers)
local Format = require(Shared.Util.Format)

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)

local CatchPopupController = {}

local popupFrame: Frame
local popupStroke: UIStroke? = nil
local popupScale: UIScale
local bannerLabel: TextLabel
local fishViewport: ViewportFrame
local nameLabel: TextLabel
local rarityBadge: Frame
local rarityBadgeScale: UIScale? = nil
local rarityText: TextLabel
local mutationLabel: TextLabel
local statsLabel: TextLabel
local fishThumbFrame: Frame? = nil
local prismaticPill: Frame? = nil

local activeToken = 0
local spinConn: RBXScriptConnection? = nil

local function stopViewportSpin()
	if spinConn then
		spinConn:Disconnect()
		spinConn = nil
	end
end

function CatchPopupController.hide()
	activeToken += 1
	stopViewportSpin()
	if popupFrame then
		popupFrame.Visible = false
	end
end

-- Hides an already-visible popup without cancelling a pending delayed Epic+/New-Index modal!
function CatchPopupController.hideVisibleOnly()
	if popupFrame and popupFrame.Visible then
		activeToken += 1
		stopViewportSpin()
		popupFrame.Visible = false
	end
end

-- Computes how long to wait before popping the Catch Modal so the 3D catch animation (fish leap,
-- spiral breach, orbit halos & cinematic camera zoom) plays completely unobstructed!
-- Applies to Epic+ tier catches (Epic / Legendary / Mythic) AND 1st-time Fish Index discoveries (isNewIndex).
function CatchPopupController.getModalDelay(result: any): number
	if type(result) ~= "table" or result.source ~= "Rod" then
		return 0
	end
	local rarity = tostring(result.rarity or "Common")
	local isNewIndex = (result.isNewIndex == true)

	-- Epic+ tiers have full breach/orbit/cinematic animations in EffectsController
	local rarityDelay = if rarity == "Mythic"
		then 2.20
		elseif rarity == "Legendary" then 1.70
		elseif rarity == "Epic" then 1.35
		elseif rarity == "Rare" then 0.20
		else 0

	-- 1st-time Fish Index discoveries also wait for the 3D leap animation to complete
	local newIndexDelay = 0
	if isNewIndex then
		newIndexDelay = if rarity == "Mythic"
			then 2.20
			elseif rarity == "Legendary" then 1.70
			elseif rarity == "Epic" then 1.35
			elseif rarity == "Rare" then 1.05
			elseif rarity == "Uncommon" then 0.80
			else 0.65
	end

	return math.max(rarityDelay, newIndexDelay)
end

-- Token-safe delayed modal trigger: automatically cancelled if CatchPopupController.hide() or a newer catch runs first!
function CatchPopupController.showDelayed(result: any, delaySec: number?)
	local d = if type(delaySec) == "number" then delaySec else CatchPopupController.getModalDelay(result)
	if d <= 0 then
		CatchPopupController.show(result)
		return
	end
	activeToken += 1
	local myToken = activeToken
	task.delay(d, function()
		if activeToken ~= myToken then
			return
		end
		CatchPopupController.show(result)
	end)
end

function CatchPopupController.show(result: any)
	if result.source ~= "Rod" then
		return
	end

	activeToken += 1
	local myToken = activeToken

	local tier = RarityConfig.Tiers[result.rarity] or RarityConfig.Tiers.Common

	local mutList: { string } = {}
	if type(result.mutations) == "table" and #result.mutations > 0 then
		for _, m in ipairs(result.mutations) do
			if type(m) == "string" and MutationsConfig.ById[m] then
				table.insert(mutList, m)
			end
		end
	elseif type(result.mutation) == "string" and MutationsConfig.ById[result.mutation] then
		table.insert(mutList, result.mutation)
	end

	stopViewportSpin()

	local rarity = tostring(result.rarity or "Common")
	local isHighRarity = RarityConfig.RareOrBetter[rarity] == true
	local isPrismaticRodCatch = (result.rodId == "PrismaticIndexRod") and isHighRarity
	local isAquaRodCatch = (result.rodId == "AquaRod") and isHighRarity
	local isPoseidonRodCatch = (result.rodId == "PoseidonRod") and isHighRarity

	if prismaticPill then
		prismaticPill.Visible = isPrismaticRodCatch
	end
	local aquaPill = popupFrame and popupFrame:FindFirstChild("AquaRodBadge")
	if aquaPill and aquaPill:IsA("GuiObject") then
		aquaPill.Visible = isAquaRodCatch
	end
	local poseidonPill = popupFrame and popupFrame:FindFirstChild("PoseidonRodBadge")
	if poseidonPill and poseidonPill:IsA("GuiObject") then
		poseidonPill.Visible = isPoseidonRodCatch
	end

	if result.isFirstCatch then
		bannerLabel.Text = "FIRST CATCH!"
		bannerLabel.TextColor3 = Palette.Colors.Highlight
	elseif rarity == "Mythic" then
		bannerLabel.Text = "🔱 MYTHIC CATCH! 🔱"
		bannerLabel.TextColor3 = Color3.fromRGB(198, 132, 255)
	elseif rarity == "Legendary" then
		bannerLabel.Text = "★ LEGENDARY CATCH! ★"
		bannerLabel.TextColor3 = tier.color
	elseif rarity == "Epic" then
		bannerLabel.Text = "✦ EPIC CATCH! ✦"
		bannerLabel.TextColor3 = tier.color
	elseif rarity == "Rare" then
		bannerLabel.Text = "★ RARE CATCH! ★"
		bannerLabel.TextColor3 = tier.color
	elseif result.isNewIndex then
		bannerLabel.Text = "NEW FISH DISCOVERED!"
		bannerLabel.TextColor3 = Palette.Colors.Success
	else
		bannerLabel.Text = "NICE CATCH!"
		bannerLabel.TextColor3 = Palette.Colors.HeaderSky
	end

	-- Giant catches (Colossal / Titanic / Unbelievable) get their own banner and a bigger celebration
	local giant = if result.source == "Rod" then SizeTiers.classify(tostring(result.fishId), tonumber(result.weight)) else nil
	local giantRatio = if giant then SizeTiers.ratio(tostring(result.fishId), tonumber(result.weight)) else nil
	if giant then
		local icon = if giant.id == "Unbelievable" then "🌌" elseif giant.id == "Titanic" then "🐋" else "🐟"
		bannerLabel.Text = string.format("%s %s %s! %s", icon, string.upper(giant.displayName), string.upper(tostring(result.rarity)), icon)
		bannerLabel.TextColor3 = giant.color
	end

	if popupStroke then
		ChunkyUI.clearMutationGradient(popupStroke)
		if #mutList > 0 then
			popupStroke.Color = Color3.new(1, 1, 1)
			popupStroke.Thickness = 4.2
			ChunkyUI.applyMutationGradient(popupStroke, mutList, { rotation = 22, speed = 1.4 })
		else
			popupStroke.Color = if isHighRarity then tier.color else Palette.Colors.OutlineDark
			popupStroke.Thickness = if rarity == "Mythic" then 4.5 elseif isHighRarity then 3.5 else 3
		end
	end

	if type(result.fishId) == "string" and fishViewport then
		local firstMut = if #mutList > 0 then mutList[1] else nil
		local _, centerPos, maxDim = ChunkyUI.setViewportFish(fishViewport, result.fishId, false, firstMut, 1.22)
		fishViewport.Visible = true
		if fishThumbFrame then
			ChunkyUI.tintCardAura(fishThumbFrame, tier.color, false, rarity)
		end
		-- Gently orbit 3D camera on Rare+/Mutated catches while ChunkyUI Aura VFX sparkles & shimmers behind!
		local vpCam = fishViewport.CurrentCamera
		local startT = os.clock()
		local shouldSpinCam = (isHighRarity or #mutList > 0) and centerPos ~= nil and maxDim ~= nil and vpCam ~= nil
		local radius = if maxDim then maxDim * 1.35 else 2.1
		local camY = if maxDim then maxDim * 0.30 else 0.42
		local spinSpeed = if rarity == "Mythic" then 1.55 elseif rarity == "Legendary" then 1.35 else 1.1
		if shouldSpinCam then
			spinConn = RunService.RenderStepped:Connect(function()
				if activeToken ~= myToken then
					stopViewportSpin()
					return
				end
				local dtSince = os.clock() - startT
				if vpCam and vpCam.Parent and centerPos then
					local angle = -math.rad(42) + dtSince * spinSpeed
					local camPos = centerPos + Vector3.new(math.sin(angle) * radius, camY, -math.cos(angle) * radius)
					vpCam.CFrame = CFrame.lookAt(camPos, centerPos)
				end
			end)
		end
	elseif fishViewport then
		fishViewport.Visible = false
	end

	nameLabel.Text = tostring(result.displayName)
	ChunkyUI.clearMutationGradient(nameLabel)
	if #mutList > 0 then
		nameLabel.TextColor3 = Color3.new(1, 1, 1)
		ChunkyUI.applyMutationGradient(nameLabel, mutList, { rotation = 10, speed = 1.35 })
	else
		nameLabel.TextColor3 = Palette.Colors.SailCream
	end
	rarityBadge.BackgroundColor3 = tier.color
	local oddsTag = if type(result.catchOdds) == "string" and result.catchOdds ~= "" and result.catchOdds ~= "—"
		then (" • " .. string.upper(result.catchOdds))
		else ""
	rarityText.Text = string.upper(tier.displayName) .. oddsTag
	rarityBadge.Size = UDim2.fromOffset(if oddsTag ~= "" then 200 else 120, 24)

	local oldGrad = rarityBadge:FindFirstChildOfClass("UIGradient")
	if oldGrad then
		oldGrad:Destroy()
	end
	if tier.rainbow then
		ChunkyUI.addRainbowGradient(rarityBadge)
	end

	if #mutList > 0 then
		local names = {}
		local product = 1
		for _, mId in ipairs(mutList) do
			local info = MutationsConfig.ById[mId]
			if info then
				table.insert(names, string.upper(info.displayName))
				product *= info.multiplier
			end
		end
		local totalMult = math.min(250, product)
		mutationLabel.Visible = true
		mutationLabel.Text = string.format("★ %s (x%d VALUE!) ★", table.concat(names, " + "), totalMult)
		mutationLabel.TextColor3 = Color3.new(1, 1, 1)
		ChunkyUI.applyMutationGradient(mutationLabel, mutList, { rotation = 6, speed = 1.55 })
	else
		ChunkyUI.clearMutationGradient(mutationLabel)
		mutationLabel.Visible = false
	end

	local finalVal = math.max(1, math.floor(tonumber(result.value) or 1))
	local weightStr = Format.weight(result.weight or 1)
	if giant and giantRatio then
		weightStr = string.format(if giantRatio >= 10 then "%s (×%d)" else "%s (×%.1f)", weightStr, if giantRatio >= 10 then math.floor(giantRatio + 0.5) else giantRatio)
	end
	if isHighRarity then
		statsLabel.Text = string.format("%s  •  Worth $0", weightStr)
		task.spawn(function()
			local steps = 16
			for s = 1, steps do
				if activeToken ~= myToken then
					return
				end
				local frac = 1 - (1 - s / steps) ^ 2
				local curVal = math.max(1, math.floor(finalVal * frac + 0.5))
				statsLabel.Text = string.format("%s  •  Worth %s", weightStr, Format.money(curVal))
				task.wait(0.028)
			end
			if activeToken == myToken then
				statsLabel.Text = string.format("%s  •  Worth %s", weightStr, Format.money(finalVal))
			end
		end)
	else
		statsLabel.Text = string.format("%s  •  Worth %s", weightStr, Format.money(finalVal))
	end

	local cam = workspace.CurrentCamera
	local vpH = if cam then cam.ViewportSize.Y else 720
	local isCompact = vpH <= 500
	local fitScale, safeCenterY = ChunkyUI.computeSafeFitScale(382, 294, {
		minScale = 0.52,
		maxScale = if isCompact then 0.74 else 0.94,
	})
	popupFrame.Position = UDim2.new(0.5, 0, 0, math.min(safeCenterY, math.floor(safeCenterY * 0.92 + 10)))
	popupFrame.Visible = true
	popupScale.Scale = fitScale * 0.25
	TweenService:Create(popupScale, TweenInfo.new(0.30, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = fitScale,
	}):Play()
	if rarityBadgeScale and isHighRarity then
		rarityBadgeScale.Scale = 0.4
		task.delay(0.14, function()
			if activeToken == myToken and rarityBadgeScale then
				TweenService:Create(rarityBadgeScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					Scale = 1.0,
				}):Play()
			end
		end)
	end

	local holdTime = (if rarity == "Mythic"
		then 3.4
		elseif rarity == "Legendary" then 2.9
		elseif result.isFirstCatch then 3.0
		elseif isHighRarity then 2.5
		else 2.2) + (if giant then 1.2 else 0)
	task.delay(holdTime, function()
		if activeToken ~= myToken then
			return
		end
		local hideTween = TweenService:Create(popupScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			Scale = 0.01,
		})
		hideTween:Play()
		hideTween.Completed:Connect(function()
			if activeToken == myToken then
				stopViewportSpin()
				popupFrame.Visible = false
			end
		end)
	end)
end

function CatchPopupController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "HarborCatchPopup"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 34
	gui.Parent = playerGui

	local pop = ChunkyUI.createWoodBrassPopup({
		name = "CatchPopup",
		size = UDim2.fromOffset(396, 320),
		position = UDim2.new(0.5, 0, 0.35, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		title = "NICE CATCH!",
		icon3D = "Fish",
		modal = false,
		parent = gui,
		zIndex = 10,
	})
	popupFrame = pop.frame
	popupFrame.Visible = false
	popupStroke = popupFrame:FindFirstChildOfClass("UIStroke")
	popupScale = pop.scale
	bannerLabel = pop.titleLabel

	local body = pop.body

	-- Tap-to-dismiss overlay on Catch Popup so mobile & PC players can dismiss immediately when rapid-fishing!
	local dismissCatchHit = Instance.new("TextButton")
	dismissCatchHit.Name = "TapDismissCatchBtn"
	dismissCatchHit.Size = UDim2.fromScale(1, 1)
	dismissCatchHit.BackgroundTransparency = 1
	dismissCatchHit.Text = ""
	dismissCatchHit.AutoButtonColor = false
	dismissCatchHit.ZIndex = 20
	dismissCatchHit.Parent = popupFrame
	dismissCatchHit.Activated:Connect(function()
		activeToken += 1
		stopViewportSpin()
		popupFrame.Visible = false
	end)

	-- Stepped-pixel Tier 4 Prismatic Rod prestige ribbon (0 UICorner!)
	local pPill = Instance.new("Frame")
	pPill.Name = "PrismaticRodBadge"
	pPill.Size = UDim2.fromOffset(180, 20)
	pPill.Position = UDim2.new(0.5, 0, 0, -10)
	pPill.AnchorPoint = Vector2.new(0.5, 0.5)
	pPill.BackgroundColor3 = Color3.fromRGB(112, 240, 255)
	pPill.BorderSizePixel = 0
	pPill.ZIndex = 19
	pPill.Visible = false
	pPill.Parent = popupFrame
	ChunkyUI.applyPixelChrome(pPill, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(112, 240, 255),
		borderColor = Palette.Colors.OutlineDark,
	})
	ChunkyUI.addRainbowGradient(pPill)

	ChunkyUI.createLabel({
		name = "Label",
		text = "★ PRISMATIC ROD CATCH",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 11,
		font = Palette.Fonts.Banner,
		parent = pPill,
		zIndex = 20,
		stroke = true,
	})
	prismaticPill = pPill

	-- Dedicated Trading Island Secret Aqua Tide Rod Catch prestige ribbon (emerald-aqua + gold!)
	local aqPill = Instance.new("Frame")
	aqPill.Name = "AquaRodBadge"
	aqPill.Size = UDim2.fromOffset(186, 20)
	aqPill.Position = UDim2.new(0.5, 0, 0, -10)
	aqPill.AnchorPoint = Vector2.new(0.5, 0.5)
	aqPill.BackgroundColor3 = Color3.fromRGB(14, 108, 104)
	aqPill.BorderSizePixel = 0
	aqPill.ZIndex = 19
	aqPill.Visible = false
	aqPill.Parent = popupFrame
	ChunkyUI.applyPixelChrome(aqPill, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(14, 108, 104),
		borderColor = Color3.fromRGB(48, 246, 220),
	})
	ChunkyUI.createLabel({
		name = "Label",
		text = "🌊 AQUA TIDE CATCH",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(224, 255, 250),
		textSize = 11,
		font = Palette.Fonts.Banner,
		parent = aqPill,
		zIndex = 20,
		stroke = true,
	})

	-- Dedicated Tier 7 Poseidon's Trident Catch prestige ribbon (oceanic cyan + royal gold!)
	local posPill = Instance.new("Frame")
	posPill.Name = "PoseidonRodBadge"
	posPill.Size = UDim2.fromOffset(196, 20)
	posPill.Position = UDim2.new(0.5, 0, 0, -10)
	posPill.AnchorPoint = Vector2.new(0.5, 0.5)
	posPill.BackgroundColor3 = Color3.fromRGB(16, 118, 168)
	posPill.BorderSizePixel = 0
	posPill.ZIndex = 19
	posPill.Visible = false
	posPill.Parent = popupFrame
	ChunkyUI.applyPixelChrome(posPill, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(16, 118, 168),
		borderColor = Color3.fromRGB(244, 198, 68),
	})
	ChunkyUI.createLabel({
		name = "Label",
		text = "🔱 POSEIDON'S TRIDENT CATCH",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(230, 254, 255),
		textSize = 11,
		font = Palette.Fonts.Banner,
		parent = posPill,
		zIndex = 20,
		stroke = true,
	})

	-- Recessed Dark-Navy Stepped-Pixel 3D Fish Preview Frame + Layered Aura VFX!
	local vpFrame = Instance.new("Frame")
	vpFrame.Name = "FishThumbFrame"
	vpFrame.Size = UDim2.fromOffset(162, 106)
	vpFrame.Position = UDim2.new(0.5, 0, 0, 4)
	vpFrame.AnchorPoint = Vector2.new(0.5, 0)
	vpFrame.BackgroundColor3 = Palette.HarborModal.CardDark
	vpFrame.BorderSizePixel = 0
	vpFrame.ClipsDescendants = true
	vpFrame.ZIndex = 11
	vpFrame.Parent = body
	ChunkyUI.applyPixelChrome(vpFrame, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.HarborModal.CardDark,
		borderColor = Palette.HarborModal.BrassGold,
		borderTransparency = 0.2,
	})
	fishThumbFrame = vpFrame
	ChunkyUI.addCardAura(vpFrame, Palette.Colors.HeaderSky, {
		sunburst = true,
		rarity = "Rare",
		zIndex = 11,
	})

	fishViewport = Instance.new("ViewportFrame")
	fishViewport.Name = "CatchFishViewport"
	fishViewport.Size = UDim2.fromScale(0.98, 0.98)
	fishViewport.Position = UDim2.fromScale(0.5, 0.5)
	fishViewport.AnchorPoint = Vector2.new(0.5, 0.5)
	fishViewport.BackgroundTransparency = 1
	fishViewport.ZIndex = 13
	fishViewport.Parent = vpFrame

	-- Crisp WHITE outlined Fish Name
	nameLabel = ChunkyUI.createLabel({
		name = "FishName",
		text = "Sunny Minnow",
		size = UDim2.new(1, -12, 0, 30),
		position = UDim2.new(0, 6, 0, 114),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 23,
		parent = body,
		zIndex = 12,
		stroke = true,
	})

	rarityBadge = Instance.new("Frame")
	rarityBadge.Name = "RarityBadge"
	rarityBadge.Size = UDim2.fromOffset(176, 26)
	rarityBadge.Position = UDim2.new(0.5, 0, 0, 148)
	rarityBadge.AnchorPoint = Vector2.new(0.5, 0)
	rarityBadge.BackgroundColor3 = Palette.Colors.Water
	rarityBadge.BorderSizePixel = 0
	rarityBadge.ZIndex = 12
	rarityBadge.Parent = body
	ChunkyUI.applyPixelChrome(rarityBadge, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.Colors.Water,
		borderColor = Palette.Colors.OutlineDark,
		topInnerHighlight = true,
	})
	local rbs = Instance.new("UIScale")
	rbs.Scale = 1
	rbs.Parent = rarityBadge
	rarityBadgeScale = rbs

	rarityText = ChunkyUI.createLabel({
		name = "RarityText",
		text = "COMMON",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 14,
		parent = rarityBadge,
		zIndex = 13,
		stroke = true,
	})

	mutationLabel = ChunkyUI.createLabel({
		name = "Mutation",
		text = "",
		size = UDim2.new(1, -12, 0, 22),
		position = UDim2.new(0, 6, 0, 178),
		textColor = Palette.Colors.Highlight,
		textSize = 14,
		parent = body,
		zIndex = 12,
		stroke = true,
	})

	statsLabel = ChunkyUI.createLabel({
		name = "Stats",
		text = "1.2 kg • Worth $15",
		size = UDim2.new(1, -12, 0, 24),
		position = UDim2.new(0, 6, 0, 204),
		textColor = Color3.fromRGB(216, 244, 228),
		textSize = 16,
		parent = body,
		zIndex = 12,
		stroke = true,
	})

	-- Subtle "Tap card to close" cue + click/tap fast-dismiss!
	ChunkyUI.createLabel({
		name = "DismissHint",
		text = "Tap card or cast to close",
		size = UDim2.new(1, -12, 0, 16),
		position = UDim2.new(0, 6, 1, -18),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 11,
		parent = body,
		zIndex = 12,
	})

	local tapDismiss = Instance.new("TextButton")
	tapDismiss.Name = "TapDismiss"
	tapDismiss.Size = UDim2.fromScale(1, 1)
	tapDismiss.BackgroundTransparency = 1
	tapDismiss.Text = ""
	tapDismiss.ZIndex = 20
	tapDismiss.Parent = popupFrame
	tapDismiss.Activated:Connect(function()
		CatchPopupController.hide()
	end)
end

return CatchPopupController
