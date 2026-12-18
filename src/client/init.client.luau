--!strict

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

-- Enforce automatic sensor-driven landscape orientation on mobile & tablet devices
pcall(function()
	StarterGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
end)

local State = require(script.State)
local UI = script.UI
local Controllers = script.Controllers

-- Mount skippable Harbor Loading Screen immediately so world, assets & 3D models load cleanly
local LoadingScreenController = require(Controllers.LoadingScreenController)
LoadingScreenController.show()

local ToastQueue = require(UI.ToastQueue)
local UiArrowTutorial = require(UI.UiArrowTutorial)
local RewardClaimModal = require(UI.RewardClaimModal)
local TutorialCompleteModal = require(UI.TutorialCompleteModal)
local EffectsController = require(Controllers.EffectsController)
local R6SwimController = require(Controllers.R6SwimController)
local CatchPopupController = require(Controllers.CatchPopupController)
local CustomPromptController = require(Controllers.CustomPromptController)
local FishingController = require(Controllers.FishingController)
local ContextActionController = require(Controllers.ContextActionController)
local SprintController = require(Controllers.SprintController)
local PlotController = require(Controllers.PlotController)
local PlotUpgradeController = require(Controllers.PlotUpgradeController)
local BoatAndSharkController = require(Controllers.BoatAndSharkController)
local BoatMotionController = require(Controllers.BoatMotionController)
local HudController = require(Controllers.HudController)
local AquariumController = require(Controllers.AquariumController)
local ChestController = require(Controllers.ChestController)
local PcHotbarController = require(Controllers.PcHotbarController)
local FlexHotbarController = require(Controllers.FlexHotbarController)
local DioramaMotionController = require(Controllers.DioramaMotionController)
local WeatherAndAudioController = require(Controllers.WeatherAndAudioController)
local NpcDialogueController = require(Controllers.NpcDialogueController)
local MessinaTownNpcController = require(Controllers.MessinaTownNpcController)
local TradingBeggarController = require(Controllers.TradingBeggarController)
local MazeController = require(Controllers.MazeController)
local TabOnboardingController = require(Controllers.TabOnboardingController)

ToastQueue.Init()
UiArrowTutorial.Init()
RewardClaimModal.Init()
TutorialCompleteModal.Init()
EffectsController.Init()
R6SwimController.Init()
CatchPopupController.Init()
CustomPromptController.Init()
FishingController.Init()
ContextActionController.Init()
SprintController.Init()
PlotController.Init()
PlotUpgradeController.Init()
BoatAndSharkController.Init()
BoatMotionController.Init()
HudController.Init()
AquariumController.Init()
ChestController.Init()
PcHotbarController.Init()
FlexHotbarController.Init()
DioramaMotionController.Init()
WeatherAndAudioController.Init()
NpcDialogueController.Init()
MessinaTownNpcController.Init()
TradingBeggarController.Init()
MazeController.Init()
TabOnboardingController.Init()

-- Request initial state & plot assignment from server after all controllers are mounted
State.init()
LoadingScreenController.beginPreload()

print("[RunAFishingHarbor] Client initialized (PC Keyboard + Touch Auto-Switch UX)")
