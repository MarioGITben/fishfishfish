--!strict

-- Builds oversized chunky brick-style fishing rod Tools (doc Part 1 §1 & Part 2 §6)
-- and ensures players spawn holding their equipped rod.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local RodsConfig = require(Shared.Config.Rods)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)

local RodToolService = {}

local function createPart(name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.Massless = true
	return p
end

local function weld(a: BasePart, b: BasePart, offset: CFrame)
	b.CFrame = a.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

function RodToolService.buildRodTool(rodId: string): Tool
	local info = RodsConfig.ById[rodId] or RodsConfig.List[1]

	local tool = Instance.new("Tool")
	tool.Name = info.displayName
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("RodId", info.id)

	-- Grip so the rod points forward and upward in a fun oversized toy pose
	tool.GripPos = Vector3.new(0, -0.35, 0)
	tool.GripForward = Vector3.new(0, 0, -1)
	tool.GripRight = Vector3.new(1, 0, 0)
	tool.GripUp = Vector3.new(0, 1, 0)

	local handle = createPart("Handle", Vector3.new(0.45, 0.45, 1.6), Color3.fromRGB(62, 54, 48))
	handle.Parent = tool

	local isGold = info.id == "GoldenBrickRod"
	local isPrismatic = info.id == "PrismaticIndexRod"

	local reelMat = if isPrismatic then Enum.Material.Neon elseif isGold then Enum.Material.Metal else Enum.Material.SmoothPlastic
	local reel = createPart("Reel", Vector3.new(0.75, 0.75, 0.75), info.accentColor, reelMat)
	reel.Shape = Enum.PartType.Cylinder
	reel.Parent = tool
	weld(handle, reel, CFrame.new(0, -0.45, -0.55) * CFrame.Angles(0, 0, math.rad(90)))

	local shaftMat = if isPrismatic then Enum.Material.Neon elseif isGold then Enum.Material.Metal else Enum.Material.SmoothPlastic
	local shaft = createPart("Shaft", Vector3.new(0.28, 0.28, info.length), info.color, shaftMat)
	shaft.Parent = tool
	weld(handle, shaft, CFrame.new(0, 0.08, -(0.8 + info.length * 0.5)) * CFrame.Angles(math.rad(10), 0, 0))

	local tip = createPart("Tip", Vector3.new(0.44, 0.44, 0.44), info.accentColor, Enum.Material.Neon)
	tip.Shape = Enum.PartType.Ball
	tip.Parent = tool
	weld(shaft, tip, CFrame.new(0, 0, -(info.length * 0.5 + 0.15)))

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "RodTip"
	tipAtt.Parent = tip

	-- Distinct visual flair per higher tier
	if info.order >= 3 then
		local ring = createPart("TrimRing", Vector3.new(0.55, 0.55, 0.35), info.accentColor, if isPrismatic then Enum.Material.Neon else Enum.Material.SmoothPlastic)
		ring.Parent = tool
		weld(shaft, ring, CFrame.new(0, 0, info.length * 0.25))
	end
	if isPrismatic then
		-- Exclusive Fish Index Prismatic Rod: twin rainbow neon rings + prismatic sparkle aura!
		local ring2 = createPart("PrismaticRing", Vector3.new(0.52, 0.52, 0.32), Color3.fromRGB(255, 226, 72), Enum.Material.Neon)
		ring2.Parent = tool
		weld(shaft, ring2, CFrame.new(0, 0, -info.length * 0.12))

		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 92, 224)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(82, 248, 255)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(255, 228, 72)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(142, 255, 136)),
		})
		sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.34), NumberSequenceKeypoint.new(1, 0) })
		sparkles.Lifetime = NumberRange.new(0.45, 0.95)
		sparkles.Rate = 20
		sparkles.Speed = NumberRange.new(1.2, 3.2)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Parent = tip
	elseif info.order >= 5 then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 224, 68), Color3.fromRGB(255, 255, 255))
		sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
		sparkles.Lifetime = NumberRange.new(0.4, 0.8)
		sparkles.Rate = 12
		sparkles.Speed = NumberRange.new(1, 2.5)
		sparkles.Parent = tip
	end

	return tool
end

local function clearHandTools(player: Player)
	local character = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, child in ipairs(backpack:GetChildren()) do
			if child:IsA("Tool") and (child:GetAttribute("RodId") ~= nil or child:GetAttribute("FlexFishUid") ~= nil) then
				child:Destroy()
			end
		end
	end
	if character then
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("Tool") and (child:GetAttribute("RodId") ~= nil or child:GetAttribute("FlexFishUid") ~= nil) then
				child:Destroy()
			end
		end
	end
end

function RodToolService.buildFlexFishTool(fish: DataService.CaughtFish): Tool
	local fInfo = FishConfig.ById[fish.fishId]
	local tier = RarityConfig.Tiers[fish.rarity] or RarityConfig.Tiers.Common
	local tool = Instance.new("Tool")
	tool.Name = if fInfo then fInfo.displayName else fish.fishId
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("FlexFishUid", fish.uid)
	tool:SetAttribute("FlexFishId", fish.fishId)

	tool.GripPos = Vector3.new(0, -0.25, -0.45)
	tool.GripForward = Vector3.new(0, 0, -1)
	tool.GripRight = Vector3.new(1, 0, 0)
	tool.GripUp = Vector3.new(0, 1, 0)

	local handle = createPart("Handle", Vector3.new(0.5, 0.5, 0.5), Color3.fromRGB(255, 255, 255))
	handle.Transparency = 1
	handle.Parent = tool

	local fishModel = BrickFishBuilder.build(fish.fishId, fish.mutation)
	-- Scale held 3D fish dynamically by actual caught weight so trophies look HUGE when flexing!
	local minW = if fInfo then fInfo.weightRange[1] else 1
	local maxW = if fInfo then fInfo.weightRange[2] else 10
	local weightFrac = math.clamp(((fish.weight or minW) - minW) / math.max(0.1, maxW - minW), 0, 1)
	local rarityBonus = if fish.rarity == "Mythic" then 0.45 elseif fish.rarity == "Legendary" then 0.32 elseif fish.rarity == "Epic" then 0.20 elseif fish.rarity == "Rare" then 0.12 else 0
	local scaleFactor = 0.62 + weightFrac * 0.48 + rarityBonus

	local primary = fishModel.PrimaryPart or fishModel:FindFirstChildWhichIsA("BasePart", true)
	if primary then
		local origin = primary.CFrame
		for _, d in ipairs(fishModel:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Size *= scaleFactor
				local rel = origin:ToObjectSpace(d.CFrame)
				d.CFrame = origin * CFrame.new(rel.Position * scaleFactor) * (rel - rel.Position)
				d.Anchored = false
				d.CanCollide = false
				d.Massless = true
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		fishModel:PivotTo(handle.CFrame * CFrame.new(0, 0.35, -0.55) * CFrame.Angles(0, math.rad(90), math.rad(10)))
		for _, d in ipairs(fishModel:GetDescendants()) do
			if d:IsA("BasePart") then
				local w = Instance.new("WeldConstraint")
				w.Part0 = handle
				w.Part1 = d
				w.Parent = d
			end
		end

		-- Close-range Flex Overhead Tag ("★ Golden Snapper • 12.4 kg")
		local bb = Instance.new("BillboardGui")
		bb.Name = "FlexFishTag"
		bb.Size = UDim2.fromOffset(170, 38)
		bb.StudsOffset = Vector3.new(0, 1.8 * scaleFactor + 0.6, 0)
		bb.MaxDistance = 32
		bb.AlwaysOnTop = false
		bb.Parent = primary

		local mutPrefix = ""
		if type(fish.mutation) == "string" and MutationsConfig.ById[fish.mutation] then
			mutPrefix = MutationsConfig.ById[fish.mutation].displayName .. " "
		end

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(22, 25, 34)
		lbl.BackgroundTransparency = 0.2
		lbl.FontFace = Palette.Fonts.Heading
		lbl.Text = string.format("★ %s%s\n%s • %s", mutPrefix, tool.Name, Format.weight(fish.weight or 1), Format.money(fish.value or 1))
		lbl.TextColor3 = tier.color
		lbl.TextSize = 12
		lbl.Parent = bb
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = lbl
		local st = Instance.new("UIStroke")
		st.Thickness = 2
		st.Color = tier.color
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = lbl
		local ts = Instance.new("UIStroke")
		ts.Thickness = 1.6
		ts.Color = Color3.fromRGB(10, 12, 18)
		ts.Parent = lbl
	end
	fishModel.Parent = tool
	return tool
end

function RodToolService.giveEquippedRod(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end

	clearHandTools(player)

	local character = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	local tool = RodToolService.buildRodTool(data.equippedRod)
	if character then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			tool.Parent = backpack or player
			humanoid:EquipTool(tool)
			return
		end
	end

	if backpack then
		tool.Parent = backpack
	end
end

function RodToolService.equipFlexFish(player: Player, fishUid: string): boolean
	local data = DataService.get(player)
	if not data then
		return false
	end
	local found: DataService.CaughtFish? = nil
	for _, f in ipairs(data.bagContents) do
		if type(f) == "table" and f.uid == fishUid then
			found = f
			break
		end
	end
	if not found then
		RodToolService.giveEquippedRod(player)
		return false
	end

	clearHandTools(player)
	local character = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	local tool = RodToolService.buildFlexFishTool(found)
	if character then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			tool.Parent = backpack or player
			humanoid:EquipTool(tool)
			return true
		end
	end
	if backpack then
		tool.Parent = backpack
	end
	return true
end

function RodToolService.unequipHandTools(player: Player)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum then
		hum:UnequipTools()
	end
	clearHandTools(player)
end

function RodToolService.Init()
	DataService.onProfileLoaded(function(player)
		if player.Character then
			task.defer(RodToolService.giveEquippedRod, player)
		end
	end)

	-- Auto-swap back to Fishing Rod if the currently flexed fish was sold/stocked/fused!
	DataService.onStateSynced(function(player, data)
		local char = player.Character
		if not char then
			return
		end
		local held = char:FindFirstChildOfClass("Tool")
		local flexUid = if held then held:GetAttribute("FlexFishUid") else nil
		if type(flexUid) == "string" then
			local stillOwned = false
			for _, f in ipairs(data.bagContents) do
				if type(f) == "table" and f.uid == flexUid then
					stillOwned = true
					break
				end
			end
			if not stillOwned then
				task.defer(RodToolService.giveEquippedRod, player)
			end
		end
	end)

	Net.get("EquipFlexItem").OnServerEvent:Connect(function(player, slotKind, fishUid)
		if not RateLimiter.allow(player, "EquipFlexItem", 0.15) then
			return
		end
		if slotKind == "Empty" then
			RodToolService.unequipHandTools(player)
		elseif slotKind == "Rod" then
			RodToolService.giveEquippedRod(player)
		elseif slotKind == "Fish" and type(fishUid) == "string" then
			RodToolService.equipFlexFish(player, fishUid)
		end
	end)
end

function RodToolService.Start()
	local function hookPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			task.wait(0.25)
			if DataService.get(player) then
				RodToolService.giveEquippedRod(player)
			end
		end)
	end

	Players.PlayerAdded:Connect(hookPlayer)
	for _, player in ipairs(Players:GetPlayers()) do
		hookPlayer(player)
	end
end

return RodToolService
