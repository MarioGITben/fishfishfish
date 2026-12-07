--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local REMOTE_NAMES = {
	-- Client -> Server
	"Cast",
	"Reel",
	"StockAll",
	"StockHeld",
	"CollectBucket",
	"CollectCash",
	"BuyItem",
	"EquipRod",
	"EquipBoat",
	"ClaimOffline",
	"RequestState",
	"TeleportHome",
	"BoardBoat",
	"SailBoat",
	"ResetBoat",
	"IslandQuickSell",
	"ClaimTreasure",
	"UpdateSettings",
	"EquipBait",
	"ClaimIndexReward",
	"ClaimAllIndexRewards",
	"ClaimMission",
	"ClaimStoryQuest",
	"ToggleFishLock",
	"LockAllRare",
	"EquipFlexItem",
	"SetHotbarSlot",
	"BoatAnchorToggle",
	"ToggleBoatLights",
	"AquariumDeposit",
	"AquariumWithdraw",
	"UpgradeAquarium",
	"ChestDeposit",
	"ChestWithdraw",
	"ChestStockMarket",
	"UpgradeChest",
	"DeliverToChest",
	"MarkHintSeen",
	"ResetHints",
	"SetSprint",
	"CallVipCash",
	"RequestCallVipRobux",
	"RequestExtraCounterPass",
	"ClaimDailyReward",
	"UsePotion",
	"UpdateCatchFilter",
	"EquipTitle",
	"RequestLeaderboard",
	"TeleportStation",

	-- Server -> Client
	"CastAccepted",
	"Bite",
	"CatchResult",
	"FishEscaped",
	"StateSync",
	"SellFeedback",
	"UpgradeFeedback",
	"OfflineReady",
	"RareAnnouncement",
	"BountyCompleted",
	"PlotAssigned",
	"AutoRodCatch",
	"CustomerSpawn",
	"CustomerPurchase",
	"SharkWarning",
	"SharkBump",
	"SharkChomp",
	"MythicWhirlpool",
	"BoatDropped",
	"BoatStateSync",
	"AchievementUnlocked",
	"HotSpotChanged",
	"PearlDropped",
	"ActionError",
	"PromptProductPurchase",
	"PromptPassPurchase",
	"RewardClaimed",
	"PlayerFishingFx",
	"FilterSkipped",
	"LevelUp",
	"LeaderboardSync",
	"ReelProgress",
	"ChestDelivered",
}

local Net = {}
local cachedFolder: Folder? = nil

local function getFolder(): Folder
	if cachedFolder and cachedFolder.Parent then
		return cachedFolder
	end

	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing and existing:IsA("Folder") then
			cachedFolder = existing
		else
			local folder = Instance.new("Folder")
			folder.Name = FOLDER_NAME
			folder.Parent = ReplicatedStorage
			cachedFolder = folder
		end

		for _, name in ipairs(REMOTE_NAMES) do
			if not (cachedFolder :: Folder):FindFirstChild(name) then
				local re = Instance.new("RemoteEvent")
				re.Name = name
				re.Parent = cachedFolder
			end
		end
	else
		cachedFolder = ReplicatedStorage:WaitForChild(FOLDER_NAME, 15) :: Folder
	end

	assert(cachedFolder, "Remotes folder not initialized")
	return cachedFolder :: Folder
end

function Net.initServer()
	getFolder()
end

function Net.get(name: string): RemoteEvent
	local folder = getFolder()
	if RunService:IsServer() then
		local re = folder:FindFirstChild(name)
		assert(re and re:IsA("RemoteEvent"), "Unknown RemoteEvent: " .. name)
		return re
	else
		local re = folder:WaitForChild(name, 15)
		assert(re and re:IsA("RemoteEvent"), "Missing RemoteEvent on client: " .. name)
		return re
	end
end

return Net
