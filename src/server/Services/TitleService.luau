--!strict

-- Prestige Overhead Player Titles (6 Exclusive Prestige Titles):
-- • Pure floating text with ZERO background box — bold outlined gradient letters + subtle halo glow!
-- • Custom per-title stylized 3D particle & curving energy-ribbon VFX anchored around the floating title.
-- • Server-authoritative unlock detection, auto-equip on first prestige unlock, and Equip/Unequip handling.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local TitlesConfig = require(Shared.Config.Titles)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)

local TitleService = {}

local knownUnlocked: { [Player]: { [string]: boolean } } = {}

local TITLE_OFFSET_Y = 2.75
local TITLE_TAG = "HarborTitleBillboard"
local SPARKLE_TEX = "rbxasset://textures/particles/sparkles_main.dds"

local function resolveActiveTitle(data: DataService.PlayerData): TitlesConfig.TitleDef?
	local id = data.equippedTitle
	if type(id) == "string" and id ~= "" then
		local migrated = TitlesConfig.LegacyMigrations[id]
		if migrated then
			id = migrated
			data.equippedTitle = migrated
		end
		if TitlesConfig.ById[id] and TitlesConfig.isUnlocked(id, data) then
			return TitlesConfig.ById[id]
		end
	end
	data.equippedTitle = nil
	return nil
end

local function clearTitleInstances(head: BasePart)
	for _, name in ipairs({ "HarborPlayerTitle", "HarborTitleVfx", "HarborTitleVfxL", "HarborTitleVfxR" }) do
		local old = head:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
end

local function attachTitleVfx(head: BasePart, def: TitlesConfig.TitleDef)
	local centerAtt = Instance.new("Attachment")
	centerAtt.Name = "HarborTitleVfx"
	centerAtt.Position = Vector3.new(0, TITLE_OFFSET_Y, 0)
	centerAtt.Parent = head

	local leftAtt = Instance.new("Attachment")
	leftAtt.Name = "HarborTitleVfxL"
	leftAtt.Position = Vector3.new(-1.65, TITLE_OFFSET_Y, 0)
	leftAtt.Parent = head

	local rightAtt = Instance.new("Attachment")
	rightAtt.Name = "HarborTitleVfxR"
	rightAtt.Position = Vector3.new(1.65, TITLE_OFFSET_Y, 0)
	rightAtt.Parent = head

	local style = def.vfxStyle
	local gradSeq = TitlesConfig.buildColorSequence(def)

	-- 1. Soft Luminous Aura Wisps drifting gently behind the floating title
	local wisps = Instance.new("ParticleEmitter")
	wisps.Name = "TitleAuraWisps"
	wisps.Color = gradSeq
	wisps.LightEmission = 1
	wisps.LightInfluence = 0
	wisps.LockedToPart = true
	wisps.SpreadAngle = Vector2.new(180, 35)
	wisps.Drag = 3.5
	wisps.RotSpeed = NumberRange.new(-40, 40)
	wisps.Rotation = NumberRange.new(0, 360)

	if style == "Abyssal" then
		wisps.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.20),
			NumberSequenceKeypoint.new(0.45, 0.56),
			NumberSequenceKeypoint.new(1, 0),
		})
		wisps.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.52),
			NumberSequenceKeypoint.new(1, 1),
		})
		wisps.Lifetime = NumberRange.new(0.9, 1.5)
		wisps.Rate = 7
		wisps.Speed = NumberRange.new(0.35, 0.85)
		wisps.Acceleration = Vector3.new(0, 0.45, 0)
	elseif style == "Ocean" then
		wisps.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(0.5, 0.48),
			NumberSequenceKeypoint.new(1, 0),
		})
		wisps.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.28, 0.58),
			NumberSequenceKeypoint.new(1, 1),
		})
		wisps.Lifetime = NumberRange.new(0.8, 1.3)
		wisps.Rate = 7
		wisps.Speed = NumberRange.new(0.4, 1.0)
		wisps.Acceleration = Vector3.new(0, 0.65, 0)
	else
		wisps.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.16),
			NumberSequenceKeypoint.new(0.45, 0.42),
			NumberSequenceKeypoint.new(1, 0),
		})
		wisps.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.60),
			NumberSequenceKeypoint.new(1, 1),
		})
		wisps.Lifetime = NumberRange.new(0.75, 1.25)
		wisps.Rate = 6
		wisps.Speed = NumberRange.new(0.35, 0.9)
		wisps.Acceleration = Vector3.new(0, 0.55, 0)
	end
	wisps.Parent = centerAtt

	-- 2. Crisp Stylized Sparkles / Star Glints / Rising Crown Embers (unique per title!)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "TitleSparkles"
	sparks.Texture = SPARKLE_TEX
	sparks.Color = if style == "Prism" or style == "Mythic"
		then gradSeq
		else ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.45, def.particlePrimary),
			ColorSequenceKeypoint.new(1, def.particleSecondary),
		})
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.LockedToPart = true
	sparks.Rotation = NumberRange.new(0, 360)
	sparks.RotSpeed = NumberRange.new(-110, 110)

	if style == "Sovereign" then
		-- Rising golden crown embers & sunlit bursts
		sparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14),
			NumberSequenceKeypoint.new(0.35, 0.34),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparks.Squash = NumberSequence.new(0.35)
		sparks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.7, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		sparks.Lifetime = NumberRange.new(0.65, 1.15)
		sparks.Rate = 11
		sparks.Speed = NumberRange.new(0.6, 1.45)
		sparks.Drag = 2.0
		sparks.Acceleration = Vector3.new(0, 1.85, 0)
		sparks.SpreadAngle = Vector2.new(140, 45)
	elseif style == "Prism" then
		-- Iridescent diamond glints shimmering across the full width
		sparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.3, 0.38),
			NumberSequenceKeypoint.new(0.7, 0.24),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.10),
			NumberSequenceKeypoint.new(0.65, 0.28),
			NumberSequenceKeypoint.new(1, 1),
		})
		sparks.Lifetime = NumberRange.new(0.7, 1.25)
		sparks.Rate = 14
		sparks.Speed = NumberRange.new(0.75, 1.65)
		sparks.Drag = 2.6
		sparks.Acceleration = Vector3.new(0, 0.85, 0)
		sparks.SpreadAngle = Vector2.new(180, 60)
	elseif style == "Abyssal" then
		-- Bioluminescent cyan-violet cosmic stardust
		sparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.10),
			NumberSequenceKeypoint.new(0.35, 0.36),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.7, 0.30),
			NumberSequenceKeypoint.new(1, 1),
		})
		sparks.Lifetime = NumberRange.new(0.8, 1.4)
		sparks.Rate = 13
		sparks.Speed = NumberRange.new(0.65, 1.5)
		sparks.Drag = 2.8
		sparks.Acceleration = Vector3.new(0, 0.5, 0)
		sparks.SpreadAngle = Vector2.new(180, 75)
	elseif style == "Mythic" then
		-- Tri-color starburst flares
		sparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.3, 0.36),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.10),
			NumberSequenceKeypoint.new(0.65, 0.30),
			NumberSequenceKeypoint.new(1, 1),
		})
		sparks.Lifetime = NumberRange.new(0.65, 1.15)
		sparks.Rate = 12
		sparks.Speed = NumberRange.new(0.7, 1.55)
		sparks.Drag = 2.4
		sparks.Acceleration = Vector3.new(0, 1.1, 0)
		sparks.SpreadAngle = Vector2.new(165, 55)
	else
		-- Archivist / Ocean: crisp shimmering dust & crystal droplets
		sparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.10),
			NumberSequenceKeypoint.new(0.35, 0.30),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.16),
			NumberSequenceKeypoint.new(0.68, 0.38),
			NumberSequenceKeypoint.new(1, 1),
		})
		sparks.Lifetime = NumberRange.new(0.7, 1.2)
		sparks.Rate = 9
		sparks.Speed = NumberRange.new(0.55, 1.25)
		sparks.Drag = 2.6
		sparks.Acceleration = Vector3.new(0, if style == "Ocean" then -0.4 else 0.9, 0)
		sparks.SpreadAngle = Vector2.new(160, 50)
	end
	sparks.Parent = centerAtt

	-- 3. Flowing Shimmering Energy Ribbon behind the floating text (zero heavy box!)
	local ribbon = Instance.new("Beam")
	ribbon.Name = "TitleShimmerRibbon"
	ribbon.Attachment0 = leftAtt
	ribbon.Attachment1 = rightAtt
	ribbon.Texture = SPARKLE_TEX
	ribbon.TextureMode = Enum.TextureMode.Wrap
	ribbon.TextureLength = 2.2
	ribbon.TextureSpeed = if style == "Prism" then 2.4 elseif style == "Abyssal" then 1.9 else 1.5
	ribbon.Color = gradSeq
	ribbon.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.18, 0.42),
		NumberSequenceKeypoint.new(0.50, 0.26),
		NumberSequenceKeypoint.new(0.82, 0.42),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	ribbon.Width0 = if style == "Prism" or style == "Abyssal" or style == "Mythic" then 0.30 else 0.22
	ribbon.Width1 = ribbon.Width0
	ribbon.Segments = 16
	ribbon.CurveSize0 = if style == "Ocean" or style == "Abyssal" then 0.55 else 0.32
	ribbon.CurveSize1 = -ribbon.CurveSize0
	ribbon.LightEmission = 1
	ribbon.LightInfluence = 0
	ribbon.FaceCamera = true
	ribbon.Parent = centerAtt

	-- Counter-curving second prism/abyssal energy ribbon on top-tier Mythic titles!
	if style == "Prism" or style == "Abyssal" or style == "Mythic" then
		local ribbonB = ribbon:Clone()
		ribbonB.Name = "TitleShimmerRibbonB"
		ribbonB.TextureSpeed = -ribbon.TextureSpeed * 0.85
		ribbonB.CurveSize0 = -ribbon.CurveSize0 * 0.95
		ribbonB.CurveSize1 = -ribbon.CurveSize1 * 0.95
		ribbonB.Width0 = ribbon.Width0 * 0.72
		ribbonB.Width1 = ribbonB.Width0
		ribbonB.Parent = centerAtt
	end
end

function TitleService.applyOverheadTitle(player: Player, data: DataService.PlayerData?)
	local liveData = data or DataService.get(player)
	if not liveData then
		return
	end
	local def = resolveActiveTitle(liveData)
	player:SetAttribute("EquippedTitle", if def then def.id else "")

	local character = player.Character
	if not character then
		return
	end
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end

	clearTitleInstances(head)
	if not def then
		return
	end

	-- Pure floating text BillboardGui (NO background frame/box!)
	local bb = Instance.new("BillboardGui")
	bb.Name = "HarborPlayerTitle"
	bb.Adornee = head
	bb.AlwaysOnTop = false -- CRITICAL: world BillboardGuis must keep AlwaysOnTop = false for crisp occlusion & Studio rendering
	bb.MaxDistance = 64
	bb.StudsOffset = Vector3.new(0, TITLE_OFFSET_Y, 0)
	bb.Size = UDim2.fromOffset(310, 44)
	bb.LightInfluence = 0
	bb:SetAttribute("TitleId", def.id)
	bb:SetAttribute("VfxStyle", def.vfxStyle)
	bb:SetAttribute("BaseOffsetY", TITLE_OFFSET_Y)
	bb.Parent = head

	local textStr = string.format("%s %s", def.icon, def.displayName)
	local gradSeq = TitlesConfig.buildColorSequence(def)

	-- Soft colored outer halo glow text behind the main letters (readability over sky & water without a box!)
	local glowLbl = Instance.new("TextLabel")
	glowLbl.Name = "TitleGlow"
	glowLbl.Size = UDim2.fromScale(1, 1)
	glowLbl.Position = UDim2.fromOffset(0, 1)
	glowLbl.BackgroundTransparency = 1
	glowLbl.Font = Enum.Font.FredokaOne
	glowLbl.Text = textStr
	glowLbl.TextColor3 = def.accentColor
	glowLbl.TextTransparency = 0.56
	glowLbl.TextScaled = true
	glowLbl.TextXAlignment = Enum.TextXAlignment.Center
	glowLbl.ZIndex = 1
	glowLbl.Parent = bb

	local glowStroke = Instance.new("UIStroke")
	glowStroke.Name = "GlowStroke"
	glowStroke.Color = def.particlePrimary
	glowStroke.Thickness = 4.2
	glowStroke.Transparency = 0.62
	glowStroke.Parent = glowLbl

	local padG = Instance.new("UIPadding")
	padG.PaddingLeft = UDim.new(0, 8)
	padG.PaddingRight = UDim.new(0, 8)
	padG.PaddingTop = UDim.new(0, 4)
	padG.PaddingBottom = UDim.new(0, 4)
	padG.Parent = glowLbl

	-- Crisp foreground floating title text tinted with per-title multi-stop UIGradient
	local label = Instance.new("TextLabel")
	label.Name = "TitleText"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = textStr
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.ZIndex = 2
	label.Parent = bb

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = label

	local grad = Instance.new("UIGradient")
	grad.Name = "TitleGradient"
	grad.Color = gradSeq
	grad.Rotation = 0
	grad.Parent = label

	local textStroke = Instance.new("UIStroke")
	textStroke.Color = Color3.fromRGB(8, 12, 22)
	textStroke.Thickness = 2.4
	textStroke.Transparency = 0.06
	textStroke.Parent = label

	CollectionService:AddTag(bb, TITLE_TAG)
	attachTitleVfx(head, def)
end

local function seedKnownUnlocks(player: Player, data: DataService.PlayerData)
	local map: { [string]: boolean } = {}
	for _, def in ipairs(TitlesConfig.List) do
		if TitlesConfig.isUnlocked(def.id, data) then
			map[def.id] = true
		end
	end
	knownUnlocked[player] = map
end

local function checkNewUnlocks(player: Player, data: DataService.PlayerData)
	local known = knownUnlocked[player]
	if not known then
		seedKnownUnlocks(player, data)
		return
	end

	local autoEquipped = false
	for _, def in ipairs(TitlesConfig.List) do
		if not known[def.id] and TitlesConfig.isUnlocked(def.id, data) then
			known[def.id] = true
			player:SetAttribute("HasNewTitle", true)
			if data.equippedTitle == nil then
				data.equippedTitle = def.id
				autoEquipped = true
			end
			Net.get("UpgradeFeedback"):FireClient(player, {
				category = "Title",
				itemId = def.id,
				displayName = string.format("🏅 Title Unlocked: %s %s!", def.icon, def.displayName),
			})
		end
	end

	if autoEquipped then
		TitleService.applyOverheadTitle(player, data)
	end
end

local function hookPlayer(player: Player)
	player.CharacterAdded:Connect(function()
		task.defer(function()
			task.wait(0.25)
			if player.Parent then
				TitleService.applyOverheadTitle(player)
			end
		end)
	end)
end

function TitleService.Init()
	for _, player in ipairs(Players:GetPlayers()) do
		hookPlayer(player)
	end
	Players.PlayerAdded:Connect(hookPlayer)

	Players.PlayerRemoving:Connect(function(player)
		knownUnlocked[player] = nil
	end)

	DataService.onProfileLoaded(function(player, data)
		seedKnownUnlocks(player, data)
		TitleService.applyOverheadTitle(player, data)
	end)

	DataService.onStateSynced(function(player, data)
		checkNewUnlocks(player, data)
	end)

	Net.get("EquipTitle").OnServerEvent:Connect(function(player, titleId)
		if not RateLimiter.allow(player, "EquipTitle", 0.25) then
			return
		end
		local data = DataService.get(player)
		if not data then
			return
		end

		-- Allow unequipping the active title by passing "" or nil
		if titleId == nil or titleId == "" then
			data.equippedTitle = nil
			player:SetAttribute("HasNewTitle", false)
			TitleService.applyOverheadTitle(player, data)
			DataService.syncClient(player)
			DataService.saveNow(player)
			Net.get("UpgradeFeedback"):FireClient(player, {
				category = "Title",
				itemId = "",
				displayName = "Overhead Title Unequipped",
			})
			return
		end

		if type(titleId) ~= "string" then
			return
		end
		local def = TitlesConfig.ById[titleId]
		if not def then
			return
		end
		if not TitlesConfig.isUnlocked(titleId, data) then
			Net.get("ActionError"):FireClient(player, {
				code = "TitleLocked",
				message = "Unlock this title first: " .. def.requirementText,
			})
			return
		end

		data.equippedTitle = def.id
		player:SetAttribute("HasNewTitle", false)
		TitleService.applyOverheadTitle(player, data)
		DataService.syncClient(player)
		DataService.saveNow(player)

		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Title",
			itemId = def.id,
			displayName = string.format("Equipped Title: %s %s!", def.icon, def.displayName),
		})
	end)
end

function TitleService.Start() end

return TitleService
