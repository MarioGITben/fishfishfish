--!strict

-- Modular Island Spec: Isla de Muerta (Sealed for Future Update!)
-- To unlock Isla de Muerta in a future update, simply flip `locked.enabled = false` below!

return {
	id = "IslaDeMuerta",
	displayName = "Isla de Muerta",
	shortLabel = "Isla de Muerta",
	workspaceName = "Isla de Muerta",
	barrierModelName = "IslaDeMuertaBarrier",
	order = 8,
	isFishableZone = false,
	price = 0,
	theme = "Cursed skull massif & shipwreck shoals — sealed behind an ancient sea barrier for a future update.",
	color = Color3.fromRGB(64, 228, 198),
	waterColor = Color3.fromRGB(16, 48, 62),
	spawnPosition = Vector3.new(-7100, 6, 8501),

	-- World-space Deep Ocean exclusion footprint (prevents Deep-Sea Hotspots from ever spawning near Isla de Muerta)
	bounds = {
		centerX = -8631,
		centerZ = 8501,
		halfX = 1480,
		halfZ = 1480,
	},

	landBox = {
		name = "IslaDeMuerta",
		minX = -10093,
		maxX = -7169,
		minZ = 7034,
		maxZ = 9969,
	},

	-- 1-Line Future Unlock Toggle + Server-Authoritative Sea Barrier AABB!
	locked = {
		enabled = true,
		minX = -10093,
		maxX = -7169,
		minZ = 7034,
		maxZ = 9969,
		pushOutBuffer = 85,
		warningBuffer = 340,
		message = "☠️ Isla de Muerta is sealed by an ancient curse — coming in a future update!",
		warningMessage = "☠️ Cursed Waters Ahead! Isla de Muerta is sealed until a future update.",
	},
}
