--!strict

-- Realistic Island Water Builder (mirrors CoralLagoonBasin.luau):
-- Upgrades inland & sanctuary water bodies across MythicZoneIsland, Trading Island, MessinaStraitsZone,
-- El Nido Islands, and Isla de Muerta to genuine shimmering Roblox Terrain Water (for lakes, lagoons,
-- springs, cascade pools, and tidepools) and PerfTier-managed translucent animated water (for narrow
-- architectural stone fountains, wells, and waterfalls), while preserving 100% of WaterCheck FishingArea
-- and InlandWater query planes!

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandRegistry = require(Shared.Config.IslandRegistry)

local IslandWaterBuilder = {}

local WATER_RIPPLE_TEX_ID = "rbxasset://textures/particles/smoke_main.dds"

local function makeDecorPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function addAnimatedRippleTex(
	part: BasePart,
	face: Enum.NormalId,
	name: string,
	tileU: number,
	tileV: number,
	scrollU: number,
	scrollV: number,
	transparency: number,
	tint: Color3
)
	if part:FindFirstChild(name) then
		return
	end
	local tex = Instance.new("Texture")
	tex.Name = name
	tex.Face = face
	tex.Texture = WATER_RIPPLE_TEX_ID
	tex.StudsPerTileU = tileU
	tex.StudsPerTileV = tileV
	tex.Transparency = transparency
	tex.Color3 = tint
	tex:SetAttribute("DayTexColor", tint)
	tex:SetAttribute("ScrollU", scrollU)
	tex:SetAttribute("ScrollV", scrollV)
	tex.Parent = part
	CollectionService:AddTag(tex, "AnimatedWaterTex")
end

local function makeQueryPlaneInvisible(part: BasePart, preserveInlandTag: boolean)
	part.Transparency = 1
	part.Reflectance = 0
	part.CanCollide = false
	part.CanQuery = true
	part.CanTouch = false
	part.CastShadow = false
	if not CollectionService:HasTag(part, "FishingArea") then
		CollectionService:AddTag(part, "FishingArea")
	end
	if preserveInlandTag then
		part:SetAttribute("IsInlandWater", true)
		if not CollectionService:HasTag(part, "InlandWater") then
			CollectionService:AddTag(part, "InlandWater")
		end
	end
end

local function upgradeArchitecturalWaterPart(part: BasePart, tint: Color3?, transparency: number?)
	if part:GetAttribute("_RealisticWaterUpgraded") == true then
		return
	end
	part:SetAttribute("_RealisticWaterUpgraded", true)
	local wasOpaque = part.Transparency < 0.08
	part.Material = Enum.Material.Glass
	part.Transparency = transparency or 0.34
	part.Reflectance = 0.24
	if tint then
		part.Color = tint
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CastShadow = false
	part.CanCollide = false
	part.CanTouch = false
	CollectionService:AddTag(part, "IslandWaterGlass")

	-- Add a recessed wet-stone depth liner directly under formerly opaque stone-basin water so translucency shows realistic depth
	if wasOpaque and part.Parent and part.Size.X >= 3 and part.Size.Z >= 3 and part.Size.Y <= 2.2 then
		local linerName = part.Name .. "_WetBasinLiner"
		if not part.Parent:FindFirstChild(linerName) then
			local linerY = part.Position.Y - part.Size.Y * 0.5 - 0.08
			local liner = makeDecorPart(
				part.Parent,
				linerName,
				Vector3.new(math.max(1.5, part.Size.X - 0.35), 0.16, math.max(1.5, part.Size.Z - 0.35)),
				CFrame.new(part.Position.X, linerY, part.Position.Z),
				Color3.fromRGB(24, 58, 72),
				Enum.Material.Slate,
				0
			)
			liner.Shape = part.Shape
		end
	end

	addAnimatedRippleTex(
		part,
		Enum.NormalId.Top,
		"WaterRippleTop",
		math.clamp(math.min(part.Size.X, part.Size.Z) * 0.85, 4, 14),
		math.clamp(math.min(part.Size.X, part.Size.Z) * 0.85, 4, 14),
		1.25,
		0.85,
		0.58,
		Color3.fromRGB(214, 248, 255)
	)
end

-- 1. MythicZoneIsland (Poseidon's Sanctuary Pool): reveal genuine shimmering Terrain Water + subtle Atlantean depths
function IslandWaterBuilder.ensureMythicSanctuaryWater()
	local mythic = workspace:FindFirstChild("MythicZoneIsland")
	if not mythic then
		return
	end
	if mythic:FindFirstChild("MythicWaterBasin") then
		return
	end

	local poolPart = mythic:FindFirstChild("MythicZoneWater")
	if poolPart and poolPart:IsA("BasePart") then
		local p = poolPart.Position
		local sz = poolPart.Size
		-- Tuck 2 studs under surrounding solid Atlantean temple decks for 0-gap corner coverage
		workspace.Terrain:FillBlock(
			CFrame.new(p.X, -1.65, p.Z),
			Vector3.new(sz.X + 4, 4.4, sz.Z + 4),
			Enum.Material.Water
		)
		makeQueryPlaneInvisible(poolPart, false)
	end

	local folder = Instance.new("Folder")
	folder.Name = "MythicWaterBasin"
	folder.Parent = mythic

	-- Submerged Atlantean floor slab + glowing rune cross visible through crystal-clear Terrain Water
	makeDecorPart(
		folder,
		"SanctuarySeabed",
		Vector3.new(62, 0.6, 62),
		CFrame.new(190, -4.4, 760),
		Color3.fromRGB(16, 56, 98),
		Enum.Material.Limestone,
		0
	)
	makeDecorPart(
		folder,
		"SanctuaryRuneCrossA",
		Vector3.new(38, 0.25, 3.2),
		CFrame.new(190, -4.02, 760),
		Color3.fromRGB(48, 224, 255),
		Enum.Material.Neon,
		0.25
	)
	makeDecorPart(
		folder,
		"SanctuaryRuneCrossB",
		Vector3.new(3.2, 0.25, 38),
		CFrame.new(190, -4.02, 760),
		Color3.fromRGB(48, 224, 255),
		Enum.Material.Neon,
		0.25
	)

	-- Gentle rising sanctuary bubbles (PerfTier-scaled & culled via IslandWaterFx tag)
	local bubbleAnchor = makeDecorPart(
		folder,
		"SanctuaryBubbleCore",
		Vector3.new(12, 0.4, 12),
		CFrame.new(190, -3.5, 760),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		1
	)
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Name = "SanctuaryBubbles"
	bubbles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	bubbles.Color = ColorSequence.new(Color3.fromRGB(142, 244, 255), Color3.fromRGB(232, 252, 255))
	bubbles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.75, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	bubbles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(1, 0.48),
	})
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Speed = NumberRange.new(1.8, 2.8)
	bubbles.Lifetime = NumberRange.new(1.4, 2.2)
	bubbles.SpreadAngle = Vector2.new(18, 18)
	bubbles.Rate = 5
	bubbles:SetAttribute("BaseRate", 5)
	bubbles.Parent = bubbleAnchor
	CollectionService:AddTag(bubbles, "IslandWaterFx")

	-- Strictly 2 budgeted underwater cerulean caustic PointLights (Shadows = false, distance-culled & OFF on Low)
	for idx, dz in ipairs({ -14, 14 }) do
		local anchor = makeDecorPart(
			folder,
			"SanctuaryCausticLight_" .. tostring(idx),
			Vector3.new(0.5, 0.5, 0.5),
			CFrame.new(190, -1.6, 760 + dz),
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic,
			1
		)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(58, 214, 255)
		pl.Range = 36
		pl.Brightness = 1.1
		pl.Shadows = false
		pl:SetAttribute("BaseBrightness", 1.1)
		pl.Parent = anchor
		CollectionService:AddTag(pl, "IslandWaterLight")
	end
end

-- 2. Trading Island: real Terrain Water in the 8 carved Spring tiles + 4 terraced Cascade Pools + translucent flowing Falls!
function IslandWaterBuilder.ensureTradingIslandWater()
	local ti = IslandRegistry.findWorkspaceIsland("Trading Island")
	if not ti then
		return
	end
	if ti:GetAttribute("_RealisticWaterApplied") == true then
		return
	end
	ti:SetAttribute("_RealisticWaterApplied", true)

	local watercourses: { BasePart } = {}
	local springs: { BasePart } = {}
	local pools: { BasePart } = {}
	local falls: { BasePart } = {}

	for _, d in ipairs(ti:GetDescendants()) do
		if d:IsA("BasePart") then
			if d.Name == "Spring" and not d.CanCollide then
				table.insert(springs, d)
			elseif d.Name == "Pool" and not d.CanCollide then
				table.insert(pools, d)
			elseif d.Name == "Watercourse" and d.CanCollide then
				table.insert(watercourses, d)
			elseif d.Name == "Fall" and not d.CanCollide then
				table.insert(falls, d)
			end
		end
	end

	-- 2A. Carved Spring stream channel (Y=[1.70..4.00], safely clear under the Y=3.43 wooden Spring crossing bridge!)
	-- Expand +8 studs in X (+4 tucked inside BOTH solid Y=4.00 Tidal shelf banks) & +6 in Z across bends for 100% wall-to-wall zero-gap water!
	for _, sp in ipairs(springs) do
		local fillW = sp.Size.X + 8.0
		local fillL = sp.Size.Z + 6.0
		workspace.Terrain:FillBlock(
			CFrame.new(sp.Position.X, 1.90, sp.Position.Z),
			Vector3.new(fillW, 2.15, fillL),
			Enum.Material.Water
		)
		sp:SetAttribute("IsCascadeSpring", true)
		makeQueryPlaneInvisible(sp, true)
	end

	-- 2B. Four terraced Cascade Pools (recess limestone Watercourse bed by 1.4 studs, tuck Terrain water +2.5 studs inside the 7-stud thick Spring walls!)
	for _, pool in ipairs(pools) do
		for _, wc in ipairs(watercourses) do
			if math.abs(wc.Position.X - pool.Position.X) <= 1.5 and math.abs(wc.Position.Z - pool.Position.Z) <= 1.5 then
				if wc:GetAttribute("_BasinRecessed") ~= true and wc.Size.Y > 3.0 then
					wc:SetAttribute("_BasinRecessed", true)
					wc.Size = Vector3.new(wc.Size.X, wc.Size.Y - 1.4, wc.Size.Z)
					wc.Position = wc.Position - Vector3.new(0, 0.7, 0)
					wc.Color = Color3.fromRGB(92, 102, 88)
				end
			end
		end
		local poolTopY = pool.Position.Y + pool.Size.Y * 0.5
		-- Tuck sides deep inside the 7-stud Spring walls & back into the upper Watercourse while staying flush behind the front Fall lip!
		workspace.Terrain:FillBlock(
			CFrame.new(pool.Position.X, poolTopY - 0.92, pool.Position.Z + 1.4),
			Vector3.new(pool.Size.X + 5.0, 1.95, pool.Size.Z + 1.0),
			Enum.Material.Water
		)
		pool:SetAttribute("IsCascadeSpring", true)
		makeQueryPlaneInvisible(pool, true)
	end

	-- 2C. Four cascading Fall waterfalls -> span full 9.8-stud channel width + translucent Glass (Medium/Low -> SmoothPlastic) + visible front-only scroll tex!
	for _, fall in ipairs(falls) do
		if fall.Size.X < 9.6 then
			fall.Size = Vector3.new(9.8, fall.Size.Y, fall.Size.Z)
		end
		fall.Material = Enum.Material.Glass
		fall.Transparency = 0.34
		fall.Reflectance = 0.22
		fall.Color = Color3.fromRGB(94, 214, 224)
		fall.CastShadow = false
		CollectionService:AddTag(fall, "IslandWaterGlass")
		addAnimatedRippleTex(fall, Enum.NormalId.Front, "CascadeFlowFront", 6, 10, 0, -7.2, 0.42, Color3.fromRGB(224, 252, 255))
	end
end

-- 3. MessinaStraitsZone: real Terrain Water in PeloroMiniLake, Cascata Verde Pool, CalabriaSpring & 3 Tidepools + translucent stone fountains/wells!
function IslandWaterBuilder.ensureMessinaInlandWater()
	local messina = workspace:FindFirstChild("MessinaStraitsZone")
	if not messina then
		return
	end
	if messina:GetAttribute("_RealisticWaterApplied") == true then
		return
	end
	messina:SetAttribute("_RealisticWaterApplied", true)

	local function fillLakeBasin(part: BasePart, insetXZ: number, fillThickness: number)
		local topY = part.Position.Y + part.Size.Y * 0.5
		local fillW = math.max(4, part.Size.X - insetXZ)
		local fillL = math.max(4, part.Size.Z - insetXZ)
		workspace.Terrain:FillBlock(
			CFrame.new(part.Position.X, topY - fillThickness * 0.5 + 0.08, part.Position.Z),
			Vector3.new(fillW, fillThickness, fillL),
			Enum.Material.Water
		)
		makeQueryPlaneInvisible(part, true)
	end

	for _, d in ipairs(messina:GetDescendants()) do
		if not d:IsA("BasePart") or d.CanCollide then
			continue
		end
		local n = d.Name
		local pn = if d.Parent then d.Parent.Name else ""

		-- Large lakes & plunge pool -> genuine shimmering Terrain Water tucked cleanly inside natural boulder rims (0 dry gap!)
		if (n == "LakeWater" and (pn == "PeloroMiniLake" or pn == "CalabriaSpring")) then
			fillLakeBasin(d, -1.5, 1.95)
			local bed = d.Parent and d.Parent:FindFirstChild("LakeBedMain")
			if bed and bed:IsA("BasePart") then
				bed.Color = Color3.fromRGB(92, 118, 108)
			end
		elseif n == "Pool" and pn == "Cascata Verde" then
			fillLakeBasin(d, 0.8, 2.0)
		elseif string.sub(n, 1, 14) == "TidepoolWater_" then
			fillLakeBasin(d, 0.4, 1.75)
		-- Compact architectural stone fountains, wells, cisterns & troughs -> translucent reflective animated water (zero voxel bleed!)
		elseif n == "SeaFountWater"
			or n == "BelvFountWater"
			or n == "WellWater"
			or n == "CisternWater"
			or n == "SpringTroughWater"
			or n == "Landmark_NE_CisternPool"
			or string.sub(n, 1, 9) == "MV_water_"
		then
			upgradeArchitecturalWaterPart(d, Color3.fromRGB(54, 184, 212), 0.32)
		end
	end
end

-- 4. El Nido Islands: pale-sand shallow lagoon seabed & subtle shore foam beneath the emerald-turquoise Terrain Water!
function IslandWaterBuilder.ensureElNidoLagoonShallows()
	local elNido = IslandRegistry.findWorkspaceIsland("El Nido Islands")
	if not elNido then
		return
	end
	if elNido:FindFirstChild("ElNidoLagoonShallows") then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "ElNidoLagoonShallows"
	folder.Parent = elNido

	local lagoons = {
		{ name = "MinilocSmallLagoon", x = -3336, z = -520, diam = 135 },
		{ name = "MinilocSecretLagoon", x = -3540, z = -503, diam = 115 },
		{ name = "MatinlocSecretBeach", x = -3096, z = -1280, diam = 115 },
	}
	for _, lg in ipairs(lagoons) do
		local shoal = makeDecorPart(
			folder,
			lg.name .. "_ShoalSand",
			Vector3.new(0.6, lg.diam, lg.diam),
			CFrame.new(lg.x, -4.25, lg.z) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(168, 224, 212),
			Enum.Material.Sand,
			0.05
		)
		shoal.Shape = Enum.PartType.Cylinder
	end
end

-- 5. Isla de Muerta: upgrade opaque Mineral Springs & Cascades to translucent emerald glass
function IslandWaterBuilder.ensureIslaDeMuertaSprings()
	local isla = IslandRegistry.findWorkspaceIsland("Isla de Muerta")
	if not isla then
		return
	end
	if isla:GetAttribute("_RealisticWaterApplied") == true then
		return
	end
	isla:SetAttribute("_RealisticWaterApplied", true)

	for _, d in ipairs(isla:GetDescendants()) do
		if d:IsA("BasePart") and not d.CanCollide and d.Parent and d.Parent.Name == "Mineral springs" then
			if d.Name == "Spring" or d.Name == "Cascade" then
				d.Material = Enum.Material.Glass
				d.Transparency = 0.34
				d.Reflectance = 0.22
				d.CastShadow = false
				CollectionService:AddTag(d, "IslandWaterGlass")
			end
		end
	end
end

-- Chunked idempotent server-boot entry point (yields cleanly between islands so startup never freezes!)
function IslandWaterBuilder.ensureAll()
	pcall(IslandWaterBuilder.ensureMythicSanctuaryWater)
	task.wait()
	pcall(IslandWaterBuilder.ensureTradingIslandWater)
	task.wait()
	pcall(IslandWaterBuilder.ensureMessinaInlandWater)
	task.wait()
	pcall(IslandWaterBuilder.ensureElNidoLagoonShallows)
	task.wait()
	pcall(IslandWaterBuilder.ensureIslaDeMuertaSprings)
end

return IslandWaterBuilder
