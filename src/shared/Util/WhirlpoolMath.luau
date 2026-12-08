--!strict

-- Pure, deterministic Whirlpool Current & Tidal Surge/Lull math shared by Server (BoatService) & Client (BoatMotionController).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BoatsConfig = require(Shared.Config.Boats)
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

-- 10-second deterministic tidal Surge/Lull multiplier (0.78x at Lull -> 1.18x at Surge)
function WhirlpoolMath.getTidalMultiplier(timeSec: number?): (number, number)
	local t = timeSec or 0
	local period = math.max(1, ZonesConfig.MessinaStraits.TidalPeriodSeconds or 10.0)
	local s = math.sin((t / period) * math.pi * 2) -- -1 .. +1
	local phase01 = (s + 1) * 0.5
	local mult = 0.98 + 0.20 * s -- 0.78 .. 1.18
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

	local totalVel = Vector3.zero
	local totalYaw = 0
	local maxIntensity = 0
	local insideEye = false
	local dominant: VortexSpec? = nil

	for _, v in ipairs(ZonesConfig.MessinaStraits.Whirlpools) do
		local dx = pos.X - v.x
		local dz = pos.Z - v.z
		local dist = math.sqrt(dx * dx + dz * dz)

		if dist < v.outerRadius then
			local falloff = math.clamp(1.0 - (dist / v.outerRadius), 0, 1) ^ 1.35
			local eff = falloff * resistanceFactor * tidalMult

			local dirOut = if dist > 0.01 then Vector3.new(dx / dist, 0, dz / dist) else Vector3.new(1, 0, 0)
			local inward = -dirOut
			local sign = if v.clockwise then 1 else -1
			-- Tangential swirl around Y axis
			local tangent = Vector3.new(-dirOut.Z * sign, 0, dirOut.X * sign)

			totalVel += (tangent * v.swirlSpeed + inward * v.pullSpeed) * eff
			totalYaw += sign * v.yawTorque * eff

			if falloff > maxIntensity then
				maxIntensity = falloff
				dominant = v
			end

			local effectiveRes = resistance + (if isBoosting then 0.10 else 0)
			if dist < v.eyeRadius and effectiveRes < v.minSafeResistance then
				insideEye = true
				dominant = v
			end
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

-- Safe open-water point on the Harbor-facing (SW) side of the gauntlet
function WhirlpoolMath.getEjectionTarget(vortex: VortexSpec?): Vector3
	if vortex then
		-- Push back SW (negative X, positive Z toward Harbor) well outside outerRadius
		return Vector3.new(vortex.x - (vortex.outerRadius + 95), 0.85, vortex.z + (vortex.outerRadius + 95))
	end
	return Vector3.new(3240, 0.85, -3370)
end

return WhirlpoolMath
