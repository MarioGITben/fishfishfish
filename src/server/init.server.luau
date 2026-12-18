--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

-- Default all joining mobile/tablet clients directly into auto-rotating Landscape orientation
StarterGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

-- Create all RemoteEvents before services bind listeners
Net.initServer()

local ServicesFolder = script:WaitForChild("Services")

local orderedServices = {
	require(ServicesFolder.DataService),
	require(ServicesFolder.PlotService),
	require(ServicesFolder.CustomerRigService),
	require(ServicesFolder.RodToolService),
	require(ServicesFolder.InventoryService),
	require(ServicesFolder.ShopService),
	require(ServicesFolder.FishingService),
	require(ServicesFolder.CoralBayService),
	require(ServicesFolder.MessinaService),
	require(ServicesFolder.IslandZoneService),
	require(ServicesFolder.MazeService),
	require(ServicesFolder.SharkService),
	require(ServicesFolder.BoatService),
	require(ServicesFolder.BucketService),
	require(ServicesFolder.AquariumService),
	require(ServicesFolder.ChestService),
	require(ServicesFolder.MarketService),
	require(ServicesFolder.QuestService),
	require(ServicesFolder.NpcService),
	require(ServicesFolder.TradingBeggarService),
	require(ServicesFolder.BountyService),
	require(ServicesFolder.IdleService),
	require(ServicesFolder.WorldCycleService),
	require(ServicesFolder.IndexRewardService),
	require(ServicesFolder.DailyRewardService),
	require(ServicesFolder.SprintService),
	require(ServicesFolder.TitleService),
	require(ServicesFolder.MonetizationService),
	require(ServicesFolder.LeaderboardService),
	require(ServicesFolder.AdminService),
}

for _, service in ipairs(orderedServices) do
	if service.Init then
		service.Init()
	end
end

for _, service in ipairs(orderedServices) do
	if service.Start then
		service.Start()
	end
end

-- Ensure legacy FusionStation world model is retired (mutated fish are strictly sea-caught!)
local hw = workspace:FindFirstChild("HarborWorld")
if hw then
	local legacyFusion = hw:FindFirstChild("FusionStation")
	if legacyFusion then
		legacyFusion:Destroy()
	end
end

print("[RunAFishingHarbor] Server initialized (" .. tostring(#orderedServices) .. " services)")
