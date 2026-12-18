--!strict

-- MagicaVoxel Flat Retro Pixel-RPG UI Helpers for Run a Fishing Harbor:
-- • Strictly 0px square boxes with crisp LineJoinMode.Miter double pixel borders
-- • Zero gloss strips, zero soft gradients — pure flat matte pixel fills & 2px/3px pixel bevel lips
-- • Arcade pixel headers/badges/numbers + clean GothamBold readable body text
-- • Shared live Animated Rotating Sunburst engine behind Fish Index, Inventory & Catch Popup models!

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.Audio)
local Palette = require(Shared.Config.Palette)
local PerfConfig = require(Shared.Config.PerfConfig)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
local HudIconBuilder = require(Shared.Util.HudIconBuilder)

local ChunkyUI = {}

type VfxMote = {
	img: ImageLabel,
	baseX: number,
	speed: number,
	swayAmp: number,
	swayFreq: number,
	phase: number,
	baseSize: number,
	isAccent: boolean,
}

type AuraVfxEntry = {
	aura: Frame,
	bloomA: ImageLabel?,
	bloomB: ImageLabel?,
	starCore: ImageLabel?,
	shimmer: Frame?,
	motes: { VfxMote },
	phase: number,
	sweepSpeed: number,
	isMythic: boolean,
	isSilhouette: boolean,
	baseBloomT: number,
	baseCoreT: number,
}

type MutGradEntry = {
	grad: UIGradient?,
	pixelEntry: { borders: { Frame }, owner: GuiObject }?,
	target: Instance,
	mutId: string,
	mutId2: string?,
	speed: number,
	phase: number,
	mode: "Sweep" | "Rainbow" | "Glitched",
}

local activeAuraVfx: { AuraVfxEntry } = {}
local activeMutGradients: { MutGradEntry } = {}
local auraVfxConn: RBXScriptConnection? = nil
local auraVfxElapsed = 0
local auraVfxAccum = 0

local SOFT_NEBULA_TEX = "rbxasset://textures/particles/smoke_main.dds"
local SOFT_SPARKLE_TEX = "rbxasset://textures/particles/sparkles_main.dds"

local function isGuiChainVisible(inst: Instance): boolean
	if not inst:IsDescendantOf(game) then
		return false
	end
	local cur: Instance? = inst
	while cur do
		if cur:IsA("GuiObject") then
			if not cur.Visible then
				return false
			end
		elseif cur:IsA("LayerCollector") then
			return cur.Enabled
		end
		cur = cur.Parent
	end
	return true
end

local function ensureAuraVfxLoop()
	if auraVfxConn then
		return
	end
	auraVfxConn = RunService.RenderStepped:Connect(function(dt)
		if #activeAuraVfx == 0 and #activeMutGradients == 0 then
			if auraVfxConn then
				auraVfxConn:Disconnect()
				auraVfxConn = nil
			end
			return
		end
		local lp = Players.LocalPlayer
		local perfTier = PerfConfig.getTier(lp)
		if perfTier >= 2 then
			return
		end
		local interval = if perfTier == 1 then 0.066 else 0.033
		auraVfxAccum += dt
		if auraVfxAccum < interval then
			return
		end
		local stepDt = auraVfxAccum
		auraVfxAccum = 0
		auraVfxElapsed += stepDt
		local tNow = auraVfxElapsed
		local gi = 1
		while gi <= #activeMutGradients do
			local ge = activeMutGradients[gi]
			local gradAlive = (ge.grad ~= nil and ge.grad.Parent ~= nil) or (ge.pixelEntry ~= nil and ge.pixelEntry.owner.Parent ~= nil)
			if not gradAlive or not ge.target.Parent then
				activeMutGradients[gi] = activeMutGradients[#activeMutGradients]
				activeMutGradients[#activeMutGradients] = nil
			else
				if isGuiChainVisible(ge.target) then
					if ge.pixelEntry then
						local borders = ge.pixelEntry.borders
						local nB = #borders
						if ge.mode == "Rainbow" then
							for idx, b in ipairs(borders) do
								local h = (tNow * ge.speed * 0.28 + ge.phase + (idx - 1) / math.max(1, nB)) % 1
								b.BackgroundColor3 = Color3.fromHSV(h, 0.80, 1.0)
								b.BackgroundTransparency = 0
							end
						elseif ge.mode == "Glitched" then
							local step = math.floor((tNow * 7.5 + ge.phase * 4) % 4)
							for idx, b in ipairs(borders) do
								local alt = ((idx + step) % 2 == 0)
								b.BackgroundColor3 = if alt then Color3.fromRGB(82, 244, 255) else Color3.fromRGB(255, 68, 212)
								b.BackgroundTransparency = 0
							end
						else
							local sweep = (tNow * ge.speed * 0.8 + ge.phase) % 1
							for idx, b in ipairs(borders) do
								local pulse = 0.5 + 0.5 * math.sin((sweep + (idx - 1) / math.max(1, nB)) * math.pi * 2)
								b.BackgroundColor3 = Color3.fromRGB(214, 242, 255):Lerp(Color3.fromRGB(255, 224, 108), pulse)
								b.BackgroundTransparency = 0
							end
						end
					elseif ge.grad then
						if ge.mode == "Rainbow" then
							local h0 = (tNow * ge.speed * 0.24 + ge.phase) % 1
							ge.grad.Color = ColorSequence.new({
								ColorSequenceKeypoint.new(0.00, Color3.fromHSV(h0, 0.78, 1.0)),
								ColorSequenceKeypoint.new(0.25, Color3.fromHSV((h0 + 0.20) % 1, 0.80, 1.0)),
								ColorSequenceKeypoint.new(0.50, Color3.fromHSV((h0 + 0.42) % 1, 0.78, 1.0)),
								ColorSequenceKeypoint.new(0.75, Color3.fromHSV((h0 + 0.66) % 1, 0.82, 1.0)),
								ColorSequenceKeypoint.new(1.00, Color3.fromHSV((h0 + 0.90) % 1, 0.78, 1.0)),
							})
						elseif ge.mode == "Glitched" then
							local step = math.floor((tNow * 6.5 + ge.phase * 4) % 4)
							local off = math.sin(tNow * 5.2 + ge.phase) * 0.55
							ge.grad.Offset = Vector2.new(off, 0)
							ge.grad.Rotation = if step == 2 then 32 else 14
						else
							local sweep = ((tNow * ge.speed * 0.55 + ge.phase) % 2.0) - 1.0
							ge.grad.Offset = Vector2.new(sweep, 0)
						end
					end
				end
				gi += 1
			end
		end
		local i = 1
		while i <= #activeAuraVfx do
			local entry = activeAuraVfx[i]
			if not entry.aura.Parent then
				activeAuraVfx[i] = activeAuraVfx[#activeAuraVfx]
				activeAuraVfx[#activeAuraVfx] = nil
			else
				if isGuiChainVisible(entry.aura) then
					local ph = entry.phase
					local breathe = math.sin(tNow * 2.1 + ph)
					if entry.bloomA and entry.bloomA.Parent then
						entry.bloomA.Rotation = (entry.bloomA.Rotation + stepDt * 10) % 360
						entry.bloomA.ImageTransparency = math.clamp(entry.baseBloomT + breathe * 0.06, 0.32, 0.94)
					end
					if entry.bloomB and entry.bloomB.Parent and entry.bloomB.Visible then
						entry.bloomB.Rotation = (entry.bloomB.Rotation - stepDt * 14) % 360
						entry.bloomB.ImageTransparency = math.clamp(entry.baseBloomT + 0.06 - breathe * 0.07, 0.36, 0.94)
					end
					if entry.starCore and entry.starCore.Parent then
						entry.starCore.Rotation = (entry.starCore.Rotation - stepDt * (if entry.isMythic then 22 else 14)) % 360
						local coreScale = 0.86 + 0.10 * math.sin(tNow * 2.8 + ph * 1.4)
						entry.starCore.Size = UDim2.fromScale(coreScale, coreScale)
						entry.starCore.ImageTransparency = math.clamp(entry.baseCoreT + breathe * 0.07, 0.34, 0.94)
					end
					if entry.shimmer and entry.shimmer.Parent then
						local cycle = (tNow * entry.sweepSpeed + ph * 0.35) % 2.8
						local xPos = -0.65 + (cycle / 1.4) * 2.30
						entry.shimmer.Visible = (not entry.isSilhouette) and (cycle <= 1.4)
						if entry.shimmer.Visible then
							entry.shimmer.Position = UDim2.fromScale(xPos, 0.5)
						end
					end
					for _, m in ipairs(entry.motes) do
						if m.img.Parent then
							local prog = (tNow * m.speed + m.phase) % 1
							local y = 1.06 - prog * 1.18
							local x = m.baseX + math.sin(tNow * m.swayFreq + m.phase * 6.28) * m.swayAmp
							local fade = math.sin(prog * math.pi)
							local twinkle = 0.72 + 0.28 * math.sin(tNow * 6.5 + m.phase * 12)
							local alpha = fade * twinkle * (if entry.isSilhouette then 0.25 else 0.92)
							local sz = m.baseSize * (0.65 + 0.45 * fade)
							m.img.Position = UDim2.fromScale(x, y)
							m.img.Size = UDim2.fromOffset(sz, sz)
							m.img.Rotation = (tNow * 42 + m.phase * 360) % 360
							m.img.ImageTransparency = math.clamp(1 - alpha, 0.08, 0.98)
						end
					end
				end
				i += 1
			end
		end
	end)
end

local lastUiClickAt = 0
local lastUiHoverAt = 0
local UI_VOICE_COUNT = 3
local uiClickVoices: { Sound } = {}
local uiHoverVoices: { Sound } = {}
local uiClickCursor = 0
local uiHoverCursor = 0
local uiPoolInitialized = false

local function attachSfxGroup(s: Sound)
	local grp = SoundService:FindFirstChild("HarborSfxGroup")
	if grp and grp:IsA("SoundGroup") then
		s.SoundGroup = grp
		return
	end
	local created = Instance.new("SoundGroup")
	created.Name = "HarborSfxGroup"
	created.Volume = 1
	created.Parent = SoundService
	s.SoundGroup = created
end

local function ensureUiSfxPools()
	if uiPoolInitialized and #uiClickVoices > 0 and uiClickVoices[1].Parent ~= nil then
		return
	end
	uiPoolInitialized = true
	table.clear(uiClickVoices)
	table.clear(uiHoverVoices)

	local existing = SoundService:FindFirstChild("_HarborUiSfxPool")
	local poolFolder: Folder
	if existing and existing:IsA("Folder") then
		poolFolder = existing
	else
		poolFolder = Instance.new("Folder")
		poolFolder.Name = "_HarborUiSfxPool"
		poolFolder.Parent = SoundService
	end

	local createdAny = false
	for i = 1, UI_VOICE_COUNT do
		local clickName = "UiClick_" .. tostring(i)
		local existingClick = poolFolder:FindFirstChild(clickName)
		local sc: Sound
		if existingClick and existingClick:IsA("Sound") then
			sc = existingClick
		else
			sc = Instance.new("Sound")
			sc.Name = clickName
			sc.SoundId = AudioConfig.Sfx.UiClick
			sc.Volume = 0.26
			attachSfxGroup(sc)
			sc.Parent = poolFolder
			createdAny = true
		end
		table.insert(uiClickVoices, sc)

		local hoverName = "UiHover_" .. tostring(i)
		local existingHover = poolFolder:FindFirstChild(hoverName)
		local sh: Sound
		if existingHover and existingHover:IsA("Sound") then
			sh = existingHover
		else
			sh = Instance.new("Sound")
			sh.Name = hoverName
			sh.SoundId = AudioConfig.Sfx.UiHover
			sh.Volume = 0.10
			attachSfxGroup(sh)
			sh.Parent = poolFolder
			createdAny = true
		end
		table.insert(uiHoverVoices, sh)
	end

	if createdAny then
		task.spawn(function()
			local probeFolder = Instance.new("Folder")
			probeFolder.Name = "_HarborUiSfxPreloadTmp"
			probeFolder.Parent = SoundService
			local p1 = Instance.new("Sound")
			p1.SoundId = AudioConfig.Sfx.UiClick
			p1.Volume = 0
			p1.Parent = probeFolder
			local p2 = Instance.new("Sound")
			p2.SoundId = AudioConfig.Sfx.UiHover
			p2.Volume = 0
			p2.Parent = probeFolder
			pcall(function()
				ContentProvider:PreloadAsync({ p1, p2 })
			end)
			if probeFolder.Parent then
				probeFolder:Destroy()
			end
		end)
	end
end

-- Pre-warm UI click/hover voices immediately on module load
ensureUiSfxPools()

local function playUiClick()
	if SoundService:GetAttribute("_HarborSfxMuted") == true then
		return
	end
	local now = os.clock()
	local globalLast = tonumber(SoundService:GetAttribute("_HarborLastUiClickAt")) or 0
	if (now - lastUiClickAt) < 0.09 or (now - globalLast) < 0.09 then
		return
	end
	lastUiClickAt = now
	SoundService:SetAttribute("_HarborLastUiClickAt", now)
	ensureUiSfxPools()
	if #uiClickVoices == 0 then
		return
	end
	uiClickCursor = (uiClickCursor % #uiClickVoices) + 1
	local s = uiClickVoices[uiClickCursor]
	pcall(function()
		if not s.SoundGroup then
			attachSfxGroup(s)
		end
		s:Stop()
		s.Volume = 0.26
		s.PlaybackSpeed = 1.0 + (math.random() - 0.5) * 0.04
		s.TimePosition = 0
		s:Play()
	end)
end

local function playUiHover()
	if SoundService:GetAttribute("_HarborSfxMuted") == true then
		return
	end
	local now = os.clock()
	if (now - lastUiHoverAt) < 0.055 then
		return
	end
	lastUiHoverAt = now
	ensureUiSfxPools()
	if #uiHoverVoices == 0 then
		return
	end
	uiHoverCursor = (uiHoverCursor % #uiHoverVoices) + 1
	local s = uiHoverVoices[uiHoverCursor]
	pcall(function()
		if not s.SoundGroup then
			attachSfxGroup(s)
		end
		s:Stop()
		s.Volume = 0.10
		s.PlaybackSpeed = 1.0 + (math.random() - 0.5) * 0.04
		s.TimePosition = 0
		s:Play()
	end)
end

local function lighten(c: Color3, amt: number): Color3
	return Color3.new(
		math.min(1, c.R + (1 - c.R) * amt),
		math.min(1, c.G + (1 - c.G) * amt),
		math.min(1, c.B + (1 - c.B) * amt)
	)
end

-- Arcade font is slightly wider per glyph than FredokaOne; keep it crisp & readable without shrinking small text!
local function fitArcadeSize(rawSize: number): number
	return math.max(11, math.floor(rawSize * 0.96 + 0.5))
end

-- Global label legibility lift so small UI copy (9-15px) reads clearly across modals, cards, and HUD pills!
local function scaleLabelSize(rawSize: number, useFont: Font): number
	local boosted = if rawSize <= 15
		then rawSize + 2
		elseif rawSize <= 20 then rawSize + 1
		else rawSize
	if useFont == Palette.Fonts.Heading or useFont == Palette.Fonts.Banner then
		return math.max(11, boosted)
	end
	return math.max(11, boosted)
end

local function darkenColor(c: Color3, factor: number): Color3
	return Color3.new(c.R * factor, c.G * factor, c.B * factor)
end

-- Registry mapping proxy UIStroke -> PixelChrome border segments (for Gold-to-Cyan selection & Rainbow/Mutation animation)
local pixelChromeRegistry: { [UIStroke]: { borders: { Frame }, owner: GuiObject, setPressed: ((boolean) -> ())? } } = {}

export type PixelChromeOpts = {
	steps: number?,
	pixelSize: number?,
	bgColor: Color3?,
	bgTransparency: number?,
	borderColor: Color3?,
	borderTransparency: number?,
	topInnerHighlight: boolean?,
	buttonBevel: boolean?,
	proxyText: boolean?,
}

function ChunkyUI.applyPixelChrome(inst: GuiObject, opts: PixelChromeOpts?): UIStroke
	local o: PixelChromeOpts = opts or {}
	local steps = if o.steps == 1 then 1 else 2
	local p = o.pixelSize or Palette.UI.PixelStep or 2

	local oldCorner = inst:FindFirstChildOfClass("UICorner")
	if oldCorner then
		oldCorner:Destroy()
	end
	local oldChrome = inst:FindFirstChild("_PixelChrome")
	if oldChrome then
		oldChrome:Destroy()
	end

	local existingStroke = inst:FindFirstChildOfClass("UIStroke")
	local st: UIStroke
	if existingStroke then
		st = existingStroke
	else
		st = Instance.new("UIStroke")
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = inst
	end
	st.LineJoinMode = Enum.LineJoinMode.Miter
	st.Enabled = false
	st:SetAttribute("_HasPixelChrome", true)

	local curBorderCol = o.borderColor or st.Color or Palette.Colors.OutlineDark
	local curBorderTrans = if o.borderTransparency ~= nil then o.borderTransparency else st.Transparency
	st.Color = curBorderCol
	st.Transparency = curBorderTrans

	local curBgCol = o.bgColor or inst.BackgroundColor3
	local curBgTrans = if o.bgTransparency ~= nil then o.bgTransparency else (if inst.BackgroundTransparency < 0.99 then inst.BackgroundTransparency else 0)
	local syncingBg = false
	inst.BackgroundColor3 = curBgCol
	syncingBg = true
	inst.BackgroundTransparency = 1
	syncingBg = false

	local isAutoSized = inst.AutomaticSize ~= Enum.AutomaticSize.None
	local holder = Instance.new("Frame")
	holder.Name = "_PixelChrome"
	holder.Size = if isAutoSized then UDim2.fromOffset(inst.AbsoluteSize.X, inst.AbsoluteSize.Y) else UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Active = false
	holder.ZIndex = inst.ZIndex
	holder.Parent = inst
	pcall(function()
		(holder :: any).Interactable = false
	end)
	if isAutoSized then
		local function syncAutoSize()
			holder.Size = UDim2.fromOffset(inst.AbsoluteSize.X, inst.AbsoluteSize.Y)
		end
		inst:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncAutoSize)
		task.defer(syncAutoSize)
	end

	local fills: { Frame } = {}
	local borders: { Frame } = {}
	local zBase = inst.ZIndex
	local fillZOff = if zBase >= 1 then -1 else 0

	local function mkSlice(name: string, size: UDim2, pos: UDim2, col: Color3, trans: number, zOff: number, isBorder: boolean): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.Size = size
		f.Position = pos
		f.BackgroundColor3 = col
		f.BackgroundTransparency = trans
		f.BorderSizePixel = 0
		f.Active = false
		f.ZIndex = zBase + zOff
		f.Parent = holder
		pcall(function()
			(f :: any).Interactable = false
		end)
		if isBorder then
			table.insert(borders, f)
		else
			table.insert(fills, f)
		end
		return f
	end

	-- Non-overlapping stepped fill slices (0 double-alpha on translucent HUD glass!)
	if steps == 2 then
		mkSlice("FillTop", UDim2.new(1, -p * 4, 0, p), UDim2.fromOffset(p * 2, p), curBgCol, curBgTrans, fillZOff, false)
		mkSlice("FillMid", UDim2.new(1, -p * 2, 1, -p * 4), UDim2.fromOffset(p, p * 2), curBgCol, curBgTrans, fillZOff, false)
		mkSlice("FillBot", UDim2.new(1, -p * 4, 0, p), UDim2.new(0, p * 2, 1, -p * 2), curBgCol, curBgTrans, fillZOff, false)

		-- Clockwise perimeter segments (Top -> TR -> Right -> BR -> Bot -> BL -> Left -> TL)
		mkSlice("EdgeT", UDim2.new(1, -p * 4, 0, p), UDim2.fromOffset(p * 2, 0), curBorderCol, curBorderTrans, 1, true)
		mkSlice("StepTR", UDim2.fromOffset(p, p), UDim2.new(1, -p * 2, 0, p), curBorderCol, curBorderTrans, 1, true)
		mkSlice("EdgeR", UDim2.new(0, p, 1, -p * 4), UDim2.new(1, -p, 0, p * 2), curBorderCol, curBorderTrans, 1, true)
		mkSlice("StepBR", UDim2.fromOffset(p, p), UDim2.new(1, -p * 2, 1, -p * 2), curBorderCol, curBorderTrans, 1, true)
		mkSlice("EdgeB", UDim2.new(1, -p * 4, 0, p), UDim2.new(0, p * 2, 1, -p), curBorderCol, curBorderTrans, 1, true)
		mkSlice("StepBL", UDim2.fromOffset(p, p), UDim2.new(0, p, 1, -p * 2), curBorderCol, curBorderTrans, 1, true)
		mkSlice("EdgeL", UDim2.new(0, p, 1, -p * 4), UDim2.fromOffset(0, p * 2), curBorderCol, curBorderTrans, 1, true)
		mkSlice("StepTL", UDim2.fromOffset(p, p), UDim2.fromOffset(p, p), curBorderCol, curBorderTrans, 1, true)
	else
		mkSlice("FillMid", UDim2.new(1, -p * 2, 1, -p * 2), UDim2.fromOffset(p, p), curBgCol, curBgTrans, fillZOff, false)
		mkSlice("EdgeT", UDim2.new(1, -p * 2, 0, p), UDim2.fromOffset(p, 0), curBorderCol, curBorderTrans, 1, true)
		mkSlice("EdgeR", UDim2.new(0, p, 1, -p * 2), UDim2.new(1, -p, 0, p), curBorderCol, curBorderTrans, 1, true)
		mkSlice("EdgeB", UDim2.new(1, -p * 2, 0, p), UDim2.new(0, p, 1, -p), curBorderCol, curBorderTrans, 1, true)
		mkSlice("EdgeL", UDim2.new(0, p, 1, -p * 2), UDim2.fromOffset(0, p), curBorderCol, curBorderTrans, 1, true)
	end

	-- Optional top-inner pixel highlight or 2px/3px arcade button bevel
	local bevelTop: Frame? = nil
	local bevelBot: Frame? = nil
	if o.buttonBevel then
		local bInset = if steps == 2 then p * 2 else p
		bevelTop = Instance.new("Frame")
		bevelTop.Name = "PixelBevelTop"
		bevelTop.Size = UDim2.new(1, -bInset * 2, 0, 2)
		bevelTop.Position = UDim2.fromOffset(bInset, p)
		bevelTop.BackgroundColor3 = lighten(curBgCol, 0.24)
		bevelTop.BorderSizePixel = 0
		bevelTop.Active = false
		bevelTop.ZIndex = zBase + 1
		bevelTop.Parent = holder

		bevelBot = Instance.new("Frame")
		bevelBot.Name = "PixelBevelBot"
		bevelBot.Size = UDim2.new(1, -bInset * 2, 0, 3)
		bevelBot.Position = UDim2.new(0, bInset, 1, -(p + 3))
		bevelBot.BackgroundColor3 = darkenColor(curBgCol, 0.66)
		bevelBot.BorderSizePixel = 0
		bevelBot.Active = false
		bevelBot.ZIndex = zBase + 1
		bevelBot.Parent = holder
	elseif o.topInnerHighlight then
		local hInset = if steps == 2 then p * 2 else p
		local topHl = Instance.new("Frame")
		topHl.Name = "PixelTopHighlight"
		topHl.Size = UDim2.new(1, -hInset * 2, 0, 2)
		topHl.Position = UDim2.fromOffset(hInset, p)
		topHl.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		topHl.BackgroundTransparency = 0.86
		topHl.BorderSizePixel = 0
		topHl.Active = false
		topHl.ZIndex = zBase + 1
		topHl.Parent = holder
	end

	-- Optional mirrored TextLabel so text always sits cleanly ABOVE PixelChrome fill!
	local textProxy: TextLabel? = nil
	if o.proxyText and (not isAutoSized) and (inst:IsA("TextButton") or inst:IsA("TextLabel")) then
		local tb = inst :: TextButton
		local tp = Instance.new("TextLabel")
		tp.Name = "_PixelTextLabel"
		tp.Size = UDim2.fromScale(1, 1)
		tp.BackgroundTransparency = 1
		tp.Text = tb.Text
		tp.TextColor3 = tb.TextColor3
		tp.TextSize = tb.TextSize
		tp.FontFace = tb.FontFace
		tp.RichText = tb.RichText
		tp.TextXAlignment = tb.TextXAlignment
		tp.TextYAlignment = tb.TextYAlignment
		tp.TextWrapped = tb.TextWrapped
		tp.TextTruncate = tb.TextTruncate
		tp.TextScaled = tb.TextScaled
		tp.Active = false
		tp.ZIndex = zBase + 2
		tp.Parent = holder
		local tStroke = Instance.new("UIStroke")
		tStroke.Thickness = 1.4
		tStroke.Color = Color3.fromRGB(12, 18, 28)
		tStroke.Transparency = 0.25
		tStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		tStroke.LineJoinMode = Enum.LineJoinMode.Miter
		tStroke.Parent = tp
		tb.TextTransparency = 1
		textProxy = tp

		tb:GetPropertyChangedSignal("Text"):Connect(function()
			tp.Text = tb.Text
		end)
		tb:GetPropertyChangedSignal("TextColor3"):Connect(function()
			tp.TextColor3 = tb.TextColor3
		end)
		tb:GetPropertyChangedSignal("TextSize"):Connect(function()
			tp.TextSize = tb.TextSize
		end)
		tb:GetPropertyChangedSignal("FontFace"):Connect(function()
			tp.FontFace = tb.FontFace
		end)
		tb:GetPropertyChangedSignal("TextXAlignment"):Connect(function()
			tp.TextXAlignment = tb.TextXAlignment
		end)
		tb:GetPropertyChangedSignal("TextWrapped"):Connect(function()
			tp.TextWrapped = tb.TextWrapped
		end)
	end

	local function refreshFillVisuals()
		for _, f in ipairs(fills) do
			f.BackgroundColor3 = curBgCol
			f.BackgroundTransparency = curBgTrans
		end
		if bevelTop and bevelBot then
			bevelTop.BackgroundColor3 = lighten(curBgCol, 0.24)
			bevelBot.BackgroundColor3 = darkenColor(curBgCol, 0.66)
		end
	end

	local function refreshBorderVisuals()
		for _, b in ipairs(borders) do
			b.BackgroundColor3 = curBorderCol
			b.BackgroundTransparency = curBorderTrans
		end
	end

	st:GetPropertyChangedSignal("Color"):Connect(function()
		curBorderCol = st.Color
		refreshBorderVisuals()
	end)
	st:GetPropertyChangedSignal("Transparency"):Connect(function()
		curBorderTrans = st.Transparency
		refreshBorderVisuals()
	end)

	inst:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		curBgCol = inst.BackgroundColor3
		refreshFillVisuals()
	end)
	inst:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		if syncingBg then
			return
		end
		local nt = inst.BackgroundTransparency
		if nt < 0.99 then
			curBgTrans = nt
			refreshFillVisuals()
			syncingBg = true
			inst.BackgroundTransparency = 1
			syncingBg = false
		end
	end)
	inst:GetPropertyChangedSignal("ZIndex"):Connect(function()
		local zb = inst.ZIndex
		local fz = if zb >= 1 then zb - 1 else zb
		holder.ZIndex = zb
		for _, f in ipairs(fills) do
			f.ZIndex = fz
		end
		for _, b in ipairs(borders) do
			b.ZIndex = zb + 1
		end
		if bevelTop then bevelTop.ZIndex = zb + 1 end
		if bevelBot then bevelBot.ZIndex = zb + 1 end
		if textProxy then textProxy.ZIndex = zb + 2 end
	end)

	local function setPressed(pressed: boolean)
		if bevelTop and bevelBot then
			if pressed then
				bevelTop.BackgroundColor3 = darkenColor(curBgCol, 0.66)
				bevelBot.BackgroundColor3 = lighten(curBgCol, 0.16)
			else
				bevelTop.BackgroundColor3 = lighten(curBgCol, 0.24)
				bevelBot.BackgroundColor3 = darkenColor(curBgCol, 0.66)
			end
		end
		if textProxy then
			textProxy.Position = if pressed then UDim2.fromOffset(0, 1) else UDim2.new(0, 0, 0, 0)
		end
	end

	pixelChromeRegistry[st] = {
		borders = borders,
		owner = inst,
		setPressed = setPressed,
	}

	return st
end

function ChunkyUI.addCorner(inst: GuiObject, radius: UDim?): UICorner?
	local existing = inst:FindFirstChildOfClass("UICorner")
	if radius and radius.Scale >= 0.9 then
		if existing then
			existing.CornerRadius = radius
			return existing
		end
		local corner = Instance.new("UICorner")
		corner.CornerRadius = radius
		corner.Parent = inst
		return corner
	end
	if existing then
		existing:Destroy()
	end
	-- Never inject a _PixelChrome Frame child into a ScrollingFrame or Layout container,
	-- otherwise UIGridLayout/UIListLayout would treat _PixelChrome as phantom Slot #1!
	if
		inst:IsA("ScrollingFrame")
		or inst:FindFirstChildOfClass("UIGridLayout") ~= nil
		or inst:FindFirstChildOfClass("UIListLayout") ~= nil
	then
		return nil
	end
	if not inst:FindFirstChild("_PixelChrome") then
		ChunkyUI.applyPixelChrome(inst, { steps = 1, pixelSize = Palette.UI.PixelStep })
	end
	return nil
end

function ChunkyUI.addStroke(inst: GuiObject, thickness: number?, color: Color3?)
	local existing = inst:FindFirstChildOfClass("UIStroke")
	if existing and existing:GetAttribute("_HasPixelChrome") == true then
		if color then
			existing.Color = color
		end
		if thickness then
			existing.Thickness = thickness
		end
		return existing
	end
	local stroke = existing or Instance.new("UIStroke")
	stroke.Thickness = thickness or Palette.UI.StrokeThickness
	stroke.Color = color or Palette.Colors.OutlineDark
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Miter
	stroke.Parent = inst
	return stroke
end

function ChunkyUI.addTextStroke(inst: TextLabel | TextButton, thickness: number?, color: Color3?)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness or 1.6
	stroke.Color = color or Palette.Colors.OutlineDark
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Miter
	stroke.Parent = inst
	return stroke
end

-- Flat matte compatibility helper (zero soft gradient sheen — pure solid pixel fill!)
function ChunkyUI.addVerticalGradient(inst: GuiObject, _baseColor: Color3): UIGradient
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	grad.Parent = inst
	return grad
end

-- Adds crisp 4x4 pixel corner blocks inside double-bordered pixel-RPG frames
function ChunkyUI.addPixelCornerDots(parent: GuiObject, color: Color3?, zIndex: number?)
	local col = color or Palette.Colors.PixelCorner
	local z = zIndex or (parent.ZIndex + 2)
	local offsets = {
		{ pos = UDim2.fromOffset(3, 3), anchor = Vector2.new(0, 0) },
		{ pos = UDim2.new(1, -3, 0, 3), anchor = Vector2.new(1, 0) },
		{ pos = UDim2.new(0, 3, 1, -3), anchor = Vector2.new(0, 1) },
		{ pos = UDim2.new(1, -3, 1, -3), anchor = Vector2.new(1, 1) },
	}
	for i, cfg in ipairs(offsets) do
		local dot = Instance.new("Frame")
		dot.Name = "PixelCorner_" .. tostring(i)
		dot.Size = UDim2.fromOffset(4, 4)
		dot.Position = cfg.pos
		dot.AnchorPoint = cfg.anchor
		dot.BackgroundColor3 = col
		dot.BorderSizePixel = 0
		dot.ZIndex = z
		dot.Parent = parent
	end
end

-- Adds discrete vertical pixel segment notch dividers onto any progress bar track
function ChunkyUI.addPixelProgressSegments(track: Frame, segmentCount: number, zIndex: number?)
	local z = zIndex or (track.ZIndex + 2)
	local count = math.max(2, segmentCount)
	for i = 1, count - 1 do
		local div = Instance.new("Frame")
		div.Name = "SegDiv_" .. tostring(i)
		div.Size = UDim2.new(0, 2, 1, 0)
		div.Position = UDim2.fromScale(i / count, 0)
		div.AnchorPoint = Vector2.new(0.5, 0)
		div.BackgroundColor3 = Palette.Colors.OutlineDark
		div.BackgroundTransparency = 0.25
		div.BorderSizePixel = 0
		div.ZIndex = z
		div.Parent = track
	end
end

-- Flat Retro Pixel-RPG Double-Bordered Square Box Panel (0px corners, Miter strokes, inner pixel border!)
function ChunkyUI.createPanel(props: {
	name: string,
	size: UDim2,
	position: UDim2,
	anchorPoint: Vector2?,
	bgColor: Color3?,
	bgTransparency: number?,
	rimColor: Color3?,
	cornerRadius: UDim?,
	strokeColor: Color3?,
	strokeThickness: number?,
	cornerDots: boolean?,
	parent: Instance,
	zIndex: number?,
}): Frame
	local frame = Instance.new("Frame")
	frame.Name = props.name
	frame.Size = props.size
	frame.Position = props.position
	frame.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	frame.BackgroundColor3 = props.bgColor or Palette.Colors.DarkPanelBg
	frame.BackgroundTransparency = props.bgTransparency or 0
	frame.BorderSizePixel = 0
	frame.ZIndex = props.zIndex or 2
	frame.Parent = props.parent

	ChunkyUI.addStroke(frame, props.strokeThickness or Palette.UI.ThickStroke, props.strokeColor or Palette.Colors.OutlineDark)

	-- Classic Stardew/Minecraft double-bordered inner pixel inset line (strictly non-interactive!)
	local innerFrame = Instance.new("Frame")
	innerFrame.Name = "PixelInnerFrame"
	innerFrame.Size = UDim2.new(1, -6, 1, -6)
	innerFrame.Position = UDim2.fromOffset(3, 3)
	innerFrame.BackgroundTransparency = 1
	innerFrame.BorderSizePixel = 0
	innerFrame.Active = false
	innerFrame.ZIndex = frame.ZIndex + 1
	innerFrame.Parent = frame
	pcall(function()
		(innerFrame :: any).Interactable = false
	end)
	local innerStroke = Instance.new("UIStroke")
	innerStroke.Thickness = 1.6
	innerStroke.Color = props.rimColor or Palette.Colors.PixelBorder
	innerStroke.Transparency = 0.25
	innerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	innerStroke.LineJoinMode = Enum.LineJoinMode.Miter
	innerStroke.Parent = innerFrame

	if props.cornerDots == true then
		ChunkyUI.addPixelCornerDots(frame, props.rimColor or Palette.Colors.PixelCorner, frame.ZIndex + 2)
	end

	return frame
end

-- Rounded Maritime Arcade Button (smooth UICorner radius, Round UIStroke, subtle bevel gradient!)
function ChunkyUI.createGlossyButton(props: {
	name: string,
	text: string,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	color: Color3,
	textColor: Color3?,
	textSize: number?,
	font: Font?,
	cornerRadius: UDim?,
	parent: Instance,
	zIndex: number?,
	silentClick: boolean?,
	onClick: (() -> ())?,
}): TextButton
	local useFont = props.font or Palette.Fonts.Body
	local rawSz = props.textSize or 15
	local finalSz = if useFont == Palette.Fonts.Heading or useFont == Palette.Fonts.Banner
		then fitArcadeSize(rawSz)
		else rawSz

	local btn = Instance.new("TextButton")
	btn.Name = props.name
	btn.Size = props.size
	btn.Position = props.position or UDim2.new(0, 0, 0, 0)
	btn.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	btn.BackgroundColor3 = props.color
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.FontFace = useFont
	btn.Text = props.text
	btn.TextColor3 = props.textColor or Palette.Colors.SailCream
	btn.TextScaled = false
	btn.TextSize = finalSz
	btn.TextTruncate = Enum.TextTruncate.AtEnd
	btn.ZIndex = props.zIndex or 4
	btn.Parent = props.parent

	local borderStroke = ChunkyUI.applyPixelChrome(btn, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = props.color,
		borderColor = Color3.fromRGB(16, 24, 38),
		borderTransparency = 0.08,
		buttonBevel = true,
		proxyText = true,
	})
	local chromeReg = pixelChromeRegistry[borderStroke]

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = btn

	local snapDown = TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local snapUp = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local baseStrokeCol = borderStroke.Color
	btn.MouseEnter:Connect(function()
		baseStrokeCol = borderStroke.Color
		borderStroke.Color = Palette.Colors.HarborBrass
		borderStroke.Transparency = 0
		playUiHover()
	end)
	btn.MouseButton1Down:Connect(function()
		if chromeReg and chromeReg.setPressed then
			chromeReg.setPressed(true)
		end
		TweenService:Create(uiScale, snapDown, { Scale = 0.96 }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		if chromeReg and chromeReg.setPressed then
			chromeReg.setPressed(false)
		end
		TweenService:Create(uiScale, snapUp, { Scale = 1.0 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		if chromeReg and chromeReg.setPressed then
			chromeReg.setPressed(false)
		end
		TweenService:Create(uiScale, snapUp, { Scale = 1.0 }):Play()
		borderStroke.Color = baseStrokeCol
		borderStroke.Transparency = 0.08
	end)

	if props.onClick then
		local cb = props.onClick
		local silentClick = props.silentClick == true
		btn.Activated:Connect(function()
			cb()
			if not silentClick then
				playUiClick()
			end
		end)
	end

	return btn
end

-- Flat Retro Pixel-RPG Modal Header (0px square box, square pixel icon frame, counter box, search box & [X]!)
function ChunkyUI.createStripedHeader(props: {
	parent: Instance,
	title: string,
	headerColor: Color3,
	height: number?,
	zIndex: number?,
	icon: string?,
	rightCounterText: string?,
	searchPlaceholder: string?,
	onSearchChanged: ((string) -> ())?,
	onClose: () -> (),
}): (Frame, TextLabel, TextLabel?, TextBox?)
	local h = props.height or 50
	local z = props.zIndex or 26

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, h)
	header.BackgroundColor3 = props.headerColor
	header.BorderSizePixel = 0
	header.ClipsDescendants = true
	header.ZIndex = z
	header.Parent = props.parent
	ChunkyUI.addStroke(header, 3, Palette.Colors.OutlineDark)

	-- Crisp flat 2px top light pixel strip & 3px dark bottom pixel seam (zero glossy sheen stripes!)
	local topLip = Instance.new("Frame")
	topLip.Name = "PixelTopLip"
	topLip.Size = UDim2.new(1, 0, 0, 2)
	topLip.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	topLip.BackgroundTransparency = 0.72
	topLip.BorderSizePixel = 0
	topLip.ZIndex = z + 1
	topLip.Parent = header

	local bottomSeam = Instance.new("Frame")
	bottomSeam.Name = "PixelBottomSeam"
	bottomSeam.Size = UDim2.new(1, 0, 0, 3)
	bottomSeam.Position = UDim2.new(0, 0, 1, -3)
	bottomSeam.BackgroundColor3 = Palette.Colors.OutlineDark
	bottomSeam.BorderSizePixel = 0
	bottomSeam.ZIndex = z + 1
	bottomSeam.Parent = header

	ChunkyUI.addPixelCornerDots(header, Palette.Colors.SailCream, z + 1)

	-- Optional Square Pixel Icon Box on Left
	local titleLeftOffset = 14
	if props.icon and props.icon ~= "" then
		local iconBox = Instance.new("Frame")
		iconBox.Name = "IconMedallion"
		iconBox.Size = UDim2.fromOffset(34, 34)
		iconBox.Position = UDim2.new(0, 10, 0.5, -1)
		iconBox.AnchorPoint = Vector2.new(0, 0.5)
		iconBox.BackgroundColor3 = Palette.Colors.DarkInnerBg
		iconBox.BorderSizePixel = 0
		iconBox.ZIndex = z + 2
		iconBox.Parent = header
		ChunkyUI.addStroke(iconBox, 2.2, Palette.Colors.OutlineDark)

		local inner = Instance.new("Frame")
		inner.Size = UDim2.new(1, -4, 1, -4)
		inner.Position = UDim2.fromOffset(2, 2)
		inner.BackgroundTransparency = 1
		inner.ZIndex = z + 2
		inner.Parent = iconBox
		ChunkyUI.addStroke(inner, 1.4, Palette.Colors.HarborBrass)

		ChunkyUI.createLabel({
			name = "IconGlyph",
			text = props.icon,
			size = UDim2.fromScale(1, 1),
			textColor = Palette.Colors.SailCream,
			textSize = 18,
			font = Palette.Fonts.Body,
			parent = iconBox,
			zIndex = z + 3,
			stroke = true,
		})
		titleLeftOffset = 52
	end

	local rightReserved = 54
	local counterLabel: TextLabel? = nil
	local searchBox: TextBox? = nil

	if props.searchPlaceholder then
		local searchWidth = 178
		local searchWrap = Instance.new("Frame")
		searchWrap.Name = "HeaderSearchWrap"
		searchWrap.Size = UDim2.fromOffset(searchWidth, 32)
		searchWrap.Position = UDim2.new(1, -52, 0.5, -1)
		searchWrap.AnchorPoint = Vector2.new(1, 0.5)
		searchWrap.BackgroundColor3 = Palette.Colors.DarkInnerBg
		searchWrap.BorderSizePixel = 0
		searchWrap.ZIndex = z + 2
		searchWrap.Parent = header
		ChunkyUI.addStroke(searchWrap, 2.2, Palette.Colors.OutlineDark)

		local sInner = Instance.new("Frame")
		sInner.Size = UDim2.new(1, -4, 1, -4)
		sInner.Position = UDim2.fromOffset(2, 2)
		sInner.BackgroundTransparency = 1
		sInner.ZIndex = z + 2
		sInner.Parent = searchWrap
		ChunkyUI.addStroke(sInner, 1.2, Palette.Colors.PixelBorder)

		local sBox = Instance.new("TextBox")
		sBox.Name = "HeaderSearchBox"
		sBox.Size = UDim2.new(1, -30, 1, 0)
		sBox.Position = UDim2.new(0, 8, 0, 0)
		sBox.BackgroundTransparency = 1
		sBox.ClearTextOnFocus = false
		sBox.FontFace = Palette.Fonts.Body
		sBox.PlaceholderText = props.searchPlaceholder
		sBox.PlaceholderColor3 = Palette.Colors.DarkMutedText
		sBox.Text = ""
		sBox.TextColor3 = Palette.Colors.SailCream
		sBox.TextSize = 14
		sBox.TextXAlignment = Enum.TextXAlignment.Left
		sBox.TextTruncate = Enum.TextTruncate.AtEnd
		sBox.ZIndex = z + 3
		sBox.Parent = searchWrap

		local clearBtn = Instance.new("TextButton")
		clearBtn.Name = "ClearSearchBtn"
		clearBtn.Size = UDim2.fromOffset(20, 20)
		clearBtn.Position = UDim2.new(1, -5, 0.5, 0)
		clearBtn.AnchorPoint = Vector2.new(1, 0.5)
		clearBtn.BackgroundColor3 = Palette.Colors.DarkCardBg
		clearBtn.BorderSizePixel = 0
		clearBtn.FontFace = Palette.Fonts.Body
		clearBtn.Text = "×"
		clearBtn.TextColor3 = Palette.Colors.SailCream
		clearBtn.TextSize = 14
		clearBtn.Visible = false
		clearBtn.ZIndex = z + 4
		clearBtn.Parent = searchWrap
		ChunkyUI.addStroke(clearBtn, 1.5, Palette.Colors.OutlineDark)

		sBox:GetPropertyChangedSignal("Text"):Connect(function()
			clearBtn.Visible = sBox.Text ~= ""
			if props.onSearchChanged then
				props.onSearchChanged(sBox.Text)
			end
		end)
		clearBtn.Activated:Connect(function()
			playUiClick()
			sBox.Text = ""
		end)

		searchBox = sBox
		rightReserved += searchWidth + 10
	elseif props.rightCounterText then
		local counterPill = Instance.new("Frame")
		counterPill.Name = "HeaderCounterPill"
		counterPill.Size = UDim2.fromOffset(98, 32)
		counterPill.Position = UDim2.new(1, -52, 0.5, -1)
		counterPill.AnchorPoint = Vector2.new(1, 0.5)
		counterPill.BackgroundColor3 = Palette.Colors.DarkInnerBg
		counterPill.BorderSizePixel = 0
		counterPill.ZIndex = z + 2
		counterPill.Parent = header
		ChunkyUI.addStroke(counterPill, 2.2, Palette.Colors.OutlineDark)

		local cInner = Instance.new("Frame")
		cInner.Size = UDim2.new(1, -4, 1, -4)
		cInner.Position = UDim2.fromOffset(2, 2)
		cInner.BackgroundTransparency = 1
		cInner.ZIndex = z + 2
		cInner.Parent = counterPill
		ChunkyUI.addStroke(cInner, 1.4, Palette.Colors.HarborBrass)

		local cLbl = ChunkyUI.createLabel({
			name = "HeaderCounter",
			text = props.rightCounterText,
			size = UDim2.fromScale(1, 1),
			textColor = Palette.Colors.HarborBrass,
			textSize = 14,
			font = Palette.Fonts.Heading,
			parent = counterPill,
			zIndex = z + 3,
			stroke = true,
		})
		counterLabel = cLbl
		rightReserved += 106
	end

	local titleLabel = ChunkyUI.createLabel({
		name = "Title",
		text = props.title,
		size = UDim2.new(1, -(titleLeftOffset + rightReserved), 1, -4),
		position = UDim2.new(0, titleLeftOffset, 0, 1),
		textColor = Palette.Colors.SailCream,
		textSize = 19,
		font = Palette.Fonts.Heading,
		xAlign = Enum.TextXAlignment.Left,
		parent = header,
		zIndex = z + 2,
		stroke = true,
	})
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd

	local closeBtn = ChunkyUI.createGlossyButton({
		name = "CloseBtn",
		text = "X",
		size = UDim2.fromOffset(36, 34),
		position = UDim2.new(1, -8, 0.5, -1),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.CloseRed,
		textSize = 16,
		parent = header,
		zIndex = z + 3,
		onClick = props.onClose,
	})
	-- Invisible expanded touch hitbox so closing scaled modals on mobile phones is effortless with one thumb!
	if props.onClose then
		local hitPad = Instance.new("TextButton")
		hitPad.Name = "CloseTouchPad"
		hitPad.Size = UDim2.fromOffset(52, 48)
		hitPad.Position = UDim2.fromScale(0.5, 0.5)
		hitPad.AnchorPoint = Vector2.new(0.5, 0.5)
		hitPad.BackgroundTransparency = 1
		hitPad.Text = ""
		hitPad.ZIndex = z + 4
		hitPad.Parent = closeBtn
		hitPad.Activated:Connect(function()
			playUiClick()
			if props.onClose then
				props.onClose()
			end
		end)
	end

	return header, titleLabel, counterLabel, searchBox
end

-- Crisp 0px Square Pixel Icon Tile for Bottom Voxel Dock & Mobile Drawer
function ChunkyUI.createIconTile(props: {
	name: string,
	icon: string,
	icon3D: string?,
	label: string,
	keyHint: string?,
	color: Color3,
	size: UDim2?,
	parent: Instance,
	zIndex: number?,
	onClick: () -> (),
}): (TextButton, TextLabel, TextLabel)
	local z = props.zIndex or 12
	local btn = Instance.new("TextButton")
	btn.Name = props.name
	btn.Size = props.size or UDim2.fromOffset(48, 48)
	btn.BackgroundColor3 = props.color
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = z
	btn.Parent = props.parent
	local st = ChunkyUI.addStroke(btn, 2.4, Palette.Colors.OutlineDark)

	local topEdge = Instance.new("Frame")
	topEdge.Name = "PixelTopEdge"
	topEdge.Size = UDim2.new(1, 0, 0, 2)
	topEdge.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	topEdge.BackgroundTransparency = 0.74
	topEdge.BorderSizePixel = 0
	topEdge.ZIndex = z + 1
	topEdge.Parent = btn

	local botEdge = Instance.new("Frame")
	botEdge.Name = "PixelBottomEdge"
	botEdge.Size = UDim2.new(1, 0, 0, 3)
	botEdge.Position = UDim2.new(0, 0, 1, -3)
	botEdge.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	botEdge.BackgroundTransparency = 0.64
	botEdge.BorderSizePixel = 0
	botEdge.ZIndex = z + 1
	botEdge.Parent = btn

	local iconCam: Camera? = nil
	local iconRestCF: CFrame? = nil
	local iconHoverCF: CFrame? = nil

	if type(props.icon3D) == "string" and props.icon3D ~= "" then
		local vp = Instance.new("ViewportFrame")
		vp.Name = "Icon3DViewport"
		vp.Size = UDim2.new(1, -6, 1, -16)
		vp.Position = UDim2.new(0, 3, 0, 2)
		vp.BackgroundTransparency = 1
		vp.BorderSizePixel = 0
		vp.ZIndex = z + 2
		vp.Parent = btn

		local model, viewDir, zoomMult = HudIconBuilder.build(props.icon3D)
		local center, dist, baseDir = ChunkyUI.setViewportModel(vp, model, viewDir, zoomMult)
		local cam = vp.CurrentCamera
		if cam and center and dist and baseDir then
			iconCam = cam
			iconRestCF = CFrame.lookAt(center + baseDir * dist, center)
			local spunDir = (CFrame.Angles(0, math.rad(32), 0):VectorToWorldSpace(baseDir)).Unit
			iconHoverCF = CFrame.lookAt(center + spunDir * (dist * 0.94), center)
		end
	else
		local iconLbl = ChunkyUI.createLabel({
			name = "Icon",
			text = props.icon,
			size = UDim2.new(1, 0, 0, 26),
			position = UDim2.new(0, 0, 0, 3),
			textColor = Palette.Colors.SailCream,
			textSize = 20,
			font = Palette.Fonts.Body,
			parent = btn,
			zIndex = z + 2,
			stroke = true,
		})
		local _ = iconLbl
	end

	local titleLbl = ChunkyUI.createLabel({
		name = "Label",
		text = props.label,
		size = UDim2.new(1, -2, 0, 14),
		position = UDim2.new(0, 1, 1, -16),
		textColor = Palette.Colors.SailCream,
		textSize = 9,
		font = Palette.Fonts.Body,
		parent = btn,
		zIndex = z + 2,
		stroke = true,
	})
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	if props.keyHint and props.keyHint ~= "" then
		local kTag = ChunkyUI.createLabel({
			name = "KeyTag",
			text = props.keyHint,
			size = UDim2.fromOffset(15, 13),
			position = UDim2.new(0, 2, 0, 2),
			textColor = Palette.Colors.HarborBrass,
			textSize = 8,
			font = Palette.Fonts.Heading,
			parent = btn,
			zIndex = z + 3,
			stroke = true,
		})
		kTag.BackgroundTransparency = 0.1
		kTag.BackgroundColor3 = Palette.Colors.DarkInnerBg
		ChunkyUI.addStroke(kTag, 1.2, Palette.Colors.OutlineDark)
	end

	-- Square Pixel Notification Badge (hidden by default!)
	local badge = ChunkyUI.createLabel({
		name = "Badge",
		text = "!",
		size = UDim2.fromOffset(22, 15),
		position = UDim2.new(1, 3, 0, -5),
		anchorPoint = Vector2.new(1, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 9,
		font = Palette.Fonts.Heading,
		parent = btn,
		zIndex = z + 4,
		stroke = true,
	})
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = Palette.Colors.CloseRed
	badge.Visible = false
	ChunkyUI.addStroke(badge, 1.8, Palette.Colors.OutlineDark)

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = btn
	btn.MouseEnter:Connect(function()
		st.Color = Palette.Colors.HarborBrass
		topEdge.BackgroundTransparency = 0.54
		if iconCam and iconCam.Parent and iconHoverCF then
			TweenService:Create(iconCam, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = iconHoverCF,
			}):Play()
		end
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.93 }):Play()
		botEdge.Visible = false
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		botEdge.Visible = true
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		st.Color = Palette.Colors.OutlineDark
		topEdge.BackgroundTransparency = 0.74
		botEdge.Visible = true
		if iconCam and iconCam.Parent and iconRestCF then
			TweenService:Create(iconCam, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = iconRestCF,
			}):Play()
		end
	end)
	btn.Activated:Connect(function()
		props.onClick()
		playUiClick()
	end)

	return btn, titleLbl, badge
end

-- Flat Pixel Wide Banner Button (for Mobile Drawer or Featured Bars)
function ChunkyUI.createBannerButton(props: {
	name: string,
	icon: string,
	label: string,
	keyHint: string?,
	color: Color3,
	size: UDim2,
	parent: Instance,
	zIndex: number?,
	onClick: () -> (),
}): (TextButton, TextLabel, TextLabel)
	local z = props.zIndex or 12
	local btn = Instance.new("TextButton")
	btn.Name = props.name
	btn.Size = props.size
	btn.BackgroundColor3 = props.color
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = z
	btn.Parent = props.parent
	local st = ChunkyUI.addStroke(btn, 2.4, Palette.Colors.OutlineDark)

	local topEdge = Instance.new("Frame")
	topEdge.Size = UDim2.new(1, 0, 0, 2)
	topEdge.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	topEdge.BackgroundTransparency = 0.74
	topEdge.BorderSizePixel = 0
	topEdge.ZIndex = z + 1
	topEdge.Parent = btn

	local botEdge = Instance.new("Frame")
	botEdge.Size = UDim2.new(1, 0, 0, 3)
	botEdge.Position = UDim2.new(0, 0, 1, -3)
	botEdge.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	botEdge.BackgroundTransparency = 0.64
	botEdge.BorderSizePixel = 0
	botEdge.ZIndex = z + 1
	botEdge.Parent = btn

	ChunkyUI.createLabel({
		name = "Icon",
		text = props.icon,
		size = UDim2.fromOffset(24, 24),
		position = UDim2.new(0, 7, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		textColor = Palette.Colors.SailCream,
		textSize = 17,
		font = Palette.Fonts.Body,
		parent = btn,
		zIndex = z + 2,
		stroke = true,
	})

	local hasKey = props.keyHint ~= nil and props.keyHint ~= ""
	local titleLbl = ChunkyUI.createLabel({
		name = "Label",
		text = props.label,
		size = UDim2.new(1, if hasKey then -56 else -36, 1, 0),
		position = UDim2.new(0, 33, 0, 0),
		textColor = Palette.Colors.SailCream,
		textSize = 11,
		font = Palette.Fonts.Heading,
		xAlign = Enum.TextXAlignment.Left,
		parent = btn,
		zIndex = z + 2,
		stroke = true,
	})
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	if hasKey and props.keyHint then
		local kTag = ChunkyUI.createLabel({
			name = "KeyTag",
			text = props.keyHint,
			size = UDim2.fromOffset(18, 16),
			position = UDim2.new(1, -6, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			textColor = Palette.Colors.HarborBrass,
			textSize = 9,
			font = Palette.Fonts.Heading,
			parent = btn,
			zIndex = z + 3,
			stroke = true,
		})
		kTag.BackgroundTransparency = 0.1
		kTag.BackgroundColor3 = Palette.Colors.DarkInnerBg
		ChunkyUI.addStroke(kTag, 1.4, Palette.Colors.OutlineDark)
	end

	local badge = ChunkyUI.createLabel({
		name = "Badge",
		text = "1!",
		size = UDim2.fromOffset(24, 16),
		position = UDim2.new(1, 4, 0, -6),
		anchorPoint = Vector2.new(1, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 9,
		font = Palette.Fonts.Heading,
		parent = btn,
		zIndex = z + 4,
		stroke = true,
	})
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = Palette.Colors.CloseRed
	badge.Visible = false
	ChunkyUI.addStroke(badge, 1.8, Palette.Colors.OutlineDark)

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = btn
	btn.MouseEnter:Connect(function()
		st.Color = Palette.Colors.HarborBrass
		playUiHover()
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.95 }):Play()
		botEdge.Visible = false
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		botEdge.Visible = true
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		st.Color = Palette.Colors.OutlineDark
		botEdge.Visible = true
	end)
	btn.Activated:Connect(function()
		props.onClick()
		playUiClick()
	end)

	return btn, titleLbl, badge
end

-- Flat Retro Pixel-RPG Detached Right-Side Rarity Tab (0px square box + 4px left rarity accent pip!)
function ChunkyUI.createDetachedTab(props: {
	name: string,
	text: string,
	color: Color3,
	size: UDim2,
	parent: Instance,
	layoutOrder: number?,
	zIndex: number?,
	onClick: () -> (),
}): TextButton
	local z = props.zIndex or 27
	local btn = Instance.new("TextButton")
	btn.Name = props.name
	btn.Size = props.size
	btn.BackgroundColor3 = props.color
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.FontFace = Palette.Fonts.Heading
	btn.Text = props.text
	btn.TextColor3 = Palette.Colors.SailCream
	btn.TextSize = 13
	btn.TextTruncate = Enum.TextTruncate.AtEnd
	btn.LayoutOrder = props.layoutOrder or 1
	btn.ZIndex = z
	btn.Parent = props.parent
	local st = ChunkyUI.addStroke(btn, 2.4, Palette.Colors.OutlineDark)
	ChunkyUI.addTextStroke(btn, 1.8, Palette.Colors.OutlineDark)

	local topEdge = Instance.new("Frame")
	topEdge.Name = "PixelTopEdge"
	topEdge.Size = UDim2.new(1, 0, 0, 2)
	topEdge.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	topEdge.BackgroundTransparency = 0.74
	topEdge.BorderSizePixel = 0
	topEdge.ZIndex = z + 1
	topEdge.Parent = btn

	local botEdge = Instance.new("Frame")
	botEdge.Name = "PixelBottomEdge"
	botEdge.Size = UDim2.new(1, 0, 0, 3)
	botEdge.Position = UDim2.new(0, 0, 1, -3)
	botEdge.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	botEdge.BackgroundTransparency = 0.64
	botEdge.BorderSizePixel = 0
	botEdge.ZIndex = z + 1
	botEdge.Parent = btn

	-- Crisp 4px pixel accent pip on left edge
	local pip = Instance.new("Frame")
	pip.Name = "RarityPip"
	pip.Size = UDim2.new(0, 4, 1, -8)
	pip.Position = UDim2.new(0, 4, 0.5, 0)
	pip.AnchorPoint = Vector2.new(0, 0.5)
	pip.BackgroundColor3 = props.color
	pip.BorderSizePixel = 0
	pip.ZIndex = z + 1
	pip.Parent = btn

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = btn
	local prevCol = Palette.Colors.OutlineDark
	btn.MouseEnter:Connect(function()
		prevCol = st.Color
		st.Color = Palette.Colors.HarborBrass
		playUiHover()
	end)
	btn.MouseLeave:Connect(function()
		st.Color = prevCol
		TweenService:Create(uiScale, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	end)
	btn.Activated:Connect(function()
		props.onClick()
		playUiClick()
	end)

	return btn
end

local function computeAuraAccentColor(rarityColor: Color3, rarityName: string?): Color3
	if rarityName == "Mythic" then
		return Color3.fromRGB(218, 146, 255) -- Radiant cosmic violet-lavender glow!
	elseif rarityName == "Legendary" then
		return Color3.fromRGB(255, 240, 152) -- Warm sunlit gold crest highlight
	elseif rarityName == "Epic" then
		return Color3.fromRGB(255, 98, 88) -- Fiery crimson-scarlet highlight
	elseif rarityName == "Rare" then
		return Color3.fromRGB(118, 224, 255) -- Cool ocean sky highlight
	end
	return lighten(rarityColor, 0.42)
end

local function darkenColor(c: Color3, factor: number): Color3
	return Color3.new(c.R * factor, c.G * factor, c.B * factor)
end

-- Layered Animated UI VFX Card / Stage Aura (soft radial nebula bloom, diagonal shimmer wave & rising sparkle motes — zero blocky rectangles!)
function ChunkyUI.addCardAura(
	parent: GuiObject,
	rarityColor: Color3,
	opts: {
		sunburst: boolean?,
		slash: boolean?,
		rainbow: boolean?,
		rarity: string?,
		zIndex: number?,
		isSilhouette: boolean?,
		spinSpeed: number?,
		cornerRadius: UDim?,
	}?
): Frame
	local o = opts or {}
	local z = o.zIndex or (parent.ZIndex + 1)
	local isSil = o.isSilhouette == true
	local isMythic = (o.rainbow == true) or (o.rarity == "Mythic")
	local isHigh = (o.slash == true) or isMythic or (o.rarity == "Epic") or (o.rarity == "Legendary")
	local accentCol = computeAuraAccentColor(rarityColor, o.rarity)

	local aura = Instance.new("Frame")
	aura.Name = "AuraLayer"
	aura.Size = UDim2.fromScale(1, 1)
	aura.BackgroundTransparency = 1
	aura.ClipsDescendants = true
	aura.ZIndex = z
	aura.Parent = parent

	-- 1. Smooth Atmospheric Rarity Gradient Backdrop (deep obsidian top -> glowing rarity base)
	local backdrop = Instance.new("Frame")
	backdrop.Name = "RarityBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	backdrop.BackgroundTransparency = if isSil then 0.88 else 0.34
	backdrop.BorderSizePixel = 0
	backdrop.ZIndex = z
	backdrop.Parent = aura

	local bgGrad = Instance.new("UIGradient")
	bgGrad.Name = "BackdropGradient"
	bgGrad.Rotation = 90
	bgGrad.Color = if isSil
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(14, 18, 26)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(26, 32, 46)),
		})
		else ColorSequence.new({
			ColorSequenceKeypoint.new(0, darkenColor(rarityColor, 0.22)),
			ColorSequenceKeypoint.new(0.58, darkenColor(rarityColor, 0.42)),
			ColorSequenceKeypoint.new(1, darkenColor(rarityColor, 0.72)),
		})
	bgGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(0.55, 0.14),
		NumberSequenceKeypoint.new(1, 0.04),
	})
	bgGrad.Parent = backdrop

	-- 2. Crisp double-bordered inner pixel inset rim
	local innerRim = Instance.new("Frame")
	innerRim.Name = "InnerRim"
	innerRim.Size = UDim2.new(1, -6, 1, -6)
	innerRim.Position = UDim2.fromOffset(3, 3)
	innerRim.BackgroundTransparency = 1
	innerRim.ZIndex = z + 2
	innerRim.Parent = aura
	local rimStroke = Instance.new("UIStroke")
	rimStroke.Thickness = 1.6
	rimStroke.Color = if isSil then Palette.Colors.PixelBorder else lighten(rarityColor, 0.28)
	rimStroke.Transparency = if isSil then 0.32 else 0.30
	rimStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rimStroke.LineJoinMode = Enum.LineJoinMode.Miter
	rimStroke.Parent = innerRim

	local bloomA: ImageLabel? = nil
	local bloomB: ImageLabel? = nil
	local starCore: ImageLabel? = nil
	local shimmer: Frame? = nil
	local motes: { VfxMote } = {}

	-- 3. Soft Radial Nebula Bloom + Starlight Core + Gliding Diagonal Shimmer + Floating Sparkle Motes!
	if o.sunburst ~= false then
		local baseBloomT = if isSil then 0.84 elseif isMythic then 0.46 elseif isHigh then 0.54 else 0.68
		local baseCoreT = if isSil then 0.88 elseif isMythic then 0.42 elseif isHigh then 0.52 else 0.70

		local bA = Instance.new("ImageLabel")
		bA.Name = "AuraBloomA"
		bA.Size = UDim2.fromScale(1.38, 1.38)
		bA.Position = UDim2.fromScale(0.5, 0.44)
		bA.AnchorPoint = Vector2.new(0.5, 0.5)
		bA.BackgroundTransparency = 1
		bA.Image = SOFT_NEBULA_TEX
		bA.ImageColor3 = if isSil then Color3.fromRGB(110, 132, 164) else lighten(rarityColor, 0.22)
		bA.ImageTransparency = baseBloomT
		bA.ScaleType = Enum.ScaleType.Fit
		bA.Rotation = math.random(0, 359)
		bA.ZIndex = z
		bA.Parent = aura
		bloomA = bA

		-- Secondary counter-rotating nebula layer (vibrant bioluminescent cyan on Mythic cards!)
		local bB = Instance.new("ImageLabel")
		bB.Name = "AuraBloomB"
		bB.Size = UDim2.fromScale(1.16, 1.16)
		bB.Position = UDim2.fromScale(0.5, 0.44)
		bB.AnchorPoint = Vector2.new(0.5, 0.5)
		bB.BackgroundTransparency = 1
		bB.Image = SOFT_NEBULA_TEX
		bB.ImageColor3 = accentCol
		bB.ImageTransparency = baseBloomT + 0.08
		bB.ScaleType = Enum.ScaleType.Fit
		bB.Rotation = math.random(0, 359)
		bB.Visible = (not isSil) and (isMythic or o.rarity == "Legendary" or o.rarity == "Epic")
		bB.ZIndex = z
		bB.Parent = aura
		bloomB = bB

		-- Soft radiant starlight halo centered right behind the 3D fish
		local sCore = Instance.new("ImageLabel")
		sCore.Name = "AuraStarCore"
		sCore.Size = UDim2.fromScale(0.92, 0.92)
		sCore.Position = UDim2.fromScale(0.5, 0.44)
		sCore.AnchorPoint = Vector2.new(0.5, 0.5)
		sCore.BackgroundTransparency = 1
		sCore.Image = SOFT_SPARKLE_TEX
		sCore.ImageColor3 = if isSil then Color3.fromRGB(140, 162, 196) else lighten(accentCol, 0.28)
		sCore.ImageTransparency = baseCoreT
		sCore.ScaleType = Enum.ScaleType.Fit
		sCore.Rotation = math.random(0, 359)
		sCore.ZIndex = z
		sCore.Parent = aura
		starCore = sCore

		-- Sleek diagonal feathered light-wave shimmer sweeping cleanly across the card
		local sh = Instance.new("Frame")
		sh.Name = "ShimmerSweep"
		sh.Size = UDim2.fromScale(0.38, 1.75)
		sh.Position = UDim2.fromScale(-0.6, 0.5)
		sh.AnchorPoint = Vector2.new(0.5, 0.5)
		sh.Rotation = 22
		sh.BackgroundColor3 = lighten(accentCol, 0.45)
		sh.BackgroundTransparency = 0
		sh.BorderSizePixel = 0
		sh.Visible = not isSil
		sh.ZIndex = z + 1
		sh.Parent = aura
		local shGrad = Instance.new("UIGradient")
		shGrad.Name = "ShimmerGrad"
		shGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.35, 0.82),
			NumberSequenceKeypoint.new(0.50, if isMythic then 0.62 elseif isHigh then 0.68 else 0.78),
			NumberSequenceKeypoint.new(0.65, 0.82),
			NumberSequenceKeypoint.new(1, 1),
		})
		shGrad.Parent = sh
		shimmer = sh

		-- Floating rising sparkle/ember/stardust VFX motes!
		local motesLayer = Instance.new("Frame")
		motesLayer.Name = "VfxMotesLayer"
		motesLayer.Size = UDim2.fromScale(1, 1)
		motesLayer.BackgroundTransparency = 1
		motesLayer.ZIndex = z + 1
		motesLayer.Parent = aura

		local moteCount = if isMythic then 8 elseif isHigh then 6 elseif o.rarity == "Rare" then 5 else 3
		for mIdx = 1, moteCount do
			local useAccent = (mIdx % 2 == 0)
			local img = Instance.new("ImageLabel")
			img.Name = "Mote_" .. tostring(mIdx)
			img.BackgroundTransparency = 1
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.Image = SOFT_SPARKLE_TEX
			img.ImageColor3 = if isSil
				then Color3.fromRGB(142, 164, 198)
				elseif useAccent then lighten(accentCol, 0.20)
				else lighten(rarityColor, 0.45)
			img.ImageTransparency = 0.5
			img.Size = UDim2.fromOffset(10, 10)
			img.ZIndex = z + 1
			img.Parent = motesLayer

			table.insert(motes, {
				img = img,
				baseX = 0.12 + ((mIdx - 0.5) / moteCount) * 0.76,
				speed = (if isMythic then 0.34 elseif isHigh then 0.28 else 0.20) + (mIdx % 3) * 0.05,
				swayAmp = 0.045 + (mIdx % 2) * 0.025,
				swayFreq = 1.6 + (mIdx % 3) * 0.55,
				phase = (mIdx - 1) / moteCount + math.random() * 0.15,
				baseSize = if isMythic then (12 + (mIdx % 3) * 4) elseif isHigh then (10 + (mIdx % 3) * 3) else (8 + (mIdx % 2) * 3),
				isAccent = useAccent,
			})
		end

		table.insert(activeAuraVfx, {
			aura = aura,
			bloomA = bloomA,
			bloomB = bloomB,
			starCore = starCore,
			shimmer = shimmer,
			motes = motes,
			phase = math.random() * 6.283,
			sweepSpeed = if isMythic then 0.92 elseif isHigh then 0.72 else 0.52,
			isMythic = isMythic,
			isSilhouette = isSil,
			baseBloomT = baseBloomT,
			baseCoreT = baseCoreT,
		})
		ensureAuraVfxLoop()
	end

	-- Crisp flat pixel corner accent squares on Epic/Legendary/Mythic cards
	if o.slash then
		ChunkyUI.addPixelCornerDots(aura, lighten(rarityColor, 0.35), z + 2)
	end

	return aura
end

-- Dynamically re-tint an existing animated AuraLayer (used by Fish Index Inspector PreviewStage & CatchPopup!)
function ChunkyUI.tintCardAura(parent: GuiObject, rarityColor: Color3, isSilhouette: boolean, rarityName: string?)
	local aura = parent:FindFirstChild("AuraLayer")
	if not aura then
		return
	end
	local isMythic = (rarityName == "Mythic")
	local isHigh = isMythic or (rarityName == "Legendary") or (rarityName == "Epic")
	local accentCol = computeAuraAccentColor(rarityColor, rarityName)

	local innerRim = aura:FindFirstChild("InnerRim")
	local rimStroke = if innerRim then innerRim:FindFirstChildOfClass("UIStroke") else nil
	if rimStroke then
		rimStroke.Color = if isSilhouette then Palette.Colors.PixelBorder else lighten(rarityColor, 0.28)
		rimStroke.Transparency = if isSilhouette then 0.32 else 0.30
	end
	local backdrop = aura:FindFirstChild("RarityBackdrop")
	if backdrop and backdrop:IsA("Frame") then
		backdrop.BackgroundTransparency = if isSilhouette then 0.88 else 0.34
		local bgGrad = backdrop:FindFirstChild("BackdropGradient")
		if bgGrad and bgGrad:IsA("UIGradient") then
			bgGrad.Color = if isSilhouette
				then ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(14, 18, 26)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(26, 32, 46)),
				})
				else ColorSequence.new({
					ColorSequenceKeypoint.new(0, darkenColor(rarityColor, 0.22)),
					ColorSequenceKeypoint.new(0.58, darkenColor(rarityColor, 0.42)),
					ColorSequenceKeypoint.new(1, darkenColor(rarityColor, 0.72)),
				})
		end
	end
	local bA = aura:FindFirstChild("AuraBloomA")
	if bA and bA:IsA("ImageLabel") then
		bA.ImageColor3 = if isSilhouette then Color3.fromRGB(110, 132, 164) else lighten(rarityColor, 0.22)
	end
	local bB = aura:FindFirstChild("AuraBloomB")
	if bB and bB:IsA("ImageLabel") then
		bB.ImageColor3 = accentCol
		bB.Visible = (not isSilhouette) and isHigh
	end
	local sCore = aura:FindFirstChild("AuraStarCore")
	if sCore and sCore:IsA("ImageLabel") then
		sCore.ImageColor3 = if isSilhouette then Color3.fromRGB(140, 162, 196) else lighten(accentCol, 0.28)
	end
	local sh = aura:FindFirstChild("ShimmerSweep")
	if sh and sh:IsA("Frame") then
		sh.BackgroundColor3 = lighten(accentCol, 0.45)
	end
	local motesLayer = aura:FindFirstChild("VfxMotesLayer")
	if motesLayer then
		for idx, ch in ipairs(motesLayer:GetChildren()) do
			if ch:IsA("ImageLabel") then
				local useAcc = (idx % 2 == 0)
				ch.ImageColor3 = if isSilhouette
					then Color3.fromRGB(142, 164, 198)
					elseif useAcc then lighten(accentCol, 0.20)
					else lighten(rarityColor, 0.45)
			end
		end
	end
	for _, entry in ipairs(activeAuraVfx) do
		if entry.aura == aura then
			entry.isMythic = isMythic
			entry.isSilhouette = isSilhouette
			entry.sweepSpeed = if isMythic then 0.92 elseif isHigh then 0.72 else 0.52
			entry.baseBloomT = if isSilhouette then 0.84 elseif isMythic then 0.46 elseif isHigh then 0.54 else 0.68
			entry.baseCoreT = if isSilhouette then 0.88 elseif isMythic then 0.42 elseif isHigh then 0.52 else 0.70
			break
		end
	end
end

-- Responsive UIGridLayout column fitter (auto-snaps cleanly on Phone, Tablet, Desktop & Ultrawide!)
function ChunkyUI.bindResponsiveGrid(
	scroll: ScrollingFrame,
	grid: UIGridLayout,
	opts: {
		minCols: number,
		maxCols: number,
		targetCellWidth: number,
		aspectRatio: number,
		padX: number?,
		padY: number?,
	}
): () -> ()
	local padX = opts.padX or 6
	local padY = opts.padY or 6
	grid.CellPadding = UDim2.fromOffset(padX, padY)

	local function recalc()
		local availW = scroll.AbsoluteSize.X - scroll.ScrollBarThickness - 6
		if availW <= 40 then
			return
		end
		local cols = math.clamp(
			math.floor((availW + padX) / (opts.targetCellWidth + padX) + 0.35),
			opts.minCols,
			opts.maxCols
		)
		local cellW = math.floor((availW - padX * (cols - 1)) / cols)
		cellW = math.max(68, cellW)
		local cellH = math.floor(cellW * opts.aspectRatio)
		grid.CellSize = UDim2.fromOffset(cellW, cellH)
	end

	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(recalc)
	task.defer(recalc)
	return recalc
end

-- 3D Fish ViewportFrame helper (supports full color, mutations, silhouette, and optional zoomMult for non-HUD upscaling!)
function ChunkyUI.createFishViewport(props: {
	parent: Instance,
	fishId: string,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	silhouette: boolean?,
	mutationId: string?,
	zIndex: number?,
	zoomMult: number?,
}): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "FishViewport"
	vp.Size = props.size
	vp.Position = props.position or UDim2.fromScale(0.5, 0.5)
	vp.AnchorPoint = props.anchorPoint or Vector2.new(0.5, 0.5)
	vp.BackgroundTransparency = 1
	vp.ZIndex = props.zIndex or 29
	vp.Parent = props.parent

	ChunkyUI.setViewportFish(vp, props.fishId, props.silhouette == true, props.mutationId, props.zoomMult)
	return vp
end

function ChunkyUI.setViewportFish(vp: ViewportFrame, fishId: string, silhouette: boolean, mutationId: string?, zoomMult: number?): (Instance?, Vector3?, number?)
	vp:ClearAllChildren()
	local clone: Instance
	if BrickFishBuilder.hasCustomModel(fishId) or mutationId then
		clone = BrickFishBuilder.build(fishId, mutationId)
	else
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local fishModels = if assets then assets:FindFirstChild("FishModels") else nil
		local template = if fishModels then fishModels:FindFirstChild(fishId) else nil
		if template then
			clone = template:Clone()
		else
			clone = BrickFishBuilder.build(fishId, mutationId)
		end
	end

	local world = Instance.new("WorldModel")
	world.Parent = vp

	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			if silhouette then
				d.Color = Color3.fromRGB(10, 12, 16)
				d.Material = Enum.Material.SmoothPlastic
			end
		elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Highlight") or d:IsA("PointLight") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Attachment") then
			d:Destroy()
		end
	end
	if clone:IsA("BasePart") then
		clone.Anchored = true
		clone.CanCollide = false
		if silhouette then
			clone.Color = Color3.fromRGB(10, 12, 16)
			clone.Material = Enum.Material.SmoothPlastic
		end
	end
	clone.Parent = world

	local cf: CFrame
	local size: Vector3
	if clone:IsA("Model") then
		cf, size = clone:GetBoundingBox()
	elseif clone:IsA("BasePart") then
		cf, size = clone.CFrame, clone.Size
	else
		return nil, nil, nil
	end

	local maxDim = math.max(size.X, size.Y, size.Z, 1.2)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 38
	local tanHalf = math.tan(math.rad(cam.FieldOfView * 0.5))
	local zMult = if type(zoomMult) == "number" and zoomMult > 0 then zoomMult else 1.0
	local sphereDist = (size.Magnitude * 0.5) / tanHalf * (if zMult > 1.0 then 0.82 else 0.86)
	local baseDist = math.max(maxDim * (if zMult > 1.0 then 1.50 else 1.66), sphereDist)
	-- Aspect-aware clip guard so long fish (Whale, Dragon, Marlin, Barracuda) fill the frame boldly without clipping nose/tail!
	local projSpan = math.max(size.X * 0.85, size.Z * 0.85, size.Y * 0.92, 1.1)
	local minClipSafeDist = (projSpan * 0.54) / tanHalf
	local frameDist = if zMult > 1.0 then math.max(minClipSafeDist, baseDist / zMult) else baseDist

	local viewDir = if size.X > size.Y * 1.85
		then Vector3.new(0.64, 0.56, -0.74).Unit
		elseif size.Y > size.Z * 1.25
		then Vector3.new(0.76, 0.14, -0.62).Unit
		else Vector3.new(0.74, 0.22, -0.64).Unit
	cam.CFrame = CFrame.lookAt(cf.Position + viewDir * frameDist, cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam

	if silhouette then
		vp.Ambient = Color3.fromRGB(0, 0, 0)
		vp.LightColor = Color3.fromRGB(0, 0, 0)
		vp.ImageColor3 = Color3.fromRGB(10, 12, 16)
	else
		vp.Ambient = Color3.fromRGB(204, 210, 222)
		vp.LightColor = Color3.fromRGB(255, 252, 246)
		vp.LightDirection = Vector3.new(-1, -1, 0.8)
		vp.ImageColor3 = Color3.fromRGB(255, 255, 255)
	end

	return clone, cf.Position, maxDim
end

-- Generic 3D Model ViewportFrame helper (used by Harbor Shop 3D Rod/Boat/Bag/Net/VIP previews!)
-- Returns (centerPos, frameDist, baseDir) so callers can smoothly orbit on hover!
function ChunkyUI.setViewportModel(
	vp: ViewportFrame,
	model: Instance,
	viewDir: Vector3?,
	zoomMult: number?
): (Vector3?, number?, Vector3?)
	vp:ClearAllChildren()
	local world = Instance.new("WorldModel")
	world.Parent = vp

	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		elseif
			d:IsA("Script")
			or d:IsA("LocalScript")
			or d:IsA("BillboardGui")
			or d:IsA("ParticleEmitter")
			or d:IsA("Highlight")
			or d:IsA("PointLight")
			or d:IsA("ProximityPrompt")
			or d:IsA("LinearVelocity")
			or d:IsA("Beam")
		then
			d:Destroy()
		end
	end
	if model:IsA("BasePart") then
		model.Anchored = true
		model.CanCollide = false
	end
	model.Parent = world

	local cf: CFrame
	local size: Vector3
	if model:IsA("Model") then
		cf, size = model:GetBoundingBox()
	elseif model:IsA("BasePart") then
		cf, size = model.CFrame, model.Size
	else
		return nil, nil, nil
	end

	local maxDim = math.max(size.X, size.Y, size.Z, 1.0)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 38
	local tanHalf = math.tan(math.rad(cam.FieldOfView * 0.5))
	local zMult = if type(zoomMult) == "number" and zoomMult > 0 then zoomMult else 1.0
	local sphereDist = (size.Magnitude * 0.5) / tanHalf * 0.88
	local frameDist = math.max(maxDim * 1.42, sphereDist) / zMult
	local dir = if viewDir and viewDir.Magnitude > 0.01 then viewDir.Unit else Vector3.new(0.72, 0.36, -0.60).Unit
	cam.CFrame = CFrame.lookAt(cf.Position + dir * frameDist, cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam

	vp.Ambient = Color3.fromRGB(208, 214, 226)
	vp.LightColor = Color3.fromRGB(255, 252, 246)
	vp.LightDirection = Vector3.new(-1, -1, 0.8)
	vp.ImageColor3 = Color3.fromRGB(255, 255, 255)

	return cf.Position, frameDist, dir
end

-- Labels default to clean readable Body font (GothamBold); headers/numbers explicitly pass Palette.Fonts.Heading (Arcade)!
function ChunkyUI.createLabel(props: {
	name: string,
	text: string,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	textColor: Color3?,
	textSize: number?,
	font: Font?,
	xAlign: Enum.TextXAlignment?,
	parent: Instance,
	zIndex: number?,
	stroke: boolean?,
}): TextLabel
	local useFont = props.font or Palette.Fonts.Body
	local lbl = Instance.new("TextLabel")
	lbl.Name = props.name
	lbl.Size = props.size
	lbl.Position = props.position or UDim2.new(0, 0, 0, 0)
	lbl.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = useFont
	lbl.Text = props.text
	lbl.TextColor3 = props.textColor or Palette.Colors.SailCream
	lbl.TextSize = scaleLabelSize(props.textSize or 15, useFont)
	lbl.TextXAlignment = props.xAlign or Enum.TextXAlignment.Center
	lbl.TextWrapped = true
	lbl.ZIndex = props.zIndex or 4
	lbl.Parent = props.parent

	if props.stroke then
		ChunkyUI.addTextStroke(lbl, 1.8, Palette.Colors.OutlineDark)
	end

	return lbl
end

function ChunkyUI.addRainbowGradient(inst: GuiObject): UIGradient
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 92, 206)),
		ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 212, 58)),
		ColorSequenceKeypoint.new(0.66, Color3.fromRGB(68, 224, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(186, 102, 255)),
	})
	grad.Parent = inst
	return grad
end

-- Crisp 0px Flat Pixel-RPG Active / Inactive Tab Styling
function ChunkyUI.styleTabButton(btn: TextButton, isActive: boolean, accentColor: Color3, edge: ("Bottom" | "Left")?)
	local inactiveBg = Palette.Colors.DarkCardBg
	btn.BackgroundColor3 = if isActive then accentColor else inactiveBg
	btn.TextColor3 = if isActive then Palette.Colors.SailCream else Palette.Colors.DarkMutedText

	for _, child in ipairs(btn:GetChildren()) do
		if child:IsA("UIStroke") and child.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			child.Color = if isActive then Palette.Colors.HarborBrass else Palette.Colors.OutlineDark
			child.Thickness = if isActive then 2.6 else 2.2
		end
	end

	local indicator = btn:FindFirstChild("ActiveTabBar") :: Frame?
	if not indicator then
		indicator = Instance.new("Frame")
		indicator.Name = "ActiveTabBar"
		indicator.BackgroundColor3 = Palette.Colors.HarborBrass
		indicator.BorderSizePixel = 0
		indicator.ZIndex = btn.ZIndex + 2
		indicator.Parent = btn
	end
	if edge == "Left" then
		indicator.Size = UDim2.new(0, 4, 0.72, 0)
		indicator.Position = UDim2.new(0, 2, 0.5, 0)
		indicator.AnchorPoint = Vector2.new(0, 0.5)
	else
		indicator.Size = UDim2.new(1, -6, 0, 3)
		indicator.Position = UDim2.new(0.5, 0, 1, -3)
		indicator.AnchorPoint = Vector2.new(0.5, 1)
	end
	indicator.Visible = isActive
end

-- Crisp square pixel notification block on actionable tabs!
function ChunkyUI.setTabDot(btn: TextButton, visible: boolean, dotColor: Color3?)
	local dot = btn:FindFirstChild("TabNotifyDot") :: Frame?
	if not dot then
		dot = Instance.new("Frame")
		dot.Name = "TabNotifyDot"
		dot.Size = UDim2.fromOffset(9, 9)
		dot.Position = UDim2.new(1, -4, 0, 4)
		dot.AnchorPoint = Vector2.new(1, 0)
		dot.BorderSizePixel = 0
		dot.ZIndex = btn.ZIndex + 3
		dot.Parent = btn
		ChunkyUI.addStroke(dot, 1.6, Palette.Colors.OutlineDark)
	end
	dot.BackgroundColor3 = dotColor or Palette.Colors.Success
	dot.Visible = visible
end

-- Crisp flat pixel scrollbar across every ScrollingFrame (touch-friendly thickness + clean bottom breathing room!)
function ChunkyUI.styleScrollFrame(scroll: ScrollingFrame)
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	scroll.ScrollBarThickness = if isTouch then 8 else 6
	scroll.ScrollBarImageColor3 = Palette.Colors.PixelCorner
	scroll.ScrollBarImageTransparency = 0.15
	scroll.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	if not scroll:FindFirstChildOfClass("UIPadding") then
		local pad = Instance.new("UIPadding")
		pad.PaddingBottom = UDim.new(0, 10)
		pad.Parent = scroll
	end
end

-- Universal Safe-Area Viewport Fit Scaler:
-- Computes proportional scale & safe vertical center beneath Roblox's top-left CoreUI inset so every modal/popup
-- stays 100% crisp, uncrushed, and unclipped from 667x375 compact phones up to 4K desktops!
function ChunkyUI.computeSafeFitScale(
	designW: number,
	designH: number,
	opts: { minScale: number?, maxScale: number?, sidePad: number?, bottomPad: number?, extraTopPad: number? }?
): (number, number, number, number, number)
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local vpW = math.max(320, vp.X)
	local vpH = math.max(240, vp.Y)

	local insetY = 48
	local okInset, topLeftInset = pcall(function()
		return GuiService:GetGuiInset()
	end)
	if okInset and typeof(topLeftInset) == "Vector2" then
		insetY = math.clamp(math.floor(topLeftInset.Y), 36, 68)
	end

	local sidePad = if opts and opts.sidePad then opts.sidePad else 12
	local bottomPad = if opts and opts.bottomPad then opts.bottomPad else 10
	local extraTop = if opts and opts.extraTopPad then opts.extraTopPad else 4
	local topSafeY = insetY + extraTop

	local availW = math.max(240, vpW - sidePad * 2)
	local availH = math.max(180, vpH - topSafeY - bottomPad)

	local minS = if opts and opts.minScale then opts.minScale else 0.44
	local maxS = if opts and opts.maxScale then opts.maxScale else 1.0
	local scale = math.clamp(math.min(availW / math.max(1, designW), availH / math.max(1, designH)), minS, maxS)
	local safeCenterY = math.floor(topSafeY + availH * 0.5 + 0.5)
	return scale, safeCenterY, topSafeY, availW, availH
end

-- Binds a standalone modal/popup Frame + UIScale to live ViewportSize & TopbarInset changes!
function ChunkyUI.bindViewportFit(
	target: GuiObject,
	scaleObj: UIScale,
	designW: number,
	designH: number,
	opts: { minScale: number?, maxScale: number?, centerInSafeArea: boolean?, bottomPad: number?, sidePad: number? }?
): () -> number
	local lastScale = 1.0
	local function update()
		local sc, safeCenterY = ChunkyUI.computeSafeFitScale(designW, designH, opts)
		lastScale = sc
		scaleObj.Scale = sc
		if opts == nil or opts.centerInSafeArea ~= false then
			target.Position = UDim2.new(0.5, 0, 0, safeCenterY)
			target.AnchorPoint = Vector2.new(0.5, 0.5)
		end
	end
	local function hookCam()
		local cam = workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(update)
		end
		update()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCam)
	pcall(function()
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(update)
	end)
	hookCam()
	return function()
		return lastScale
	end
end

-- Mutation animated gradient palettes (sweeping UIGradient driven by the single shared RenderStepped loop!)
local MUTATION_GRAD_PALETTES: { [string]: { Color3 } } = {
	Shiny = {
		Color3.fromRGB(168, 224, 255),
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(78, 224, 255),
	},
	Golden = {
		Color3.fromRGB(218, 134, 18),
		Color3.fromRGB(255, 214, 48),
		Color3.fromRGB(255, 252, 204),
	},
	Giant = {
		Color3.fromRGB(224, 72, 22),
		Color3.fromRGB(255, 146, 38),
		Color3.fromRGB(255, 228, 96),
	},
	Glitched = {
		Color3.fromRGB(0, 255, 228),
		Color3.fromRGB(255, 48, 216),
		Color3.fromRGB(238, 255, 255),
	},
	Rainbow = {
		Color3.fromRGB(255, 92, 142),
		Color3.fromRGB(255, 224, 72),
		Color3.fromRGB(78, 236, 255),
	},
}

function ChunkyUI.clearMutationGradient(target: Instance?)
	if not target then
		return
	end
	local old = target:FindFirstChild("MutatedAnimGradient")
	if old then
		old:Destroy()
	end
end

function ChunkyUI.applyMutationGradient(
	target: Instance?,
	mutationOrList: (string | { string })?,
	opts: { rotation: number?, speed: number? }?
): UIGradient?
	if not target then
		return nil
	end

	local mut1: string? = nil
	local mut2: string? = nil
	if type(mutationOrList) == "string" and mutationOrList ~= "" then
		mut1 = mutationOrList
	elseif type(mutationOrList) == "table" and #mutationOrList > 0 then
		mut1 = if type(mutationOrList[1]) == "string" then mutationOrList[1] else nil
		mut2 = if type(mutationOrList[2]) == "string" then mutationOrList[2] else nil
	end
	if not mut1 or not MUTATION_GRAD_PALETTES[mut1] then
		ChunkyUI.clearMutationGradient(target)
		return nil
	end

	local rot = if opts and opts.rotation then opts.rotation else 18
	local spd = if opts and opts.speed then opts.speed else 1.25
	local gradKey = string.format("%s|%s|%.1f|%.2f", mut1, tostring(mut2 or ""), rot, spd)
	local existing = target:FindFirstChild("MutatedAnimGradient")
	if existing and existing:IsA("UIGradient") and existing:GetAttribute("_MutGradKey") == gradKey then
		return existing
	end
	ChunkyUI.clearMutationGradient(target)

	local rot = if opts and opts.rotation then opts.rotation else 18
	local spd = if opts and opts.speed then opts.speed else 1.25
	local mode: "Sweep" | "Rainbow" | "Glitched" = if mut1 == "Rainbow" or mut2 == "Rainbow"
		then "Rainbow"
		elseif mut1 == "Glitched" or mut2 == "Glitched" then "Glitched"
		else "Sweep"

	local pixEntry = if target:GetAttribute("_HasPixelChrome") == true and target:IsA("UIStroke") then pixelChromeRegistry[target] else nil
	if pixEntry then
		table.insert(activeMutGradients, {
			grad = nil,
			pixelEntry = pixEntry,
			target = target,
			mutId = mut1,
			mutId2 = mut2,
			speed = spd,
			phase = (math.random() * 1.9),
			mode = mode,
		})
		ensureAuraVfxLoop()
		return nil
	end

	local gradKey = string.format("%s|%s|%.1f|%.2f", mut1, tostring(mut2 or ""), rot, spd)
	local grad = Instance.new("UIGradient")
	grad.Name = "MutatedAnimGradient"
	grad.Rotation = rot
	grad:SetAttribute("_MutGradKey", gradKey)

	local p1 = MUTATION_GRAD_PALETTES[mut1]
	local p2 = if mut2 then MUTATION_GRAD_PALETTES[mut2] else nil
	if mode == "Rainbow" then
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 94, 138)),
			ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 218, 66)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(76, 244, 174)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(82, 186, 255)),
			ColorSequenceKeypoint.new(1.00, Color3.fromRGB(224, 108, 255)),
		})
	elseif p2 then
		-- Dual-mutation blended shimmer!
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, p1[1]),
			ColorSequenceKeypoint.new(0.25, p1[3]),
			ColorSequenceKeypoint.new(0.50, p2[2]),
			ColorSequenceKeypoint.new(0.75, p2[3]),
			ColorSequenceKeypoint.new(1.00, p1[1]),
		})
	else
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, p1[1]),
			ColorSequenceKeypoint.new(0.32, p1[2]),
			ColorSequenceKeypoint.new(0.52, p1[3]),
			ColorSequenceKeypoint.new(0.72, p1[2]),
			ColorSequenceKeypoint.new(1.00, p1[1]),
		})
	end

	grad.Parent = target
	table.insert(activeMutGradients, {
		grad = grad,
		target = target,
		mutId = mut1,
		mutId2 = mut2,
		speed = if opts and opts.speed then opts.speed else 1.25,
		phase = (math.random() * 1.9),
		mode = mode,
	})
	ensureAuraVfxLoop()
	return grad
end

-- ============================================================================
-- Sleek Modern Maritime Dark-Navy Glass HUD Builders (Reference Images 1 & 2)
-- ============================================================================

function ChunkyUI.attachHudIcon3D(
	parent: Instance,
	iconId: string,
	size: UDim2,
	position: UDim2,
	anchorPoint: Vector2?,
	zIndex: number?
): (ViewportFrame, Camera?, CFrame?, CFrame?)
	local vp = Instance.new("ViewportFrame")
	vp.Name = "HudIcon3D_" .. iconId
	vp.Size = size
	vp.Position = position
	vp.AnchorPoint = anchorPoint or Vector2.new(0, 0.5)
	vp.BackgroundTransparency = 1
	vp.BorderSizePixel = 0
	vp.ZIndex = zIndex or 12
	vp.Parent = parent

	local model, viewDir, zoomMult = HudIconBuilder.build(iconId)
	local center, dist, baseDir = ChunkyUI.setViewportModel(vp, model, viewDir, zoomMult)
	local cam = vp.CurrentCamera
	if cam and center and dist and baseDir then
		local restCF = CFrame.lookAt(center + baseDir * dist, center)
		local spunDir = (CFrame.Angles(0, math.rad(28), 0):VectorToWorldSpace(baseDir)).Unit
		local hoverCF = CFrame.lookAt(center + spunDir * (dist * 0.94), center)
		return vp, cam, restCF, hoverCF
	end
	return vp, nil, nil, nil
end

function ChunkyUI.createGlassPill(props: {
	name: string,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	bgColor: Color3?,
	bgTransparency: number?,
	borderColor: Color3?,
	borderThickness: number?,
	cornerRadius: UDim?,
	parent: Instance,
	zIndex: number?,
}): (Frame, UIStroke)
	local G = Palette.HudGlass
	local frame = Instance.new("Frame")
	frame.Name = props.name
	frame.Size = props.size
	frame.Position = props.position or UDim2.new(0, 0, 0, 0)
	frame.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	frame.BackgroundColor3 = props.bgColor or G.Bg
	frame.BackgroundTransparency = if props.bgTransparency ~= nil then props.bgTransparency else G.BgTransparency
	frame.BorderSizePixel = 0
	frame.ZIndex = props.zIndex or 10
	frame.Parent = props.parent

	local st = ChunkyUI.applyPixelChrome(frame, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = props.bgColor or G.Bg,
		bgTransparency = if props.bgTransparency ~= nil then props.bgTransparency else G.BgTransparency,
		borderColor = props.borderColor or G.Border,
		borderTransparency = 0.12,
		topInnerHighlight = true,
	})

	return frame, st
end

function ChunkyUI.createGlassButton(props: {
	name: string,
	text: string,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	bgColor: Color3?,
	bgTransparency: number?,
	borderColor: Color3?,
	textColor: Color3?,
	textSize: number?,
	cornerRadius: UDim?,
	richText: boolean?,
	parent: Instance,
	zIndex: number?,
	silentClick: boolean?,
	onClick: (() -> ())?,
}): (TextButton, UIStroke)
	local G = Palette.HudGlass
	local btn = Instance.new("TextButton")
	btn.Name = props.name
	btn.Size = props.size
	btn.Position = props.position or UDim2.new(0, 0, 0, 0)
	btn.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	btn.BackgroundColor3 = props.bgColor or G.Bg
	btn.BackgroundTransparency = if props.bgTransparency ~= nil then props.bgTransparency else G.BgTransparency
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.FontFace = Palette.Fonts.Body
	btn.Text = props.text
	btn.RichText = props.richText == true
	btn.TextColor3 = props.textColor or Palette.Colors.SailCream
	btn.TextScaled = false
	btn.TextSize = props.textSize or 13
	btn.TextTruncate = Enum.TextTruncate.AtEnd
	btn.ZIndex = props.zIndex or 10
	btn.Parent = props.parent

	local st = ChunkyUI.applyPixelChrome(btn, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = props.bgColor or G.Bg,
		bgTransparency = if props.bgTransparency ~= nil then props.bgTransparency else G.BgTransparency,
		borderColor = props.borderColor or G.Border,
		borderTransparency = 0.14,
		topInnerHighlight = true,
		proxyText = true,
	})

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = btn

	local baseBorder = st.Color
	btn.MouseEnter:Connect(function()
		baseBorder = st.Color
		st.Color = G.BorderLight
		st.Transparency = 0
		playUiHover()
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.95 }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		st.Color = baseBorder
		st.Transparency = 0.14
	end)

	if props.onClick then
		local cb = props.onClick
		local silentClick = props.silentClick == true
		btn.Activated:Connect(function()
			cb()
			if not silentClick then
				playUiClick()
			end
		end)
	end

	return btn, st
end

-- Sleek Rounded Maritime Glass Bottom-Dock Tile (Reference Image 1: dark translucent glass, white keycap badge, 3D icon & crisp label)
function ChunkyUI.createGlassDockTile(props: {
	name: string,
	icon: string?,
	icon3D: string?,
	label: string,
	keyHint: string?,
	accentColor: Color3?,
	size: UDim2?,
	parent: Instance,
	zIndex: number?,
	onClick: () -> (),
}): (TextButton, TextLabel, TextLabel)
	local G = Palette.HudGlass
	local z = props.zIndex or 12
	local btn = Instance.new("TextButton")
	btn.Name = props.name
	btn.Size = props.size or UDim2.fromOffset(52, 54)
	btn.BackgroundColor3 = G.Bg
	btn.BackgroundTransparency = 0.14
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = z
	btn.Parent = props.parent

	local baseBorderCol = G.Border
	local st = ChunkyUI.applyPixelChrome(btn, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = G.Bg,
		bgTransparency = 0.14,
		borderColor = baseBorderCol,
		borderTransparency = 0.12,
		topInnerHighlight = true,
	})

	local iconCam: Camera? = nil
	local iconRestCF: CFrame? = nil
	local iconHoverCF: CFrame? = nil

	if type(props.icon3D) == "string" and props.icon3D ~= "" then
		local _, cam, restCF, hoverCF = ChunkyUI.attachHudIcon3D(
			btn,
			props.icon3D,
			UDim2.new(1, -10, 1, -20),
			UDim2.new(0.5, 0, 0, 4),
			Vector2.new(0.5, 0),
			z + 2
		)
		iconCam = cam
		iconRestCF = restCF
		iconHoverCF = hoverCF
	else
		ChunkyUI.createLabel({
			name = "Icon",
			text = props.icon or "",
			size = UDim2.new(1, 0, 0, 28),
			position = UDim2.new(0, 0, 0, 4),
			textColor = Palette.Colors.SailCream,
			textSize = 20,
			font = Palette.Fonts.Body,
			parent = btn,
			zIndex = z + 2,
			stroke = true,
		})
	end

	local titleLbl = ChunkyUI.createLabel({
		name = "Label",
		text = props.label,
		size = UDim2.new(1, -4, 0, 14),
		position = UDim2.new(0, 2, 1, -16),
		textColor = Color3.fromRGB(224, 238, 252),
		textSize = 10,
		font = Palette.Fonts.Body,
		parent = btn,
		zIndex = z + 2,
		stroke = true,
	})
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	if props.keyHint and props.keyHint ~= "" then
		local kTag = ChunkyUI.createLabel({
			name = "KeyTag",
			text = props.keyHint,
			size = UDim2.fromOffset(16, 16),
			position = UDim2.new(0, 4, 0, 2),
			textColor = Color3.fromRGB(246, 250, 255),
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = btn,
			zIndex = z + 4,
			stroke = true,
		})
	end

	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.Text = "!"
	badge.Size = UDim2.fromOffset(22, 16)
	badge.Position = UDim2.new(1, 4, 0, -5)
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.BackgroundColor3 = Palette.Colors.CloseRed
	badge.BackgroundTransparency = 0
	badge.BorderSizePixel = 0
	badge.FontFace = Palette.Fonts.Body
	badge.TextSize = 10
	badge.TextColor3 = Color3.fromRGB(255, 255, 255)
	badge.Visible = false
	badge.ZIndex = z + 5
	badge.Parent = btn
	ChunkyUI.applyPixelChrome(badge, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.Colors.CloseRed,
		bgTransparency = 0,
		borderColor = Color3.fromRGB(10, 18, 30),
		proxyText = true,
	})

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = btn

	local hoverBorderCol = props.accentColor or G.BorderLight
	btn.MouseEnter:Connect(function()
		st.Color = hoverBorderCol
		st.Transparency = 0
		btn.BackgroundTransparency = 0.06
		playUiHover()
		if iconCam and iconCam.Parent and iconHoverCF then
			TweenService:Create(iconCam, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = iconHoverCF,
			}):Play()
		end
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.93 }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		st.Color = baseBorderCol
		st.Transparency = 0.12
		btn.BackgroundTransparency = 0.14
		if iconCam and iconCam.Parent and iconRestCF then
			TweenService:Create(iconCam, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = iconRestCF,
			}):Play()
		end
	end)
	btn.Activated:Connect(function()
		props.onClick()
		playUiClick()
	end)

	return btn, titleLbl, badge
end

-- ============================================================================
-- Harbor Wood-and-Brass Modal Chrome & Reusable Card/Tab/Switch/Spin Helpers
-- ============================================================================

function ChunkyUI.addBrassCornerBrackets(parent: GuiObject, zIndex: number?)
	local M = Palette.HarborModal
	local z = zIndex or (parent.ZIndex + 6)
	local corners = {
		{ pos = UDim2.fromOffset(-4, -4), anc = Vector2.new(0, 0), hx = 0, hy = 0, vx = 0, vy = 0 },
		{ pos = UDim2.new(1, 4, 0, -4), anc = Vector2.new(1, 0), hx = 1, hy = 0, vx = 1, vy = 0 },
		{ pos = UDim2.new(0, -4, 1, 4), anc = Vector2.new(0, 1), hx = 0, hy = 1, vx = 0, vy = 1 },
		{ pos = UDim2.new(1, 4, 1, 4), anc = Vector2.new(1, 1), hx = 1, hy = 1, vx = 1, vy = 1 },
	}
	for i, c in ipairs(corners) do
		local holder = Instance.new("Frame")
		holder.Name = "BrassCorner_" .. tostring(i)
		holder.Size = UDim2.fromOffset(22, 22)
		holder.Position = c.pos
		holder.AnchorPoint = c.anc
		holder.BackgroundTransparency = 1
		holder.ZIndex = z
		holder.Parent = parent

		local hArm = Instance.new("Frame")
		hArm.Size = UDim2.fromOffset(22, 7)
		hArm.Position = UDim2.fromScale(c.hx, c.hy)
		hArm.AnchorPoint = Vector2.new(c.hx, c.hy)
		hArm.BackgroundColor3 = M.BrassLight
		hArm.BorderSizePixel = 0
		hArm.ZIndex = z
		hArm.Parent = holder
		ChunkyUI.addStroke(hArm, 1.4, M.BrassDark)

		local vArm = Instance.new("Frame")
		vArm.Size = UDim2.fromOffset(7, 22)
		vArm.Position = UDim2.fromScale(c.vx, c.vy)
		vArm.AnchorPoint = Vector2.new(c.vx, c.vy)
		vArm.BackgroundColor3 = M.BrassMid
		vArm.BorderSizePixel = 0
		vArm.ZIndex = z
		vArm.Parent = holder
		ChunkyUI.addStroke(vArm, 1.4, M.BrassDark)

		local cap = Instance.new("Frame")
		cap.Size = UDim2.fromOffset(9, 9)
		cap.Position = UDim2.fromScale(c.hx, c.hy)
		cap.AnchorPoint = Vector2.new(c.hx, c.hy)
		cap.BackgroundColor3 = M.BrassLight
		cap.BorderSizePixel = 0
		cap.ZIndex = z + 1
		cap.Parent = holder
		ChunkyUI.addStroke(cap, 1.2, M.BrassDark)
	end
end

function ChunkyUI.addMiniBrassCorners(parent: GuiObject, zIndex: number?, color: Color3?)
	local M = Palette.HarborModal
	local z = zIndex or (parent.ZIndex + 4)
	local lightCol = color or M.BrassLight
	local darkCol = M.BrassDark
	local corners = {
		{ pos = UDim2.fromOffset(-2, -2), anc = Vector2.new(0, 0), hx = 0, hy = 0, vx = 0, vy = 0 },
		{ pos = UDim2.new(1, 2, 0, -2), anc = Vector2.new(1, 0), hx = 1, hy = 0, vx = 1, vy = 0 },
		{ pos = UDim2.new(0, -2, 1, 2), anc = Vector2.new(0, 1), hx = 0, hy = 1, vx = 0, vy = 1 },
		{ pos = UDim2.new(1, 2, 1, 2), anc = Vector2.new(1, 1), hx = 1, hy = 1, vx = 1, vy = 1 },
	}
	for i, c in ipairs(corners) do
		local holder = Instance.new("Frame")
		holder.Name = "MiniBrassCorner_" .. tostring(i)
		holder.Size = UDim2.fromOffset(12, 12)
		holder.Position = c.pos
		holder.AnchorPoint = c.anc
		holder.BackgroundTransparency = 1
		holder.Active = false
		holder.ZIndex = z
		holder.Parent = parent

		local hArm = Instance.new("Frame")
		hArm.Size = UDim2.fromOffset(12, 3)
		hArm.Position = UDim2.fromScale(c.hx, c.hy)
		hArm.AnchorPoint = Vector2.new(c.hx, c.hy)
		hArm.BackgroundColor3 = lightCol
		hArm.BorderSizePixel = 0
		hArm.Active = false
		hArm.ZIndex = z
		hArm.Parent = holder
		ChunkyUI.addStroke(hArm, 1, darkCol)

		local vArm = Instance.new("Frame")
		vArm.Size = UDim2.fromOffset(3, 12)
		vArm.Position = UDim2.fromScale(c.vx, c.vy)
		vArm.AnchorPoint = Vector2.new(c.vx, c.vy)
		vArm.BackgroundColor3 = lightCol
		vArm.BorderSizePixel = 0
		vArm.Active = false
		vArm.ZIndex = z
		vArm.Parent = holder
		ChunkyUI.addStroke(vArm, 1, darkCol)
	end
end

function ChunkyUI.createHarborModalHeader(props: {
	parent: Instance,
	title: string,
	height: number?,
	zIndex: number?,
	icon3D: string?,
	icon: string?,
	headerBadgeText: string?,
	showCapacityBar: boolean?,
	rightCounterText: string?,
	searchPlaceholder: string?,
	onSearchChanged: ((string) -> ())?,
	onClose: () -> (),
}): (Frame, TextLabel, TextLabel?, TextBox?, TextLabel?, Frame?, TextLabel?)
	local M = Palette.HarborModal
	local h = props.height or 54
	local z = props.zIndex or 26

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, h)
	header.BackgroundColor3 = M.WoodMid
	header.BorderSizePixel = 0
	header.ClipsDescendants = true
	header.ZIndex = z
	header.Parent = props.parent

	local hGrad = Instance.new("UIGradient")
	hGrad.Rotation = 90
	hGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, M.WoodTop),
		ColorSequenceKeypoint.new(0.5, M.WoodMid),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(118, 74, 36)),
	})
	hGrad.Parent = header

	-- Subtle horizontal wood-plank seams
	for idx, sy in ipairs({ 0.34, 0.68 }) do
		local seam = Instance.new("Frame")
		seam.Name = "PlankSeam_" .. tostring(idx)
		seam.Size = UDim2.new(1, 0, 0, 1)
		seam.Position = UDim2.fromScale(0, sy)
		seam.BackgroundColor3 = M.WoodSeam
		seam.BackgroundTransparency = 0.48
		seam.BorderSizePixel = 0
		seam.ZIndex = z + 1
		seam.Parent = header
	end

	local botTrim = Instance.new("Frame")
	botTrim.Name = "HeaderBottomSeam"
	botTrim.Size = UDim2.new(1, 0, 0, 3)
	botTrim.Position = UDim2.new(0, 0, 1, -3)
	botTrim.BackgroundColor3 = M.BrassDark
	botTrim.BorderSizePixel = 0
	botTrim.ZIndex = z + 2
	botTrim.Parent = header

	local titleLeft = 14
	if type(props.icon3D) == "string" and props.icon3D ~= "" then
		ChunkyUI.attachHudIcon3D(header, props.icon3D, UDim2.fromOffset(34, 34), UDim2.new(0, 12, 0.5, -1), Vector2.new(0, 0.5), z + 2)
		titleLeft = 52
	elseif type(props.icon) == "string" and props.icon ~= "" then
		ChunkyUI.createLabel({
			name = "IconGlyph",
			text = props.icon,
			size = UDim2.fromOffset(32, 32),
			position = UDim2.new(0, 12, 0.5, -1),
			anchorPoint = Vector2.new(0, 0.5),
			textColor = Palette.Colors.SailCream,
			textSize = 20,
			font = Palette.Fonts.Body,
			parent = header,
			zIndex = z + 2,
			stroke = true,
		})
		titleLeft = 48
	end

	local titleLabel = ChunkyUI.createLabel({
		name = "Title",
		text = string.upper(props.title),
		size = UDim2.new(0, 260, 1, -4),
		position = UDim2.new(0, titleLeft, 0, 0),
		textColor = Color3.fromRGB(255, 252, 244),
		textSize = 20,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = header,
		zIndex = z + 2,
		stroke = true,
	})
	titleLabel.AutomaticSize = Enum.AutomaticSize.X
	titleLabel.Size = UDim2.new(0, 0, 1, -4)

	local badgeLabel: TextLabel? = nil
	local capFill: Frame? = nil
	local capText: TextLabel? = nil

	if props.showCapacityBar then
		local capWrap = Instance.new("Frame")
		capWrap.Name = "HeaderCapacityWrap"
		capWrap.Size = UDim2.fromOffset(176, 26)
		capWrap.Position = UDim2.new(0, titleLeft + 132, 0.5, -1)
		capWrap.AnchorPoint = Vector2.new(0, 0.5)
		capWrap.BackgroundTransparency = 1
		capWrap.ZIndex = z + 2
		capWrap.Parent = header

		local cTxt = ChunkyUI.createLabel({
			name = "CapacityText",
			text = "(0 / 5)",
			size = UDim2.fromOffset(74, 24),
			position = UDim2.new(0, 0, 0.5, 0),
			anchorPoint = Vector2.new(0, 0.5),
			textColor = Color3.fromRGB(255, 232, 168),
			textSize = 14,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = capWrap,
			zIndex = z + 3,
			stroke = true,
		})
		capText = cTxt

		local track = Instance.new("Frame")
		track.Name = "CapacityTrack"
		track.Size = UDim2.fromOffset(92, 12)
		track.Position = UDim2.new(0, 78, 0.5, 0)
		track.AnchorPoint = Vector2.new(0, 0.5)
		track.BackgroundColor3 = M.CardDark
		track.BorderSizePixel = 0
		track.ClipsDescendants = true
		track.ZIndex = z + 2
		track.Parent = capWrap
		ChunkyUI.applyPixelChrome(track, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = M.CardDark,
			borderColor = M.BrassDark,
		})

		local fill = Instance.new("Frame")
		fill.Name = "CapacityFill"
		fill.Size = UDim2.fromScale(0.1, 1)
		fill.BackgroundColor3 = Color3.fromRGB(88, 224, 128)
		fill.BorderSizePixel = 0
		fill.ZIndex = z + 3
		fill.Parent = track
		local fg = Instance.new("UIGradient")
		fg.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(78, 224, 126)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(246, 206, 72)),
		})
		fg.Parent = fill
		capFill = fill
	elseif type(props.headerBadgeText) == "string" and props.headerBadgeText ~= "" then
		local bParams = Instance.new("GetTextBoundsParams")
		bParams.Text = props.headerBadgeText
		bParams.Font = Palette.Fonts.Body
		bParams.Size = 11
		bParams.Width = 500
		local okB, bBounds = pcall(function()
			return TextService:GetTextBoundsAsync(bParams)
		end)
		local badgeW = if okB and bBounds then math.clamp(math.ceil(bBounds.X) + 22, 72, 280) else math.clamp(#props.headerBadgeText * 7 + 22, 72, 280)

		local badgePill = Instance.new("TextLabel")
		badgePill.Name = "HeaderBadgePill"
		badgePill.Size = UDim2.fromOffset(badgeW, 22)
		badgePill.Position = UDim2.new(0, titleLeft + 150, 0.5, -1)
		badgePill.AnchorPoint = Vector2.new(0, 0.5)
		badgePill.BackgroundColor3 = Color3.fromRGB(108, 72, 34)
		badgePill.BackgroundTransparency = 0.14
		badgePill.BorderSizePixel = 0
		badgePill.FontFace = Palette.Fonts.Body
		badgePill.Text = props.headerBadgeText
		badgePill.TextColor3 = Color3.fromRGB(255, 232, 168)
		badgePill.TextSize = 11
		badgePill.ZIndex = z + 2
		badgePill.Parent = header
		ChunkyUI.applyPixelChrome(badgePill, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Color3.fromRGB(108, 72, 34),
			bgTransparency = 0.14,
			borderColor = M.BrassMid,
			proxyText = true,
		})
		badgeLabel = badgePill

		-- Keep badge positioned cleanly right beside dynamic title text (works even while modal is hidden)!
		local function syncBadgePos()
			local tParams = Instance.new("GetTextBoundsParams")
			tParams.Text = titleLabel.Text
			tParams.Font = titleLabel.FontFace
			tParams.Size = titleLabel.TextSize
			tParams.Width = 600
			local okT, tBounds = pcall(function()
				return TextService:GetTextBoundsAsync(tParams)
			end)
			local measured = if okT and tBounds then math.ceil(tBounds.X) else (#titleLabel.Text * 11)
			local w = math.max(90, titleLabel.TextBounds.X, measured)
			badgePill.Position = UDim2.new(0, titleLeft + w + 14, 0.5, -1)
		end
		titleLabel:GetPropertyChangedSignal("TextBounds"):Connect(syncBadgePos)
		titleLabel:GetPropertyChangedSignal("Text"):Connect(syncBadgePos)
		task.defer(syncBadgePos)
	end

	local searchBox: TextBox? = nil
	if props.searchPlaceholder then
		local searchWrap = Instance.new("Frame")
		searchWrap.Name = "HeaderSearchWrap"
		searchWrap.Size = UDim2.fromOffset(186, 30)
		searchWrap.Position = UDim2.new(1, -58, 0.5, -1)
		searchWrap.AnchorPoint = Vector2.new(1, 0.5)
		searchWrap.BackgroundColor3 = M.CardDark
		searchWrap.BorderSizePixel = 0
		searchWrap.Active = true
		searchWrap.ZIndex = z + 3
		searchWrap.Parent = header
		local searchChrome = ChunkyUI.applyPixelChrome(searchWrap, {
			steps = 2,
			pixelSize = Palette.UI.PixelStep,
			bgColor = M.CardDark,
			borderColor = Color3.fromRGB(58, 86, 118),
		})

		local sBox = Instance.new("TextBox")
		sBox.Name = "HeaderSearchBox"
		sBox.Size = UDim2.new(1, -34, 1, 0)
		sBox.Position = UDim2.new(0, 10, 0, 0)
		sBox.BackgroundTransparency = 1
		sBox.ClearTextOnFocus = false
		sBox.TextEditable = true
		sBox.Selectable = true
		sBox.Active = true
		sBox.FontFace = Palette.Fonts.Body
		sBox.PlaceholderText = props.searchPlaceholder
		sBox.PlaceholderColor3 = Palette.Colors.DarkMutedText
		sBox.Text = ""
		sBox.TextColor3 = Palette.Colors.SailCream
		sBox.TextSize = 13
		sBox.TextXAlignment = Enum.TextXAlignment.Left
		sBox.TextTruncate = Enum.TextTruncate.AtEnd
		sBox.ZIndex = z + 4
		sBox.Parent = searchWrap

		local magBtn = Instance.new("TextButton")
		magBtn.Name = "SearchActionBtn"
		magBtn.Size = UDim2.fromOffset(24, 24)
		magBtn.Position = UDim2.new(1, -4, 0.5, 0)
		magBtn.AnchorPoint = Vector2.new(1, 0.5)
		magBtn.BackgroundTransparency = 1
		magBtn.BorderSizePixel = 0
		magBtn.AutoButtonColor = false
		magBtn.Text = "🔍"
		magBtn.TextColor3 = Color3.fromRGB(168, 198, 228)
		magBtn.TextSize = 13
		magBtn.FontFace = Palette.Fonts.Body
		magBtn.ZIndex = z + 5
		magBtn.Parent = searchWrap

		searchWrap.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				sBox:CaptureFocus()
			end
		end)
		magBtn.Activated:Connect(function()
			playUiClick()
			if sBox.Text ~= "" then
				sBox.Text = ""
			else
				sBox:CaptureFocus()
			end
		end)
		sBox.Focused:Connect(function()
			searchChrome.Color = Palette.HarborModal.BrassGold
		end)
		sBox.FocusLost:Connect(function()
			searchChrome.Color = if sBox.Text ~= "" then Color3.fromRGB(82, 168, 214) else Color3.fromRGB(58, 86, 118)
		end)
		sBox:GetPropertyChangedSignal("Text"):Connect(function()
			local hasTxt = sBox.Text ~= ""
			magBtn.Text = if hasTxt then "×" else "🔍"
			magBtn.TextColor3 = if hasTxt then Color3.fromRGB(255, 224, 132) else Color3.fromRGB(168, 198, 228)
			magBtn.TextSize = if hasTxt then 17 else 13
			if not sBox:IsFocused() then
				searchChrome.Color = if hasTxt then Color3.fromRGB(82, 168, 214) else Color3.fromRGB(58, 86, 118)
			end
			if props.onSearchChanged then
				props.onSearchChanged(sBox.Text)
			end
		end)
		searchBox = sBox
	end

	-- Clean Rounded Crimson Close Button (no ESC badge, no black square border artifact!)
	local closeBtn = ChunkyUI.createGlossyButton({
		name = "CloseBtn",
		text = "×",
		size = UDim2.fromOffset(34, 32),
		position = UDim2.new(1, -12, 0.5, -1),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.CloseRed,
		font = Palette.Fonts.Body,
		textSize = 22,
		cornerRadius = UDim.new(0, 7),
		parent = header,
		zIndex = z + 3,
		onClick = props.onClose,
	})
	local closeStroke = closeBtn:FindFirstChildOfClass("UIStroke")
	if closeStroke then
		closeStroke.Color = Color3.fromRGB(96, 22, 26)
		closeStroke.Thickness = 1.8
		closeStroke.Transparency = 0
	end

	if props.onClose then
		local hitPad = Instance.new("TextButton")
		hitPad.Name = "CloseTouchPad"
		hitPad.Size = UDim2.fromOffset(52, 48)
		hitPad.Position = UDim2.fromScale(0.5, 0.5)
		hitPad.AnchorPoint = Vector2.new(0.5, 0.5)
		hitPad.BackgroundTransparency = 1
		hitPad.Text = ""
		hitPad.ZIndex = z + 4
		hitPad.Parent = closeBtn
		hitPad.Activated:Connect(function()
			playUiClick()
			if props.onClose then
				props.onClose()
			end
		end)
	end

	return header, titleLabel, nil, searchBox, badgeLabel, capFill, capText
end

function ChunkyUI.createModalCard(props: {
	name: string,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	bgColor: Color3?,
	borderColor: Color3?,
	parent: Instance,
	zIndex: number?,
	clickable: boolean?,
	onClick: (() -> ())?,
}): { frame: GuiObject, stroke: UIStroke, setSelected: (selected: boolean) -> () }
	local M = Palette.HarborModal
	local z = props.zIndex or 27
	local inst: GuiObject
	if props.clickable or props.onClick then
		local btn = Instance.new("TextButton")
		btn.AutoButtonColor = false
		btn.Text = ""
		if props.onClick then
			local cb = props.onClick
			btn.Activated:Connect(function()
				cb()
				playUiClick()
			end)
		end
		inst = btn
	else
		inst = Instance.new("Frame")
	end
	inst.Name = props.name
	inst.Size = props.size
	inst.Position = props.position or UDim2.new(0, 0, 0, 0)
	inst.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	inst.BackgroundColor3 = props.bgColor or M.CardBg
	inst.BorderSizePixel = 0
	inst.ZIndex = z
	inst.Parent = props.parent

	local defaultBorder = props.borderColor or M.CardBorder
	local st = ChunkyUI.applyPixelChrome(inst, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = props.bgColor or M.CardBg,
		borderColor = defaultBorder,
		borderTransparency = 0.14,
		topInnerHighlight = true,
	})
	local cardReg = pixelChromeRegistry[st]

	local function setSelected(selected: boolean)
		if selected then
			st.Transparency = 0
			if cardReg then
				local b = cardReg.borders
				local seafoam = Color3.fromRGB(168, 224, 186)
				for idx, seg in ipairs(b) do
					local col = if idx == 1 or idx == 7 or idx == 8
						then M.GoldSelect
						elseif idx == 2 or idx == 6 then seafoam
						else M.CyanSelect
					seg.BackgroundColor3 = col
					seg.BackgroundTransparency = 0
				end
			else
				st.Color = M.GoldSelect
			end
		else
			st.Color = defaultBorder
			st.Transparency = 0.14
		end
	end

	return {
		frame = inst,
		stroke = st,
		setSelected = setSelected,
	}
end

function ChunkyUI.createLeftNavTab(props: {
	name: string,
	icon3D: string,
	label: string,
	parent: Instance,
	zIndex: number?,
	layoutOrder: number?,
	onClick: () -> (),
}): { btn: TextButton, setActive: (active: boolean) -> () }
	local M = Palette.HarborModal
	local z = props.zIndex or 27
	local btn = Instance.new("TextButton")
	btn.Name = props.name
	btn.Size = UDim2.fromOffset(66, 66)
	btn.BackgroundColor3 = M.CardBg
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.LayoutOrder = props.layoutOrder or 1
	btn.ZIndex = z
	btn.Parent = props.parent

	local st = ChunkyUI.applyPixelChrome(btn, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardBg,
		borderColor = M.CardBorder,
		borderTransparency = 0.16,
		topInnerHighlight = true,
	})

	ChunkyUI.attachHudIcon3D(btn, props.icon3D, UDim2.fromOffset(36, 36), UDim2.new(0.5, 0, 0, 5), Vector2.new(0.5, 0), z + 1)

	local lbl = ChunkyUI.createLabel({
		name = "TabLabel",
		text = string.upper(props.label),
		size = UDim2.new(1, -4, 0, 16),
		position = UDim2.new(0, 2, 1, -18),
		textColor = Color3.fromRGB(192, 212, 236),
		textSize = 10,
		font = Palette.Fonts.Body,
		parent = btn,
		zIndex = z + 2,
		stroke = true,
	})

	btn.Activated:Connect(function()
		props.onClick()
		playUiClick()
	end)

	local function setActive(active: boolean)
		if active then
			btn.BackgroundColor3 = M.ActiveTabBg
			st.Color = M.ActiveTabBorder
			st.Thickness = 2.2
			st.Transparency = 0
			lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		else
			btn.BackgroundColor3 = M.CardBg
			st.Color = M.CardBorder
			st.Thickness = 1.6
			st.Transparency = 0.16
			lbl.TextColor3 = Color3.fromRGB(192, 212, 236)
		end
	end

	return {
		btn = btn,
		setActive = setActive,
	}
end

function ChunkyUI.createToggleSwitch(props: {
	name: string,
	initialOn: boolean?,
	position: UDim2?,
	anchorPoint: Vector2?,
	parent: Instance,
	zIndex: number?,
	onToggle: () -> (),
}): { btn: TextButton, setState: (on: boolean) -> () }
	local z = props.zIndex or 28
	local btn = Instance.new("TextButton")
	btn.Name = props.name
	btn.Size = UDim2.fromOffset(66, 28)
	btn.Position = props.position or UDim2.new(1, -12, 0.5, 0)
	btn.AnchorPoint = props.anchorPoint or Vector2.new(1, 0.5)
	btn.BackgroundColor3 = Color3.fromRGB(54, 178, 96)
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = z
	btn.Parent = props.parent

	local st = ChunkyUI.applyPixelChrome(btn, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(54, 178, 96),
		borderColor = Color3.fromRGB(14, 24, 38),
	})

	local txt = ChunkyUI.createLabel({
		name = "StateText",
		text = "ON",
		size = UDim2.new(0, 36, 1, 0),
		position = UDim2.new(0, 4, 0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = btn,
		zIndex = z + 2,
		stroke = true,
	})

	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.Size = UDim2.fromOffset(20, 20)
	knob.Position = UDim2.new(1, -4, 0.5, 0)
	knob.AnchorPoint = Vector2.new(1, 0.5)
	knob.BackgroundColor3 = Color3.fromRGB(132, 238, 168)
	knob.BorderSizePixel = 0
	knob.ZIndex = z + 2
	knob.Parent = btn
	ChunkyUI.applyPixelChrome(knob, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(132, 238, 168),
		borderColor = Color3.fromRGB(14, 24, 38),
		borderTransparency = 0.35,
	})

	local function setState(on: boolean)
		if on then
			btn.BackgroundColor3 = Color3.fromRGB(48, 172, 92)
			st.Color = Color3.fromRGB(92, 236, 142)
			txt.Text = "ON"
			txt.Position = UDim2.new(0, 4, 0, 0)
			knob.BackgroundColor3 = Color3.fromRGB(142, 244, 178)
			knob.Position = UDim2.new(1, -4, 0.5, 0)
			knob.AnchorPoint = Vector2.new(1, 0.5)
		else
			btn.BackgroundColor3 = Color3.fromRGB(48, 64, 88)
			st.Color = Color3.fromRGB(84, 108, 138)
			txt.Text = "OFF"
			txt.Position = UDim2.new(1, -40, 0, 0)
			knob.BackgroundColor3 = Color3.fromRGB(132, 152, 178)
			knob.Position = UDim2.new(0, 4, 0.5, 0)
			knob.AnchorPoint = Vector2.new(0, 0.5)
		end
	end
	setState(props.initialOn ~= false)

	btn.Activated:Connect(function()
		props.onToggle()
	end)

	return {
		btn = btn,
		setState = setState,
	}
end

-- Interactive Drag-to-Rotate + PerfTier-aware gentle turntable spin on any 3D Showcase ViewportFrame!
function ChunkyUI.bindViewportDragSpin(vp: ViewportFrame, center: Vector3?, dist: number?, baseDir: Vector3?)
	-- Clean previous spin connection if re-bound on same ViewportFrame
	local prevAttr = vp:GetAttribute("_SpinToken")
	local myToken = (if type(prevAttr) == "number" then prevAttr else 0) + 1
	vp:SetAttribute("_SpinToken", myToken)
	if typeof(center) ~= "Vector3" or type(dist) ~= "number" or typeof(baseDir) ~= "Vector3" then
		return
	end

	local yaw = 0
	local dragging = false
	local lastX = 0

	if not vp:GetAttribute("_DragHooked") then
		vp:SetAttribute("_DragHooked", true)
		vp.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				lastX = inp.Position.X
			end
		end)
		UserInputService.InputChanged:Connect(function(inp)
			if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
				local dx = inp.Position.X - lastX
				lastX = inp.Position.X
				yaw -= dx * 0.012
			end
		end)
		UserInputService.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)
	end

	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function(dt)
		if not vp.Parent or vp:GetAttribute("_SpinToken") ~= myToken then
			if conn then
				conn:Disconnect()
				conn = nil
			end
			return
		end
		if not isGuiChainVisible(vp) then
			return
		end
		local lp = Players.LocalPlayer
		local perfTier = if lp then math.clamp(math.floor(tonumber(lp:GetAttribute("PerfTier")) or (if lp:GetAttribute("LowVfxMode") == true then 2 else 0)), 0, 2) else 0
		if not dragging and perfTier < 2 then
			local spd = if perfTier == 1 then 0.24 else 0.42
			yaw += math.min(dt, 0.05) * spd
		end
		local cam = vp.CurrentCamera
		if cam and cam.Parent then
			local rotatedDir = (CFrame.Angles(0, yaw, 0):VectorToWorldSpace(baseDir)).Unit
			cam.CFrame = CFrame.lookAt(center + rotatedDir * dist, center)
		end
	end)
end

function ChunkyUI.createInspectorStatTile(props: {
	name: string,
	label: string,
	value: string,
	valueColor: Color3?,
	parent: Instance,
	zIndex: number?,
	layoutOrder: number?,
}): { frame: Frame, labelLbl: TextLabel, valueLbl: TextLabel }
	local z = props.zIndex or 29
	local tile = Instance.new("Frame")
	tile.Name = props.name
	tile.BackgroundColor3 = Palette.HarborModal.CardDark
	tile.BorderSizePixel = 0
	tile.ZIndex = z
	if props.layoutOrder then
		tile.LayoutOrder = props.layoutOrder
	end
	tile.Parent = props.parent
	ChunkyUI.applyPixelChrome(tile, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.HarborModal.CardDark,
		borderColor = Palette.HarborModal.CardBorder,
		borderTransparency = 0.35,
	})

	local labelLbl = ChunkyUI.createLabel({
		name = "StatLabel",
		text = props.label,
		size = UDim2.new(1, -12, 0, 14),
		position = UDim2.fromOffset(6, 5),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 10,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = tile,
		zIndex = z + 2,
	})
	labelLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local valueLbl = ChunkyUI.createLabel({
		name = "StatValue",
		text = props.value,
		size = UDim2.new(1, -12, 0, 18),
		position = UDim2.fromOffset(6, 20),
		textColor = props.valueColor or Color3.new(1, 1, 1),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = tile,
		zIndex = z + 2,
	})
	valueLbl.TextTruncate = Enum.TextTruncate.AtEnd

	return {
		frame = tile,
		labelLbl = labelLbl,
		valueLbl = valueLbl,
	}
end

export type ActionButtonVariant = "Primary" | "Gold" | "Secondary" | "Danger" | "Muted"

local ACTION_VARIANT_COLORS: { [ActionButtonVariant]: { bg: Color3, border: Color3, text: Color3 } } = {
	Primary = { bg = Palette.Colors.Success, border = Color3.fromRGB(22, 46, 36), text = Color3.new(1, 1, 1) },
	Gold = { bg = Color3.fromRGB(214, 156, 36), border = Palette.HarborModal.BrassGold, text = Color3.new(1, 1, 1) },
	Secondary = { bg = Color3.fromRGB(42, 122, 198), border = Palette.HarborModal.ActiveTabBorder, text = Color3.new(1, 1, 1) },
	Danger = { bg = Palette.Colors.CloseRed, border = Color3.fromRGB(98, 22, 26), text = Color3.new(1, 1, 1) },
	Muted = { bg = Color3.fromRGB(64, 72, 92), border = Palette.HarborModal.CardBorder, text = Color3.fromRGB(228, 236, 248) },
}

function ChunkyUI.createActionButton(props: {
	name: string?,
	text: string,
	variant: ActionButtonVariant?,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	textSize: number?,
	parent: Instance,
	zIndex: number?,
	layoutOrder: number?,
	onClick: (() -> ())?,
}): (TextButton, TextLabel)
	local pal = ACTION_VARIANT_COLORS[props.variant or "Primary"] or ACTION_VARIANT_COLORS.Primary
	local z = props.zIndex or 30
	local btn = Instance.new("TextButton")
	btn.Name = props.name or "ActionBtn"
	btn.Size = props.size
	if props.position then
		btn.Position = props.position
	end
	if props.anchorPoint then
		btn.AnchorPoint = props.anchorPoint
	end
	if props.layoutOrder then
		btn.LayoutOrder = props.layoutOrder
	end
	btn.BackgroundColor3 = pal.bg
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = z
	btn.Parent = props.parent
	btn:SetAttribute("_ActionBaseBg", pal.bg)

	ChunkyUI.applyPixelChrome(btn, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = pal.bg,
		borderColor = pal.border,
		borderTransparency = 0.14,
		topInnerHighlight = true,
	})

	local lbl = ChunkyUI.createLabel({
		name = "Label",
		text = props.text,
		size = UDim2.new(1, -10, 1, -4),
		position = UDim2.fromOffset(5, 2),
		textColor = pal.text,
		textSize = props.textSize or 14,
		font = Palette.Fonts.Body,
		parent = btn,
		zIndex = z + 2,
		stroke = true,
	})
	lbl.TextWrapped = true

	btn.MouseEnter:Connect(function()
		if btn.Active then
			local baseBg = (btn:GetAttribute("_ActionBaseBg") :: Color3?) or pal.bg
			btn.BackgroundColor3 = baseBg:Lerp(Color3.new(1, 1, 1), 0.12)
		end
	end)
	btn.MouseLeave:Connect(function()
		if btn.Active then
			local baseBg = (btn:GetAttribute("_ActionBaseBg") :: Color3?) or pal.bg
			btn.BackgroundColor3 = baseBg
		end
	end)
	btn.Activated:Connect(function()
		if props.onClick then
			props.onClick()
		end
		playUiClick()
	end)

	return btn, lbl
end

function ChunkyUI.setActionButtonVariant(btn: TextButton, variant: ActionButtonVariant, textOverride: string?)
	local pal = ACTION_VARIANT_COLORS[variant] or ACTION_VARIANT_COLORS.Primary
	btn:SetAttribute("_ActionBaseBg", pal.bg)
	btn.BackgroundColor3 = pal.bg
	local st = btn:FindFirstChildOfClass("UIStroke")
	if st then
		st.Color = pal.border
	end
	local lbl = btn:FindFirstChild("Label")
	if lbl and lbl:IsA("TextLabel") then
		if textOverride ~= nil then
			lbl.Text = textOverride
		end
		lbl.TextColor3 = pal.text
	end
end

function ChunkyUI.createWoodBrassPopup(props: {
	name: string?,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	title: string,
	icon3D: string?,
	badgeText: string?,
	subtitleBadgeText: string?,
	cautionTrim: boolean?,
	headerHeight: number?,
	showClose: boolean?,
	modal: boolean?,
	accentColor: Color3?,
	parent: Instance,
	zIndex: number?,
	onClose: (() -> ())?,
}): {
	frame: Frame,
	header: Frame,
	titleLabel: TextLabel,
	badgeLabel: TextLabel?,
	body: Frame,
	scale: UIScale,
	setAccentColor: (col: Color3) -> (),
	popIn: (targetScale: number?) -> (),
}
	local M = Palette.HarborModal
	local z = props.zIndex or 30
	local hdrH = props.headerHeight or 42
	local frame = Instance.new("Frame")
	frame.Name = props.name or "WoodBrassPopup"
	frame.Size = props.size
	frame.Position = props.position or UDim2.fromScale(0.5, 0.5)
	frame.AnchorPoint = props.anchorPoint or Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = M.FrameBg
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.ZIndex = z
	frame.Parent = props.parent

	if props.modal ~= false then
		local popupSink = Instance.new("TextButton")
		popupSink.Name = "_PopupClickSink"
		popupSink.Size = UDim2.fromScale(1, 1)
		popupSink.BackgroundTransparency = 1
		popupSink.BorderSizePixel = 0
		popupSink.Text = ""
		popupSink.AutoButtonColor = false
		popupSink.Active = true
		popupSink.Selectable = false
		popupSink.ZIndex = z
		popupSink.Parent = frame
	end

	local outerStroke = ChunkyUI.applyPixelChrome(frame, {
		steps = 2,
		pixelSize = Palette.UI.PixelStepLarge,
		bgColor = M.FrameBg,
		borderColor = props.accentColor or M.BrassGold,
		topInnerHighlight = true,
	})
	ChunkyUI.addBrassCornerBrackets(frame, z + 8)

	if props.cautionTrim then
		local segCount = 14
		local stripeRed = Palette.Colors.CloseRed
		local stripeGold = M.BrassGold
		for _, edgeY in ipairs({ UDim2.fromOffset(22, 0), UDim2.new(0, 22, 1, -4) }) do
			local strip = Instance.new("Frame")
			strip.Name = "CautionHazardStrip"
			strip.Size = UDim2.new(1, -44, 0, 4)
			strip.Position = edgeY
			strip.BackgroundTransparency = 1
			strip.Active = false
			strip.ZIndex = z + 7
			strip.Parent = frame
			for i = 0, segCount - 1 do
				local seg = Instance.new("Frame")
				seg.Size = UDim2.fromScale(1 / segCount, 1)
				seg.Position = UDim2.fromScale(i / segCount, 0)
				seg.BackgroundColor3 = if i % 2 == 0 then stripeRed else stripeGold
				seg.BorderSizePixel = 0
				seg.Active = false
				seg.ZIndex = z + 7
				seg.Parent = strip
			end
		end
	end

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = frame

	if props.modal ~= false then
		local fpUnlock = Instance.new("TextButton")
		fpUnlock.Name = "FirstPersonCursorUnlock"
		fpUnlock.Size = UDim2.fromOffset(1, 1)
		fpUnlock.BackgroundTransparency = 1
		fpUnlock.BorderSizePixel = 0
		fpUnlock.Text = ""
		fpUnlock.AutoButtonColor = false
		fpUnlock.Active = false
		fpUnlock.Selectable = false
		fpUnlock.Modal = true
		fpUnlock.ZIndex = z
		fpUnlock.Parent = frame
	end

	local header = Instance.new("Frame")
	header.Name = "WoodHeader"
	header.Size = UDim2.new(1, -6, 0, hdrH)
	header.Position = UDim2.fromOffset(3, 3)
	header.BackgroundColor3 = M.WoodMid
	header.BorderSizePixel = 0
	header.ZIndex = z + 1
	header.Parent = frame
	ChunkyUI.applyPixelChrome(header, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.WoodMid,
		borderColor = M.BrassDark,
		borderTransparency = 0.2,
	})

	local titleLeft = 12
	if props.icon3D and props.icon3D ~= "" then
		local iconWell = Instance.new("Frame")
		iconWell.Name = "HeaderIconWell"
		iconWell.Size = UDim2.fromOffset(hdrH - 10, hdrH - 10)
		iconWell.Position = UDim2.new(0, 7, 0.5, 0)
		iconWell.AnchorPoint = Vector2.new(0, 0.5)
		iconWell.BackgroundColor3 = M.CardDark
		iconWell.BorderSizePixel = 0
		iconWell.ZIndex = z + 2
		iconWell.Parent = header
		ChunkyUI.applyPixelChrome(iconWell, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = M.CardDark,
			borderColor = M.BrassGold,
			borderTransparency = 0.15,
		})
		ChunkyUI.attachHudIcon3D(iconWell, props.icon3D, UDim2.fromOffset(hdrH - 14, hdrH - 14), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), z + 3)
		titleLeft = hdrH + 4
	end

	local titleRightReserve = 12
	if props.showClose then
		titleRightReserve += 38
	end
	local badgeLabel: TextLabel? = nil
	if props.badgeText and props.badgeText ~= "" then
		local params = Instance.new("GetTextBoundsParams")
		params.Text = props.badgeText
		params.Font = Palette.Fonts.Body
		params.Size = 11
		params.Width = 400
		local okBounds, bounds = pcall(function()
			return TextService:GetTextBoundsAsync(params)
		end)
		local badgeW = if okBounds and bounds then math.clamp(math.ceil(bounds.X) + 22, 72, 210) else math.clamp(#props.badgeText * 7 + 24, 72, 210)
		local badgeBox = Instance.new("Frame")
		badgeBox.Name = "HeaderBadge"
		badgeBox.Size = UDim2.fromOffset(badgeW, 22)
		badgeBox.Position = UDim2.new(1, -(titleRightReserve), 0.5, 0)
		badgeBox.AnchorPoint = Vector2.new(1, 0.5)
		badgeBox.BackgroundColor3 = Color3.fromRGB(48, 34, 18)
		badgeBox.BorderSizePixel = 0
		badgeBox.ZIndex = z + 2
		badgeBox.Parent = header
		ChunkyUI.applyPixelChrome(badgeBox, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Color3.fromRGB(48, 34, 18),
			borderColor = M.BrassGold,
			borderTransparency = 0.2,
		})
		badgeLabel = ChunkyUI.createLabel({
			name = "BadgeTxt",
			text = props.badgeText,
			size = UDim2.fromScale(1, 1),
			textColor = Color3.fromRGB(255, 224, 128),
			textSize = 11,
			font = Palette.Fonts.Body,
			parent = badgeBox,
			zIndex = z + 3,
		})
		titleRightReserve += badgeW + 8
	end

	local hasSubBadge = (props.subtitleBadgeText ~= nil and props.subtitleBadgeText ~= "")
	local titleLabel = ChunkyUI.createLabel({
		name = "PopupTitle",
		text = props.title,
		size = if hasSubBadge then UDim2.new(1, -(titleLeft + titleRightReserve), 0, 24) else UDim2.new(1, -(titleLeft + titleRightReserve), 1, 0),
		position = if hasSubBadge then UDim2.fromOffset(titleLeft, 4) else UDim2.fromOffset(titleLeft, 0),
		textColor = Color3.new(1, 1, 1),
		textSize = if hasSubBadge then 15 else 16,
		font = Palette.Fonts.Banner,
		xAlign = Enum.TextXAlignment.Left,
		parent = header,
		zIndex = z + 3,
		stroke = true,
	})
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd

	if hasSubBadge and props.subtitleBadgeText then
		local subParams = Instance.new("GetTextBoundsParams")
		subParams.Text = props.subtitleBadgeText
		subParams.Font = Palette.Fonts.Body
		subParams.Size = 10
		subParams.Width = 400
		local okSub, subBounds = pcall(function()
			return TextService:GetTextBoundsAsync(subParams)
		end)
		local subW = if okSub and subBounds then math.clamp(math.ceil(subBounds.X) + 20, 80, 260) else math.clamp(#props.subtitleBadgeText * 7 + 20, 80, 260)
		local subBox = Instance.new("Frame")
		subBox.Name = "HeaderSubtitleBadge"
		subBox.Size = UDim2.fromOffset(subW, 19)
		subBox.Position = UDim2.fromOffset(titleLeft, 29)
		subBox.BackgroundColor3 = Color3.fromRGB(58, 38, 18)
		subBox.BorderSizePixel = 0
		subBox.ZIndex = z + 2
		subBox.Parent = header
		ChunkyUI.applyPixelChrome(subBox, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Color3.fromRGB(58, 38, 18),
			borderColor = M.BrassGold,
			borderTransparency = 0.22,
		})
		ChunkyUI.createLabel({
			name = "SubBadgeTxt",
			text = props.subtitleBadgeText,
			size = UDim2.fromScale(1, 1),
			textColor = Color3.fromRGB(255, 224, 128),
			textSize = 10,
			font = Palette.Fonts.Body,
			parent = subBox,
			zIndex = z + 3,
		})
	end

	if props.showClose then
		local closeBtn = Instance.new("TextButton")
		closeBtn.Name = "CloseBtn"
		closeBtn.Size = UDim2.fromOffset(28, 28)
		closeBtn.Position = UDim2.new(1, -8, 0.5, 0)
		closeBtn.AnchorPoint = Vector2.new(1, 0.5)
		closeBtn.BackgroundColor3 = Palette.Colors.CloseRed
		closeBtn.BorderSizePixel = 0
		closeBtn.AutoButtonColor = false
		closeBtn.Text = ""
		closeBtn.ZIndex = z + 4
		closeBtn.Parent = header
		ChunkyUI.applyPixelChrome(closeBtn, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Palette.Colors.CloseRed,
			borderColor = Color3.fromRGB(98, 22, 26),
			borderTransparency = 0.15,
		})
		ChunkyUI.createLabel({
			name = "X",
			text = "×",
			size = UDim2.fromScale(1, 1),
			textColor = Color3.new(1, 1, 1),
			textSize = 16,
			font = Palette.Fonts.Banner,
			parent = closeBtn,
			zIndex = z + 5,
			stroke = true,
		})
		closeBtn.Activated:Connect(function()
			playUiClick()
			if props.onClose then
				props.onClose()
			end
		end)
	end

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.new(1, -16, 1, -(hdrH + 14))
	body.Position = UDim2.fromOffset(8, hdrH + 8)
	body.BackgroundTransparency = 1
	body.ZIndex = z + 1
	body.Parent = frame

	return {
		frame = frame,
		header = header,
		titleLabel = titleLabel,
		badgeLabel = badgeLabel,
		body = body,
		scale = scale,
		setAccentColor = function(col: Color3)
			outerStroke.Color = col
		end,
		popIn = function(targetScale: number?)
			local ts = targetScale or 1.0
			frame.Visible = true
			scale.Scale = ts * 0.86
			TweenService:Create(scale, TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Scale = ts,
			}):Play()
		end,
	}
end

function ChunkyUI.createToastRibbon(props: {
	name: string,
	size: UDim2,
	position: UDim2,
	anchorPoint: Vector2?,
	textSize: number?,
	xAlign: Enum.TextXAlignment?,
	showStatusGlyph: boolean?,
	showDrainBar: boolean?,
	parent: Instance,
	zIndex: number?,
}): {
	frame: Frame,
	scale: UIScale,
	label: TextLabel,
	setAccent: (accent: Color3, glyph: string?) -> (),
	startDrain: (durationSec: number) -> (),
}
	local M = Palette.HarborModal
	local z = props.zIndex or 24
	local frame = Instance.new("Frame")
	frame.Name = props.name
	frame.Size = props.size
	frame.Position = props.position
	frame.AnchorPoint = props.anchorPoint or Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = M.CardDark
	frame.BackgroundTransparency = 0.04
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.ZIndex = z
	frame.Parent = props.parent

	local innerStroke = ChunkyUI.applyPixelChrome(frame, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = Palette.Colors.HeaderSky,
		borderTransparency = 0.08,
		topInnerHighlight = true,
	})
	ChunkyUI.addBrassCornerBrackets(frame, z + 4)

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = frame

	if props.modal ~= false then
		local fpUnlock = Instance.new("TextButton")
		fpUnlock.Name = "FirstPersonCursorUnlock"
		fpUnlock.Size = UDim2.fromOffset(1, 1)
		fpUnlock.BackgroundTransparency = 1
		fpUnlock.BorderSizePixel = 0
		fpUnlock.Text = ""
		fpUnlock.AutoButtonColor = false
		fpUnlock.Active = false
		fpUnlock.Selectable = false
		fpUnlock.Modal = true
		fpUnlock.ZIndex = z
		fpUnlock.Parent = frame
	end

	local accentStrip = Instance.new("Frame")
	accentStrip.Name = "AccentStrip"
	accentStrip.Size = UDim2.new(0, 6, 1, -8)
	accentStrip.Position = UDim2.fromOffset(4, 4)
	accentStrip.BackgroundColor3 = Palette.Colors.HeaderSky
	accentStrip.BorderSizePixel = 0
	accentStrip.ZIndex = z + 2
	accentStrip.Parent = frame

	local glyphLbl: TextLabel? = nil
	local textLeft = 16
	if props.showStatusGlyph then
		glyphLbl = ChunkyUI.createLabel({
			name = "StatusGlyph",
			text = "★",
			size = UDim2.fromOffset(24, 24),
			position = UDim2.new(0, 15, 0.5, -1),
			anchorPoint = Vector2.new(0, 0.5),
			textColor = M.BrassGold,
			textSize = 15,
			font = Palette.Fonts.Banner,
			parent = frame,
			zIndex = z + 3,
			stroke = true,
		})
		textLeft = 42
	end

	local label = ChunkyUI.createLabel({
		name = "ToastText",
		text = "",
		size = UDim2.new(1, -(textLeft + 12), 1, -10),
		position = UDim2.fromOffset(textLeft, 4),
		textColor = Color3.new(1, 1, 1),
		textSize = props.textSize or 15,
		font = Palette.Fonts.Title,
		xAlign = props.xAlign or Enum.TextXAlignment.Left,
		parent = frame,
		zIndex = z + 3,
		stroke = true,
	})
	label.TextWrapped = true

	local drainFill: Frame? = nil
	if props.showDrainBar then
		local track = Instance.new("Frame")
		track.Name = "DrainTrack"
		track.Size = UDim2.new(1, -12, 0, 3)
		track.Position = UDim2.new(0, 6, 1, -4)
		track.AnchorPoint = Vector2.new(0, 1)
		track.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
		track.BorderSizePixel = 0
		track.ClipsDescendants = true
		track.ZIndex = z + 2
		track.Parent = frame

		local fill = Instance.new("Frame")
		fill.Name = "DrainFill"
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = Palette.Colors.HeaderSky
		fill.BorderSizePixel = 0
		fill.ZIndex = z + 3
		fill.Parent = track
		drainFill = fill
	end

	return {
		frame = frame,
		scale = scale,
		label = label,
		setAccent = function(accent: Color3, glyph: string?)
			innerStroke.Color = accent
			accentStrip.BackgroundColor3 = accent
			if drainFill then
				drainFill.BackgroundColor3 = accent
			end
			if glyphLbl then
				glyphLbl.Text = glyph or "★"
				glyphLbl.TextColor3 = accent
			end
		end,
		startDrain = function(durationSec: number)
			if not drainFill then
				return
			end
			drainFill.Size = UDim2.fromScale(1, 1)
			TweenService:Create(drainFill, TweenInfo.new(math.max(0.2, durationSec), Enum.EasingStyle.Linear), {
				Size = UDim2.fromScale(0, 1),
			}):Play()
		end,
	}
end

export type PixelSliderHandle = {
	frame: Frame,
	setValue: (val: number) -> (),
	getValue: () -> number,
}

function ChunkyUI.createPixelSlider(props: {
	name: string?,
	min: number,
	max: number,
	initialValue: number,
	defaultValue: number?,
	step: number?,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	fillColor: Color3?,
	formatValue: ((number) -> string)?,
	parent: Instance,
	zIndex: number?,
	onChanged: ((number) -> ())?,
	onRelease: ((number) -> ())?,
}): PixelSliderHandle
	local z = props.zIndex or 29
	local minV = props.min
	local maxV = math.max(minV + 0.001, props.max)
	local step = props.step or 0
	local fmt = props.formatValue or function(v: number): string
		return string.format("%.0f%%", v * 100)
	end
	local fillCol = props.fillColor or Palette.Colors.HeaderSky

	local function snapVal(raw: number): number
		local clamped = math.clamp(raw, minV, maxV)
		if step > 0 then
			clamped = math.floor((clamped - minV) / step + 0.5) * step + minV
			clamped = math.clamp(clamped, minV, maxV)
		end
		return math.floor(clamped * 100 + 0.5) / 100
	end

	local curVal = snapVal(props.initialValue)
	local isDragging = false
	local lastTapAt = 0

	local root = Instance.new("Frame")
	root.Name = props.name or "PixelSlider"
	root.Size = props.size
	root.Position = props.position or UDim2.new(0, 0, 0, 0)
	root.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	root.BackgroundTransparency = 1
	root.ZIndex = z
	root.Parent = props.parent

	local valLbl = Instance.new("TextLabel")
	valLbl.Name = "ValueReadout"
	valLbl.Size = UDim2.fromOffset(44, 22)
	valLbl.Position = UDim2.new(1, 0, 0.5, 0)
	valLbl.AnchorPoint = Vector2.new(1, 0.5)
	valLbl.BackgroundColor3 = Palette.HarborModal.CardDark
	valLbl.BorderSizePixel = 0
	valLbl.FontFace = Palette.Fonts.Body
	valLbl.TextSize = 11
	valLbl.TextColor3 = Color3.new(1, 1, 1)
	valLbl.Text = fmt(curVal)
	valLbl.ZIndex = z + 1
	valLbl.Parent = root
	local vStroke = Instance.new("UIStroke")
	vStroke.Thickness = 1.5
	vStroke.Color = Palette.HarborModal.CardBorder
	vStroke.LineJoinMode = Enum.LineJoinMode.Miter
	vStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	vStroke.Parent = valLbl

	local trackHit = Instance.new("TextButton")
	trackHit.Name = "TrackHitbox"
	trackHit.Size = UDim2.new(1, -52, 0, 26)
	trackHit.Position = UDim2.new(0, 0, 0.5, 0)
	trackHit.AnchorPoint = Vector2.new(0, 0.5)
	trackHit.BackgroundTransparency = 1
	trackHit.Text = ""
	trackHit.AutoButtonColor = false
	trackHit.ZIndex = z + 2
	trackHit.Parent = root

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Size = UDim2.new(1, 0, 0, 10)
	track.Position = UDim2.fromScale(0, 0.5)
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.BackgroundColor3 = Palette.HarborModal.CardDark
	track.BorderSizePixel = 0
	track.ZIndex = z + 1
	track.Parent = trackHit
	local tStroke = Instance.new("UIStroke")
	tStroke.Thickness = 1.5
	tStroke.Color = Palette.HarborModal.CardBorder
	tStroke.LineJoinMode = Enum.LineJoinMode.Miter
	tStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	tStroke.Parent = track

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0.5, 1)
	fill.BackgroundColor3 = fillCol
	fill.BorderSizePixel = 0
	fill.ZIndex = z + 2
	fill.Parent = track

	local thumb = Instance.new("Frame")
	thumb.Name = "Thumb"
	thumb.Size = UDim2.fromOffset(12, 20)
	thumb.Position = UDim2.fromScale(0.5, 0.5)
	thumb.AnchorPoint = Vector2.new(0.5, 0.5)
	thumb.BackgroundColor3 = Palette.HarborModal.BrassGold
	thumb.BorderSizePixel = 0
	thumb.ZIndex = z + 3
	thumb.Parent = track
	local thStroke = Instance.new("UIStroke")
	thStroke.Thickness = 1.5
	thStroke.Color = Palette.Colors.OutlineDark
	thStroke.LineJoinMode = Enum.LineJoinMode.Miter
	thStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	thStroke.Parent = thumb

	local function render()
		local frac = math.clamp((curVal - minV) / (maxV - minV), 0, 1)
		fill.Size = UDim2.fromScale(frac, 1)
		thumb.Position = UDim2.fromScale(frac, 0.5)
		valLbl.Text = fmt(curVal)
	end
	render()

	local function applyScreenX(screenX: number)
		local absX = track.AbsolutePosition.X
		local absW = math.max(1, track.AbsoluteSize.X)
		local frac = math.clamp((screenX - absX) / absW, 0, 1)
		local nextV = snapVal(minV + frac * (maxV - minV))
		if nextV ~= curVal then
			curVal = nextV
			render()
			if props.onChanged then
				props.onChanged(curVal)
			end
		end
	end

	trackHit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local now = os.clock()
			if props.defaultValue ~= nil and (now - lastTapAt) <= 0.32 then
				lastTapAt = 0
				isDragging = false
				curVal = snapVal(props.defaultValue)
				render()
				if props.onChanged then props.onChanged(curVal) end
				if props.onRelease then props.onRelease(curVal) end
				return
			end
			lastTapAt = now
			isDragging = true
			applyScreenX(input.Position.X)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if not isDragging then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			applyScreenX(input.Position.X)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if not isDragging then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isDragging = false
			if props.onRelease then
				props.onRelease(curVal)
			end
		end
	end)

	return {
		frame = root,
		setValue = function(v: number)
			if isDragging then return end
			curVal = snapVal(v)
			render()
		end,
		getValue = function(): number
			return curVal
		end,
	}
end

return ChunkyUI
