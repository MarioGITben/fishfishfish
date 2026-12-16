--!strict

-- Pure, deterministic 360° Whirlpool Maelstrom Ring & Tidal Surge/Lull math shared by Server (BoatService) & Client (BoatMotionController).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local BoatsConfig = require(Shared.Config.Boats)
local WeatherConfig = require(Shared.Config.Weather)
local ZonesConfig = require(Shared.Config.Zones)
local IslandRegistry = require(Shared.Config.IslandRegistry)

export type VortexSpec = ZonesConfig.WhirlpoolVortexSpec

export type OceanWaveSample = {
	height: number,
	slopeX: number,
	slopeZ: number,
	driftVel: Vector3,
	crest01: number,
	openSeaMask: number,
	messinaMask: number,
	pierCalmMask: number,
	weatherHeightMult: number,
}

export type CurrentForceResult = {
	velocity: Vector3,
	yawTorque: number,
	intensity: number,
	surgePhase: number, -- 0..1 (0 = calmest Lull, 1 = peak Surge)
	insideEye: boolean,
	inVortexEye: boolean,
	eyeDistRatio: number,
	nearestVortexPos: Vector3?,
	dominantVortex: VortexSpec?,
	waveHeight: number,
	waveSlopeX: number,
	waveSlopeZ: number,
	openSeaMask: number,
	messinaMask: number,
}

local WhirlpoolMath = {}

-- 4 Messina Pier calm-water pockets so docked boats stay peacefully moored beside town & island piers
local MESSINA_PIER_POCKETS: { { x: number, z: number, radius: number } } = {
	{ x = 3745, z = -3966, radius = 190 }, -- MessinaTownDock (aligned over deep water)
	{ x = 3930, z = -3960, radius = 104 }, -- SicilyFishingPier (orthogonal over deep water)
	{ x = 4320, z = -3100, radius = 224 }, -- CalabriaPier
	{ x = 4520, z = -5350, radius = 224 }, -- AeolianPier
}

-- Primary & cross travelling ocean swell wave vectors (shared by physics drift AND 3D visual wave crests!)
local WAVE1_DIR_X, WAVE1_DIR_Z = -0.62, 0.7846 -- NE -> SW along the Messina Strait channel
local WAVE1_K = (math.pi * 2) / 148 -- ~148 stud ocean swell wavelength
local WAVE1_OMEGA = 1.62

local WAVE2_DIR_X, WAVE2_DIR_Z = -0.88, -0.475 -- Cross-swell chop
local WAVE2_K = (math.pi * 2) / 94
local WAVE2_OMEGA = 2.18

local WAVE3_DIR_X, WAVE3_DIR_Z = 0.36, -0.933 -- Short-wavelength surface ripple chop
local WAVE3_K = (math.pi * 2) / 46
local WAVE3_OMEGA = 3.05

local function smoothstep01(x: number): number
	local c = math.clamp(x, 0, 1)
	return c * c * (3 - 2 * c)
end

-- Dynamic weather ocean swell & drift scaling (Clear -> Windy -> Rain -> Storm)
function WhirlpoolMath.getWeatherWaveScale(weatherId: string?): (number, number, number)
	local id = weatherId or tostring(workspace:GetAttribute("WeatherId") or "Clear")
	if id == "Storm" then
		return 2.45, 1.95, 1.55
	elseif id == "Rain" then
		return 1.68, 1.48, 1.28
	elseif id == "Windy" then
		return 1.38, 1.28, 1.16
	end
	return 0.68, 0.72, 0.80
end

-- Weather-driven 3D breaking wave crest density (0 in Clear -> 1.0 in Storm)
function WhirlpoolMath.getWeatherCrestDensity(weatherId: string?): number
	local id = weatherId or tostring(workspace:GetAttribute("WeatherId") or "Clear")
	if id == "Storm" then
		return 1.0
	elseif id == "Rain" then
		return 0.55
	elseif id == "Windy" then
		return 0.45
	end
	return 0.0
end

-- Single source of truth: checks whether world (x, z) lies inside ANY actual Harbor, Coral, Mythic, or Messina island land footprint
function WhirlpoolMath.isOverAnyIsland(x: number, z: number, margin: number?): boolean
	local m = margin or 18
	-- Main Harbor island
	if math.abs(x - (-134)) <= (235 + m) and math.abs(z - 0) <= (195 + m) then
		return true
	end
	for _, exc in ipairs(ZonesConfig.IslandExclusions) do
		-- Skip the whole MessinaStraits water+island bounding box; check its 3 individual islands below!
		if exc.id ~= "MessinaStraits" then
			if math.abs(x - exc.centerX) <= (exc.halfX + m) and math.abs(z - exc.centerZ) <= (exc.halfZ + m) then
				return true
			end
		end
	end
	-- Exact Messina 3-island bounding boxes (+ margin)
	-- Capo Peloro: center (2942, -4570), half (1080, 740)
	if math.abs(x - 2942) <= (1080 + m) and math.abs(z - (-4570)) <= (740 + m) then
		return true
	end
	-- Calabria Cliffs: center (5180, -3100), half (980, 700)
	if math.abs(x - 5180) <= (980 + m) and math.abs(z - (-3100)) <= (700 + m) then
		return true
	end
	-- Aeolian Treasure Island: center (5580, -5460), half (1040, 880)
	if math.abs(x - 5580) <= (1040 + m) and math.abs(z - (-5460)) <= (880 + m) then
		return true
	end
	return false
end

-- Deterministic travelling ocean swell field: calm inside Main Harbor, alive across all open ocean,
-- peaking in the Straits of Messina, and dynamically intensifying during Windy / Rain / Storm!
function WhirlpoolMath.sampleOceanWave(pos: Vector3, timeSec: number?, weatherId: string?): OceanWaveSample
	local t = timeSec or 0
	local hMult, dMult, sMult = WhirlpoolMath.getWeatherWaveScale(weatherId)
	local tidalMult, _ = WhirlpoolMath.getTidalMultiplier(t)

	-- 1. Smooth shelter around Main Harbor (0 inside inner pier R<=95m, gentle coastal swell 95..280m, ramps to 1.0 by R=720m!)
	local hx = pos.X - (ZonesConfig.DeepOcean.HarborCenterX or -134)
	local hz = pos.Z - (ZonesConfig.DeepOcean.HarborCenterZ or 0)
	local distHarbor = math.sqrt(hx * hx + hz * hz)
	local coastalWaveMask = smoothstep01((distHarbor - 95) / 165) * 0.34
	local openSeaMask = smoothstep01((distHarbor - 280) / 440)

	-- 2. Smooth amplification inside the Straits of Messina
	local mCfg = ZonesConfig.MessinaStraits
	local mc = mCfg.Center
	local rdx = pos.X - mc.X
	local rdz = pos.Z - mc.Z
	local rDist = math.sqrt(rdx * rdx + rdz * rdz)
	local rOuter = mCfg.RingOuterRadius or 2690
	local messinaMask = smoothstep01(1.0 - (rDist - (rOuter + 120)) / 360)

	-- 3. Pier & Lagoon calm pockets (Messina's 4 docks + modular Trading Island piers & El Nido inner lagoons!)
	local pierCalmMask = IslandRegistry.getCalmPocketMask(pos)
	if messinaMask > 0.01 then
		for _, pk in ipairs(MESSINA_PIER_POCKETS) do
			local pdx = pos.X - pk.x
			local pdz = pos.Z - pk.z
			local pDist = math.sqrt(pdx * pdx + pdz * pdz)
			if pDist < pk.radius then
				local pocket = smoothstep01((pDist - pk.radius * 0.42) / (pk.radius * 0.58))
				if pocket < pierCalmMask then
					pierCalmMask = pocket
				end
			end
		end
	end

	local envMask = math.max(openSeaMask, messinaMask, coastalWaveMask) * pierCalmMask
	if envMask <= 0.002 then
		return {
			height = 0,
			slopeX = 0,
			slopeZ = 0,
			driftVel = Vector3.zero,
			crest01 = 0,
			openSeaMask = openSeaMask,
			messinaMask = messinaMask,
			pierCalmMask = pierCalmMask,
			weatherHeightMult = hMult,
		}
	end

	-- 4. Triple crossing travelling wave trains (analytical height + surface slope derivatives!)
	local baseAmp = (0.48 + 0.44 * messinaMask) * hMult * (0.85 + 0.15 * tidalMult) * envMask
	local a1 = baseAmp * 0.64
	local a2 = baseAmp * 0.24
	local a3 = baseAmp * 0.12

	local ph1 = (pos.X * WAVE1_DIR_X + pos.Z * WAVE1_DIR_Z) * WAVE1_K - t * WAVE1_OMEGA * sMult
	local ph2 = (pos.X * WAVE2_DIR_X + pos.Z * WAVE2_DIR_Z) * WAVE2_K - t * WAVE2_OMEGA * sMult
	local ph3 = (pos.X * WAVE3_DIR_X + pos.Z * WAVE3_DIR_Z) * WAVE3_K - t * WAVE3_OMEGA * sMult

	local s1, c1 = math.sin(ph1), math.cos(ph1)
	local s2, c2 = math.sin(ph2), math.cos(ph2)
	local s3, c3 = math.sin(ph3), math.cos(ph3)

	local height = a1 * s1 + a2 * s2 + a3 * s3
	local slopeX = a1 * WAVE1_K * WAVE1_DIR_X * c1 + a2 * WAVE2_K * WAVE2_DIR_X * c2 + a3 * WAVE3_K * WAVE3_DIR_X * c3
	local slopeZ = a1 * WAVE1_K * WAVE1_DIR_Z * c1 + a2 * WAVE2_K * WAVE2_DIR_Z * c2 + a3 * WAVE3_K * WAVE3_DIR_Z * c3
	local crest01 = math.clamp((s1 * 0.64 + s2 * 0.24 + s3 * 0.12 + 1) * 0.5, 0, 1)

	-- 5. Directional Ocean Swell & Messina Strait Tidal Drift Velocity (stronger on crests & in Rain/Storm!)
	local baseDrift = (3.8 * openSeaMask + 8.6 * messinaMask) * dMult * tidalMult * pierCalmMask
	local crestPush = 0.78 + 0.44 * crest01
	local driftDirX = WAVE1_DIR_X * 0.86 + WAVE2_DIR_X * 0.14
	local driftDirZ = WAVE1_DIR_Z * 0.86 + WAVE2_DIR_Z * 0.14
	local driftMag = math.sqrt(driftDirX * driftDirX + driftDirZ * driftDirZ)
	local driftVel = Vector3.new(driftDirX / driftMag, 0, driftDirZ / driftMag) * (baseDrift * crestPush)

	return {
		height = height,
		slopeX = slopeX,
		slopeZ = slopeZ,
		driftVel = driftVel,
		crest01 = crest01,
		openSeaMask = openSeaMask,
		messinaMask = messinaMask,
		pierCalmMask = pierCalmMask,
		weatherHeightMult = hMult,
	}
end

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
	local inVortexEye = false
	local eyeDistRatio = 0
	local nearestVortexPos: Vector3? = nil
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

			if dist < v.eyeRadius then
				inVortexEye = true
				local ratio = math.clamp(1.0 - dist / v.eyeRadius, 0, 1)
				if ratio >= eyeDistRatio then
					eyeDistRatio = ratio
					nearestVortexPos = Vector3.new(v.x, 0.85, v.z)
				end
				if effectiveRes < v.minSafeResistance then
					insideEye = true
					dominant = v
				end
			end
		end
	end

	-- 2. Continuous 360° Outer Maelstrom Ring Band + Wide Approaching Messina Outer Swell
	local mCfg = ZonesConfig.MessinaStraits
	local mc = mCfg.Center
	local rdx = pos.X - mc.X
	local rdz = pos.Z - mc.Z
	local rDist = math.sqrt(rdx * rdx + rdz * rdz)
	local rInner = mCfg.RingInnerRadius or 2050
	local rCenter = mCfg.RingCenterRadius or 2620
	local rOuter = mCfg.RingOuterRadius or 3320
	local rSafe = mCfg.RingSafeRadius or 3750
	local halfBand = math.max(1, (rOuter - rInner) * 0.5)

	if rDist >= rInner and rDist <= rOuter then
		local bandFalloff = math.clamp(1.0 - (math.abs(rDist - rCenter) / halfBand), 0.12, 1)
		maxIntensity = math.max(maxIntensity, bandFalloff * 0.90)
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
		totalVel += (tangent * 62 + dirIn * 38) * ringEff
		totalYaw += sign * 1.85 * ringEff

		if bandFalloff > 0.45 and effectiveRes < (mCfg.RingMinSafeResistance or 0.62) then
			dominant = dominant or nearestV
			insideEye = true
		end
	elseif rDist > rOuter and rDist <= rSafe then
		-- Wide Approaching Messina Current Band: smoothly ramps sweeping cross-current as boats approach the strait!
		local approachT = 1.0 - math.clamp((rDist - rOuter) / math.max(1, rSafe - rOuter), 0, 1)
		local approachFalloff = approachT * 0.72
		maxIntensity = math.max(maxIntensity, approachFalloff * 0.85)
		local dirOut = if rDist > 0.01 then Vector3.new(rdx / rDist, 0, rdz / rDist) else Vector3.new(-0.707, 0, 0.707)
		local dirIn = -dirOut
		local tangent = Vector3.new(-dirOut.Z, 0, dirOut.X)
		local appEff = approachFalloff * resistanceFactor * envMult
		totalVel += (tangent * 52 + dirIn * 28) * appEff
		totalYaw += 1.25 * appEff
	end

	-- 3. Global Open-Ocean Wave Swells & Messina Strait Directional Tidal Drift Current
	local wave = WhirlpoolMath.sampleOceanWave(pos, timeSec)
	if wave.driftVel.Magnitude > 0.05 then
		totalVel += wave.driftVel * resistanceFactor
		-- Gentle broadside swell yaw tug in Messina & Stormy seas so hulls feel alive on the waves
		local waveYawAmp = (0.06 * wave.openSeaMask + 0.14 * wave.messinaMask) * wave.weatherHeightMult * wave.pierCalmMask
		totalYaw += math.clamp(wave.slopeX * 1.8 - wave.slopeZ * 1.4, -1, 1) * waveYawAmp * resistanceFactor
		local waveIntensity = math.clamp((wave.openSeaMask * 0.16 + wave.messinaMask * 0.34) * wave.weatherHeightMult * wave.pierCalmMask, 0, 0.72)
		if waveIntensity > maxIntensity then
			maxIntensity = waveIntensity
		end
	end

	return {
		velocity = totalVel,
		yawTorque = totalYaw,
		intensity = math.clamp(maxIntensity, 0, 1),
		surgePhase = surgePhase,
		insideEye = insideEye,
		inVortexEye = inVortexEye,
		eyeDistRatio = eyeDistRatio,
		nearestVortexPos = nearestVortexPos,
		dominantVortex = dominant,
		waveHeight = wave.height,
		waveSlopeX = wave.slopeX,
		waveSlopeZ = wave.slopeZ,
		openSeaMask = wave.openSeaMask,
		messinaMask = wave.messinaMask,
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

export type WindCurrentSample = {
	windHeadingDeg: number,
	windCardinal: string,
	windKnots: number,
	windTier: "Calm" | "Breeze" | "Fresh" | "Gale",
	currentHeadingDeg: number,
	currentCardinal: string,
	currentKnots: number,
	currentIntensity: number,
	tidalSurge: "Lull" | "Rising" | "Surge",
	inMaelstrom: boolean,
	hasCurrent: boolean,
}

local CARDINALS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
local function headingToCardinal(deg: number): string
	local idx = (math.floor(((deg % 360) + 22.5) / 45) % 8) + 1
	return CARDINALS[idx]
end

function WhirlpoolMath.sampleWindAndCurrent(pos: Vector3, boatId: string?, isBoosting: boolean, timeSec: number?): WindCurrentSample
	local windDeg = tonumber(workspace:GetAttribute("WindHeadingDeg")) or 55
	local windKts = math.max(0, math.floor((tonumber(workspace:GetAttribute("WindKnots")) or 6) + 0.5))
	local windTier: "Calm" | "Breeze" | "Fresh" | "Gale" = if windKts >= 25 then "Gale"
		elseif windKts >= 15 then "Fresh"
		elseif windKts >= 9 then "Breeze"
		else "Calm"

	local cf = WhirlpoolMath.computeCurrentForce(pos, boatId, isBoosting, timeSec)
	local horiz = Vector3.new(cf.velocity.X, 0, cf.velocity.Z)
	local spd = horiz.Magnitude
	local curDeg = if spd > 0.1 then (math.deg(math.atan2(horiz.X, -horiz.Z)) % 360) else 227
	local curKts = math.floor(spd + 0.5)
	local surge: "Lull" | "Rising" | "Surge" = if cf.surgePhase >= 0.68 then "Surge"
		elseif cf.surgePhase >= 0.34 then "Rising"
		else "Lull"
	local hasCurrent = (cf.openSeaMask > 0.05) or (cf.messinaMask > 0.05) or (cf.intensity > 0.02) or (spd >= 1.0)

	return {
		windHeadingDeg = windDeg % 360,
		windCardinal = headingToCardinal(windDeg),
		windKnots = windKts,
		windTier = windTier,
		currentHeadingDeg = curDeg,
		currentCardinal = headingToCardinal(curDeg),
		currentKnots = curKts,
		currentIntensity = cf.intensity,
		tidalSurge = surge,
		inMaelstrom = cf.insideEye or (cf.intensity >= 0.35),
		hasCurrent = hasCurrent,
	}
end

return WhirlpoolMath
