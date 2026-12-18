--!strict

local Players = game:GetService("Players")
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
	"ClaimMessinaTreasure",
	"UpdateSettings",
	"EquipBait",
	"ClaimIndexReward",
	"ClaimAllIndexRewards",
	"ClaimMission",
	"ClaimStoryQuest",
	"ClaimCompanyQuest",
	"TalkToNpc",
	"SellToMessinaCompany",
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
	"RequestAutoCollect12hRobux",
	"RequestDoubleCashPass",
	"RequestDoubleXpPass",
	"ClaimDailyReward",
	"UsePotion",
	"UpdateCatchFilter",
	"EquipTitle",
	"RequestLeaderboard",
	"TeleportStation",
	"TipMessinaBeggar",
	"MazeInteract",
	"MazeSubmitPuzzle",
	"MazeSubmitQuiz",
	"MazeTicTacToeMove",
	"MazeClaimVault",
	"MazeWaystoneReturn",
	"MazeMountaineerChoice",
	"UnlockCompassLandmark",
	"AdminAction",
	"DonateTradingBeggar",
	"BuyTradingBeggarItem",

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
	"WhirlpoolEject",
	"MessinaTreasureSync",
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
	"MazeStateSync",
	"MazeOpenPuzzle",
	"MazePuzzleFeedback",
	"MazeDeathVfx",
	"MazeTrapTriggered",
	"MazeConduitSurge",
	"MazeNpcEvent",
	"MazeShiftWarning",
	"ShipwrightBoatAction",
	"ShipwrightBoatResult",
	"WhirlpoolEyeDeath",
	"AdminFeedback",
	"TradingBeggarFeedback",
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

function Net.fireNear(eventName: string, originPos: Vector3, maxDist: number, payload: any, alwaysInclude: Player?)
	if not RunService:IsServer() then
		return
	end
	local re = Net.get(eventName)
	local maxDistSq = maxDist * maxDist
	for _, p in ipairs(Players:GetPlayers()) do
		if p == alwaysInclude then
			re:FireClient(p, payload)
		else
			local ch = p.Character
			local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
			if hrp and hrp:IsA("BasePart") then
				local delta = hrp.Position - originPos
				if (delta.X * delta.X + delta.Y * delta.Y + delta.Z * delta.Z) <= maxDistSq then
					re:FireClient(p, payload)
				end
			end
		end
	end
end

return Net
