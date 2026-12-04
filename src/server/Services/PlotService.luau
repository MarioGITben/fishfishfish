--!strict

-- Manages the 8 per-player Harbor Plots (Workspace.Plots.Plot1..Plot8):
-- Assignment on join, respawn on own plot, replicated attributes for visitors, cleanup on leave.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)
local RarityConfig = require(Shared.Config.Rarity)
local TradeConfig = require(Shared.Config.Trade)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)

local PlotService = {}

local plotsById: { [number]: Model } = {}
local ownerByPlotId: { [number]: Player } = {}
local plotIdByPlayer: { [Player]: number } = {}
local onTeleportHomeCallbacks: { (Player) -> () } = {}

function PlotService.onTeleportHome(cb: (Player) -> ())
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
	plotModel:SetAttribute("TradeListingCount", 0)
	plotModel:SetAttribute("TradeListingsJson", "[]")
	plotModel:SetAttribute("TradeTagline", "")
	plotModel:SetAttribute("TradeTopRarity", "")
	setNameplate(plotModel, "")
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

function PlotService.updatePlotAttributes(player: Player, data: DataService.PlayerData)
	local plot = PlotService.getPlot(player)
	if not plot then
		return
	end

	plot:SetAttribute("AutoRods", data.autoRods)
	plot:SetAttribute("AutoRodTier", data.autoRodTier or 1)
	local spotRods = data.autoRodRods or {}
	local r1 = tostring(spotRods[1] or "StarterRod")
	local r2 = tostring(spotRods[2] or "StarterRod")
	local r3 = tostring(spotRods[3] or "StarterRod")
	plot:SetAttribute("AutoRod1Id", r1)
	plot:SetAttribute("AutoRod2Id", r2)
	plot:SetAttribute("AutoRod3Id", r3)
	plot:SetAttribute("AutoRod1Level", DataService.getRodLevel(data, r1))
	plot:SetAttribute("AutoRod2Level", DataService.getRodLevel(data, r2))
	plot:SetAttribute("AutoRod3Level", DataService.getRodLevel(data, r3))
	plot:SetAttribute("BucketLevel", data.bucketLevel)
	plot:SetAttribute("BucketCount", #data.bucketContents)
	plot:SetAttribute("BucketCapacity", DataService.getBucketCapacity(data))
	plot:SetAttribute("CustomerLevel", data.customerLevel)
	plot:SetAttribute("StockCount", #data.marketStock)
	plot:SetAttribute("StockCapacity", DataService.getMarketStockCapacity(data))
	plot:SetAttribute("RegisterCash", data.registerCash)

	local maxDisplay = HarborConfig.Market.maxDisplayModels
	local displayList = {}
	local limit = math.min(#data.marketStock, maxDisplay)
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
	plot:SetAttribute("StockIds", if ok then encoded else "[]")

	-- Replicate Aquarium tier, prestige bonus, and live visible swimmers for every player in the harbor!
	plot:SetAttribute("AquariumLevel", data.aquariumLevel or 1)
	plot:SetAttribute("AquariumCount", #(data.aquariumContents or {}))
	plot:SetAttribute("AquariumCapacity", DataService.getAquariumCapacity(data))
	plot:SetAttribute("AquariumBonusPct", math.floor(DataService.getAquariumMarketBonus(data) * 100 + 0.5))

	local swimList = {}
	local aqList = data.aquariumContents or {}
	local maxSwim = math.min(#aqList, HarborConfig.Aquarium.maxVisibleSwimmers)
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
	plot:SetAttribute("AquariumFishJson", if aqOk then aqEncoded else "[]")

	-- Replicate Player Trade Stall listings, preset tagline, and top rarity beacon to all clients!
	local tradeList = data.tradeListings or {}
	local tradePayload = {}
	local bestTierIdx = 0
	local topRarity = ""
	local hasMutated = false
	for _, listing in ipairs(tradeList) do
		if type(listing) == "table" and type(listing.listingId) == "string" then
			if listing.itemType == "Fish" and type(listing.fish) == "table" then
				local f = listing.fish
				local tierInfo = RarityConfig.Tiers[f.rarity]
				local tIdx = if tierInfo then tierInfo.tierIndex else 1
				if tIdx > bestTierIdx then
					bestTierIdx = tIdx
					topRarity = f.rarity
				end
				if (type(f.mutation) == "string" and f.mutation ~= "") or (type(f.mutations) == "table" and #f.mutations > 0) then
					hasMutated = true
				end
				table.insert(tradePayload, {
					listingId = listing.listingId,
					itemType = "Fish",
					price = listing.price,
					listedAt = listing.listedAt,
					fish = {
						uid = f.uid,
						fishId = f.fishId,
						rarity = f.rarity,
						mutation = f.mutation,
						mutations = f.mutations,
						weight = f.weight,
						value = f.value,
					},
				})
			elseif listing.itemType == "Potion" and type(listing.potionId) == "string" then
				if listing.potionId == "MegaLuckPotion" and bestTierIdx < 4 then
					bestTierIdx = 4
					topRarity = "Epic"
				end
				table.insert(tradePayload, {
					listingId = listing.listingId,
					itemType = "Potion",
					price = listing.price,
					listedAt = listing.listedAt,
					potionId = listing.potionId,
				})
			end
		end
	end
	if topRarity ~= "Mythic" and topRarity ~= "Legendary" and hasMutated then
		topRarity = "Mutated"
	end
	local trOk, trEncoded = pcall(HttpService.JSONEncode, HttpService, tradePayload)
	plot:SetAttribute("TradeListingCount", #tradePayload)
	plot:SetAttribute("TradeListingsJson", if trOk then trEncoded else "[]")
	plot:SetAttribute("TradeTagline", TradeConfig.resolveTaglineText(data.tradeStallTagline))
	plot:SetAttribute("TradeTopRarity", topRarity)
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

	Players.PlayerRemoving:Connect(releasePlot)
end

function PlotService.Start()
	local function hookRespawn(player: Player)
		player.CharacterAdded:Connect(function()
			task.wait(0.15)
			if plotIdByPlayer[player] then
				PlotService.teleportToPlot(player)
			end
		end)
	end

	Players.PlayerAdded:Connect(hookRespawn)
	for _, player in ipairs(Players:GetPlayers()) do
		hookRespawn(player)
	end
end

return PlotService
