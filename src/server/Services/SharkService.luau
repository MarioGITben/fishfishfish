--!strict

-- Server-authoritative Shark Water & Anti-Exploit Island Gate (Coral Bay Expansion Plan §5, §6, §11.1, §12):
-- 1. First swim into SharkZone -> playful warning bump back onto plot dock (NO death).
-- 2. Later swims -> 1.5s warning fin + cartoon chomp + safe respawn on own plot (NO money/fish loss) + "FISH FOOD!" badge.
-- 3. Disables jumping while wading in SharkZone and bounces players who teleport to Coral Bay without sailing.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)

local SharkService = {}

local sharkZones: { BasePart } = {}
local coralBounds: { BasePart } = {}
local mythicBounds: { BasePart } = {}
local eating: { [Player]: boolean } = {}
local slowedInWater: { [Player]: boolean } = {}
local lastTeleportWarn: { [Player]: number } = {}

local function refreshTagged(tag: string, targetList: { BasePart })
	table.clear(targetList)
	for _, inst in ipairs(CollectionService:GetTagged(tag)) do
		if inst:IsA("BasePart") then
			table.insert(targetList, inst)
		end
	end
end

function SharkService.isPointInBox(cf: CFrame, size: Vector3, pos: Vector3): boolean
	local localPos = cf:PointToObjectSpace(pos)
	local half = size * 0.5
	return math.abs(localPos.X) <= half.X
		and math.abs(localPos.Y) <= half.Y
		and math.abs(localPos.Z) <= half.Z
end

function SharkService.isInSharkZone(position: Vector3): boolean
	for _, zone in ipairs(sharkZones) do
		if zone.Parent and SharkService.isPointInBox(zone.CFrame, zone.Size, position) then
			return true
		end
	end
	return false
end

function SharkService.isInCoralBayBounds(position: Vector3): boolean
	for _, box in ipairs(coralBounds) do
		if box.Parent and SharkService.isPointInBox(box.CFrame, box.Size, position) then
			return true
		end
	end
	return false
end

function SharkService.isInMythicZoneBounds(position: Vector3): boolean
	for _, box in ipairs(mythicBounds) do
		if box.Parent and SharkService.isPointInBox(box.CFrame, box.Size, position) then
			return true
		end
	end
	return false
end

local function isOnBoat(character: Model): boolean
	return character:GetAttribute("OnBoat") == true
end

-- Bulletproof solid-land guard: Sharks can NEVER bite a player standing on solid land, plazas, piers, or islands!
local function isStandingOnSolidLand(character: Model, root: BasePart): boolean
	-- Water surface sits at Y ≈ 0.0 (wading HRP is at Y ≈ 0.4..1.8); plazas/docks/sand sit at Y >= 3.5 (HRP >= 5.5)!
	if root.Position.Y >= 2.8 then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -4.4, 0), params)
	if hit and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide and hit.Instance.Transparency < 0.95 then
		local topY = hit.Instance.Position.Y + hit.Instance.Size.Y * 0.5
		if topY >= 1.2 then
			return true
		end
	end
	return false
end

local function setWaterImpairment(player: Player, hum: Humanoid, impaired: boolean)
	local char = player.Character
	if impaired then
		if not slowedInWater[player] then
			slowedInWater[player] = true
			if char then
				char:SetAttribute("InSharkWater", true)
			end
			hum.WalkSpeed = 9
			hum.JumpPower = 0
			hum.JumpHeight = 0
		end
	else
		if slowedInWater[player] then
			slowedInWater[player] = nil
			if char then
				char:SetAttribute("InSharkWater", false)
			end
			hum.WalkSpeed = 16
			hum.JumpPower = 50
			hum.JumpHeight = 7.2
		end
	end
end

local function triggerSharkEncounter(player: Player, character: Model, root: BasePart)
	local data = DataService.get(player)
	if not data then
		return
	end

	eating[player] = true
	local isFirstBump = (data.sharkWarned ~= true)

	-- 1. Warning: circling fin + "Shark nearby!" cue
	Net.get("SharkWarning"):FireClient(player, {
		pos = root.Position,
		isFirstBump = isFirstBump,
	})

	task.delay(if isFirstBump then 1.0 else 1.5, function()
		if not player.Parent then
			eating[player] = nil
			return
		end

		local latestChar = player.Character
		local latestRoot = if latestChar then latestChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local latestHum = if latestChar then latestChar:FindFirstChildOfClass("Humanoid") else nil

		-- If player managed to climb back onto safe land/boat during warning, cancel cleanly
		if not latestChar or not latestRoot or isOnBoat(latestChar) or isStandingOnSolidLand(latestChar, latestRoot) or not SharkService.isInSharkZone(latestRoot.Position) then
			if latestHum then
				setWaterImpairment(player, latestHum, false)
			end
			eating[player] = nil
			return
		end

		if isFirstBump then
			-- Teach first, then threaten: playful bump back onto dock with NO death
			data.sharkWarned = true
			DataService.syncClient(player)
			Net.get("SharkBump"):FireClient(player, { pos = latestRoot.Position })
			if latestHum then
				setWaterImpairment(player, latestHum, false)
			end
			PlotService.teleportToPlot(player)
		else
			-- Cartoon chomp + safe respawn on player's own plot (zero coin/item loss!)
			data.sharkDeaths += 1
			Net.get("SharkChomp"):FireClient(player, {
				pos = latestRoot.Position,
				deathCount = data.sharkDeaths,
			})
			task.wait(0.55)
			if player.Parent then
				if latestHum then
					setWaterImpairment(player, latestHum, false)
				end
				PlotService.teleportToPlot(player)
				DataService.awardBadge(player, "FishFood")
			end
		end

		task.delay(0.8, function()
			eating[player] = nil
		end)
	end)
end

function SharkService.Init()
	refreshTagged("SharkZone", sharkZones)
	refreshTagged("CoralBayBounds", coralBounds)

	CollectionService:GetInstanceAddedSignal("SharkZone"):Connect(function()
		refreshTagged("SharkZone", sharkZones)
	end)
	CollectionService:GetInstanceRemovedSignal("SharkZone"):Connect(function()
		refreshTagged("SharkZone", sharkZones)
	end)
	CollectionService:GetInstanceAddedSignal("CoralBayBounds"):Connect(function()
		refreshTagged("CoralBayBounds", coralBounds)
	end)
	CollectionService:GetInstanceRemovedSignal("CoralBayBounds"):Connect(function()
		refreshTagged("CoralBayBounds", coralBounds)
	end)
	refreshTagged("MythicZoneBounds", mythicBounds)
	CollectionService:GetInstanceAddedSignal("MythicZoneBounds"):Connect(function()
		refreshTagged("MythicZoneBounds", mythicBounds)
	end)
	CollectionService:GetInstanceRemovedSignal("MythicZoneBounds"):Connect(function()
		refreshTagged("MythicZoneBounds", mythicBounds)
	end)

	Players.PlayerRemoving:Connect(function(player)
		eating[player] = nil
		slowedInWater[player] = nil
		lastTeleportWarn[player] = nil
	end)
end

function SharkService.Start()
	local accum = 0
	RunService.Heartbeat:Connect(function(dt)
		accum += dt
		if accum < 0.15 then
			return
		end
		accum = 0

		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			if not character then
				continue
			end
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = character:FindFirstChildOfClass("Humanoid")
			if not root or not hum or hum.Health <= 0 then
				continue
			end

			local onBoat = isOnBoat(character)

			-- Anti-exploit check: players on Coral Bay or Mythic Zone must have arrived validly by boat
			if not onBoat and not DataService.isOnCoralBay(player) and SharkService.isInCoralBayBounds(root.Position) then
				local now = os.clock()
				if (now - (lastTeleportWarn[player] or 0)) > 2 then
					lastTeleportWarn[player] = now
					warn("[SharkService] Bounced unauthorized Coral Bay entry for " .. player.Name)
					Net.get("FishEscaped"):FireClient(player, { reason = "NeedBoat" })
				end
				PlotService.teleportToPlot(player)
				continue
			end
			if not onBoat and not DataService.isOnMythicZone(player) and SharkService.isInMythicZoneBounds(root.Position) then
				local now = os.clock()
				if (now - (lastTeleportWarn[player] or 0)) > 2 then
					lastTeleportWarn[player] = now
					warn("[SharkService] Bounced unauthorized Mythic Zone entry for " .. player.Name)
					Net.get("FishEscaped"):FireClient(player, { reason = "NeedBoat" })
				end
				PlotService.teleportToPlot(player)
				continue
			end

			-- Shark Zone check (ONLY when actually wading in dark water, NEVER when standing on solid land or on a Boat!)
			if not onBoat and not isStandingOnSolidLand(character, root) and SharkService.isInSharkZone(root.Position) then
				setWaterImpairment(player, hum, true)
				if not eating[player] then
					triggerSharkEncounter(player, character, root)
				end
			else
				setWaterImpairment(player, hum, false)
			end
		end
	end)
end

return SharkService
