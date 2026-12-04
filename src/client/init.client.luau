--!strict

local State = require(script.State)
local UI = script.UI
local Controllers = script.Controllers

local ToastQueue = require(UI.ToastQueue)
local EffectsController = require(Controllers.EffectsController)
local CatchPopupController = require(Controllers.CatchPopupController)
local CustomPromptController = require(Controllers.CustomPromptController)
local FishingController = require(Controllers.FishingController)
local ContextActionController = require(Controllers.ContextActionController)
local PlotController = require(Controllers.PlotController)
local PlotUpgradeController = require(Controllers.PlotUpgradeController)
local BoatAndSharkController = require(Controllers.BoatAndSharkController)
local HudController = require(Controllers.HudController)

ToastQueue.Init()
EffectsController.Init()
CatchPopupController.Init()
CustomPromptController.Init()
FishingController.Init()
ContextActionController.Init()
PlotController.Init()
PlotUpgradeController.Init()
BoatAndSharkController.Init()
HudController.Init()

-- Request initial state & plot assignment from server after all controllers are mounted
State.init()

print("[RunAFishingHarbor] Client initialized (3-layer minimal UX)")
