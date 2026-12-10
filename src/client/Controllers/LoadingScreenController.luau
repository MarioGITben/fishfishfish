--!strict

-- Skippable Clean Dark Voxel Harbor Loading Screen (DisplayOrder = 100, IgnoreGuiInset = true):
-- • Mounts immediately on join so world, textures, 3D Fish/Rod models & server plot state are fully ready
-- • Includes a prominent SKIP button (plus [Space]/[Enter] on PC) that dismisses cleanly anytime
-- • If skipped early, remaining 3D template warmup finishes silently at low priority in the background!

local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local FishConfig = require(Shared.Config.Fish)
local RodsConfig = require(Shared.Config.Rods)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local EffectsController = require(script.Parent.EffectsController)

local LoadingScreenController = {}

local TIPS = {
	"💡 Toggle Player Auto-Fish [Z] on any rod to catch all tiers — including Legendary & Mythic!",
	"💡 Stay on the Atlantean decks in Poseidon's Zone — falling into the water summons a deadly whirlpool!",
	"💡 Visit your plot's Harbor Quartermaster for bigger Bags and Timed Auto-Collect Cash Passes!",
	"💡 Hunt wild Shiny, Golden, Giant, Rainbow & Glitched mutations straight from the sea!",
	"💡 Sail into the Deep Ocean past 1,350m to discover drifting 3× Legendary Hotspots!",
}

local LOADING_BG_IMAGE = "rbxassetid://130602360642180"

local screenGui: ScreenGui? = nil
local backdrop: Frame? = nil
local bgImage: ImageLabel? = nil
local bgImageScale: UIScale? = nil
local bgScrim: Frame? = nil
local card: Frame? = nil
local cardScale: UIScale? = nil
local emblemBox: Frame? = nil
local stageLabel: TextLabel? = nil
local pctLabel: TextLabel? = nil
local progressFill: Frame? = nil
local tipLabel: TextLabel? = nil
local skipBtn: TextButton? = nil

local dismissed = false
local animConn: RBXScriptConnection? = nil
local keyConn: RBXScriptConnection? = nil
local currentFrac = 0

local function setProgress(frac: number, text: string)
	currentFrac = math.clamp(math.max(currentFrac, frac), 0, 1)
	if dismissed then
		return
	end
	if stageLabel then
		stageLabel.Text = text
	end
	if pctLabel then
		pctLabel.Text = string.format("%d%%", math.floor(currentFrac * 100 + 0.5))
	end
	if progressFill then
		TweenService:Create(progressFill, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(math.max(0.02, currentFrac), 1),
		}):Play()
	end
end

function LoadingScreenController.isVisible(): boolean
	return (not dismissed) and screenGui ~= nil and screenGui.Parent ~= nil
end

function LoadingScreenController.dismiss()
	if dismissed then
		return
	end
	dismissed = true
	if animConn then
		animConn:Disconnect()
		animConn = nil
	end
	if keyConn then
		keyConn:Disconnect()
		keyConn = nil
	end

	local gui = screenGui
	local bg = backdrop
	local panel = card
	local sc = cardScale
	if not gui or not bg then
		return
	end

	if skipBtn then
		skipBtn.Active = false
		skipBtn.Visible = false
	end
	if sc then
		TweenService:Create(sc, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Scale = 0.92,
		}):Play()
	end
	TweenService:Create(bg, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
	if bgImage then
		TweenService:Create(bgImage, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			ImageTransparency = 1,
		}):Play()
	end
	if bgScrim then
		TweenService:Create(bgScrim, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		}):Play()
	end
	if panel then
		for _, desc in ipairs(panel:GetDescendants()) do
			if desc:IsA("TextLabel") or desc:IsA("TextButton") then
				TweenService:Create(desc, TweenInfo.new(0.22), { TextTransparency = 1 }):Play()
			elseif desc:IsA("Frame") then
				TweenService:Create(desc, TweenInfo.new(0.22), { BackgroundTransparency = 1 }):Play()
			elseif desc:IsA("UIStroke") then
				TweenService:Create(desc, TweenInfo.new(0.22), { Transparency = 1 }):Play()
			end
		end
		TweenService:Create(panel, TweenInfo.new(0.24), { BackgroundTransparency = 1 }):Play()
	end
	task.delay(0.30, function()
		if gui.Parent then
			gui:Destroy()
		end
		if screenGui == gui then
			screenGui = nil
		end
	end)
end

function LoadingScreenController.show()
	if screenGui and screenGui.Parent then
		return
	end
	dismissed = false
	currentFrac = 0

	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "HarborLoadingScreenGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 100
	gui.Parent = playerGui
	screenGui = gui

	local bg = Instance.new("Frame")
	bg.Name = "LoadingBackdrop"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(10, 18, 32)
	bg.BorderSizePixel = 0
	bg.Active = true
	bg.ZIndex = 100
	bg.Parent = gui
	backdrop = bg

	-- Full-bleed Harbor Key Art Background Image (warm coastal sunset stall artwork + gentle Ken Burns zoom!)
	local art = Instance.new("ImageLabel")
	art.Name = "LoadingBgImage"
	art.Size = UDim2.fromScale(1, 1)
	art.Position = UDim2.fromScale(0.5, 0.5)
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.BackgroundTransparency = 1
	art.Image = LOADING_BG_IMAGE
	art.ScaleType = Enum.ScaleType.Crop
	art.ZIndex = 100
	art.Parent = bg
	bgImage = art

	local artScale = Instance.new("UIScale")
	artScale.Scale = 1.0
	artScale.Parent = art
	bgImageScale = artScale

	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ art })
		end)
	end)

	-- Soft bottom-weighted cinematic vignette scrim so the center sunset artwork & character shine clearly!
	local scrim = Instance.new("Frame")
	scrim.Name = "LoadingBgScrim"
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.BackgroundColor3 = Color3.fromRGB(8, 16, 30)
	scrim.BackgroundTransparency = 0.0
	scrim.BorderSizePixel = 0
	scrim.ZIndex = 101
	scrim.Parent = bg
	bgScrim = scrim

	local bgGrad = Instance.new("UIGradient")
	bgGrad.Rotation = 90
	bgGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.82),
		NumberSequenceKeypoint.new(0.45, 0.72),
		NumberSequenceKeypoint.new(0.75, 0.34),
		NumberSequenceKeypoint.new(1.0, 0.14),
	})
	bgGrad.Parent = scrim

	-- Sleek Wood-and-Brass Lower-Third Loading Bar Card (leaves center sunset key art 100% unobstructed!)
	local M = Palette.HarborModal
	local c = Instance.new("Frame")
	c.Name = "LoadingCard"
	c.Size = UDim2.fromOffset(564, 186)
	c.Position = UDim2.new(0.5, 0, 1, -22)
	c.AnchorPoint = Vector2.new(0.5, 1)
	c.BackgroundColor3 = M.FrameBg
	c.BackgroundTransparency = 0.08
	c.BorderSizePixel = 0
	c.ZIndex = 102
	c.Parent = bg
	card = c
	ChunkyUI.applyPixelChrome(c, {
		steps = 2,
		pixelSize = Palette.UI.PixelStepLarge,
		bgColor = M.FrameBg,
		borderColor = M.BrassGold,
		topInnerHighlight = true,
	})
	ChunkyUI.addBrassCornerBrackets(c, 110)

	local sc = Instance.new("UIScale")
	sc.Scale = 1
	sc.Parent = c
	cardScale = sc

	local function updateCardScale()
		local cam = workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local s = math.min(vp.X / 600, vp.Y / 390)
		sc.Scale = math.clamp(s, 0.74, 1.05)
	end
	updateCardScale()

	-- Wood-plank top header bar
	local woodHeader = Instance.new("Frame")
	woodHeader.Name = "WoodHeader"
	woodHeader.Size = UDim2.new(1, -6, 0, 44)
	woodHeader.Position = UDim2.fromOffset(3, 3)
	woodHeader.BackgroundColor3 = M.WoodMid
	woodHeader.BorderSizePixel = 0
	woodHeader.ZIndex = 103
	woodHeader.Parent = c
	ChunkyUI.applyPixelChrome(woodHeader, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.WoodMid,
		borderColor = M.BrassDark,
		borderTransparency = 0.2,
	})

	local anchorWell = Instance.new("Frame")
	anchorWell.Name = "AnchorWell"
	anchorWell.Size = UDim2.fromOffset(34, 34)
	anchorWell.Position = UDim2.new(0, 8, 0.5, 0)
	anchorWell.AnchorPoint = Vector2.new(0, 0.5)
	anchorWell.BackgroundColor3 = M.CardDark
	anchorWell.BorderSizePixel = 0
	anchorWell.ZIndex = 104
	anchorWell.Parent = woodHeader
	ChunkyUI.applyPixelChrome(anchorWell, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassGold,
		borderTransparency = 0.15,
	})
	ChunkyUI.attachHudIcon3D(anchorWell, "ZoneMessinaAnchor", UDim2.fromOffset(30, 30), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 105)
	emblemBox = anchorWell

	ChunkyUI.createLabel({
		name = "GameTitle",
		text = "RUN A HARBOR",
		size = UDim2.fromOffset(178, 30),
		position = UDim2.new(0, 50, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		textColor = Color3.fromRGB(255, 246, 214),
		textSize = 18,
		font = Palette.Fonts.Banner,
		xAlign = Enum.TextXAlignment.Left,
		parent = woodHeader,
		zIndex = 106,
		stroke = true,
	})

	local edBadge = Instance.new("Frame")
	edBadge.Name = "EditionBadge"
	edBadge.Size = UDim2.fromOffset(118, 22)
	edBadge.Position = UDim2.new(0, 228, 0.5, 0)
	edBadge.AnchorPoint = Vector2.new(0, 0.5)
	edBadge.BackgroundColor3 = Color3.fromRGB(48, 34, 18)
	edBadge.BorderSizePixel = 0
	edBadge.ZIndex = 105
	edBadge.Parent = woodHeader
	ChunkyUI.applyPixelChrome(edBadge, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(48, 34, 18),
		borderColor = M.BrassGold,
		borderTransparency = 0.2,
	})
	ChunkyUI.createLabel({
		name = "BadgeTxt",
		text = "HARBOR EDITION",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 224, 128),
		textSize = 10,
		font = Palette.Fonts.Title,
		parent = edBadge,
		zIndex = 106,
	})

	-- Prominent stepped-pixel SKIP button
	local skipText = if InputMode.isPC() then "SKIP  [SPACE]" else "TAP TO SKIP"
	local skipBtnInst = Instance.new("TextButton")
	skipBtnInst.Name = "SkipLoadingBtn"
	skipBtnInst.Size = UDim2.fromOffset(136, 30)
	skipBtnInst.Position = UDim2.new(1, -10, 0.5, 0)
	skipBtnInst.AnchorPoint = Vector2.new(1, 0.5)
	skipBtnInst.BackgroundColor3 = Color3.fromRGB(42, 122, 198)
	skipBtnInst.BorderSizePixel = 0
	skipBtnInst.AutoButtonColor = false
	skipBtnInst.Text = ""
	skipBtnInst.ZIndex = 107
	skipBtnInst.Parent = woodHeader
	ChunkyUI.applyPixelChrome(skipBtnInst, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(42, 122, 198),
		borderColor = M.ActiveTabBorder,
		borderTransparency = 0.15,
		topInnerHighlight = true,
	})
	ChunkyUI.createLabel({
		name = "SkipLbl",
		text = skipText,
		size = UDim2.fromScale(1, 1),
		textColor = Color3.new(1, 1, 1),
		textSize = 12,
		font = Palette.Fonts.Title,
		parent = skipBtnInst,
		zIndex = 108,
		stroke = true,
	})
	skipBtnInst.Activated:Connect(function()
		EffectsController.playSound("UiClick")
		LoadingScreenController.dismiss()
	end)
	skipBtn = skipBtnInst

	stageLabel = ChunkyUI.createLabel({
		name = "StageText",
		text = "Loading Harbor World & Assets...",
		size = UDim2.new(1, -104, 0, 20),
		position = UDim2.new(0, 18, 0, 54),
		textColor = Color3.fromRGB(162, 224, 255),
		textSize = 12,
		font = Palette.Fonts.Heading,
		xAlign = Enum.TextXAlignment.Left,
		parent = c,
		zIndex = 106,
		stroke = true,
	})

	pctLabel = ChunkyUI.createLabel({
		name = "PercentText",
		text = "0%",
		size = UDim2.fromOffset(64, 20),
		position = UDim2.new(1, -18, 0, 54),
		anchorPoint = Vector2.new(1, 0),
		textColor = M.BrassGold,
		textSize = 13,
		font = Palette.Fonts.Banner,
		xAlign = Enum.TextXAlignment.Right,
		parent = c,
		zIndex = 106,
		stroke = true,
	})

	-- Segmented 20-block Ocean-to-Gold pixel progress bar
	local track = Instance.new("Frame")
	track.Name = "ProgressTrack"
	track.Size = UDim2.new(1, -36, 0, 24)
	track.Position = UDim2.new(0, 18, 0, 78)
	track.BackgroundColor3 = M.CardDark
	track.BorderSizePixel = 0
	track.ClipsDescendants = true
	track.ZIndex = 105
	track.Parent = c
	ChunkyUI.applyPixelChrome(track, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.CardBorder,
	})

	local fill = Instance.new("Frame")
	fill.Name = "ProgressFill"
	fill.Size = UDim2.fromScale(0.02, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	fill.BorderSizePixel = 0
	fill.ZIndex = 106
	fill.Parent = track
	progressFill = fill

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(48, 178, 228)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(82, 228, 168)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 62)),
	})
	grad.Parent = fill
	ChunkyUI.addPixelProgressSegments(track, 20, 108)

	-- Brass-framed Rotating Harbor Tip strip along the bottom edge
	local tipBox = Instance.new("Frame")
	tipBox.Name = "TipBox"
	tipBox.Size = UDim2.new(1, -36, 0, 56)
	tipBox.Position = UDim2.new(0, 18, 0, 112)
	tipBox.BackgroundColor3 = M.CardDark
	tipBox.BorderSizePixel = 0
	tipBox.ZIndex = 105
	tipBox.Parent = c
	ChunkyUI.applyPixelChrome(tipBox, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassGold,
		borderTransparency = 0.25,
	})

	tipLabel = ChunkyUI.createLabel({
		name = "TipText",
		text = TIPS[1],
		size = UDim2.new(1, -16, 1, -6),
		position = UDim2.new(0, 8, 0, 3),
		textColor = Palette.Colors.SailCream,
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = tipBox,
		zIndex = 106,
		stroke = true,
	})
	tipLabel.TextWrapped = true

	-- Gentle Ken Burns background zoom, anchor bob & rotating tips while loading
	local t0 = os.clock()
	local tipIdx = 1
	local lastTipAt = t0
	animConn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local elapsed = now - t0
		if bgImageScale then
			bgImageScale.Scale = 1.0 + math.min(0.075, elapsed * 0.008)
		end
		if emblemBox then
			emblemBox.Rotation = math.sin(elapsed * 2.6) * 8
		end
		if tipLabel and (now - lastTipAt) >= 3.2 then
			lastTipAt = now
			tipIdx = (tipIdx % #TIPS) + 1
			tipLabel.Text = TIPS[tipIdx]
		end
	end)

	keyConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if dismissed or gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return then
			LoadingScreenController.dismiss()
		end
	end)
end

-- Runs the 4-stage real world/asset/model/state readiness pipeline asynchronously.
-- If the player clicks SKIP early, remaining 3D template caches finish warming silently in the background!
function LoadingScreenController.beginPreload()
	task.spawn(function()
		-- STAGE 1 (0% -> 22%): Wait for core Workspace folders & local Character
		setProgress(0.08, "Connecting to Harbor World...")
		local worldTargets = { "HarborWorld", "Plots", "CoralBayIsland", "MythicZoneIsland" }
		for i, folderName in ipairs(worldTargets) do
			workspace:WaitForChild(folderName, 2.5)
			setProgress(0.08 + (i / #worldTargets) * 0.14, "Loading " .. folderName .. "...")
		end
		local lp = Players.LocalPlayer
		if not lp.Character then
			local waitStart = os.clock()
			while not lp.Character and (os.clock() - waitStart) < 3.0 do
				task.wait(0.08)
			end
		end

		-- STAGE 2 (22% -> 50%): Preload Skybox, Water textures, ReplicatedStorage Assets & Unique SFX Audio IDs
		setProgress(0.26, "Preloading Ocean Sky, Textures & Audio...")
		local preloadTargets: { any } = {}
		local sky = Lighting:FindFirstChild("HarborSky")
		if sky then
			table.insert(preloadTargets, sky)
		end
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		if assets then
			for _, ch in ipairs(assets:GetChildren()) do
				table.insert(preloadTargets, ch)
			end
		end
		local hw = workspace:FindFirstChild("HarborWorld")
		if hw then
			local shop = hw:FindFirstChild("ShopStall")
			if shop then table.insert(preloadTargets, shop) end
		end
		-- Preload every unique SFX asset ID via Sound instances so ContentProvider decodes them as Audio (zero asset-type warnings!)
		local preloadAudioFolder = Instance.new("Folder")
		preloadAudioFolder.Name = "_LoadingAudioPreload"
		preloadAudioFolder.Parent = SoundService
		local seenAudioIds: { [string]: boolean } = {}
		for key, def in pairs(EffectsController.getSfxRegistry()) do
			if type(def.id) == "string" and def.id ~= "" and not seenAudioIds[def.id] then
				seenAudioIds[def.id] = true
				local snd = Instance.new("Sound")
				snd.Name = "Preload_" .. key
				snd.SoundId = def.id
				snd.Volume = 0
				snd.Parent = preloadAudioFolder
				table.insert(preloadTargets, snd)
			end
		end
		if #preloadTargets > 0 then
			local donePreload = false
			task.spawn(function()
				pcall(function()
					ContentProvider:PreloadAsync(preloadTargets)
				end)
				donePreload = true
				if preloadAudioFolder.Parent then
					preloadAudioFolder:Destroy()
				end
			end)
			local preStart = os.clock()
			while not donePreload and (os.clock() - preStart) < 3.5 do
				local pFrac = math.clamp((os.clock() - preStart) / 3.5, 0, 1)
				setProgress(0.26 + pFrac * 0.24, "Preloading Harbor Textures & Audio...")
				task.wait(0.10)
			end
			if donePreload and preloadAudioFolder.Parent then
				preloadAudioFolder:Destroy()
			end
		else
			preloadAudioFolder:Destroy()
		end
		setProgress(0.50, "Warming 3D Fish & Rod Models...")

		-- STAGE 3 (50% -> 86%): Warm all 27 3D MagicaVoxel Fish templates + 6 Rod models
		local totalFish = #FishConfig.List
		for i, fish in ipairs(FishConfig.List) do
			pcall(function()
				local m = BrickFishBuilder.build(fish.id)
				m:Destroy()
			end)
			if not dismissed then
				setProgress(0.50 + (i / math.max(1, totalFish)) * 0.28, string.format("Warming 3D Fish Models (%d / %d)...", i, totalFish))
				if i % 3 == 0 then
					task.wait()
				end
			else
				-- Player skipped: finish warming silently at gentle background pace!
				task.wait(0.05)
			end
		end

		for i, rod in ipairs(RodsConfig.List) do
			pcall(function()
				local r = RodModelBuilder.buildShowcaseModel(rod.id, 1, false)
				r:Destroy()
			end)
			if not dismissed then
				setProgress(0.78 + (i / math.max(1, #RodsConfig.List)) * 0.08, string.format("Preparing 3D Fishing Rods (%d / %d)...", i, #RodsConfig.List))
				task.wait()
			else
				task.wait(0.04)
			end
		end

		-- STAGE 4 (86% -> 100%): Wait for initial Server StateSync & Harbor Plot assignment
		if not dismissed then
			setProgress(0.90, "Syncing Your Harbor Plot & Stall...")
			local syncStart = os.clock()
			while not dismissed and (os.clock() - syncStart) < 5.0 do
				local st = State.get()
				if type(st) == "table" and st.money ~= nil and State.getPlotId() > 0 then
					break
				end
				task.wait(0.10)
			end
			setProgress(1.0, "⚓ Harbor Ready! Tight lines!")
			task.wait(0.28)
			LoadingScreenController.dismiss()
		end
	end)
end

return LoadingScreenController
