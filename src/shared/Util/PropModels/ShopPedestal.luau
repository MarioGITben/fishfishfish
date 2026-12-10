--!strict

-- Modular 3D Prop: ShopPedestal (MagicaVoxel Edition)
-- Reusable stepped circular turntable pedestals for Harbor Shop & 360° Showroom:
--   • "Stone": Multi-tier charcoal/slate voxel plinth with subtle cyan & brass rim accents
--   • "Water": Stepped dark-slate stone basin with shallow translucent turquoise voxel water & foam ripples
-- Zero Studs surfaces, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false.

local MagicaVoxelKit = require(script.Parent.Parent:WaitForChild("MagicaVoxelKit"))

export type PedestalStyle = "Stone" | "Water"

local ShopPedestal = {}

local templateCache: { [string]: Model } = {}

local PALETTE: MagicaVoxelKit.VoxelPalette = {
	baseDark = { color = Color3.fromRGB(28, 34, 46), material = Enum.Material.SmoothPlastic, castShadow = false },
	stoneMid = { color = Color3.fromRGB(48, 56, 72), material = Enum.Material.SmoothPlastic, castShadow = false },
	stoneTop = { color = Color3.fromRGB(64, 74, 94), material = Enum.Material.SmoothPlastic, castShadow = false },
	brassRim = { color = Color3.fromRGB(214, 166, 56), material = Enum.Material.Metal, castShadow = false },
	cyanRim = { color = Color3.fromRGB(56, 208, 232), material = Enum.Material.Neon, castShadow = false },
	waterDeep = { color = Color3.fromRGB(28, 152, 198), material = Enum.Material.SmoothPlastic, transparency = 0.16, castShadow = false },
	waterFoam = { color = Color3.fromRGB(162, 240, 255), material = Enum.Material.Neon, transparency = 0.08, castShadow = false },
}

local function buildTemplate(style: PedestalStyle): Model
	local cached = templateCache[style]
	if cached then
		return cached
	end

	local voxelSize = 0.24
	local g = MagicaVoxelKit.createGrid(voxelSize)

	-- Stepped octagonal-voxel disc base
	g:fillCylinder(0, 0, -2, -2, 8, "baseDark")
	g:fillCylinder(0, 0, -1, -1, 7, "stoneMid")

	if style == "Water" then
		-- Outer stone basin wall + translucent turquoise water pool + foam accents
		g:fillCylinder(0, 0, 0, 0, 7, "stoneMid", 6)
		g:fillCylinder(0, 0, 0, 0, 6, "waterDeep")
		-- Cardinal & diagonal foam ripple voxels
		for _, pt in ipairs({
			{ -4, 1 }, { -3, 3 }, { 2, -4 }, { 4, -2 },
			{ -2, -3 }, { 3, 2 }, { 0, 4 }, { -4, -1 },
		}) do
			g:set(pt[1], 0, pt[2], "waterFoam")
		end
		-- Brass corner rivets on outer stone ring
		for _, pt in ipairs({ { 0, -7 }, { 0, 7 }, { -7, 0 }, { 7, 0 } }) do
			g:set(pt[1], -1, pt[2], "brassRim")
		end
	else
		-- Stone turntable top deck + subtle cyan ring accent + brass cardinal rivets
		g:fillCylinder(0, 0, 0, 0, 6, "stoneTop")
		for _, pt in ipairs({
			{ -6, 0 }, { 6, 0 }, { 0, -6 }, { 0, 6 },
			{ -4, -4 }, { 4, -4 }, { -4, 4 }, { 4, 4 },
		}) do
			g:set(pt[1], -1, pt[2], "cyanRim")
		end
		for _, pt in ipairs({ { -7, 0 }, { 7, 0 }, { 0, -7 }, { 0, 7 } }) do
			g:set(pt[1], -2, pt[2], "brassRim")
		end
	end

	local model = MagicaVoxelKit.compile(g, PALETTE, {
		name = "ShopPedestal_" .. style,
		originCF = CFrame.new(0, 0, 0),
		defaultCanCollide = false,
		defaultCanQuery = false,
	})
	templateCache[style] = model
	return model
end

function ShopPedestal.build(style: PedestalStyle, targetRadius: number?): Model
	local clone = buildTemplate(style):Clone()
	local baseRadius = 1.92 -- 8 voxels * 0.24
	if targetRadius and targetRadius > 0.1 then
		local scaleFactor = math.clamp(targetRadius / baseRadius, 0.55, 8.0)
		if math.abs(scaleFactor - 1) > 0.02 then
			clone:ScaleTo(scaleFactor)
		end
	end
	return clone
end

function ShopPedestal.mountOnPedestal(itemModel: Model, style: PedestalStyle): Model
	local container = Instance.new("Model")
	container.Name = itemModel.Name .. "_OnPedestal"

	local itemCF, itemSize = itemModel:GetBoundingBox()
	local horizExtent = math.max(itemSize.X, itemSize.Z)
	local desiredRadius = math.max(1.55, horizExtent * 0.64)
	if style == "Water" then
		desiredRadius = math.max(2.2, horizExtent * 0.68)
	end

	local pedestal = ShopPedestal.build(style, desiredRadius)
	local pedCF, pedSize = pedestal:GetBoundingBox()
	local pedTopY = pedCF.Position.Y + pedSize.Y * 0.5

	-- Seat item cleanly above pedestal top deck (with 0.08 stud clearance for Stone, or nestled slightly at waterline for Water)
	local itemBottomY = itemCF.Position.Y - itemSize.Y * 0.5
	local clearance = if style == "Water" then -math.min(0.14, itemSize.Y * 0.08) else 0.08
	local targetYOffset = (pedTopY + clearance) - itemBottomY
	local targetXOffset = -itemCF.Position.X
	local targetZOffset = -itemCF.Position.Z

	itemModel:PivotTo(itemModel:GetPivot() + Vector3.new(targetXOffset, targetYOffset, targetZOffset))

	pedestal.Parent = container
	itemModel.Parent = container
	container.PrimaryPart = pedestal.PrimaryPart or itemModel.PrimaryPart
	return container
end

return ShopPedestal
