--!strict

local State = require(script.State)
local Controllers = script.Controllers

local EffectsController = require(Controllers.EffectsController)
local CatchPopupController = require(Controllers.CatchPopupController)
local FishingController = require(Controllers.FishingController)
local PlotController = require(Controllers.PlotController)
local HudController = require(Controllers.HudController)

EffectsController.Init()
CatchPopupController.Init()
FishingController.Init()
PlotController.Init()
HudController.Init()

-- Request initial state & plot assignment from server after all controllers are mounted
State.init()

print("[RunAFishingHarbor] Client initialized")
