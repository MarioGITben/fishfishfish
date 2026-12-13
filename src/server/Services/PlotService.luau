--!strict

-- Manages the 8 per-player Harbor Plots (Workspace.Plots.Plot1..Plot8):
-- Assignment on join, respawn on own plot, replicated attributes for visitors, cleanup on leave.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)
local RodsConfig = require(Shared.Config.Rods)
local NetsConfig = require(Shared.Config.Nets)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local StationsConfig = require(Shared.Config.Stations)
local MazeConfig = require(Shared.Config.MazeConfig)
local MarketStallBuilder = require(Shared.Util.MarketStallBuilder)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)

local PlotService = {}

local plotsById: { [number]: Model } = {}
local ownerByPlotId: { [number]: Player } = {}
local plotIdByPlayer: { [Player]: number } = {}
local onTeleportHomeCallbacks: { (Player, string?) -> () } = {}
local plotAttrSigCache: { [Model]: { stockSig: string?, aqSig: string?, rodsSig: string?, lastCustomerLvl: number? } } = {}

local function setAttrIfChanged(inst: Instance, key: string, value: any)
	if inst:GetAttribute(key) ~= value then
		inst:SetAttribute(key, value)
	end
end

function PlotService.onTeleportHome(cb: (Player, string?) -> ())
	table.insert(onTeleportHomeCallbacks, cb)
end

local function setNameplate(plotModel: Model, text: string)
	local signPart = plotModel:FindFirstChild("Nameplate", true)
	if not signPart then
		return
	end
	-- Update physical SurfaceGui signboard (both sides) and any legacy BillboardGui fallback
	for _, desc in ipairs(signPart:GetDescendants()) do
		if desc:IsA("TextLabel") then
			desc.Text = text
		end
	end
end

-- Dynamically moves CashRegister + MV_PlotCashRegister AND NpcCounter to match the plot's active Market Stall tier!
function PlotService.syncCashRegisterPosition(plotModel: Model, customerLevel: number)
	local mc = plotModel:FindFirstChild("MarketCounter", true)
	if not (mc and mc:IsA("BasePart")) then
		return
	end

	-- 1. Sync CashRegister + MV_PlotCashRegister (front-right Lv.1–7, Rear Courtyard facing 180° on Lv.8–10!)
	local reg = plotModel:FindFirstChild("CashRegister", true)
	if reg and reg:IsA("BasePart") then
		local targetCF = MarketStallBuilder.getCashRegisterCFrame(mc.CFrame, customerLevel)
		local posDiff = (reg.Position - targetCF.Position).Magnitude
		local rotDot = reg.CFrame.LookVector:Dot(targetCF.LookVector)
		if posDiff >= 0.05 or rotDot < 0.999 then
			reg.CFrame = targetCF
			local mvReg = plotModel:FindFirstChild("MV_PlotCashRegister")
			if mvReg and mvReg:IsA("Model") then
				mvReg:PivotTo(targetCF * CFrame.new(0, -1.6, 0))
			end
		end
	end

	-- 2. Sync NpcCounter right in front of the stall (slides forward toward Harbor Boulevard on giant Lv.8–Lv.10!)
	local npcSpot = plotModel:FindFirstChild("NpcCounter", true)
	if npcSpot and npcSpot:IsA("BasePart") then
		local targetNpcCF = MarketStallBuilder.getNpcCounterCFrame(mc.CFrame, customerLevel)
		if (npcSpot.Position - targetNpcCF.Position).Magnitude >= 0.05 or npcSpot.CFrame.LookVector:Dot(targetNpcCF.LookVector) < 0.999 then
			npcSpot.CFrame = targetNpcCF
		end
	end
end

local function resetPlotAttributes(plotModel: Model)
	plotModel:SetAttribute("OwnerUserId", 0)
	plotModel:SetAttribute("OwnerName", "")
	plotModel:SetAttribute("AutoRods", 0)
	plotModel:SetAttribute("AutoRodTier", 1)
	plotModel:SetAttribute("AutoRod1Id", "StarterRod")
	plotModel:SetAttribute("AutoRod2Id", "StarterRod")
	plotModel:SetAttribute("AutoRod3Id", "StarterRod")
	plotModel:SetAttribute("AutoRod1Level", 1)
	plotModel:SetAttribute("AutoRod2Level", 1)
	plotModel:SetAttribute("AutoRod3Level", 1)
	plotModel:SetAttribute("BucketLevel", 1)
	plotModel:SetAttribute("BucketCount", 0)
	plotModel:SetAttribute("BucketCapacity", HarborConfig.Bucket.levels[1].capacity)
	plotModel:SetAttribute("PierNetSpec", "")
	plotModel:SetAttribute("NetCappedIds", "")
	plotModel:SetAttribute("CustomerLevel", 1)
	plotModel:SetAttribute("StockCount", 0)
	plotModel:SetAttribute("StockCapacity", HarborConfig.Market.customerLevels[1].stockCapacity)
	plotModel:SetAttribute("StockIds", "[]")
	plotModel:SetAttribute("RegisterCash", 0)
	plotModel:SetAttribute("AquariumLevel", 1)
	plotModel:SetAttribute("AquariumCount", 0)
	plotModel:SetAttribute("AquariumCapacity", HarborConfig.Aquarium.levels[1].capacity)
	plotModel:SetAttribute("AquariumBonusPct", 0)
	plotModel:SetAttribute("AquariumFishJson", "[]")
	plotModel:SetAttribute("ChestLevel", 0)
	plotModel:SetAttribute("ChestCount", 0)
	plotModel:SetAttribute("ChestCapacity", 0)
	plotModel:SetAttribute("OwnerLevel", 1)
	plotModel:SetAttribute("TopOwnedRodsJson", "[]")
	plotModel:SetAttribute("TrophyFishId", "")
	setNameplate(plotModel, "")
	PlotService.syncCashRegisterPosition(plotModel, 1)
end

function PlotService.discoverPlots()
	table.clear(plotsById)
	local folder = workspace:FindFirstChild("Plots")
	if not folder then
		warn("[PlotService] Workspace.Plots folder not found yet.")
		return
	end

	for i = 1, HarborConfig.MaxPlots do
		local plot = folder:FindFirstChild("Plot" .. tostring(i))
		if plot and plot:IsA("Model") then
			plot:SetAttribute("PlotId", i)
			plotsById[i] = plot
			-- Keep shoreline RodSpot1..3 synced to HarborConfig so the eastern Aquarium strip stays 100% clear
			local mc = plot:FindFirstChild("MarketCounter", true)
			if mc and mc:IsA("BasePart") and HarborConfig.AutoRod.spotOffsetsX then
				local spotY = HarborConfig.AutoRod.spotOffsetY or -1.6
				local spotZ = HarborConfig.AutoRod.spotOffsetZ or -29.0
				for sIdx, ox in ipairs(HarborConfig.AutoRod.spotOffsetsX) do
					local spot = plot:FindFirstChild("RodSpot" .. tostring(sIdx), true)
					if spot and spot:IsA("BasePart") then
						spot.CFrame = mc.CFrame * CFrame.new(ox, spotY, spotZ)
					end
				end
			end
			resetPlotAttributes(plot)
		end
	end
end

function PlotService.getPlotId(player: Player): number?
	return plotIdByPlayer[player]
end

function PlotService.getPlot(player: Player): Model?
	local id = plotIdByPlayer[player]
	return if id then plotsById[id] else nil
end

-- Backwards-compatible alias
PlotService.getPlotModel = PlotService.getPlot

function PlotService.getPlotById(plotId: number): Model?
	return plotsById[plotId]
end

function PlotService.getOwnerByPlotId(plotId: number): Player?
	return ownerByPlotId[plotId]
end

function PlotService.getAllOccupied(): { { plotId: number, player: Player, plot: Model } }
	local out = {}
	for plotId, player in pairs(ownerByPlotId) do
		local plot = plotsById[plotId]
		if plot and player.Parent then
			table.insert(out, { plotId = plotId, player = player, plot = plot })
		end
	end
	return out
end

function PlotService.getPlotPart(player: Player, partName: string): BasePart?
	local plot = PlotService.getPlot(player)
	if not plot then
		return nil
	end
	local found = plot:FindFirstChild(partName, true)
	if found and found:IsA("BasePart") then
		return found
	end
	return nil
end

function PlotService.isNear(player: Player, partName: string, maxDist: number): boolean
	local character = player.Character
	local hrp = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return false
	end

	local part = PlotService.getPlotPart(player, partName)
	if not part then
		return false
	end

	return (hrp.Position - part.Position).Magnitude <= maxDist
end

function PlotService.teleportToPlot(player: Player)
	local spawnPart = PlotService.getPlotPart(player, "PlotSpawn")
	if not spawnPart then
		return
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if hrp then
		hrp.CFrame = spawnPart.CFrame + Vector3.new(0, 3.2, 0)
	end
end

function PlotService.resolveStationCFrame(player: Player, stationId: string): CFrame?
	local resolvedId = StationsConfig.resolveStationId(stationId)
	local info = if resolvedId then StationsConfig.ById[resolvedId] else nil
	if not info or not resolvedId then
		return nil
	end
	if resolvedId == "MyPlot" then
		local spawnPart = PlotService.getPlotPart(player, "PlotSpawn")
		if spawnPart then
			return spawnPart.CFrame + Vector3.new(0, 3.2, 0)
		end
		return CFrame.new(info.fallbackPos)
	end

	local targetPos = info.fallbackPos
	local lookTarget = info.lookAtPos
	if info.landmarkName then
		local lm = workspace:FindFirstChild(info.landmarkName, true)
		if lm then
			local basePos = if lm:IsA("BasePart") then lm.Position elseif lm:IsA("Model") then lm:GetPivot().Position else nil
			if basePos then
				targetPos = Vector3.new(basePos.X + info.frontOffset.X, math.max(6.8, basePos.Y + info.frontOffset.Y), basePos.Z + info.frontOffset.Z)
				lookTarget = Vector3.new(basePos.X, targetPos.Y, basePos.Z)
			end
		end
	end

	if lookTarget and (lookTarget - targetPos).Magnitude > 0.5 then
		return CFrame.lookAt(targetPos, lookTarget)
	end
	return CFrame.new(targetPos)
end

local function isInsideMazeBox(pos: Vector3, cfg: any): boolean
	local ox, oy, oz = cfg.origin.X, cfg.origin.Y, cfg.origin.Z
	local tw = cfg.cols * cfg.cellSize
	local td = cfg.rows * cfg.cellSize
	return pos.X >= ox - 8 and pos.X <= ox + tw + 8
		and pos.Z >= oz - 8 and pos.Z <= oz + td + 14
		and pos.Y >= oy - 14 and pos.Y <= oy + cfg.wallHeight + 10
end

local function isInsideAnyMaze(pos: Vector3): boolean
	return isInsideMazeBox(pos, MazeConfig.Volcano) or isInsideMazeBox(pos, MazeConfig.Mountain)
end

function PlotService.teleportToStation(player: Player, stationId: any): boolean
	local id = StationsConfig.resolveStationId(stationId)
	if not id then
		Net.get("ActionError"):FireClient(player, {
			code = "InvalidStation",
			message = "Unknown Harbor station! Sail your Boat to visit islands.",
		})
		return false
	end

	local info = StationsConfig.ById[id]
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return false
	end

	if info.region == "Messina" then
		local data = DataService.get(player)
		local pLvl = if data then math.max(1, math.floor(tonumber(data.level) or 1)) else 1
		if pLvl < (info.minLevel or 12) then
			Net.get("ActionError"):FireClient(player, {
				code = "MessinaLevelLocked",
				message = string.format("Reach Lv. %d to unlock %s Fast Travel!", info.minLevel or 12, info.displayName),
			})
			return false
		end
		if StationsConfig.resolveRegion(hrp.Position) ~= "Messina" then
			Net.get("ActionError"):FireClient(player, {
				code = "NotInMessina",
				message = "Sail into the Messina Straits first to travel between island piers!",
			})
			return false
		end
		if isInsideAnyMaze(hrp.Position) then
			Net.get("ActionError"):FireClient(player, {
				code = "MazeBlocked",
				message = "Use the Return Waystone or exit the labyrinth before fast traveling!",
			})
			return false
		end
		if info.requiresDiscovery and (not data or not data.discoveredStations or data.discoveredStations[id] ~= true) then
			Net.get("ActionError"):FireClient(player, {
				code = "StationUndiscovered",
				message = string.format("Sail and step onto %s first to unlock its pier!", info.displayName),
			})
			return false
		end
	end

	local targetCF = PlotService.resolveStationCFrame(player, id)
	if not targetCF then
		return false
	end

	for _, cb in ipairs(onTeleportHomeCallbacks) do
		cb(player, id)
	end

	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.CFrame = targetCF

	local msg = if info.region == "Messina"
		then string.format("⚓ Arrived at %s! Visit the Shipwright to launch your boat.", info.displayName)
		else string.format("%s Arrived at %s!", info.icon, info.displayName)
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "Teleport",
		itemId = id,
		displayName = msg,
	})
	return true
end

function PlotService.updatePlotAttributes(player: Player, data: DataService.PlayerData)
	local plot = PlotService.getPlot(player)
	if not plot then
		return
	end
	local cache = plotAttrSigCache[plot]
	if not cache then
		cache = {}
		plotAttrSigCache[plot] = cache
	end

	setAttrIfChanged(plot, "AutoRods", data.autoRods)
	setAttrIfChanged(plot, "AutoRodTier", data.autoRodTier or 1)
	local spotRods = data.autoRodRods or {}
	local r1 = tostring(spotRods[1] or "StarterRod")
	local r2 = tostring(spotRods[2] or "StarterRod")
	local r3 = tostring(spotRods[3] or "StarterRod")
	setAttrIfChanged(plot, "AutoRod1Id", r1)
	setAttrIfChanged(plot, "AutoRod2Id", r2)
	setAttrIfChanged(plot, "AutoRod3Id", r3)
	setAttrIfChanged(plot, "AutoRod1Level", DataService.getRodLevel(data, r1))
	setAttrIfChanged(plot, "AutoRod2Level", DataService.getRodLevel(data, r2))
	setAttrIfChanged(plot, "AutoRod3Level", DataService.getRodLevel(data, r3))
	setAttrIfChanged(plot, "BucketLevel", data.bucketLevel)
	setAttrIfChanged(plot, "BucketCount", #data.bucketContents)
	setAttrIfChanged(plot, "BucketCapacity", DataService.getBucketCapacity(data))
	local hasTrawlNet = data.nets and data.nets.HarborTrawlNet == true
	if hasTrawlNet then
		local nl = if type(data.netLevels) == "table" then data.netLevels else {}
		local tLvl = NetsConfig.clampScoopLevel(nl.HarborTrawlNet)
		setAttrIfChanged(plot, "PierNetSpec", tostring(tLvl))
	else
		setAttrIfChanged(plot, "PierNetSpec", "")
	end
	local custLvl = data.customerLevel or 1
	setAttrIfChanged(plot, "CustomerLevel", custLvl)
	if cache.lastCustomerLvl ~= custLvl then
		cache.lastCustomerLvl = custLvl
		PlotService.syncCashRegisterPosition(plot, custLvl)
	end
	setAttrIfChanged(plot, "StockCount", #data.marketStock)
	setAttrIfChanged(plot, "StockCapacity", DataService.getMarketStockCapacity(data))
	setAttrIfChanged(plot, "RegisterCash", data.registerCash)

	local maxDisplay = HarborConfig.Market.maxDisplayModels
	local limit = math.min(#data.marketStock, maxDisplay)
	local stockSigParts = table.create(limit)
	for i = 1, limit do
		local f = data.marketStock[i]
		if type(f) == "table" and type(f.uid) == "string" then
			stockSigParts[i] = f.uid
		end
	end
	local stockSig = table.concat(stockSigParts, "|")
	if cache.stockSig ~= stockSig then
		cache.stockSig = stockSig
		local displayList = {}
		for i = 1, limit do
			local f = data.marketStock[i]
			if type(f) == "table" and type(f.uid) == "string" and type(f.fishId) == "string" then
				table.insert(displayList, {
					uid = f.uid,
					fishId = f.fishId,
					mutation = f.mutation,
					rarity = f.rarity,
				})
			end
		end
		local ok, encoded = pcall(HttpService.JSONEncode, HttpService, displayList)
		setAttrIfChanged(plot, "StockIds", if ok then encoded else "[]")
	end

	-- Replicate Aquarium tier, prestige bonus, and live visible swimmers for every player in the harbor!
	setAttrIfChanged(plot, "AquariumLevel", data.aquariumLevel or 1)
	setAttrIfChanged(plot, "AquariumCount", #(data.aquariumContents or {}))
	setAttrIfChanged(plot, "AquariumCapacity", DataService.getAquariumCapacity(data))
	setAttrIfChanged(plot, "AquariumBonusPct", math.floor(DataService.getAquariumMarketBonus(data) * 100 + 0.5))

	local aqList = data.aquariumContents or {}
	local maxSwim = math.min(#aqList, HarborConfig.Aquarium.maxVisibleSwimmers)
	local aqSigParts = table.create(maxSwim)
	for i = 1, maxSwim do
		local f = aqList[i]
		if type(f) == "table" and type(f.uid) == "string" then
			aqSigParts[i] = f.uid
		end
	end
	local aqSig = table.concat(aqSigParts, "|")
	if cache.aqSig ~= aqSig then
		cache.aqSig = aqSig
		local swimList = {}
		for i = 1, maxSwim do
			local f = aqList[i]
			if type(f) == "table" and type(f.uid) == "string" and type(f.fishId) == "string" then
				table.insert(swimList, {
					uid = f.uid,
					fishId = f.fishId,
					rarity = f.rarity,
					mutation = f.mutation,
					weight = f.weight,
				})
			end
		end
		local aqOk, aqEncoded = pcall(HttpService.JSONEncode, HttpService, swimList)
		setAttrIfChanged(plot, "AquariumFishJson", if aqOk then aqEncoded else "[]")
	end

	-- Replicate purchasable 4-tier Storage Chest state across all clients!
	setAttrIfChanged(plot, "ChestLevel", data.chestLevel or 0)
	setAttrIfChanged(plot, "ChestCount", #(data.chestContents or {}))
	setAttrIfChanged(plot, "ChestCapacity", DataService.getChestCapacity(data))

	-- Replicate owner level, top 3 owned rods (for Plot Rod Rack), and rarest discovered species (for Shoreline Trophy Figurine!)
	setAttrIfChanged(plot, "OwnerLevel", math.max(1, math.floor(tonumber(data.level) or 1)))
	local topRods: { { id: string, level: number } } = {}
	local rodSigParts: { string } = {}
	for i = #RodsConfig.List, 1, -1 do
		local r = RodsConfig.List[i]
		if data.rods and data.rods[r.id] then
			local rLvl = DataService.getRodLevel(data, r.id)
			table.insert(topRods, { id = r.id, level = rLvl })
			table.insert(rodSigParts, r.id .. ":" .. tostring(rLvl))
			if #topRods >= 3 then
				break
			end
		end
	end
	local rodsSig = table.concat(rodSigParts, "|")
	if cache.rodsSig ~= rodsSig then
		cache.rodsSig = rodsSig
		local rodsOk, rodsEncoded = pcall(HttpService.JSONEncode, HttpService, topRods)
		setAttrIfChanged(plot, "TopOwnedRodsJson", if rodsOk then rodsEncoded else "[]")
	end

	local indexCount = 0
	if type(data.index) == "table" then
		for _ in pairs(data.index) do
			indexCount += 1
		end
	end
	if cache.indexCount ~= indexCount then
		cache.indexCount = indexCount
		local bestFishId = ""
		local bestRank = 0
		if type(data.index) == "table" then
			for fId, entry in pairs(data.index) do
				if type(entry) == "table" and (tonumber(entry.caught) or 0) > 0 then
					local fInfo = FishConfig.ById[fId]
					if fInfo then
						local tier = RarityConfig.Tiers[fInfo.rarity]
						local rank = ((if tier then (tier.tierIndex or 0) else 0) + 1) * 10000 + (fInfo.baseValue or 0)
						if rank > bestRank then
							bestRank = rank
							bestFishId = fId
						end
					end
				end
			end
		end
		cache.bestFishId = bestFishId
	end
	setAttrIfChanged(plot, "TrophyFishId", cache.bestFishId or "")
end

local function assignPlot(player: Player, data: DataService.PlayerData)
	if plotIdByPlayer[player] then
		PlotService.updatePlotAttributes(player, data)
		return
	end

	if next(plotsById) == nil then
		PlotService.discoverPlots()
	end

	local chosenId: number? = nil
	local order = HarborConfig.AssignmentOrder
	for _, id in ipairs(order) do
		if plotsById[id] and not ownerByPlotId[id] then
			chosenId = id
			break
		end
	end
	if not chosenId then
		for i = 1, HarborConfig.MaxPlots do
			if plotsById[i] and not ownerByPlotId[i] then
				chosenId = i
				break
			end
		end
	end

	if not chosenId then
		warn("[PlotService] All plots occupied; player " .. player.Name .. " can fish at the hub.")
		Net.get("PlotAssigned"):FireClient(player, { plotId = 0, full = true })
		return
	end

	local plot = plotsById[chosenId]
	ownerByPlotId[chosenId] = player
	plotIdByPlayer[player] = chosenId

	-- Populate ALL saved tier attributes (Stall/Bucket/AutoRods/Aquarium) BEFORE OwnerUserId so clients render exact saved tiers atomically on join/relog!
	PlotService.updatePlotAttributes(player, data)
	plot:SetAttribute("OwnerName", player.DisplayName)
	plot:SetAttribute("OwnerUserId", player.UserId)
	setNameplate(plot, player.DisplayName .. "'s Harbor")

	Net.get("PlotAssigned"):FireClient(player, {
		plotId = chosenId,
		plotName = plot.Name,
	})

	if player.Character then
		task.defer(PlotService.teleportToPlot, player)
	end
end

local function releasePlot(player: Player)
	local plotId = plotIdByPlayer[player]
	if not plotId then
		return
	end
	plotIdByPlayer[player] = nil
	if ownerByPlotId[plotId] == player then
		ownerByPlotId[plotId] = nil
		local plot = plotsById[plotId]
		if plot then
			plotAttrSigCache[plot] = nil
			resetPlotAttributes(plot)
		end
	end
end

function PlotService.Init()
	PlotService.discoverPlots()

	DataService.onProfileLoaded(function(player, data)
		assignPlot(player, data)
	end)

	DataService.onStateSynced(function(player, data)
		if plotIdByPlayer[player] then
			PlotService.updatePlotAttributes(player, data)
		end
	end)

	Net.get("RequestState").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "PlotRequestState", 2.0) then
			return
		end
		local plotId = plotIdByPlayer[player]
		if plotId and plotsById[plotId] then
			Net.get("PlotAssigned"):FireClient(player, {
				plotId = plotId,
				plotName = plotsById[plotId].Name,
			})
		end
	end)

	Net.get("TeleportHome").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "TeleportHome", HarborConfig.Interaction.teleportHomeCooldown) then
			return
		end
		for _, cb in ipairs(onTeleportHomeCallbacks) do
			cb(player)
		end
		if plotIdByPlayer[player] then
			PlotService.teleportToPlot(player)
		end
	end)

	Net.get("TeleportStation").OnServerEvent:Connect(function(player, stationId)
		if not RateLimiter.allow(player, "TeleportStation", HarborConfig.Interaction.teleportHomeCooldown) then
			Net.get("ActionError"):FireClient(player, {
				code = "TeleportCooldown",
				message = "Station travel cooling down — wait a moment!",
			})
			return
		end
		PlotService.teleportToStation(player, stationId)
	end)

	Players.PlayerRemoving:Connect(releasePlot)
end

function PlotService.Start()
	local function hookRespawn(player: Player)
		player.CharacterAdded:Connect(function()
			task.wait(0.15)
			local guardUntil = tonumber(player:GetAttribute("_MazeRespawnGuardUntil")) or 0
			local wpGuardUntil = tonumber(player:GetAttribute("_WhirlpoolRespawnGuardUntil")) or 0
			if player:GetAttribute("_MazeRespawnPending") ~= nil or player:GetAttribute("_WhirlpoolRespawnPending") ~= nil or os.clock() < guardUntil or os.clock() < wpGuardUntil then
				return
			end
			if plotIdByPlayer[player] then
				PlotService.teleportToPlot(player)
			end
		end)
	end

	Players.PlayerAdded:Connect(hookRespawn)
	for _, player in ipairs(Players:GetPlayers()) do
		hookRespawn(player)
	end

	-- 1 Hz Step-On Messina Island Discovery Tracker (unlocks each island's station on first visit)
	task.spawn(function()
		while true do
			task.wait(1.0)
			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if not hrp or hrp.Position.X <= 2000 or hrp.Position.Z >= -2000 or hrp.Position.Y < 4.2 then
					continue
				end
				if isInsideAnyMaze(hrp.Position) then
					continue
				end
				local data = DataService.get(player)
				if not data then
					continue
				end
				local pos = hrp.Position
				for _, st in ipairs(StationsConfig.List) do
					if st.requiresDiscovery and st.discoveryBounds and (not data.discoveredStations or not data.discoveredStations[st.id]) then
						local b = st.discoveryBounds
						if math.abs(pos.X - b.center.X) <= b.halfSize.X
							and math.abs(pos.Y - b.center.Y) <= b.halfSize.Y
							and math.abs(pos.Z - b.center.Z) <= b.halfSize.Z then
							DataService.discoverStation(player, st.id)
						end
					end
				end
			end
		end
	end)
end

return PlotService
