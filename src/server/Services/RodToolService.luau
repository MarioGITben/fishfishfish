--!strict

-- Builds oversized chunky brick-style fishing rod Tools (doc Part 1 §1 & Part 2 §6)
-- and ensures players spawn holding their equipped rod.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local RodsConfig = require(Shared.Config.Rods)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local SizeTiers = require(Shared.Config.SizeTiers)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)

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

function RodToolService.buildRodTool(rodId: string, rodLevel: number?): Tool
	return RodModelBuilder.buildRodTool(rodId, rodLevel or 1)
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
	-- Bold, upscaled held 3D fish (~35-40% bigger!) scaled dynamically by caught weight & rarity so trophies look HUGE in hand!
	local minW = if fInfo then fInfo.weightRange[1] else 1
	local maxW = if fInfo then fInfo.weightRange[2] else 10
	local weightFrac = math.clamp(((fish.weight or minW) - minW) / math.max(0.1, maxW - minW), 0, 1)
	local rarityBonus = if fish.rarity == "Mythic" then 0.62 elseif fish.rarity == "Legendary" then 0.44 elseif fish.rarity == "Epic" then 0.28 elseif fish.rarity == "Rare" then 0.16 else 0
	local scaleFactor = 0.90 + weightFrac * 0.62 + rarityBonus
	-- Giants: scale by how far past the species max they are (capped so the fish never swallows the player)
	local giantTier = SizeTiers.classify(fish.fishId, tonumber(fish.weight))
	if giantTier then
		local ratio = SizeTiers.ratio(fish.fishId, tonumber(fish.weight)) or 1
		scaleFactor *= SizeTiers.visualScale(ratio, "held")
	end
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
		-- Dynamic forward torso clearance so oversized fish sit proudly in front of the player without clipping!
		fishModel:PivotTo(handle.CFrame * CFrame.new(0, 0.42 + scaleFactor * 0.18, -0.68 - scaleFactor * 0.28) * CFrame.Angles(0, math.rad(90), math.rad(10)))

		-- Keep TailPivot / TailSegment articulated via a Motor6D so the held fish wags its tail LIVE in your hands!
		local tailPivotInst = fishModel:FindFirstChild("TailPivot", true)
		local tailPivot: BasePart? = if tailPivotInst and tailPivotInst:IsA("BasePart") then tailPivotInst else nil
		local tailSeg = fishModel:FindFirstChild("TailSegment", true)

		if tailPivot then
			local tailJoint = Instance.new("Motor6D")
			tailJoint.Name = "HeldFishTailJoint"
			tailJoint.Part0 = handle
			tailJoint.Part1 = tailPivot
			tailJoint.C0 = handle.CFrame:ToObjectSpace(tailPivot.CFrame)
			tailJoint.C1 = CFrame.new()
			tailJoint:SetAttribute("SwimStyle", tostring(fishModel:GetAttribute("SwimStyle") or "Wiggle"))
			tailJoint.Parent = handle
			CollectionService:AddTag(tailJoint, "HeldFishTailJoint")
		end

		for _, d in ipairs(fishModel:GetDescendants()) do
			if d:IsA("BasePart") then
				if tailPivot and d == tailPivot then
					-- Connected via HeldFishTailJoint Motor6D above!
				elseif tailPivot and tailSeg and d:IsDescendantOf(tailSeg) then
					local w = Instance.new("WeldConstraint")
					w.Part0 = tailPivot
					w.Part1 = d
					w.Parent = d
				else
					local w = Instance.new("WeldConstraint")
					w.Part0 = handle
					w.Part1 = d
					w.Parent = d
				end
			end
		end

		-- Close-range Flex Overhead Tag ("★ Golden Snapper • 12.4 kg")
		local bb = Instance.new("BillboardGui")
		bb.Name = "FlexFishTag"
		bb.Size = UDim2.fromOffset(if giantTier then 232 else 176, 40)
		bb.StudsOffset = Vector3.new(0, 1.9 * scaleFactor + 0.75, 0)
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
		lbl.Text = string.format("★ %s%s%s\n%s • %s", if giantTier then (string.upper(giantTier.displayName) .. " ") else "", mutPrefix, tool.Name, Format.weight(fish.weight or 1), Format.money(fish.value or 1))
		lbl.TextColor3 = if giantTier then giantTier.color else tier.color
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

function RodToolService.giveEquippedRod(player: Player, playUpgradeBurst: boolean?)
	local data = DataService.get(player)
	if not data then
		return
	end

	clearHandTools(player)

	local character = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	local rodLevel = DataService.getRodLevel(data, data.equippedRod)
	local tool = RodToolService.buildRodTool(data.equippedRod, rodLevel)
	if character then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			tool.Parent = backpack or player
			humanoid:EquipTool(tool)
			if playUpgradeBurst then
				local tip = tool:FindFirstChild("Tip", true)
				if tip and tip:IsA("BasePart") then
					local burst = Instance.new("ParticleEmitter")
					burst.Color = ColorSequence.new(Color3.fromRGB(255, 232, 96), Color3.fromRGB(118, 246, 255))
					burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.42), NumberSequenceKeypoint.new(1, 0) })
					burst.Lifetime = NumberRange.new(0.45, 0.85)
					burst.Speed = NumberRange.new(3.5, 7.5)
					burst.SpreadAngle = Vector2.new(180, 180)
					burst.LightEmission = 0.9
					burst.Rate = 0
					burst.Parent = tip
					burst:Emit(28)
					task.delay(1.1, function()
						if burst.Parent then
							burst:Destroy()
						end
					end)
				end
			end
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
