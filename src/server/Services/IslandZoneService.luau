--!strict

-- Server-Authoritative Modular Island Zone Service:
-- 1. Provides server-validated island fishing bonuses (Trading Island +15% Cascade Spring, El Nido +25% Secret Lagoons).
-- 2. Syncs sealed-island physical barriers on boot (auto-removes barrier if `locked.enabled == false`!).
-- 3. Server-side proximity discovery for modular island Compass Landmarks (Signal Point Beacon & Mount Cadlao Summit).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local IslandRegistry = require(Shared.Config.IslandRegistry)
local IslandWaterBuilder = require(Shared.Util.PropModels.IslandWaterBuilder)

local DataService = require(script.Parent.DataService)
local FishingService = require(script.Parent.FishingService)

local IslandZoneService = {}

-- Pure testable helper: checks if a player's world position qualifies to auto-chart an undiscovered modular island landmark
function IslandZoneService.findDiscoverableLandmarkAt(pos: Vector3, discovered: { [string]: boolean }?): any?
	for _, spec in ipairs(IslandRegistry.List) do
		local isLocked = spec.locked ~= nil and spec.locked.enabled == true
		local lm = spec.compassLandmark
		if not isLocked and lm and not lm.unlockedByDefault and typeof(lm.unlockPosition) == "Vector3" then
			local already = discovered ~= nil and discovered[lm.id] == true
			if not already then
				local rad = tonumber(lm.unlockRadius) or 55
				-- Check 3D distance (with generous vertical tolerance for mountain trails/beacons)
				local dx = pos.X - lm.unlockPosition.X
				local dz = pos.Z - lm.unlockPosition.Z
				local dy = math.abs(pos.Y - lm.unlockPosition.Y)
				if (dx * dx + dz * dz) <= (rad * rad) and dy <= 55 then
					return lm
				end
			end
		end
	end
	return nil
end

function IslandZoneService.Init()
	-- Hook server-authoritative modular island luck bonus provider (Cascade Spring & El Nido Secret Lagoons!)
	FishingService.setIslandBonusProvider(function(zoneId: string, splashPos: Vector3, waterPart: BasePart?): (number, number, string?)
		return IslandRegistry.getFishingBonus(zoneId, splashPos, waterPart)
	end)

	-- Sync physical barrier models with config `locked.enabled` toggle (1-line unlock for future Isla de Muerta update!)
	for _, spec in ipairs(IslandRegistry.List) do
		if spec.barrierModelName then
			local isLocked = spec.locked ~= nil and spec.locked.enabled == true
			if not isLocked then
				local bar = IslandRegistry.findWorkspaceIsland(spec.barrierModelName)
				if bar then
					bar:Destroy()
				end
			end
		end
	end
end

function IslandZoneService.Start()
	-- Upgrade inland & sanctuary island water bodies to realistic shimmering Terrain Water / translucent flows (chunked, idempotent!)
	task.spawn(IslandWaterBuilder.ensureAll)

	-- Server-authoritative exploration discovery loop (1.5s interval, zero client spoofing!)
	task.spawn(function()
		while true do
			task.wait(1.5)
			for _, player in ipairs(Players:GetPlayers()) do
				local data = DataService.get(player)
				local char = player.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				if data and hrp and hum and hum.Health > 0 then
					-- Security: never allow unlocking landmarks while inside a locked barrier
					if IslandRegistry.getLockedIslandAt(hrp.Position) == nil then
						local lm = IslandZoneService.findDiscoverableLandmarkAt(hrp.Position, data.discoveredLandmarks)
						if lm then
							if type(data.discoveredLandmarks) ~= "table" then
								data.discoveredLandmarks = {}
							end
							data.discoveredLandmarks[lm.id] = true
							DataService.saveNow(player)
							DataService.syncClient(player)
							Net.get("UpgradeFeedback"):FireClient(player, {
								category = "Compass",
								itemId = lm.id,
								displayName = lm.unlockToast or ("🧭 Charted " .. tostring(lm.label) .. "!"),
							})
						end
					end
				end
			end
		end
	end)
end

return IslandZoneService
