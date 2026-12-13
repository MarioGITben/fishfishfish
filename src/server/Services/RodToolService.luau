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
local ItemsConfig = require(Shared.Config.Items)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local SizeTiers = require(Shared.Config.SizeTiers)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
local ItemModelBuilder = require(Shared.Util.ItemModelBuilder)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)

local RodToolService = {}

RodToolService.HELD_FISH_UPSCALE = 1.65

local unequipRodListeners: { (Player) -> () } = {}

function RodToolService.onUnequipRod(cb: (Player) -> ())
	table.insert(unequipRodListeners, cb)
end

local function notifyUnequipRod(player: Player)
	for _, cb in ipairs(unequipRodListeners) do
		task.spawn(cb, player)
	end
end

-- Pure, unit-testable held-in-hand fish scale resolver (~1.65x bold trophy flex across all rarities + Giant scaling!)
function RodToolService.computeHeldFishScale(fishId: string, rarity: string, weight: number?): number
	local fInfo = FishConfig.ById[fishId]
	local minW = if fInfo then fInfo.weightRange[1] else 1
	local maxW = if fInfo then fInfo.weightRange[2] else 10
	local weightFrac = math.clamp(((weight or minW) - minW) / math.max(0.1, maxW - minW), 0, 1)
	local rarityBonus = if rarity == "Mythic" then 0.62 elseif rarity == "Legendary" then 0.44 elseif rarity == "Epic" then 0.28 elseif rarity == "Rare" then 0.16 else 0
	local speciesHeldMult = if fInfo and type((fInfo :: any).heldScaleMult) == "number" then (fInfo :: any).heldScaleMult else 1.0
	local scaleFactor = (0.90 + weightFrac * 0.62 + rarityBonus) * RodToolService.HELD_FISH_UPSCALE * speciesHeldMult
	local giantTier = SizeTiers.classify(fishId, tonumber(weight))
	if giantTier then
		local ratio = SizeTiers.ratio(fishId, tonumber(weight)) or 1
		scaleFactor *= SizeTiers.visualScale(ratio, "held")
	end
	return scaleFactor
end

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

local function setBackHolsterVisible(holster: Model, visible: boolean)
	holster:SetAttribute("ShouldShow", visible)
	for _, d in ipairs(holster:GetDescendants()) do
		if d:IsA("BasePart") then
			if d.Name == "Handle" then
				d.Transparency = 1
			else
				local baseT = d:GetAttribute("_BaseTrans")
				if type(baseT) ~= "number" then
					baseT = d.Transparency
					d:SetAttribute("_BaseTrans", baseT)
				end
				d.Transparency = if visible then (baseT :: number) else 1
			end
		elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("BillboardGui") then
			d.Enabled = visible
		elseif d:IsA("PointLight") then
			d.Enabled = visible
		end
	end
end

-- Pure, unit-testable back-holster CFrame resolver (Tip-Up Hero Diagonal: grip at lower-left back,
-- glowing shaft & tip angled cleanly UP & RIGHT above the shoulder with >= 0.96 stud back clearance!)
function RodToolService.computeBackHolsterCFrame(rodId: string): CFrame
	local rInfo = RodsConfig.ById[rodId]
	local rodLen = if rInfo and type(rInfo.length) == "number" then rInfo.length else 6.0
	local zClear = 0.96 + (if rodLen >= 7.8 then 0.06 else 0)
	local yGrip = -0.42 - math.clamp((rodLen - 5.8) * 0.08, 0, 0.24)
	-- Local -Z (shaft & tip) rotated +98° around X points UP & slightly BACK (+Z), then -38° around Z angles toward right shoulder (+X, +Y)!
	return CFrame.new(-0.34, yGrip, zClear)
		* CFrame.Angles(0, 0, math.rad(-38))
		* CFrame.Angles(math.rad(98), math.rad(8), 0)
end

function RodToolService.syncBackHolsterRod(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end

	local showSetting = (data.settings == nil) or (data.settings.showBackRod ~= false)
	local existing = character:FindFirstChild("BackHolsteredRod")
	if not showSetting then
		if existing then
			existing:Destroy()
		end
		return
	end

	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	if not torso then
		return
	end

	local rodId = tostring(data.equippedRod or "StarterRod")
	local rodLevel = DataService.getRodLevel(data, rodId)
	local heldTool = character:FindFirstChildOfClass("Tool")
	local holdingRod = (heldTool ~= nil and heldTool:GetAttribute("RodId") ~= nil)

	local holster: Model? = if existing and existing:IsA("Model") then existing else nil
	if holster then
		if holster:GetAttribute("RodId") ~= rodId or holster:GetAttribute("RodLevel") ~= rodLevel then
			holster:Destroy()
			holster = nil
		end
	end

	if not holster then
		local built = RodModelBuilder.buildBackHolsterModel(rodId, rodLevel)
		local primary = built.PrimaryPart
		if not primary then
			built:Destroy()
			return
		end
		-- Tip-Up Hero Diagonal mount: ornate reel at lower-left back, tip angling diagonally UP above right shoulder!
		local backOffset = RodToolService.computeBackHolsterCFrame(rodId)
		built:PivotTo(torso.CFrame * backOffset)
		built.Parent = character

		local joint = Instance.new("Motor6D")
		joint.Name = "BackRodJoint"
		joint.Part0 = torso
		joint.Part1 = primary
		joint.C0 = backOffset
		joint.C1 = CFrame.new()
		joint.Parent = torso

		holster = built
	end

	if holster then
		setBackHolsterVisible(holster, not holdingRod)
	end
end

local function clearHandTools(player: Player)
	local character = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, child in ipairs(backpack:GetChildren()) do
			if child:IsA("Tool") and (child:GetAttribute("RodId") ~= nil or child:GetAttribute("FlexFishUid") ~= nil or child:GetAttribute("ItemId") ~= nil) then
				child:Destroy()
			end
		end
	end
	if character then
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("Tool") and (child:GetAttribute("RodId") ~= nil or child:GetAttribute("FlexFishUid") ~= nil or child:GetAttribute("ItemId") ~= nil) then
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

	tool.GripPos = Vector3.new(0, -0.05, -0.10)
	tool.GripForward = Vector3.new(0, 0, -1)
	tool.GripRight = Vector3.new(1, 0, 0)
	tool.GripUp = Vector3.new(0, 1, 0)

	local handle = createPart("Handle", Vector3.new(0.5, 0.5, 0.5), Color3.fromRGB(255, 255, 255))
	handle.Transparency = 1
	handle.Parent = tool

	local fishModel = BrickFishBuilder.build(fish.fishId, fish.mutation)
	-- Bold ~1.65x upscaled held 3D fish scaled dynamically by caught weight, rarity & Giant tier!
	local giantTier = SizeTiers.classify(fish.fishId, tonumber(fish.weight))
	local scaleFactor = RodToolService.computeHeldFishScale(fish.fishId, fish.rarity, fish.weight)
	tool:SetAttribute("FlexFishScale", scaleFactor)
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
		-- Bounding-box-driven forward/vertical torso clearance so upscaled fish & leviathans never clip into the player!
		-- Note: Fish nose faces -Z and width is X before the 90-deg Y pivot, so bboxSize.X = chest-to-flank thickness & bboxSize.Y = height.
		local _, bboxSize = fishModel:GetBoundingBox()
		local extraLift = 0.14 + bboxSize.Y * 0.32
		local extraFwd = -(0.34 + bboxSize.X * 0.46)
		fishModel:PivotTo(handle.CFrame * CFrame.new(0, extraLift, extraFwd) * CFrame.Angles(0, math.rad(90), math.rad(10)))

		-- Keep Tail, Mythic Mouth/Jaw & Mythic Left/Right Wings articulated via Motor6Ds so held fish come ALIVE in your hands!
		local swimStyle = tostring(fishModel:GetAttribute("SwimStyle") or "Wiggle")
		local tailAxis = tostring(fishModel:GetAttribute("TailAxis") or "Yaw")

		local function bindArticulatedSegment(pivotName: string, segName: string, jointName: string, tagName: string): (BasePart?, Instance?)
			local pivInst = fishModel:FindFirstChild(pivotName, true)
			local piv: BasePart? = if pivInst and pivInst:IsA("BasePart") then pivInst else nil
			local seg = fishModel:FindFirstChild(segName, true)
			if piv then
				local joint = Instance.new("Motor6D")
				joint.Name = jointName
				joint.Part0 = handle
				joint.Part1 = piv
				joint.C0 = handle.CFrame:ToObjectSpace(piv.CFrame)
				joint.C1 = CFrame.new()
				joint:SetAttribute("SwimStyle", swimStyle)
				joint:SetAttribute("TailAxis", tailAxis)
				joint.Parent = handle
				CollectionService:AddTag(joint, tagName)
			end
			return piv, seg
		end

		local tailPivot, tailSeg = bindArticulatedSegment("TailPivot", "TailSegment", "HeldFishTailJoint", "HeldFishTailJoint")
		local jawPivot, jawSeg = bindArticulatedSegment("JawPivot", "JawSegment", "HeldFishJawJoint", "HeldFishJawJoint")
		local wingLPivot, wingLSeg = bindArticulatedSegment("LeftWingPivot", "LeftWingSegment", "HeldFishWingLJoint", "HeldFishWingLJoint")
		local wingRPivot, wingRSeg = bindArticulatedSegment("RightWingPivot", "RightWingSegment", "HeldFishWingRJoint", "HeldFishWingRJoint")

		for _, d in ipairs(fishModel:GetDescendants()) do
			if d:IsA("BasePart") then
				if (tailPivot and d == tailPivot)
					or (jawPivot and d == jawPivot)
					or (wingLPivot and d == wingLPivot)
					or (wingRPivot and d == wingRPivot)
				then
					-- Connected via Motor6D above!
				elseif tailPivot and tailSeg and d:IsDescendantOf(tailSeg) then
					local w = Instance.new("WeldConstraint")
					w.Part0 = tailPivot
					w.Part1 = d
					w.Parent = d
				elseif jawPivot and jawSeg and d:IsDescendantOf(jawSeg) then
					local w = Instance.new("WeldConstraint")
					w.Part0 = jawPivot
					w.Part1 = d
					w.Parent = d
				elseif wingLPivot and wingLSeg and d:IsDescendantOf(wingLSeg) then
					local w = Instance.new("WeldConstraint")
					w.Part0 = wingLPivot
					w.Part1 = d
					w.Parent = d
				elseif wingRPivot and wingRSeg and d:IsDescendantOf(wingRSeg) then
					local w = Instance.new("WeldConstraint")
					w.Part0 = wingRPivot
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

		-- Scale glow-gradient wisp widths & attach a luminous held stardust ribbon Trail for Legendary & Mythic Flex Fish!
		if fish.rarity == "Legendary" or fish.rarity == "Mythic" then
			local isMythic = (fish.rarity == "Mythic")
			local sMult = math.clamp(scaleFactor, 1.0, 2.6)
			for _, desc in ipairs(fishModel:GetDescendants()) do
				if desc:IsA("Beam") and (desc.Name == "TierGlowWisp" or desc.Name == "TierGlowWispB") then
					desc.Width0 *= sMult
					desc.Width1 *= sMult
					local baseAmp = tonumber(desc:GetAttribute("WispAmp")) or 0.9
					desc:SetAttribute("WispAmp", baseAmp * sMult)
				end
			end
			local trA = Instance.new("Attachment")
			trA.Name = "HeldGlowTrailA"
			trA.Position = Vector3.new(0, bboxSize.Y * 0.36, 0)
			trA.Parent = primary
			local trB = Instance.new("Attachment")
			trB.Name = "HeldGlowTrailB"
			trB.Position = Vector3.new(0, -bboxSize.Y * 0.36, 0)
			trB.Parent = primary

			local trail = Instance.new("Trail")
			trail.Name = "HeldFishGlowTrail"
			trail.Attachment0 = trA
			trail.Attachment1 = trB
			trail.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			trail.TextureMode = Enum.TextureMode.Wrap
			trail.TextureLength = 3.0
			trail.Color = if isMythic
				then ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(250, 238, 255)),
					ColorSequenceKeypoint.new(0.32, Color3.fromRGB(218, 142, 255)),
					ColorSequenceKeypoint.new(0.68, Color3.fromRGB(168, 82, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(108, 40, 214)),
				})
				else ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 238)),
					ColorSequenceKeypoint.new(0.40, Color3.fromRGB(255, 218, 72)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 138, 38)),
				})
			trail.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.14),
				NumberSequenceKeypoint.new(0.60, 0.50),
				NumberSequenceKeypoint.new(1, 1),
			})
			trail.Lifetime = if isMythic then 0.65 else 0.50
			trail.LightEmission = 1
			trail.LightInfluence = 0
			trail.Parent = primary
		end

		-- Close-range Flex Overhead Tag ("★ Golden Snapper • 12.4 kg")
		local bb = Instance.new("BillboardGui")
		bb.Name = "FlexFishTag"
		bb.Size = UDim2.fromOffset(if giantTier then 232 else 176, 40)
		bb.StudsOffset = Vector3.new(0, bboxSize.Y * 0.58 + 1.1, 0)
		bb.MaxDistance = 36
		bb.AlwaysOnTop = false
		bb.Parent = primary

		local mutPrefix = ""
		local mut1: string? = if type(fish.mutations) == "table" and type(fish.mutations[1]) == "string"
			then fish.mutations[1]
			elseif type(fish.mutation) == "string" and fish.mutation ~= "" then fish.mutation
			else nil
		local mut2: string? = if type(fish.mutations) == "table" and type(fish.mutations[2]) == "string" then fish.mutations[2] else nil
		if mut1 and MutationsConfig.ById[mut1] then
			mutPrefix = MutationsConfig.ById[mut1].displayName .. " "
			if mut2 and MutationsConfig.ById[mut2] then
				mutPrefix ..= "+ " .. MutationsConfig.ById[mut2].displayName .. " "
			end
		end

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(22, 25, 34)
		lbl.BackgroundTransparency = 0.2
		lbl.FontFace = Palette.Fonts.Heading
		lbl.Text = string.format("★ %s%s%s\n%s • %s", if giantTier then (string.upper(giantTier.displayName) .. " ") else "", mutPrefix, tool.Name, Format.weight(fish.weight or 1), Format.money(fish.value or 1))
		lbl.TextColor3 = if mut1 then Color3.new(1, 1, 1) elseif giantTier then giantTier.color else tier.color
		lbl.TextSize = 12
		lbl.Parent = bb
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = lbl
		local st = Instance.new("UIStroke")
		st.Thickness = if mut1 then 2.4 else 2
		st.Color = if mut1 then Color3.new(1, 1, 1) else tier.color
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = lbl
		local ts = Instance.new("UIStroke")
		ts.Thickness = 1.6
		ts.Color = Color3.fromRGB(10, 12, 18)
		ts.Parent = lbl
		if mut1 then
			lbl:SetAttribute("MutationId", mut1)
			st:SetAttribute("MutationId", mut1)
			if mut2 then
				lbl:SetAttribute("MutationId2", mut2)
				st:SetAttribute("MutationId2", mut2)
			end
			CollectionService:AddTag(lbl, "MutatedUiGradient")
			CollectionService:AddTag(st, "MutatedUiGradient")
			if mut1 == "Rainbow" or mut1 == "Glitched" or mut2 == "Rainbow" or mut2 == "Glitched" then
				fishModel:SetAttribute("MutationId", if mut1 == "Rainbow" or mut2 == "Rainbow" then "Rainbow" else "Glitched")
				CollectionService:AddTag(fishModel, "MutatedFish3D")
			end
		end
	end
	fishModel.Parent = tool
	return tool
end

local function isDrivingBoat(player: Player): boolean
	local char = player.Character
	if not char then
		return false
	end
	if char:GetAttribute("DrivingBoat") == true then
		return true
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.SeatPart ~= nil and hum.SeatPart:IsA("VehicleSeat")
end

function RodToolService.giveEquippedRod(player: Player, playUpgradeBurst: boolean?)
	if isDrivingBoat(player) then
		return
	end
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
			RodToolService.syncBackHolsterRod(player)
			return
		end
	end

	if backpack then
		tool.Parent = backpack
	end
end

function RodToolService.giveEquippedRodAndSync(player: Player, playUpgradeBurst: boolean?)
	RodToolService.giveEquippedRod(player, playUpgradeBurst)
	RodToolService.syncBackHolsterRod(player)
end

function RodToolService.equipFlexFish(player: Player, fishUid: string): boolean
	if isDrivingBoat(player) then
		return false
	end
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
			RodToolService.syncBackHolsterRod(player)
			return true
		end
	end
	if backpack then
		tool.Parent = backpack
	end
	RodToolService.syncBackHolsterRod(player)
	return true
end

function RodToolService.equipItem(player: Player, itemId: string): boolean
	if isDrivingBoat(player) then
		return false
	end
	if type(itemId) ~= "string" or ItemsConfig.ById[itemId] == nil then
		return false
	end
	local data = DataService.get(player)
	if not data or type(data.items) ~= "table" or data.items[itemId] ~= true then
		RodToolService.giveEquippedRod(player)
		return false
	end

	clearHandTools(player)
	local character = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	local tool = ItemModelBuilder.buildItemTool(itemId)
	if character then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			tool.Parent = backpack or player
			humanoid:EquipTool(tool)
			RodToolService.syncBackHolsterRod(player)
			return true
		end
	end
	if backpack then
		tool.Parent = backpack
	end
	RodToolService.syncBackHolsterRod(player)
	return true
end

function RodToolService.unequipHandTools(player: Player)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum then
		hum:UnequipTools()
	end
	clearHandTools(player)
	RodToolService.syncBackHolsterRod(player)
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
		local heldItemId = if held then held:GetAttribute("ItemId") else nil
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
		elseif type(heldItemId) == "string" then
			if type(data.items) ~= "table" or data.items[heldItemId] ~= true then
				task.defer(RodToolService.giveEquippedRod, player)
			end
		end
		task.defer(RodToolService.syncBackHolsterRod, player)
	end)

	Net.get("EquipFlexItem").OnServerEvent:Connect(function(player, slotKind, fishUid)
		if not RateLimiter.allow(player, "EquipFlexItem", 0.15) then
			return
		end
		if isDrivingBoat(player) then
			RodToolService.unequipHandTools(player)
			return
		end
		if slotKind == "Empty" then
			notifyUnequipRod(player)
			RodToolService.unequipHandTools(player)
		elseif slotKind == "Rod" then
			RodToolService.giveEquippedRod(player)
		elseif slotKind == "Fish" and type(fishUid) == "string" then
			notifyUnequipRod(player)
			RodToolService.equipFlexFish(player, fishUid)
		elseif slotKind == "Item" and type(fishUid) == "string" then
			notifyUnequipRod(player)
			RodToolService.equipItem(player, fishUid)
		end
	end)

	-- Minecraft-style persistent 5-slot Hotbar editor (Slot 1 is permanently locked to Fishing Rod; Slots 2..5 hold chosen fish).
	Net.get("SetHotbarSlot").OnServerEvent:Connect(function(player, action, slotA, argB)
		if not RateLimiter.allow(player, "SetHotbarSlot", 0.08) then
			return
		end
		local data = DataService.get(player)
		if not data then
			return
		end
		local slots = DataService.pruneHotbarSlots(data)

		if action == "Assign" then
			local slotIdx = math.floor(tonumber(slotA) or 0)
			if slotIdx == 1 then
				Net.get("ActionError"):FireClient(player, "Slot 1 is permanently locked to your Fishing Rod!")
				return
			end
			if slotIdx < 2 or slotIdx > 5 or type(argB) ~= "string" or argB == "" then
				return
			end
			-- Verify player owns this fish in their bag OR owns this equippable Item
			local owned = false
			local parsedItemId = ItemsConfig.parseHotbarToken(argB)
			if parsedItemId ~= nil then
				owned = type(data.items) == "table" and data.items[parsedItemId] == true
			else
				for _, f in ipairs(data.bagContents) do
					if type(f) == "table" and f.uid == argB then
						owned = true
						break
					end
				end
			end
			if not owned then
				return
			end
			local targetKey = tostring(slotIdx)
			local existingKey: string? = nil
			for idx = 2, 5 do
				local k = tostring(idx)
				if slots[k] == argB then
					existingKey = k
					break
				end
			end
			if existingKey == targetKey then
				return
			end
			if existingKey then
				-- Moving a fish already in another hotbar slot swaps them cleanly!
				local displaced = slots[targetKey]
				slots[targetKey] = argB
				slots[existingKey] = displaced
			else
				slots[targetKey] = argB
			end
			DataService.syncClient(player)
			DataService.saveNow(player)
		elseif action == "Swap" then
			local idxA = math.floor(tonumber(slotA) or 0)
			local idxB = math.floor(tonumber(argB) or 0)
			if idxA == 1 or idxB == 1 then
				Net.get("ActionError"):FireClient(player, "Slot 1 is permanently locked to your Fishing Rod!")
				return
			end
			if idxA < 2 or idxA > 5 or idxB < 2 or idxB > 5 or idxA == idxB then
				return
			end
			local keyA = tostring(idxA)
			local keyB = tostring(idxB)
			slots[keyA], slots[keyB] = slots[keyB], slots[keyA]
			DataService.syncClient(player)
			DataService.saveNow(player)
		elseif action == "Clear" then
			local slotIdx = math.floor(tonumber(slotA) or 0)
			if slotIdx == 1 then
				Net.get("ActionError"):FireClient(player, "Slot 1 is permanently locked to your Fishing Rod!")
				return
			end
			if slotIdx < 2 or slotIdx > 5 then
				return
			end
			local key = tostring(slotIdx)
			local prevUid = slots[key]
			if prevUid == nil then
				return
			end
			slots[key] = nil
			-- If player is currently flexing the fish/item they just unassigned from hotbar, swap cleanly back to Rod
			local char = player.Character
			local held = if char then char:FindFirstChildOfClass("Tool") else nil
			local clearedItemId = ItemsConfig.parseHotbarToken(prevUid)
			if held and (held:GetAttribute("FlexFishUid") == prevUid or (clearedItemId ~= nil and held:GetAttribute("ItemId") == clearedItemId)) then
				task.defer(RodToolService.giveEquippedRod, player)
			end
			DataService.syncClient(player)
			DataService.saveNow(player)
		end
	end)
end

function RodToolService.Start()
	local function hookPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			task.wait(0.25)
			if DataService.get(player) then
				RodToolService.giveEquippedRod(player)
				RodToolService.syncBackHolsterRod(player)
			end
		end)
	end

	Players.PlayerAdded:Connect(hookPlayer)
	for _, player in ipairs(Players:GetPlayers()) do
		hookPlayer(player)
	end
end

return RodToolService
