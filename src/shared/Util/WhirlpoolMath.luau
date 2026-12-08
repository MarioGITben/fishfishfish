--!strict

-- Pure, deterministic 360° Whirlpool Maelstrom Ring & Tidal Surge/Lull math shared by Server (BoatService) & Client (BoatMotionController).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BoatsConfig = require(Shared.Config.Boats)
local WeatherConfig = require(Shared.Config.Weather)
local ZonesConfig = require(Shared.Config.Zones)

export type VortexSpec = ZonesConfig.WhirlpoolVortexSpec

export type CurrentForceResult = {
	velocity: Vector3,
	yawTorque: number,
	intensity: number,
	surgePhase: number, -- 0..1 (0 = calmest Lull, 1 = peak Surge)
	insideEye: boolean,
	dominantVortex: VortexSpec?,
}

local WhirlpoolMath = {}

-- 10-second deterministic tidal Surge/Lull multiplier (0.72x at Lull -> 1.34x at Surge)
function WhirlpoolMath.getTidalMultiplier(timeSec: number?): (number, number)
	local t = timeSec or 0
	local period = math.max(1, ZonesConfig.MessinaStraits.TidalPeriodSeconds or 10.0)
	local s = math.sin((t / period) * math.pi * 2) -- -1 .. +1
	local phase01 = (s + 1) * 0.5
	local mult = 1.03 + 0.31 * s -- 0.72 .. 1.34
	return mult, phase01
end

function WhirlpoolMath.computeCurrentForce(
	pos: Vector3,
	boatId: string?,
	isBoosting: boolean,
	timeSec: number?
): CurrentForceResult
	local boatInfo = if boatId then BoatsConfig.ById[boatId] else nil
	local resistance = if boatInfo and type(boatInfo.currentResistance) == "number"
		then boatInfo.currentResistance
		else 0.15

	-- Boosting helps motors/sails cut through currents, especially on Trawler+
	local boostMitigation = if isBoosting then 0.92 else 0.78
	local resistanceFactor = math.clamp(1.0 - resistance * boostMitigation, 0.12, 1.0)
	local tidalMult, surgePhase = WhirlpoolMath.getTidalMultiplier(timeSec)
	local weatherMult = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear")).currentMult
	local envMult = tidalMult * weatherMult

	local totalVel = Vector3.zero
	local totalYaw = 0
	local maxIntensity = 0
	local insideEye = false
	local dominant: VortexSpec? = nil
	local effectiveRes = resistance + (if isBoosting then 0.10 else 0)

	-- 1. Individual 12 encircling Charybdis vortices
	for _, v in ipairs(ZonesConfig.MessinaStraits.Whirlpools) do
		local dx = pos.X - v.x
		local dz = pos.Z - v.z
		local dist = math.sqrt(dx * dx + dz * dz)

		if dist < v.outerRadius then
			local falloff = math.clamp(1.0 - (dist / v.outerRadius), 0, 1) ^ 1.25
			local coreRatio = if dist < v.eyeRadius * 1.8 then (1.0 - dist / (v.eyeRadius * 1.8)) else 0
			local coreSwirlMult = 1.0 + 0.65 * coreRatio
			local corePullMult = 1.0 + 0.80 * coreRatio
			local coreYawMult = 1.0 + 1.05 * coreRatio
			local eff = falloff * resistanceFactor * envMult

			local dirOut = if dist > 0.01 then Vector3.new(dx / dist, 0, dz / dist) else Vector3.new(1, 0, 0)
			local inward = -dirOut
			local sign = if v.clockwise then 1 else -1
			local tangent = Vector3.new(-dirOut.Z * sign, 0, dirOut.X * sign)

			totalVel += (tangent * v.swirlSpeed * coreSwirlMult + inward * v.pullSpeed * corePullMult) * eff
			totalYaw += sign * v.yawTorque * coreYawMult * eff

			if falloff > maxIntensity then
				maxIntensity = falloff
				dominant = v
			end

			if dist < v.eyeRadius and effectiveRes < v.minSafeResistance then
				insideEye = true
				dominant = v
			end
		end
	end

	-- 2. Continuous 360° Outer Maelstrom Ring Band (prevents weak boats from ever slipping between vortices!)
	local mCfg = ZonesConfig.MessinaStraits
	local mc = mCfg.Center
	local rdx = pos.X - mc.X
	local rdz = pos.Z - mc.Z
	local rDist = math.sqrt(rdx * rdx + rdz * rdz)
	local rInner = mCfg.RingInnerRadius or 940
	local rCenter = mCfg.RingCenterRadius or 1180
	local rOuter = mCfg.RingOuterRadius or 1420
	local halfBand = math.max(1, (rOuter - rInner) * 0.5)

	if rDist >= rInner and rDist <= rOuter then
		local bandFalloff = math.clamp(1.0 - (math.abs(rDist - rCenter) / halfBand), 0, 1)
		maxIntensity = math.max(maxIntensity, bandFalloff * 0.85)
		-- Find nearest vortex in the ring so the current pulls boats INWARD toward the nearest whirlpool instead of outward!
		local nearestV: VortexSpec? = dominant
		local bestVDist = math.huge
		for _, v in ipairs(mCfg.Whirlpools) do
			local vx = v.x - pos.X
			local vz = v.z - pos.Z
			local vd = vx * vx + vz * vz
			if vd < bestVDist then
				bestVDist = vd
				nearestV = v
			end
		end
		local dirIn = if nearestV and bestVDist > 1
			then Vector3.new(nearestV.x - pos.X, 0, nearestV.z - pos.Z).Unit
			elseif rDist > 0.01 then Vector3.new(-rdx / rDist, 0, -rdz / rDist)
			else Vector3.new(0.707, 0, -0.707)
		local dirOut = -dirIn
		local sign = if nearestV and not nearestV.clockwise then -1 else 1
		local tangent = Vector3.new(-dirOut.Z * sign, 0, dirOut.X * sign)
		local ringEff = bandFalloff * resistanceFactor * envMult
		-- Pulls boats strongly into the swirling eddy + tangentially along the maelstrom!
		totalVel += (tangent * 42 + dirIn * 26) * ringEff
		totalYaw += sign * 1.38 * ringEff

		if bandFalloff > 0.45 and effectiveRes < (mCfg.RingMinSafeResistance or 0.62) then
			dominant = dominant or nearestV
			insideEye = true
		end
	end

	return {
		velocity = totalVel,
		yawTorque = totalYaw,
		intensity = math.clamp(maxIntensity, 0, 1),
		surgePhase = surgePhase,
		insideEye = insideEye,
		dominantVortex = dominant,
	}
end

-- Physics-based tangential slingshot velocity when a boat gets sucked into a whirlpool eye (no static teleport!)
function WhirlpoolMath.getSlingshotVelocity(vortex: VortexSpec?, boatPos: Vector3): Vector3
	local refX = if vortex then vortex.x else ZonesConfig.MessinaStraits.Center.X
	local refZ = if vortex then vortex.z else ZonesConfig.MessinaStraits.Center.Z
	local dx = boatPos.X - refX
	local dz = boatPos.Z - refZ
	local mag = math.sqrt(dx * dx + dz * dz)
	local dirOut = if mag > 0.5 then Vector3.new(dx / mag, 0, dz / mag) else Vector3.new(-0.707, 0, 0.707)
	local sign = if vortex and not vortex.clockwise then -1 else 1
	local tangent = Vector3.new(-dirOut.Z * sign, 0, dirOut.X * sign)
	-- Strong tangential swirl + outward fling so the hull whips around and exits organically
	return (tangent * 78 + dirOut * 42)
end

-- Safe open-water point radially OUTSIDE the 360° Charybdis Maelstrom Ring
function WhirlpoolMath.getEjectionTarget(vortex: VortexSpec?, boatPos: Vector3?): Vector3
	local mCfg = ZonesConfig.MessinaStraits
	local mc = mCfg.Center
	local safeR = mCfg.RingSafeRadius or 1560
	local refPos = boatPos or (if vortex then Vector3.new(vortex.x, 0.85, vortex.z) else Vector3.new(3240, 0.85, -3370))
	local dx = refPos.X - mc.X
	local dz = refPos.Z - mc.Z
	local mag = math.sqrt(dx * dx + dz * dz)
	local dirOut = if mag > 1 then Vector3.new(dx / mag, 0, dz / mag) else Vector3.new(-0.707, 0, 0.707)
	return Vector3.new(math.floor(mc.X + dirOut.X * safeR + 0.5), 0.85, math.floor(mc.Z + dirOut.Z * safeR + 0.5))
end

return WhirlpoolMath
