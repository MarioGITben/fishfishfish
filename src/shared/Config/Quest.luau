--!strict

export type QuestStep = {
	id: string,
	title: string,
	prompt: string,
	target: number,
	arrowTarget: string, -- "Plot:<PartName>" resolves inside player's own harbor plot
	uiArrowTarget: string?, -- Optional 2D UI tab/button arrow key
	rewardMoney: number,
	rewardXp: number,
	rewardPearls: number?,
}

export type RepeatableMission = {
	id: string,
	title: string,
	prompt: string,
	target: number,
	rewardMoney: number,
	rewardXp: number,
	rewardPearls: number,
}

export type ChapterSubStep = {
	subIndex: number,
	code: string,
	title: string,
	prompt: string,
	prog: number,
	target: number,
	state: "Done" | "Active" | "Locked",
}

export type StoryQuest = {
	id: string,
	chapter: number,
	minLevel: number,
	title: string,
	shortTitle: string,
	prompt: string,
	target: number,
	npcId: string?,
	requiresNpcTalkFirst: boolean?,
	locationHint: string?,
	guideTarget: string?,
	briefingPrompt: string?,
	npcBriefingDialogue: string?,
	subSteps: { { title: string, prompt: string, target: number? } }?,
	rewardMoney: number,
	rewardXp: number,
	rewardPearls: number,
	rewardPotionId: string?,
	rewardPotionCount: number?,
	rewardItemId: string?,
}

-- Strict sequential 5-step starter tutorial:
-- Catch 5 Fish -> Stock at Market Stall -> Collect Cash -> Upgrade Bag at Harbor Shop -> Plant Auto Rod #1!
local Steps: { QuestStep } = {
	{
		id = "Catch5",
		title = "Catch 5 Fish",
		prompt = "Walk to your pier, face the water & catch 5 fish!",
		target = 5,
		arrowTarget = "Plot:PlotWater",
		rewardMoney = 25,
		rewardXp = 20,
	},
	{
		id = "StockFish",
		title = "Stock Your Stall",
		prompt = "Walk to your Market Stall & stock your fish!",
		target = 1,
		arrowTarget = "Plot:MarketCounter",
		rewardMoney = 30,
		rewardXp = 25,
	},
	{
		id = "CollectCash",
		title = "Collect Register Cash",
		prompt = "Wait for a customer & collect cash from your Cash Register!",
		target = 1,
		arrowTarget = "Plot:CashRegister",
		rewardMoney = 35,
		rewardXp = 30,
	},
	{
		id = "BuyBag",
		title = "Upgrade Your Bag",
		prompt = "Walk to your plot's Harbor Quartermaster NPC & buy Canvas Sack ($200)!",
		target = 1,
		arrowTarget = "Plot:BagMerchant",
		uiArrowTarget = "ShopTab_Bags",
		rewardMoney = 50,
		rewardXp = 40,
	},
	{
		id = "BuyAutoRod",
		title = "Plant Auto Rod #1",
		prompt = "Step on your orange Rod Spot & plant Spring Auto Rod #1!",
		target = 1,
		arrowTarget = "Plot:RodSpot1",
		rewardMoney = 100,
		rewardXp = 75,
		rewardPearls = 1,
	},
}

-- Ongoing repeatable Harbor Missions inside the Missions tab (claimable anytime once filled!)
local RepeatableMissions: { RepeatableMission } = {
	{
		id = "Catch10",
		title = "Harbor Angler",
		prompt = "Catch 10 fish with your rod",
		target = 10,
		rewardMoney = 120,
		rewardXp = 45,
		rewardPearls = 0,
	},
	{
		id = "Sell10",
		title = "Market Mogul",
		prompt = "Sell 10 fish to harbor customers",
		target = 10,
		rewardMoney = 180,
		rewardXp = 65,
		rewardPearls = 1,
	},
	{
		id = "CatchRare",
		title = "Rare Hunter",
		prompt = "Catch a Rare or better fish",
		target = 1,
		rewardMoney = 220,
		rewardXp = 80,
		rewardPearls = 1,
	},
	{
		id = "MessinaCatch5",
		title = "Messina Manifest",
		prompt = "Catch 5 fish in the Straits of Messina",
		target = 5,
		rewardMoney = 950,
		rewardXp = 220,
		rewardPearls = 2,
	},
}

local RepeatableById: { [string]: RepeatableMission } = {}
for _, m in ipairs(RepeatableMissions) do
	RepeatableById[m.id] = m
end

-- Level-reactive 11-Chapter Progressive Harbor Quest Chain (unlocks post-tutorial as the game goes on;
-- once all chapters are claimed, displays "Next Quest: ???"!)
local StoryQuests: { StoryQuest } = {
	{
		id = "Story_FirstRodUpgrade",
		chapter = 1,
		minLevel = 1,
		title = "Harbor Briefing & Rod Upgrade",
		shortTitle = "Upgrade Rod",
		locationHint = "Harbor Plaza / Bag → Rods",
		guideTarget = "ShopStall",
		prompt = "Buy any new Rod at Harbor Shop OR upgrade your Rod to Lv.2+ inside Bag → Rods!",
		briefingPrompt = "Step 1: Talk to Harbormaster Barnaby at Harbor Plaza to start this chapter.",
		npcBriefingDialogue = "Welcome to the guild, Captain! Upgrade your gear at the Harbor Shop or boost your rod to Lv.2+ in your Bag to bring in steadier catches.",
		target = 1,
		npcId = "HarbormasterBarnaby",
		rewardMoney = 350,
		rewardXp = 90,
		rewardPearls = 1,
	},
	{
		id = "Story_RareCatch3",
		chapter = 2,
		minLevel = 3,
		title = "Chasing Shimmer",
		shortTitle = "Catch 3 Rare+",
		locationHint = "Harbor Pier or Open Water",
		guideTarget = "Plot:PlotWater",
		prompt = "Catch 3 Rare (or higher) fish from any pier or boat! Higher Rod Luck boosts Rare odds.",
		briefingPrompt = "Step 1: Talk to Old Angler Sal on the Harbor Plaza Promenade to unlock this goal.",
		npcBriefingDialogue = "See that glimmer out past the pilings? Upgrade your rod's Luck and cast into deeper water — bring back 3 Rare or better catches for me!",
		target = 3,
		npcId = "OldAnglerSal",
		rewardMoney = 650,
		rewardXp = 160,
		rewardPearls = 2,
	},
	{
		id = "Story_StallLv3",
		chapter = 3,
		minLevel = 8,
		title = "Growing Harbor Market",
		shortTitle = "Stall Lv.3",
		locationHint = "Your Plot → Market Stall",
		guideTarget = "Plot:MarketCounter",
		prompt = "Walk to your plot's Market Stall and upgrade it to Level 3!",
		briefingPrompt = "Step 1: Talk to Harbormaster Barnaby at Harbor Plaza to begin your stall expansion.",
		npcBriefingDialogue = "Your fish are the talk of the pier! Upgrade your Market Stall to Level 3 so bigger buyers and bulk shoppers can visit your counter.",
		target = 3,
		npcId = "HarbormasterBarnaby",
		rewardMoney = 1500,
		rewardXp = 260,
		rewardPearls = 2,
	},
	{
		id = "Story_FirstBoat",
		chapter = 4,
		minLevel = 10,
		title = "Set Sail with Captain Maris!",
		shortTitle = "Own a Boat",
		locationHint = "Harbor Shop → Boats Tab",
		guideTarget = "ShopStall",
		prompt = "Buy your first Boat (Rowboat) inside Harbor Shop → Boats!",
		briefingPrompt = "Step 1: Talk to Captain Maris at East Dock to unlock your first sea voyage.",
		npcBriefingDialogue = "Tired of casting from shore, rookie? Pick up your first Rowboat at the Harbor Shop — the open sea holds treasures you can't reach on foot!",
		target = 1,
		npcId = "CaptainMaris",
		rewardMoney = 3500,
		rewardXp = 420,
		rewardPearls = 3,
	},
	{
		id = "Story_CoralVoyage",
		chapter = 5,
		minLevel = 10,
		title = "Coral Bay Explorer",
		shortTitle = "Coral Bay Fish",
		locationHint = "Coral Bay Island (Sail South)",
		guideTarget = "Npc:CaptainMaris",
		prompt = "Sail South in your boat to Coral Bay Island and catch 8 Coral Bay fish!",
		briefingPrompt = "Step 1: Talk to Captain Maris at East Dock for charts to Coral Bay Island.",
		npcBriefingDialogue = "Now that you have a vessel, steer toward the warm reefs of Coral Bay Island and reel in 8 tropical Coral Bay species!",
		target = 8,
		npcId = "CaptainMaris",
		rewardMoney = 8000,
		rewardXp = 650,
		rewardPearls = 4,
		rewardPotionId = "LuckPotion",
		rewardPotionCount = 1,
	},
	{
		id = "Story_Index10",
		chapter = 6,
		minLevel = 14,
		title = "Master Naturalist",
		shortTitle = "10 Index Fish",
		locationHint = "Fish Index (Harbor & Islands)",
		guideTarget = "Plot:PlotWater",
		prompt = "Discover 10 different fish species in your Fish Index (try Shallow Dock, Coral Bay & Night Tide!).",
		briefingPrompt = "Step 1: Talk to Old Angler Sal on the Plaza Promenade to start your Naturalist log.",
		npcBriefingDialogue = "A true angler knows every fin in the sea. Chart at least 10 unique species in your Fish Index and report back to me!",
		target = 10,
		npcId = "OldAnglerSal",
		rewardMoney = 18000,
		rewardXp = 950,
		rewardPearls = 5,
	},
	{
		id = "Story_EpicCatch",
		chapter = 7,
		minLevel = 18,
		title = "Deep-Sea Trophy",
		shortTitle = "Catch Epic+",
		locationHint = "Any Fishing Water (Rod Luck Helps)",
		guideTarget = "Plot:PlotWater",
		prompt = "Catch 1 Epic, Legendary, or Mythic fish! Watch for Thrash Surges while reeling.",
		briefingPrompt = "Step 1: Talk to Old Angler Sal on the Plaza Promenade about hunting an Epic trophy.",
		npcBriefingDialogue = "Heard the big ones tugging hard out there? Watch for Thrash Surges, hold steady on the reel, and land an Epic or better catch!",
		target = 1,
		npcId = "OldAnglerSal",
		rewardMoney = 35000,
		rewardXp = 1400,
		rewardPearls = 6,
		rewardPotionId = "LuckPotion",
		rewardPotionCount = 1,
	},
	{
		id = "Story_StallLv6",
		chapter = 8,
		minLevel = 20,
		title = "Oceanic Bazaar",
		shortTitle = "Stall Lv.6",
		locationHint = "Your Plot → Market Stall",
		guideTarget = "Plot:MarketCounter",
		prompt = "Walk to your plot's Market Stall and upgrade it to Level 6 (2-Story Oceanic Bazaar)!",
		briefingPrompt = "Step 1: Talk to Harbormaster Barnaby at Harbor Plaza to plan your Oceanic Bazaar.",
		npcBriefingDialogue = "Merchants from across the sea are docking here now. Expand your Market Stall to Level 6 — the 2-Story Oceanic Bazaar!",
		target = 6,
		npcId = "HarbormasterBarnaby",
		rewardMoney = 75000,
		rewardXp = 2000,
		rewardPearls = 8,
	},
	{
		id = "Story_MythicVoyage",
		chapter = 9,
		minLevel = 25,
		title = "Enter the Mythic Zone",
		shortTitle = "Mythic Zone",
		locationHint = "Mythic Zone Island (Sail SE • Lv.25+)",
		guideTarget = "Npc:CaptainMaris",
		prompt = "Sail Southeast to Mythic Zone Island (Poseidon's Sanctuary) and catch 5 fish from shore or boat!",
		briefingPrompt = "Step 1: Talk to Captain Maris at East Dock for Mythic Zone charts.",
		npcBriefingDialogue = "You're ready for the deep trenches, Captain. Take these Mythic Zone charts — stay in your boat away from Poseidon's whirlpools and catch 5 fish!",
		target = 5,
		npcId = "CaptainMaris",
		rewardMoney = 160000,
		rewardXp = 3200,
		rewardPearls = 10,
		rewardPotionId = "MegaLuckPotion",
		rewardPotionCount = 1,
	},
	{
		id = "Story_LegendaryCatch",
		chapter = 10,
		minLevel = 30,
		title = "Harbor Legend",
		shortTitle = "Legendary+",
		locationHint = "Offshore / Islands / Hotspots",
		guideTarget = "Plot:PlotWater",
		prompt = "Catch 1 Legendary or Mythic fish! Deep Ocean, Coral Bay, Mythic Zone, and Messina boost odds.",
		briefingPrompt = "Step 1: Speak with Old Angler Sal on the Plaza Promenade to begin the Legend hunt.",
		npcBriefingDialogue = "Only a handful of captains ever tame a true Leviathan. Bring back a Legendary or Mythic trophy and your name will echo across the harbor!",
		target = 1,
		npcId = "OldAnglerSal",
		rewardMoney = 400000,
		rewardXp = 5000,
		rewardPearls = 15,
		rewardPotionId = "MegaLuckPotion",
		rewardPotionCount = 1,
	},
	{
		id = "Story_MasterFleet",
		chapter = 11,
		minLevel = 34,
		title = "Fleet Admiral",
		shortTitle = "Flagship Yacht",
		locationHint = "Harbor Shop → Boats Tab",
		guideTarget = "ShopStall",
		prompt = "Buy the Solar Flybridge Yacht (Lv.34) or Pirate Schooner (Lv.38) at Harbor Shop → Boats!",
		briefingPrompt = "Step 1: Talk to Captain Maris at East Dock about commanding a Flagship.",
		npcBriefingDialogue = "A Fleet Admiral needs a flagship worthy of the Straits. Commission the Solar Flybridge Yacht or Royal Schooner at the Harbor Shop!",
		target = 1,
		npcId = "CaptainMaris",
		rewardMoney = 900000,
		rewardXp = 8000,
		rewardPearls = 20,
	},
	{
		id = "Story_WeatherHunter",
		chapter = 12,
		minLevel = 14,
		title = "Storm & Night Angler",
		shortTitle = "Weather/Night 5",
		locationHint = "Any Water (Rain / Storm / Windy / Night)",
		guideTarget = "Plot:PlotWater",
		prompt = "Catch 5 fish while Rain, Storm, Windy weather, or Night Tide is active!",
		briefingPrompt = "Step 1: Talk to Old Angler Sal on the Plaza Promenade to start Weather Hunting.",
		npcBriefingDialogue = "Fair-weather fishers stay on the porch. Cast out during Rain, Storm, Windy seas, or Night Tide and land 5 catches for me!",
		target = 5,
		npcId = "OldAnglerSal",
		rewardMoney = 25000,
		rewardXp = 1200,
		rewardPearls = 5,
		rewardPotionId = "LuckPotion",
		rewardPotionCount = 1,
	},
	{
		id = "Story_StorageChest",
		chapter = 13,
		minLevel = 16,
		title = "Harbor Vault & Logistics",
		shortTitle = "Storage Chest",
		locationHint = "Your Plot → Rear-West Chest Pad",
		guideTarget = "Plot:StorageChest",
		prompt = "Walk to the Storage Chest pad on the rear-west side of your plot and build Chest Lv.1+!",
		briefingPrompt = "Step 1: Talk to Harbormaster Barnaby at Harbor Plaza about building a Storage Chest.",
		npcBriefingDialogue = "Your pockets must be bursting! Build a Storage Chest on your plot so our Ghost Courier skiffs can ferry your catches straight from sea.",
		target = 1,
		npcId = "HarbormasterBarnaby",
		rewardMoney = 35000,
		rewardXp = 1600,
		rewardPearls = 6,
	},
	{
		id = "Story_AncientVault",
		chapter = 14,
		minLevel = 22,
		title = "Secrets Beneath the Volcano",
		shortTitle = "Aeolian Vault",
		locationHint = "Aeolian Island (Sail NE → Messina Straits)",
		guideTarget = "Npc:ExplorerSofia",
		prompt = "Sail NE to Aeolian Island (Messina Straits), enter Stromboli's volcanic cavern, and claim the Grand Vault!",
		briefingPrompt = "Step 1: Sail NE to Aeolian Island (Messina Straits) and talk to Explorer Sofia.",
		npcBriefingDialogue = "Beneath Stromboli's obsidian ridges lies a shifting volcanic labyrinth full of traps and ancient seals. Brave its depths and claim the Grand Vault!",
		target = 1,
		npcId = "ExplorerSofia",
		rewardMoney = 150000,
		rewardXp = 4000,
		rewardPearls = 12,
		rewardPotionId = "MegaLuckPotion",
		rewardPotionCount = 2,
	},
}

local StoryById: { [string]: StoryQuest } = {}
for _, sq in ipairs(StoryQuests) do
	StoryById[sq.id] = sq
end

-- Parallel Messina Maritime Trading Company Quest Line (unlocks Lv. 12+ once player can sail!)
local CompanyQuests: { StoryQuest } = {
	{
		id = "Company_Charter",
		chapter = 1,
		minLevel = 12,
		title = "Messina Charter",
		shortTitle = "Talk to Maris",
		locationHint = "Harbor East Dock",
		guideTarget = "Npc:CaptainMaris",
		prompt = "Walk to Harbor East Dock and speak with Captain Maris to receive your Messina Charter!",
		requiresNpcTalkFirst = false,
		npcBriefingDialogue = "You've earned your sea legs, Captain! Take these sealed Messina Charter papers northeast to Capo Peloro and show Director Lorenzo you mean business.",
		target = 1,
		npcId = "CaptainMaris",
		rewardMoney = 2500,
		rewardXp = 320,
		rewardPearls = 2,
	},
	{
		id = "Company_ReportHQ",
		chapter = 2,
		minLevel = 12,
		title = "Welcome to Messina Co.",
		shortTitle = "Meet Lorenzo",
		locationHint = "Capo Peloro HQ (Sail NE)",
		guideTarget = "Npc:DirectorLorenzo",
		prompt = "Follow the NE buoys to Capo Peloro (Straits of Messina) and talk to Director Lorenzo at Messina HQ!",
		requiresNpcTalkFirst = false,
		npcBriefingDialogue = "Ah, Maris's newest charter captain! Welcome to Capo Peloro. Our Export Desk is nearly ready for your hauls — check in with Keeper Elena next!",
		target = 1,
		npcId = "DirectorLorenzo",
		rewardMoney = 5000,
		rewardXp = 520,
		rewardPearls = 3,
	},
	{
		id = "Company_TameStrait",
		chapter = 3,
		minLevel = 14,
		title = "Taming the Strait",
		shortTitle = "Messina Catch",
		locationHint = "Straits of Messina (Capo Peloro)",
		guideTarget = "Npc:KeeperElena",
		prompt = "Catch 5 fish anywhere inside the Straits of Messina (piers, trench, or inland lakes all count!).",
		briefingPrompt = "Step 1: Speak with Keeper Elena at Torre Faro Lighthouse (Capo Peloro) first.",
		npcBriefingDialogue = "Mind the Charybdis whirlpools out there, Captain! Cast between the surging currents and bring in 5 Straits of Messina fish.",
		target = 5,
		npcId = "KeeperElena",
		rewardMoney = 12000,
		rewardXp = 850,
		rewardPearls = 4,
	},
	{
		id = "Company_AeolianRelic",
		chapter = 4,
		minLevel = 16,
		title = "Aeolian Expedition",
		shortTitle = "Aeolian Chest",
		locationHint = "Aeolian Island (NE of Capo Peloro)",
		guideTarget = "Npc:ExplorerSofia",
		prompt = "Search Aeolian Island's rocky coves or Stromboli Cavern and claim 1 Aeolian Relic Chest or Grand Vault!",
		briefingPrompt = "Step 1: Meet Explorer Sofia on Aeolian Island (NE Messina) to start your survey.",
		npcBriefingDialogue = "Treasure chests keep washing ashore on Aeolian Island! Search the rocky coves or Stromboli's fissure and recover 1 Aeolian Relic Chest or Vault.",
		target = 1,
		npcId = "ExplorerSofia",
		rewardMoney = 22000,
		rewardXp = 1300,
		rewardPearls = 5,
		rewardPotionId = "LuckPotion",
		rewardPotionCount = 1,
	},
	{
		id = "Company_BoilingRare",
		chapter = 5,
		minLevel = 18,
		title = "Boiling Current Manifest",
		shortTitle = "3 Messina Rare+",
		locationHint = "Straits of Messina (Boiling Current)",
		guideTarget = "Npc:DirectorLorenzo",
		prompt = "Catch 3 Rare (or higher) fish inside the Straits of Messina! Look for the glowing Boiling Current.",
		briefingPrompt = "Step 1: Report to Director Lorenzo at Capo Peloro HQ to accept this contract.",
		npcBriefingDialogue = "Our mainland buyers are paying top coin for rare Messina species. Watch the Boiling Current trench and land 3 Rare or better Messina catches!",
		target = 3,
		npcId = "DirectorLorenzo",
		rewardMoney = 42000,
		rewardXp = 2000,
		rewardPearls = 6,
	},
	{
		id = "Company_Partner",
		chapter = 6,
		minLevel = 22,
		title = "Messina Company Partner",
		shortTitle = "Trawler+ & Report",
		locationHint = "Harbor Shop → Capo Peloro HQ",
		guideTarget = "Npc:DirectorLorenzo",
		prompt = "Buy a Captain's Trawler (or better boat) at Harbor Shop, then report back to Director Lorenzo at Messina HQ!",
		briefingPrompt = "Step 1: Speak with Director Lorenzo at Capo Peloro HQ about Company Partnership.",
		npcBriefingDialogue = "Only a heavy hull can conquer the outer Maelstrom. Commission a Captain's Trawler (or flagship) and report back to seal your Partnership and claim the Messina Torch!",
		target = 1,
		npcId = "DirectorLorenzo",
		rewardMoney = 95000,
		rewardXp = 3600,
		rewardPearls = 10,
		rewardPotionId = "MegaLuckPotion",
		rewardPotionCount = 1,
		rewardItemId = "MessinaTorch",
	},
}

local CompanyById: { [string]: StoryQuest } = {}
for _, cq in ipairs(CompanyQuests) do
	CompanyById[cq.id] = cq
end

local function needsChapterBriefing(quest: StoryQuest, data: any): boolean
	if quest.requiresNpcTalkFirst == false or type(quest.npcId) ~= "string" then
		return false
	end
	local accepted = if type(data) == "table" and type(data.acceptedChapters) == "table" then data.acceptedChapters else nil
	return not (accepted ~= nil and accepted[quest.id] == true)
end

-- Pure shared progress evaluator for StoryQuests (used identically by Server QuestService & Client HudController!)
local function getStoryProgress(quest: StoryQuest, data: any): (number, number, boolean, boolean, boolean)
	if type(data) ~= "table" then
		return 0, quest.target, false, true, false
	end
	local curLevel = math.max(1, math.floor(tonumber(data.level) or 1))
	local levelLocked = curLevel < quest.minLevel
	if not levelLocked and needsChapterBriefing(quest, data) then
		return 0, quest.target, false, false, true
	end
	local savedMap = if type(data.storyQuestProgress) == "table" then data.storyQuestProgress else {}
	local prog = math.max(0, math.floor(tonumber(savedMap[quest.id]) or 0))

	if quest.id == "Story_FirstRodUpgrade" then
		local hasExtraRod = false
		if type(data.rods) == "table" then
			for rodId, owned in pairs(data.rods) do
				if owned == true and rodId ~= "StarterRod" then
					hasExtraRod = true
					break
				end
			end
		end
		local hasUpgradedRod = false
		if type(data.rodLevels) == "table" then
			for _, lv in pairs(data.rodLevels) do
				if (tonumber(lv) or 1) >= 2 then
					hasUpgradedRod = true
					break
				end
			end
		end
		if hasExtraRod or hasUpgradedRod then
			prog = 1
		end
	elseif quest.id == "Story_StallLv3" or quest.id == "Story_StallLv6" then
		local stallLv = math.max(1, math.floor(tonumber(data.customerLevel) or 1))
		prog = math.max(prog, stallLv)
	elseif quest.id == "Story_FirstBoat" then
		if type(data.boats) == "table" then
			for _, owned in pairs(data.boats) do
				if owned == true then
					prog = 1
					break
				end
			end
		end
	elseif quest.id == "Story_Index10" then
		local idxCount = 0
		if type(data.index) == "table" then
			for _ in pairs(data.index) do
				idxCount += 1
			end
		end
		prog = math.max(prog, idxCount)
	elseif quest.id == "Story_MasterFleet" then
		if type(data.boats) == "table" and (data.boats.SolarYacht == true or data.boats.RoyalSchooner == true) then
			prog = 1
		end
	elseif quest.id == "Story_StorageChest" then
		if (tonumber(data.chestLevel) or 0) >= 1 then
			prog = 1
		end
	elseif quest.id == "Story_AncientVault" then
		if (tonumber(data.volcanoMazeClears) or 0) >= 1 then
			prog = 1
		end
	end

	prog = math.min(quest.target, prog)
	local ready = (not levelLocked) and (prog >= quest.target)
	return prog, quest.target, ready, levelLocked, false
end

local function getCompanyProgress(quest: StoryQuest, data: any): (number, number, boolean, boolean, boolean)
	if type(data) ~= "table" then
		return 0, quest.target, false, true, false
	end
	local curLevel = math.max(1, math.floor(tonumber(data.level) or 1))
	local levelLocked = curLevel < quest.minLevel
	if not levelLocked and needsChapterBriefing(quest, data) then
		return 0, quest.target, false, false, true
	end
	local savedMap = if type(data.companyQuestProgress) == "table" then data.companyQuestProgress else {}
	local prog = math.max(0, math.floor(tonumber(savedMap[quest.id]) or 0))
	local talked = if type(data.talkedNpcs) == "table" then data.talkedNpcs else {}

	if quest.id == "Company_Charter" then
		if talked.CaptainMaris == true then
			prog = 1
		end
	elseif quest.id == "Company_ReportHQ" then
		if talked.DirectorLorenzo == true then
			prog = 1
		end
	elseif quest.id == "Company_Partner" then
		local boats = if type(data.boats) == "table" then data.boats else {}
		local hasTrawlerPlus = boats.Trawler == true or boats.SolarYacht == true or boats.RoyalSchooner == true
		if hasTrawlerPlus and talked.DirectorLorenzo == true then
			prog = 1
		end
	end

	prog = math.min(quest.target, prog)
	local ready = (not levelLocked) and (prog >= quest.target)
	return prog, quest.target, ready, levelLocked, false
end

-- Pure sequential tutorial gate helper (shared by server MarketService/ShopService & client UI):
-- Guarantees players complete each step in order before jumping ahead!
local function checkActionGate(
	questStep: number,
	questProgress: number,
	action: "Stock" | "CollectCash" | "BuyShop" | "BuyAutoRod"
): (boolean, string?)
	local stepIdx = math.floor(tonumber(questStep) or 1)
	if stepIdx > #Steps then
		return true, nil
	end

	local cur = Steps[stepIdx]
	local prog = math.floor(tonumber(questProgress) or 0)

	if stepIdx == 1 then
		-- Must catch 5 fish before stocking, cashing out, shopping, or planting Auto Rods
		return false, string.format("Tutorial Step 1: Catch 5 fish first! (%d/%d)", math.min(prog, cur.target), cur.target)
	elseif stepIdx == 2 then
		if action == "Stock" then
			return true, nil
		end
		return false, "Tutorial Step 2: Stock your fish at your Market Stall first!"
	elseif stepIdx == 3 then
		if action == "Stock" or action == "CollectCash" then
			return true, nil
		end
		return false, "Tutorial Step 3: Collect cash from your Cash Register first!"
	elseif stepIdx == 4 then
		if action == "Stock" or action == "CollectCash" or action == "BuyShop" then
			return true, nil
		end
		return false, "Tutorial Step 4: Buy Canvas Sack from your Harbor Quartermaster NPC (or Harbor Shop) first!"
	end

	-- Step 5 unlocks everything (including planting Auto Rod #1)
	return true, nil
end

local MAX_DAILY_REPEATS = 3
local DAILY_ALL_COMPLETE_BONUS = {
	money = 1500,
	pearls = 2,
}

local function getDailyMissionDayKey(nowSec: number?): number
	return math.floor((nowSec or os.time()) / 86400)
end

local function getSecondsUntilDailyMissionReset(nowSec: number?): number
	local t = math.floor(nowSec or os.time())
	return math.max(1, 86400 - (t % 86400))
end

local function getScaledMissionMoney(baseMoney: number, playerLevel: number?): number
	local lvl = math.max(1, math.floor(tonumber(playerLevel) or 1))
	return math.max(1, math.floor(baseMoney * (1 + math.min(lvl - 1, 45) * 0.12) + 0.5))
end

local function getScaledMissionXp(baseXp: number, playerLevel: number?): number
	local lvl = math.max(1, math.floor(tonumber(playerLevel) or 1))
	return math.max(1, math.floor(baseXp * (1 + math.min(lvl - 1, 50) * 0.08) + 0.5))
end

local function getChapterSubSteps(
	quest: StoryQuest,
	data: any,
	isStory: boolean,
	isDone: boolean,
	isActive: boolean,
	levelLocked: boolean
): { ChapterSubStep }
	local prefix = if isStory then "Ch." else "Co."
	local stepsOut: { ChapterSubStep } = {}

	local prog = 0
	local tgt = quest.target
	if isDone then
		prog = tgt
	elseif isActive then
		if isStory then
			prog, tgt = getStoryProgress(quest, data)
		else
			prog, tgt = getCompanyProgress(quest, data)
		end
	end

	-- Optional explicit multi-step list on future quests (Ch.X.1, Ch.X.2, Ch.X.3, ...)
	if type(quest.subSteps) == "table" and #quest.subSteps > 0 then
		for idx, raw in ipairs(quest.subSteps) do
			local stepTgt = math.max(1, math.floor(tonumber(raw.target) or (if idx == #quest.subSteps then tgt else 1)))
			local stepProg = 0
			local stepState: "Done" | "Active" | "Locked" = "Locked"
			if isDone then
				stepProg = stepTgt
				stepState = "Done"
			elseif isActive and not levelLocked then
				if idx == 1 and quest.requiresNpcTalkFirst ~= false and type(quest.npcId) == "string" then
					local accepted = type(data) == "table" and type(data.acceptedChapters) == "table" and data.acceptedChapters[quest.id] == true
					stepProg = if accepted then 1 else 0
					stepState = if accepted then "Done" else "Active"
				else
					local prevDone = (#stepsOut == 0) or (stepsOut[#stepsOut].state == "Done")
					if idx == #quest.subSteps then
						stepProg = math.min(stepTgt, prog)
						stepState = if stepProg >= stepTgt then "Done" elseif prevDone then "Active" else "Locked"
					else
						stepState = if prevDone then "Active" else "Locked"
					end
				end
			end
			table.insert(stepsOut, {
				subIndex = idx,
				code = string.format("%s%d.%d", prefix, quest.chapter, idx),
				title = raw.title,
				prompt = raw.prompt,
				prog = stepProg,
				target = stepTgt,
				state = stepState,
			})
		end
		return stepsOut
	end

	-- Default 2-step derivation for any chapter with an NPC Briefing + Objective (clear human-readable titles!)
	if quest.requiresNpcTalkFirst ~= false and type(quest.npcId) == "string" then
		local accepted = type(data) == "table" and type(data.acceptedChapters) == "table" and data.acceptedChapters[quest.id] == true
		local s1State: "Done" | "Active" | "Locked" = if isDone or accepted
			then "Done"
			elseif isActive and not levelLocked then "Active"
			else "Locked"
		local s1Prog = if s1State == "Done" then 1 else 0
		table.insert(stepsOut, {
			subIndex = 1,
			code = "Step 1/2",
			title = "Talk to NPC First",
			prompt = quest.briefingPrompt or ("Speak with " .. tostring(quest.npcId) .. " to unlock this goal."),
			prog = s1Prog,
			target = 1,
			state = s1State,
		})

		local s2State: "Done" | "Active" | "Locked" = if isDone or (isActive and not levelLocked and accepted and prog >= tgt)
			then "Done"
			elseif isActive and not levelLocked and accepted then "Active"
			else "Locked"
		local s2Prog = if isDone then tgt elseif s1State == "Done" then math.min(tgt, prog) else 0
		table.insert(stepsOut, {
			subIndex = 2,
			code = "Step 2/2",
			title = quest.shortTitle or "Complete Goal",
			prompt = quest.prompt,
			prog = s2Prog,
			target = tgt,
			state = s2State,
		})
	end

	return stepsOut
end

return {
	Steps = Steps,
	CompletedStepIndex = #Steps + 1,
	RepeatableMissions = RepeatableMissions,
	RepeatableById = RepeatableById,
	MaxDailyRepeats = MAX_DAILY_REPEATS,
	DailyAllCompleteBonus = DAILY_ALL_COMPLETE_BONUS,
	getDailyMissionDayKey = getDailyMissionDayKey,
	getSecondsUntilDailyMissionReset = getSecondsUntilDailyMissionReset,
	getScaledMissionMoney = getScaledMissionMoney,
	getScaledMissionXp = getScaledMissionXp,
	StoryQuests = StoryQuests,
	StoryById = StoryById,
	AllStoryCompleteIndex = #StoryQuests + 1,
	getStoryProgress = getStoryProgress,
	CompanyQuests = CompanyQuests,
	CompanyById = CompanyById,
	AllCompanyCompleteIndex = #CompanyQuests + 1,
	getCompanyProgress = getCompanyProgress,
	getChapterSubSteps = getChapterSubSteps,
	checkActionGate = checkActionGate,
}
