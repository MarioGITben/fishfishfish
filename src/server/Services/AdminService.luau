--!strict

-- Server-Authoritative Admin Service (Hardened Server-Only AdminAccess Gate — No DBRBAC Yet):
-- • Admin authorization lives strictly in ServerScriptService (src/server/Config/AdminAccess.luau)
--   and is cached per session in `verifiedAdmins[player]` on PlayerAdded (cleared on PlayerRemoving).
-- • Sets replicated read-only attribute `_IsAdmin = true` on authorized players for lazy UI mounting.
-- • Zero server world-model spawning — purely manages grants, equip, plot upgrades, quests,
--   world cycle/weather, universal teleports, presets, and profile resets with [AdminAudit] logs.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local AdminConfig = require(Shared.Config.Admin)
local FishConfig = require(Shared.Config.Fish)
local RodsConfig = require(Shared.Config.Rods)
local BoatsConfig = require(Shared.Config.Boats)
local BagsConfig = require(Shared.Config.Bags)
local NetsConfig = require(Shared.Config.Nets)
local ItemsConfig = require(Shared.Config.Items)
local BaitConfig = require(Shared.Config.Bait)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local HarborConfig = require(Shared.Config.Harbor)
local MutationsConfig = require(Shared.Config.Mutations)
local TitlesConfig = require(Shared.Config.Titles)
local BadgesConfig = require(Shared.Config.Badges)
local QuestConfig = require(Shared.Config.Quest)
local Progression = require(Shared.Config.Progression)
local RetentionConfig = require(Shared.Config.Retention)
local WeatherConfig = require(Shared.Config.Weather)
local CompassLandmarks = require(Shared.Config.CompassLandmarks)
local StationsConfig = require(Shared.Config.Stations)
local Format = require(Shared.Util.Format)
local MarketStallBuilder = require(Shared.Util.MarketStallBuilder)

local AdminAccess = require(script.Parent.Parent.Config.AdminAccess)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local RodToolService = require(script.Parent.RodToolService)
local BoatService = require(script.Parent.BoatService)
local MarketService = require(script.Parent.MarketService)
local TitleService = require(script.Parent.TitleService)
local SprintService = require(script.Parent.SprintService)
local RollService = require(script.Parent.RollService)
local QuestService = require(script.Parent.QuestService)

local AdminService = {}

local VALID_ACTIONS: { [string]: boolean } = {
	-- Economy & Player
	AddMoney = true,
	SetMoney = true,
	AddPearls = true,
	SetPearls = true,
	SetLevel = true,
	AddXp = true,
	MaxSandboxPreset = true,
	ResetProfile = true,
	SetWalkSpeed = true,

	-- Buyables & Gear
	GrantRod = true,
	SetRodLevel = true,
	GrantAllRods = true,
	GrantBoat = true,
	GrantAllBoats = true,
	DespawnBoat = true,
	SetBag = true,
	GrantNet = true,
	SetOfflineCap = true,
	GrantItem = true,
	GrantAllItems = true,
	GrantBait = true,
	GrantAllBait = true,
	GrantPotion = true,
	ActivatePotion = true,
	ClearLuckBoost = true,
	TogglePass = true,
	GrantBoostDuration = true,
	ResetDailyBoostCaps = true,
	SpawnVipBuyer = true,
	EquipTitle = true,
	GrantBadge = true,
	GrantAllBadges = true,
	UnlockAllLandmarks = true,
	CompleteFishIndex = true,

	-- Plot & Containers
	SetPlotUpgrade = true,
	AssignAutoRod = true,
	ClearContainer = true,
	AddRegisterCash = true,

	-- Fish
	GiveFish = true,

	-- Quests & Storylines
	SetTutorialStep = true,
	SetStoryChapter = true,
	SetCompanyContract = true,
	ResetDailyMissions = true,
	ResetDailyReward = true,

	-- World, Environment & Teleports
	SetWorldTime = true,
	SetWeather = true,
	SetInDemandFish = true,
	Teleport = true,
	TeleportToPlayer = true,
	BringPlayer = true,
}

local verifiedAdmins: { [Player]: boolean } = {}

local function isPlayerVerifiedAdmin(player: Player): boolean
	local cached = verifiedAdmins[player]
	if cached ~= nil then
		return cached
	end
	local resolved = AdminAccess.resolveIsAdmin(player)
	verifiedAdmins[player] = resolved
	return resolved
end

-- Pure testable validation helper
function AdminService.isValidAction(action: any): boolean
	return type(action) == "string" and VALID_ACTIONS[action] == true
end

function AdminService.sanitizeFiniteNumber(val: any, minVal: number, maxVal: number, fallback: number): number
	local n = tonumber(val)
	if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
		return fallback
	end
	return math.clamp(n, minVal, maxVal)
end

function AdminService.sanitizeActionPayload(payload: any): (boolean, string?, number?, { [string]: any }?)
	if type(payload) ~= "table" then
		return false, nil, nil, nil
	end
	local action = payload.action
	if not AdminService.isValidAction(action) then
		return false, nil, nil, nil
	end
	local targetUserId: number? = nil
	if payload.targetUserId ~= nil then
		local n = tonumber(payload.targetUserId)
		if type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge then
			targetUserId = math.floor(n)
		end
	end
	local args: { [string]: any } = if type(payload.args) == "table" then payload.args else {}
	return true, action :: string, targetUserId, args
end

local function resolveTargetPlayer(admin: Player, targetUserId: number?): Player?
	if targetUserId == nil or targetUserId == admin.UserId then
		return admin
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.UserId == targetUserId then
			return p
		end
	end
	return nil
end

local function fireFeedback(admin: Player, ok: boolean, message: string, action: string)
	Net.get("AdminFeedback"):FireClient(admin, {
		ok = ok,
		message = message,
		action = action,
	})
end

local function ensureIndexDiscovery(data: DataService.PlayerData, fishId: string, weight: number, mutationId: string?)
	if type(data.index) ~= "table" then
		data.index = {}
	end
	local rec = data.index[fishId]
	if not rec then
		rec = { caught = 0, bestWeight = 0, mutations = {} }
		data.index[fishId] = rec
	end
	rec.caught = math.max(1, (tonumber(rec.caught) or 0) + 1)
	if weight > (tonumber(rec.bestWeight) or 0) then
		rec.bestWeight = weight
	end
	if mutationId then
		if type(rec.mutations) ~= "table" then
			rec.mutations = {}
		end
		rec.mutations[mutationId] = true
	end
end

local function dismountIfSeated(player: Player)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum and hum.SeatPart then
		hum.Sit = false
		task.wait(0.05)
	end
end

local function teleportPlayerToCFrame(player: Player, cf: CFrame, zoneHint: string?)
	dismountIfSeated(player)
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return false
	end
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	if char then
		char:PivotTo(cf)
	end
	if zoneHint == "CoralBay" then
		DataService.setOnCoralBay(player, true)
		DataService.setOnMythicZone(player, false)
		DataService.setOnMessinaStraits(player, false)
	elseif zoneHint == "MythicZone" then
		DataService.setOnCoralBay(player, false)
		DataService.setOnMythicZone(player, true)
		DataService.setOnMessinaStraits(player, false)
	elseif zoneHint == "MessinaStraits" then
		DataService.setOnCoralBay(player, false)
		DataService.setOnMythicZone(player, false)
		DataService.setOnMessinaStraits(player, true)
	elseif zoneHint == "Harbor" then
		DataService.setOnCoralBay(player, false)
		DataService.setOnMythicZone(player, false)
		DataService.setOnMessinaStraits(player, false)
	end
	return true
end

-- =============================================================================
-- MAIN ACTION DISPATCHER
-- =============================================================================

function AdminService.executeAction(
	admin: Player,
	action: string,
	targetUserId: number?,
	args: { [string]: any }
): (boolean, string)
	if not isPlayerVerifiedAdmin(admin) then
		return false, "Unauthorized"
	end

	local target = resolveTargetPlayer(admin, targetUserId)
	if not target then
		return false, "Target player is no longer online"
	end

	local data = DataService.get(target)
	if not data then
		return false, "Target profile not loaded yet"
	end

	local targetLabel = if target == admin then "Self" else target.Name

	-- -------------------------------------------------------------------------
	-- ECONOMY & PLAYER
	-- -------------------------------------------------------------------------
	if action == "AddMoney" then
		local amt = math.floor(AdminService.sanitizeFiniteNumber(args.amount, -1e11, 1e11, 0))
		if amt == 0 then
			return false, "Amount must be non-zero"
		end
		data.money = math.max(0, math.floor(data.money + amt))
		if amt > 0 then
			data.stats.totalEarned += amt
		end
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Money %s (Now %s)", targetLabel, if amt > 0 then ("+" .. Format.money(amt)) else ("-" .. Format.money(-amt)), Format.money(data.money))

	elseif action == "SetMoney" then
		local amt = math.floor(AdminService.sanitizeFiniteNumber(args.amount, 0, 1e12, 0))
		data.money = amt
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Set Money to %s", targetLabel, Format.money(amt))

	elseif action == "AddPearls" then
		local amt = math.floor(AdminService.sanitizeFiniteNumber(args.amount, -100000, 100000, 0))
		if amt == 0 then
			return false, "Amount must be non-zero"
		end
		data.pearls = math.max(0, math.floor(data.pearls + amt))
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Pearls %+d (Now %d)", targetLabel, amt, data.pearls)

	elseif action == "SetPearls" then
		local amt = math.floor(AdminService.sanitizeFiniteNumber(args.amount, 0, 1e6, 0))
		data.pearls = amt
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Set Pearls to %d", targetLabel, amt)

	elseif action == "SetLevel" then
		local lvl = math.floor(AdminService.sanitizeFiniteNumber(args.level, 1, Progression.MaxLevel, 1))
		local applied = DataService.setLevelDirect(target, lvl)
		if not applied then
			return false, "Failed to set level"
		end
		return true, string.format("[%s] Set Level to Lv.%d", targetLabel, applied)

	elseif action == "AddXp" then
		local amt = math.floor(AdminService.sanitizeFiniteNumber(args.amount, 1, 1e8, 500))
		DataService.addXp(target, amt)
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Added +%d XP (Lv.%d)", targetLabel, amt, data.level)

	elseif action == "SetWalkSpeed" then
		local spd = math.floor(AdminService.sanitizeFiniteNumber(args.speed, 0, 200, 16))
		if spd <= 16 then
			target:SetAttribute("_AdminWalkSpeed", nil)
			SprintService.applySpeed(target)
			return true, string.format("[%s] WalkSpeed reset to Normal", targetLabel)
		else
			target:SetAttribute("_AdminWalkSpeed", spd)
			SprintService.applySpeed(target)
			return true, string.format("[%s] WalkSpeed set to %d", targetLabel, spd)
		end

	elseif action == "MaxSandboxPreset" then
		data.money = math.max(data.money, 50000000)
		data.pearls = math.max(data.pearls, 500)
		data.level = Progression.MaxLevel
		data.xp = 0
		data.questStep = QuestConfig.CompletedStepIndex
		data.questProgress = 0
		data.hasEverStocked = true
		data.hasEverCollectedCash = true
		data.offlineCapHours = 4
		-- Unlock all rods @ Lv.5 + equip PoseidonRod
		for _, r in ipairs(RodsConfig.List) do
			data.rods[r.id] = true
			data.rodLevels[r.id] = 5
		end
		data.equippedRod = if RodsConfig.ById.PoseidonRod then "PoseidonRod" else RodsConfig.List[#RodsConfig.List].id
		-- Unlock all boats + equip top boat
		for _, b in ipairs(BoatsConfig.List) do
			data.boats[b.id] = true
		end
		data.equippedBoat = BoatsConfig.List[#BoatsConfig.List].id
		-- Top bag & nets
		data.bag = BagsConfig.List[#BagsConfig.List].id
		for _, n in ipairs(NetsConfig.List) do
			data.nets[n.id] = true
			data.netLevels[n.id] = 5
		end
		-- All items, baits, potions
		for _, it in ipairs(ItemsConfig.List) do
			data.items[it.id] = true
		end
		for _, b in ipairs(BaitConfig.List) do
			data.bait[b.id] = math.max(tonumber(data.bait[b.id]) or 0, 99)
		end
		data.equippedBait = BaitConfig.List[#BaitConfig.List].id
		for _, p in ipairs(DailyRewardsConfig.Potions) do
			data.potions[p.id] = math.max(tonumber(data.potions[p.id]) or 0, 25)
		end
		-- Max Plot Stations
		data.customerLevel = MarketStallBuilder.MaxLevel or 10
		data.chestLevel = 4
		data.aquariumLevel = 4
		data.bucketLevel = 3
		data.autoRods = 3
		data.autoRodTier = 7
		data.autoRodRods = { [1] = data.equippedRod, [2] = data.equippedRod, [3] = data.equippedRod }
		-- Landmarks & Stations
		for _, lm in ipairs(CompassLandmarks.List) do
			data.discoveredLandmarks[lm.id] = true
		end
		for _, st in ipairs(StationsConfig.List) do
			data.discoveredStations[st.id] = true
		end
		-- Session Passes + 12h Auto-Idle
		DataService.setHasExtraCounterSlot(target, true)
		DataService.setHasDoubleCashPass(target, true)
		DataService.setHasDoubleXpPass(target, true)
		DataService.grantAutoCollectDuration(data, 12 * 3600)
		-- Refresh physical rod & plot
		RodToolService.giveEquippedRodAndSync(target, true)
		local plotModel = PlotService.getPlot(target)
		if plotModel then
			PlotService.syncCashRegisterPosition(plotModel, data.customerLevel)
		end
		DataService.forceFullSync(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Applied MAX SANDBOX Preset!", targetLabel)

	elseif action == "ResetProfile" then
		BoatService.despawnBoatForPlayer(target)
		target:SetAttribute("_AdminForcedTitle", nil)
		target:SetAttribute("_AdminWalkSpeed", nil)
		SprintService.applySpeed(target)
		local fresh = DataService.resetProfile(target)
		if not fresh then
			return false, "Failed to reset profile"
		end
		RodToolService.giveEquippedRodAndSync(target, false)
		TitleService.applyOverheadTitle(target, fresh)
		local plotModel = PlotService.getPlot(target)
		if plotModel then
			PlotService.syncCashRegisterPosition(plotModel, fresh.customerLevel)
		end
		return true, string.format("[%s] Profile reset to fresh Lv.1 save!", targetLabel)

	-- -------------------------------------------------------------------------
	-- BUYABLES & GEAR
	-- -------------------------------------------------------------------------
	elseif action == "GrantRod" then
		local rodId = tostring(args.rodId or "")
		local rod = RodsConfig.ById[rodId]
		if not rod then
			return false, "Unknown rod: " .. rodId
		end
		local lvl = math.floor(AdminService.sanitizeFiniteNumber(args.level, 1, 5, tonumber(data.rodLevels[rodId]) or 1))
		data.rods[rodId] = true
		data.rodLevels[rodId] = lvl
		if args.equip ~= false then
			data.equippedRod = rodId
			RodToolService.giveEquippedRodAndSync(target, true)
		end
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Granted %s (Lv.%d)", targetLabel, rod.displayName, lvl)

	elseif action == "SetRodLevel" then
		local rodId = tostring(args.rodId or data.equippedRod or "")
		local rod = RodsConfig.ById[rodId]
		if not rod then
			return false, "Unknown rod: " .. rodId
		end
		local lvl = math.floor(AdminService.sanitizeFiniteNumber(args.level, 1, 5, 5))
		data.rods[rodId] = true
		data.rodLevels[rodId] = lvl
		if data.equippedRod == rodId then
			RodToolService.giveEquippedRodAndSync(target, true)
		end
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] %s set to Lv.%d", targetLabel, rod.displayName, lvl)

	elseif action == "GrantAllRods" then
		local lvl = math.floor(AdminService.sanitizeFiniteNumber(args.level, 1, 5, 5))
		for _, r in ipairs(RodsConfig.List) do
			data.rods[r.id] = true
			data.rodLevels[r.id] = lvl
		end
		data.equippedRod = if RodsConfig.ById.PoseidonRod then "PoseidonRod" else RodsConfig.List[#RodsConfig.List].id
		RodToolService.giveEquippedRodAndSync(target, true)
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Unlocked all %d Rods at Lv.%d!", targetLabel, #RodsConfig.List, lvl)

	elseif action == "GrantBoat" then
		local boatId = tostring(args.boatId or "")
		local boat = BoatsConfig.ById[boatId]
		if not boat then
			return false, "Unknown boat: " .. boatId
		end
		data.boats[boatId] = true
		if args.equip ~= false then
			data.equippedBoat = boatId
		end
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Granted & Equipped %s", targetLabel, boat.displayName)

	elseif action == "GrantAllBoats" then
		for _, b in ipairs(BoatsConfig.List) do
			data.boats[b.id] = true
		end
		data.equippedBoat = BoatsConfig.List[#BoatsConfig.List].id
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Unlocked all %d Boats!", targetLabel, #BoatsConfig.List)

	elseif action == "DespawnBoat" then
		BoatService.despawnBoatForPlayer(target)
		return true, string.format("[%s] Despawned active boat", targetLabel)

	elseif action == "SetBag" then
		local bagId = tostring(args.bagId or "")
		local bag = BagsConfig.ById[bagId]
		if not bag then
			return false, "Unknown bag: " .. bagId
		end
		data.bag = bagId
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Bag set to %s (Cap %d)", targetLabel, bag.displayName, bag.capacity)

	elseif action == "GrantNet" then
		local netId = tostring(args.netId or NetsConfig.List[1].id)
		local net = NetsConfig.ById[netId]
		if not net then
			return false, "Unknown net: " .. netId
		end
		local scoopLvl = math.floor(AdminService.sanitizeFiniteNumber(args.scoopLevel, 1, 5, 5))
		data.nets[netId] = true
		data.netLevels[netId] = scoopLvl
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Granted %s (Scoop Lv.%d)", targetLabel, net.displayName, scoopLvl)

	elseif action == "SetOfflineCap" then
		local hrs = math.floor(AdminService.sanitizeFiniteNumber(args.hours, 2, 4, 4))
		data.offlineCapHours = hrs
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Offline Cap set to %dh", targetLabel, hrs)

	elseif action == "GrantItem" then
		local itemId = tostring(args.itemId or "")
		local item = ItemsConfig.ById[itemId]
		if not item then
			return false, "Unknown item: " .. itemId
		end
		data.items[itemId] = true
		if args.equip == true then
			RodToolService.equipItem(target, itemId)
		end
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Granted %s", targetLabel, item.displayName)

	elseif action == "GrantAllItems" then
		for _, it in ipairs(ItemsConfig.List) do
			data.items[it.id] = true
		end
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Granted all %d Items", targetLabel, #ItemsConfig.List)

	elseif action == "GrantBait" then
		local baitId = tostring(args.baitId or "")
		local bait = BaitConfig.ById[baitId]
		if not bait then
			return false, "Unknown bait: " .. baitId
		end
		local amt = math.floor(AdminService.sanitizeFiniteNumber(args.amount, 1, BaitConfig.MaxStack, 50))
		data.bait[baitId] = math.min(BaitConfig.MaxStack, (tonumber(data.bait[baitId]) or 0) + amt)
		if args.equip == true then
			data.equippedBait = baitId
		end
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] +%d %s (Total %d)", targetLabel, amt, bait.displayName, data.bait[baitId])

	elseif action == "GrantAllBait" then
		local amt = math.floor(AdminService.sanitizeFiniteNumber(args.amount, 1, BaitConfig.MaxStack, 99))
		for _, b in ipairs(BaitConfig.List) do
			data.bait[b.id] = math.min(BaitConfig.MaxStack, (tonumber(data.bait[b.id]) or 0) + amt)
		end
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Added +%d of all %d Baits", targetLabel, amt, #BaitConfig.List)

	elseif action == "GrantPotion" then
		local potId = tostring(args.potionId or "")
		local pot = DailyRewardsConfig.PotionById[potId]
		if not pot then
			return false, "Unknown potion: " .. potId
		end
		local amt = math.floor(AdminService.sanitizeFiniteNumber(args.amount, 1, 99, 10))
		data.potions[potId] = math.min(99, (tonumber(data.potions[potId]) or 0) + amt)
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] +%d %s (Total %d)", targetLabel, amt, pot.displayName, data.potions[potId])

	elseif action == "ActivatePotion" then
		local potId = tostring(args.potionId or "")
		local pot = DailyRewardsConfig.PotionById[potId]
		if not pot then
			return false, "Unknown potion: " .. potId
		end
		local nowSec = os.time()
		data.activeLuckBoost = {
			potionId = pot.id,
			label = pot.displayName,
			bonus = pot.luckBonus,
			mutationMultiplier = pot.mutationMultiplier,
			giantChanceMult = pot.giantChanceMult,
			expiresAt = nowSec + pot.durationSeconds,
		}
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Activated %s (%s)", targetLabel, pot.displayName, pot.shortLabel)

	elseif action == "ClearLuckBoost" then
		data.activeLuckBoost = nil
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Cleared active Luck Boost", targetLabel)

	elseif action == "TogglePass" then
		local passKey = tostring(args.pass or "")
		local enabled = args.enabled == true
		if passKey == "ExtraCounterSlot" then
			DataService.setHasExtraCounterSlot(target, enabled)
		elseif passKey == "DoubleCash" then
			DataService.setHasDoubleCashPass(target, enabled)
		elseif passKey == "DoubleXp" then
			DataService.setHasDoubleXpPass(target, enabled)
		else
			return false, "Unknown pass: " .. passKey
		end
		DataService.syncClient(target)
		return true, string.format("[%s] %s = %s (Session)", targetLabel, passKey, if enabled then "ON" else "OFF")

	elseif action == "GrantBoostDuration" then
		local kind = tostring(args.kind or "")
		local hours = AdminService.sanitizeFiniteNumber(args.hours, 0.25, 12, 1)
		local sec = math.floor(hours * 3600)
		if kind == "AutoCollect" then
			DataService.grantAutoCollectDuration(data, sec)
		elseif kind == "DoubleCash" then
			DataService.grantDoubleCashDuration(data, sec)
		else
			return false, "Unknown boost kind: " .. kind
		end
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Granted +%gh %s", targetLabel, hours, kind)

	elseif action == "ResetDailyBoostCaps" then
		data.dailyBoostPurchaseDays = {}
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Cleared daily Quartermaster boost caps", targetLabel)

	elseif action == "SpawnVipBuyer" then
		local ok, msg = MarketService.spawnGuaranteedVipForPlayer(target)
		return ok, string.format("[%s] %s", targetLabel, msg)

	elseif action == "EquipTitle" then
		local titleId = args.titleId
		if titleId == nil or titleId == "" then
			data.equippedTitle = nil
			target:SetAttribute("_AdminForcedTitle", nil)
			TitleService.applyOverheadTitle(target, data)
			DataService.syncClient(target)
			DataService.saveNow(target)
			return true, string.format("[%s] Unequipped Title", targetLabel)
		end
		local tId = tostring(titleId)
		local def = TitlesConfig.ById[tId]
		if not def then
			return false, "Unknown title: " .. tId
		end
		target:SetAttribute("_AdminForcedTitle", tId)
		data.equippedTitle = tId
		TitleService.applyOverheadTitle(target, data)
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Equipped Title: %s", targetLabel, def.displayName)

	elseif action == "GrantBadge" then
		local badgeId = tostring(args.badgeId or "")
		if not BadgesConfig.ById[badgeId] then
			return false, "Unknown badge: " .. badgeId
		end
		DataService.awardBadge(target, badgeId)
		return true, string.format("[%s] Awarded Badge: %s", targetLabel, badgeId)

	elseif action == "GrantAllBadges" then
		for _, b in ipairs(BadgesConfig.List) do
			DataService.awardBadge(target, b.id)
		end
		return true, string.format("[%s] Awarded all %d Badges", targetLabel, #BadgesConfig.List)

	elseif action == "UnlockAllLandmarks" then
		for _, lm in ipairs(CompassLandmarks.List) do
			data.discoveredLandmarks[lm.id] = true
		end
		for _, st in ipairs(StationsConfig.List) do
			data.discoveredStations[st.id] = true
		end
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Unlocked all Compass Landmarks & Piers", targetLabel)

	elseif action == "CompleteFishIndex" then
		for _, f in ipairs(FishConfig.List) do
			ensureIndexDiscovery(data, f.id, f.weightRange[2], nil)
		end
		DataService.forceFullSync(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Completed Fish Index (%d/%d species)", targetLabel, #FishConfig.List, #FishConfig.List)

	-- -------------------------------------------------------------------------
	-- PLOT STATIONS & CONTAINERS
	-- -------------------------------------------------------------------------
	elseif action == "SetPlotUpgrade" then
		local kind = tostring(args.kind or "")
		if kind == "Stall" then
			local maxLvl = MarketStallBuilder.MaxLevel or 10
			local lvl = math.floor(AdminService.sanitizeFiniteNumber(args.level, 1, maxLvl, 1))
			data.customerLevel = lvl
			local plotModel = PlotService.getPlot(target)
			if plotModel then
				PlotService.syncCashRegisterPosition(plotModel, lvl)
			end
			DataService.syncClient(target)
			DataService.saveNow(target)
			return true, string.format("[%s] Market Stall set to Lv.%d", targetLabel, lvl)
		elseif kind == "Chest" then
			local lvl = math.floor(AdminService.sanitizeFiniteNumber(args.level, 0, 4, 1))
			data.chestLevel = lvl
			DataService.syncClient(target)
			DataService.saveNow(target)
			return true, string.format("[%s] Storage Chest set to Lv.%d", targetLabel, lvl)
		elseif kind == "Aquarium" then
			local lvl = math.floor(AdminService.sanitizeFiniteNumber(args.level, 1, 4, 1))
			data.aquariumLevel = lvl
			DataService.syncClient(target)
			DataService.saveNow(target)
			return true, string.format("[%s] Aquarium set to Lv.%d", targetLabel, lvl)
		elseif kind == "Bucket" then
			local lvl = math.floor(AdminService.sanitizeFiniteNumber(args.level, 1, 3, 1))
			data.bucketLevel = lvl
			DataService.syncClient(target)
			DataService.saveNow(target)
			return true, string.format("[%s] Harbor Bucket set to Lv.%d", targetLabel, lvl)
		elseif kind == "AutoRods" then
			local count = math.floor(AdminService.sanitizeFiniteNumber(args.level, 0, HarborConfig.AutoRod.maxSpots or 3, 3))
			data.autoRods = count
			if type(data.autoRodRods) ~= "table" then
				data.autoRodRods = {}
			end
			for spot = 1, count do
				if not data.autoRodRods[spot] then
					data.autoRodRods[spot] = data.equippedRod or "StarterRod"
				end
			end
			DataService.syncClient(target)
			DataService.saveNow(target)
			return true, string.format("[%s] Planted Auto-Rods set to %d", targetLabel, count)
		end
		return false, "Unknown plot upgrade kind: " .. kind

	elseif action == "AssignAutoRod" then
		local spot = math.floor(AdminService.sanitizeFiniteNumber(args.spot, 1, 3, 1))
		local rodId = tostring(args.rodId or "")
		local rod = RodsConfig.ById[rodId]
		if not rod then
			return false, "Unknown rod: " .. rodId
		end
		data.rods[rodId] = true
		data.rodLevels[rodId] = math.max(1, tonumber(data.rodLevels[rodId]) or 1)
		data.autoRods = math.max(data.autoRods, spot)
		if type(data.autoRodRods) ~= "table" then
			data.autoRodRods = {}
		end
		data.autoRodRods[spot] = rodId
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Auto-Rod Spot #%d -> %s", targetLabel, spot, rod.displayName)

	elseif action == "ClearContainer" then
		local kind = tostring(args.kind or "")
		if kind == "Bag" then
			table.clear(data.bagContents)
		elseif kind == "Chest" then
			table.clear(data.chestContents)
		elseif kind == "Aquarium" then
			table.clear(data.aquariumContents)
		elseif kind == "Bucket" then
			table.clear(data.bucketContents)
		elseif kind == "MarketStock" then
			table.clear(data.marketStock)
		else
			return false, "Unknown container: " .. kind
		end
		DataService.forceFullSync(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Cleared %s", targetLabel, kind)

	elseif action == "AddRegisterCash" then
		local amt = math.floor(AdminService.sanitizeFiniteNumber(args.amount, 1, 1e9, 10000))
		data.registerCash = math.floor((tonumber(data.registerCash) or 0) + amt)
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Added %s to Register Cash", targetLabel, Format.money(amt))

	-- -------------------------------------------------------------------------
	-- FISH SPAWNER & 3D WORLD MODELS
	-- -------------------------------------------------------------------------
	elseif action == "GiveFish" then
		local fishId = tostring(args.fishId or "")
		local fishDef = FishConfig.ById[fishId]
		if not fishDef then
			return false, "Unknown fish: " .. fishId
		end
		local count = math.floor(AdminService.sanitizeFiniteNumber(args.count, 1, 25, 1))
		local dest = tostring(args.destination or "Bag")
		local mutId: string? = nil
		if type(args.mutationId) == "string" and args.mutationId ~= "" and args.mutationId ~= "None" then
			if MutationsConfig.ById[args.mutationId] then
				mutId = args.mutationId
			end
		end
		local weightMode = tostring(args.weightMode or "Normal")

		local targetList: { DataService.CaughtFish }
		local cap: number
		if dest == "Chest" then
			if data.chestLevel < 1 then
				data.chestLevel = 1
			end
			targetList = data.chestContents
			cap = DataService.getChestCapacity(data)
		elseif dest == "Aquarium" then
			targetList = data.aquariumContents
			cap = DataService.getAquariumCapacity(data)
		elseif dest == "MarketStock" then
			targetList = data.marketStock
			cap = DataService.getMarketStockCapacity(data)
		else
			dest = "Bag"
			targetList = data.bagContents
			cap = DataService.getPlayerBagCapacity(target)
		end

		local free = math.max(0, cap - #targetList)
		if free <= 0 then
			return false, string.format("%s is full (%d/%d)!", dest, #targetList, cap)
		end
		local toAdd = math.min(count, free)
		for _ = 1, toAdd do
			local minW, maxW = fishDef.weightRange[1], fishDef.weightRange[2]
			local w: number
			if weightMode == "Giant" then
				w = math.floor(maxW * 2.25 * 10 + 0.5) / 10
			elseif weightMode == "Max" then
				w = maxW
			else
				w = math.floor((minW + (maxW - minW) * (0.45 + math.random() * 0.45)) * 10 + 0.5) / 10
			end
			local val = RollService.computeValue(fishDef.baseValue, w, fishDef.weightRange, mutId)
			local entry: DataService.CaughtFish = {
				uid = HttpService:GenerateGUID(false),
				fishId = fishDef.id,
				rarity = fishDef.rarity,
				mutation = mutId,
				mutations = if mutId then { mutId } else nil,
				weight = w,
				value = val,
				source = "Rod",
				locked = if weightMode == "Giant" then true else nil,
			}
			table.insert(targetList, entry)
			if dest == "Bag" then
				DataService.autoFillHotbarSlot(data, entry.uid)
			end
			ensureIndexDiscovery(data, fishDef.id, w, mutId)
		end
		DataService.forceFullSync(target)
		DataService.saveNow(target)
		local mutLabel = if mutId then (mutId .. " ") else ""
		return true, string.format("[%s] Gave %dx %s%s -> %s", targetLabel, toAdd, mutLabel, fishDef.displayName, dest)

	-- -------------------------------------------------------------------------
	-- QUESTS & STORYLINES
	-- -------------------------------------------------------------------------
	elseif action == "SetTutorialStep" then
		local step = math.floor(AdminService.sanitizeFiniteNumber(args.step, 1, QuestConfig.CompletedStepIndex, QuestConfig.CompletedStepIndex))
		data.questStep = step
		data.questProgress = 0
		if step >= QuestConfig.CompletedStepIndex then
			data.hasEverStocked = true
			data.hasEverCollectedCash = true
		end
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Tutorial Step -> %d%s", targetLabel, step, if step >= QuestConfig.CompletedStepIndex then " (Completed)" else "")

	elseif action == "SetStoryChapter" then
		local maxIdx = QuestConfig.AllStoryCompleteIndex or (#QuestConfig.StoryQuests + 1)
		local chIdx = math.floor(AdminService.sanitizeFiniteNumber(args.chapterIndex, 1, maxIdx, 1))
		data.questStep = QuestConfig.CompletedStepIndex
		data.storyQuestIndex = chIdx
		for i = 1, math.min(chIdx - 1, #QuestConfig.StoryQuests) do
			local sq = QuestConfig.StoryQuests[i]
			if sq then
				data.acceptedChapters[sq.id] = true
				if sq.npcId then
					data.talkedNpcs[sq.npcId] = true
				end
			end
		end
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Harbor Story -> Chapter %d", targetLabel, chIdx)

	elseif action == "SetCompanyContract" then
		local maxIdx = QuestConfig.AllCompanyCompleteIndex or (#QuestConfig.CompanyQuests + 1)
		local coIdx = math.floor(AdminService.sanitizeFiniteNumber(args.contractIndex, 1, maxIdx, 1))
		data.questStep = QuestConfig.CompletedStepIndex
		data.companyQuestIndex = coIdx
		for i = 1, math.min(coIdx - 1, #QuestConfig.CompanyQuests) do
			local cq = QuestConfig.CompanyQuests[i]
			if cq then
				data.acceptedChapters[cq.id] = true
				if cq.npcId then
					data.talkedNpcs[cq.npcId] = true
				end
			end
		end
		if coIdx >= maxIdx and ItemsConfig.ById.MessinaTorch then
			data.items.MessinaTorch = true
		end
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Messina Co. -> Contract %d", targetLabel, coIdx)

	elseif action == "ResetDailyMissions" then
		data.missions = {}
		data.missionCompletions = {}
		data.dailyAllMissionsBonusClaimed = false
		QuestService.ensureDailyMissionReset(data)
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Reset Daily Harbor Missions", targetLabel)

	elseif action == "ResetDailyReward" then
		data.lastDailyClaim = 0
		DataService.syncClient(target)
		DataService.saveNow(target)
		return true, string.format("[%s] Reset Daily Reward cooldown", targetLabel)

	-- -------------------------------------------------------------------------
	-- WORLD, ENVIRONMENT & TELEPORTS
	-- -------------------------------------------------------------------------
	elseif action == "SetWorldTime" then
		local mode = tostring(args.mode or "Auto")
		local dayDur = RetentionConfig.NightTide.dayDurationSeconds
		if mode == "Auto" then
			workspace:SetAttribute("_DebugForceNightTide", nil)
			workspace:SetAttribute("_DebugForceElapsed", nil)
		elseif mode == "Sunrise" then
			workspace:SetAttribute("_DebugForceNightTide", nil)
			workspace:SetAttribute("_DebugForceElapsed", 15)
		elseif mode == "Midday" then
			workspace:SetAttribute("_DebugForceNightTide", nil)
			workspace:SetAttribute("_DebugForceElapsed", math.floor(dayDur * 0.5))
		elseif mode == "Sunset" then
			workspace:SetAttribute("_DebugForceNightTide", nil)
			workspace:SetAttribute("_DebugForceElapsed", math.floor(dayDur * 0.90))
		elseif mode == "NightTide" then
			workspace:SetAttribute("_DebugForceElapsed", nil)
			workspace:SetAttribute("_DebugForceNightTide", true)
		else
			return false, "Unknown time mode: " .. mode
		end
		return true, "World Time -> " .. mode

	elseif action == "SetWeather" then
		local wId = tostring(args.weatherId or "Auto")
		if wId == "Auto" then
			workspace:SetAttribute("_DebugForceWeather", nil)
			return true, "Weather -> Auto Scheduler"
		end
		if not WeatherConfig.ById[wId :: WeatherConfig.WeatherId] then
			return false, "Unknown weather: " .. wId
		end
		workspace:SetAttribute("_DebugForceWeather", wId)
		return true, "Weather -> " .. wId

	elseif action == "SetInDemandFish" then
		local fishId = tostring(args.fishId or "")
		local fishDef = FishConfig.ById[fishId]
		if not fishDef then
			return false, "Unknown fish: " .. fishId
		end
		MarketService.setInDemandFish(fishId)
		return true, "In-Demand Fish (+50%) -> " .. fishDef.displayName

	elseif action == "Teleport" then
		local destId = tostring(args.destinationId or "")
		if destId == "MyPlot" then
			dismountIfSeated(target)
			PlotService.teleportToPlot(target)
			DataService.setOnCoralBay(target, false)
			DataService.setOnMythicZone(target, false)
			DataService.setOnMessinaStraits(target, false)
			return true, string.format("[%s] Teleported to Plot", targetLabel)
		end
		local tp = AdminConfig.TeleportsById[destId]
		if not tp then
			return false, "Unknown teleport: " .. destId
		end
		local cf = if tp.lookAt then CFrame.lookAt(tp.position, tp.lookAt) else CFrame.new(tp.position)
		if not teleportPlayerToCFrame(target, cf, tp.zoneHint) then
			return false, "Target character missing"
		end
		return true, string.format("[%s] Teleported -> %s", targetLabel, tp.displayName)

	elseif action == "TeleportToPlayer" then
		local destChar = target.Character
		local destHrp = if destChar then destChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not destHrp then
			return false, target.Name .. " has no character"
		end
		if not teleportPlayerToCFrame(admin, destHrp.CFrame * CFrame.new(0, 0, -5), nil) then
			return false, "Your character is missing"
		end
		return true, "Teleported to " .. target.Name

	elseif action == "BringPlayer" then
		local adminChar = admin.Character
		local adminHrp = if adminChar then adminChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not adminHrp then
			return false, "Your character is missing"
		end
		if not teleportPlayerToCFrame(target, adminHrp.CFrame * CFrame.new(0, 0, -5), nil) then
			return false, target.Name .. " has no character"
		end
		return true, "Brought " .. target.Name .. " to you"
	end

	return false, "Unhandled action: " .. action
end

local function tagAdminAttribute(player: Player)
	local isAdm = AdminAccess.resolveIsAdmin(player)
	verifiedAdmins[player] = isAdm
	player:SetAttribute("_IsAdmin", isAdm)
end

function AdminService.Init()
	for _, p in ipairs(Players:GetPlayers()) do
		tagAdminAttribute(p)
	end
	Players.PlayerAdded:Connect(tagAdminAttribute)
	Players.PlayerRemoving:Connect(function(player)
		verifiedAdmins[player] = nil
	end)

	Net.get("AdminAction").OnServerEvent:Connect(function(player, payload)
		if not isPlayerVerifiedAdmin(player) then
			if RateLimiter.allow(player, "AdminUnauthorizedWarn", 5.0) then
				warn(string.format("[AdminSecurity] Blocked unauthorized AdminAction from %s (%d)", player.Name, player.UserId))
			end
			return
		end
		if not RateLimiter.allow(player, "AdminAction", AdminConfig.ActionCooldownSec) then
			return
		end
		local valid, action, targetUserId, args = AdminService.sanitizeActionPayload(payload)
		if not valid or not action or not args then
			fireFeedback(player, false, "Invalid admin command payload", tostring(type(payload) == "table" and payload.action or "?"))
			return
		end
		local ok, resultOrErr = pcall(function()
			return table.pack(AdminService.executeAction(player, action, targetUserId, args))
		end)
		if not ok then
			warn("[AdminService] Error in action " .. action .. ": " .. tostring(resultOrErr))
			fireFeedback(player, false, "Error: " .. tostring(resultOrErr), action)
			return
		end
		local packed = resultOrErr :: any
		local actionOk = packed[1] == true
		local actionMsg = tostring(packed[2] or "Done")
		print(string.format("[AdminAudit] %s (%d) -> %s [%s]: %s", player.Name, player.UserId, action, if actionOk then "OK" else "FAIL", actionMsg))
		fireFeedback(player, actionOk, actionMsg, action)
	end)
end

function AdminService.Start() end

return AdminService
