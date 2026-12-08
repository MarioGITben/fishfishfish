--!strict

-- Reusable Unified MagicaVoxel Model Engine
-- • 3D integer voxel canvas with X-mirroring, ellipsoids, lines, fin blades, radial spikes & eyes
-- • Exact 3D greedy cuboid brick merger (compresses ~1,200+ voxels into ~60-180 crisp matte Parts)
-- • Clean MagicaVoxel matte SmoothPlastic voxels, Neon emissives, and crisp dark 3D Highlight outlines
-- • Semantic palette mutation remapper (Golden, Shiny, Giant, Rainbow, Glitched)
-- • Articulated TailSegment + TailPivot for smooth swimming tail wag without drift

export type RoleStyle = {
	color: Color3,
	material: Enum.Material?,
	studs: boolean?,
	transparency: number?,
	reflectance: number?,
}

export type PaletteMap = { [string]: RoleStyle }

export type ArticulatedPartSpec = {
	grid: VoxelGrid,
	pivotVoxel: Vector3,
}

export type CompileOptions = {
	name: string,
	scale: number?,
	includeHighlight: boolean?,
	outlineColor: Color3?,
	tailSplitZ: number?,
	tailPivotY: number?,
	tailAxis: ("Yaw" | "Pitch")?,
	jaw: ArticulatedPartSpec?,
	leftWing: ArticulatedPartSpec?,
	rightWing: ArticulatedPartSpec?,
	glowColor: Color3?,
	glowBrightness: number?,
	glowRange: number?,
	sparkleRate: number?,
	sparkleColorA: Color3?,
	sparkleColorB: Color3?,
	bubbleRate: number?,
	swimStyle: string?,
}

export type VoxelGrid = {
	voxelSize: number,
	cells: { [number]: string },
	minX: number,
	maxX: number,
	minY: number,
	maxY: number,
	minZ: number,
	maxZ: number,
	set: (self: VoxelGrid, x: number, y: number, z: number, role: string?) -> (),
	setMirrored: (self: VoxelGrid, x: number, y: number, z: number, role: string?) -> (),
	get: (self: VoxelGrid, x: number, y: number, z: number) -> string?,
	clear: (self: VoxelGrid, x: number, y: number, z: number) -> (),
	fillBox: (self: VoxelGrid, x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, role: string, mirrored: boolean?) -> (),
	fillEllipsoid: (
		self: VoxelGrid,
		cx: number,
		cy: number,
		cz: number,
		rx: number,
		ry: number,
		rz: number,
		role: string,
		predicate: ((number, number, number, number) -> string?)?
	) -> (),
	drawLine: (self: VoxelGrid, x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, role: string, mirrored: boolean?) -> (),
	drawFinBlade: (
		self: VoxelGrid,
		zStart: number,
		zEnd: number,
		baseYFn: (number) -> number,
		tipYFn: (number) -> number,
		xOffset: number,
		roleFn: (number, number, number, number) -> string?,
		mirrored: boolean?
	) -> (),
	drawConeSpike: (
		self: VoxelGrid,
		ox: number,
		oy: number,
		oz: number,
		dx: number,
		dy: number,
		dz: number,
		length: number,
		baseRadius: number,
		baseRole: string,
		tipRole: string,
		mirrored: boolean?
	) -> (),
	drawExpressiveEye: (
		self: VoxelGrid,
		cx: number,
		cy: number,
		cz: number,
		pupilRole: string,
		irisRole: string,
		sparkleRole: string?,
		large: boolean?,
		mirrored: boolean?
	) -> (),
}

local VoxelFishEngine = {}

local OFFSET = 256
local STRIDE_Y = 512
local STRIDE_Z = 512 * 512

local function packKey(x: number, y: number, z: number): number
	return (x + OFFSET) + (y + OFFSET) * STRIDE_Y + (z + OFFSET) * STRIDE_Z
end

local function roundInt(n: number): number
	return math.floor(n + 0.5)
end

function VoxelFishEngine.createGrid(voxelSize: number): VoxelGrid
	local grid: any = {
		voxelSize = voxelSize,
		cells = {},
		minX = 9999,
		maxX = -9999,
		minY = 9999,
		maxY = -9999,
		minZ = 9999,
		maxZ = -9999,
	}

	function grid:set(x: number, y: number, z: number, role: string?)
		local ix = roundInt(x)
		local iy = roundInt(y)
		local iz = roundInt(z)
		local k = packKey(ix, iy, iz)
		if role == nil then
			self.cells[k] = nil
			return
		end
		self.cells[k] = role
		if ix < self.minX then self.minX = ix end
		if ix > self.maxX then self.maxX = ix end
		if iy < self.minY then self.minY = iy end
		if iy > self.maxY then self.maxY = iy end
		if iz < self.minZ then self.minZ = iz end
		if iz > self.maxZ then self.maxZ = iz end
	end

	function grid:setMirrored(x: number, y: number, z: number, role: string?)
		local ix = roundInt(x)
		self:set(ix, y, z, role)
		if ix ~= 0 then
			self:set(-ix, y, z, role)
		end
	end

	function grid:get(x: number, y: number, z: number): string?
		return self.cells[packKey(roundInt(x), roundInt(y), roundInt(z))]
	end

	function grid:clear(x: number, y: number, z: number)
		self.cells[packKey(roundInt(x), roundInt(y), roundInt(z))] = nil
	end

	function grid:fillBox(x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, role: string, mirrored: boolean?)
		local ax, bx = math.min(roundInt(x1), roundInt(x2)), math.max(roundInt(x1), roundInt(x2))
		local ay, by = math.min(roundInt(y1), roundInt(y2)), math.max(roundInt(y1), roundInt(y2))
		local az, bz = math.min(roundInt(z1), roundInt(z2)), math.max(roundInt(z1), roundInt(z2))
		for ix = ax, bx do
			for iy = ay, by do
				for iz = az, bz do
					if mirrored then
						self:setMirrored(ix, iy, iz, role)
					else
						self:set(ix, iy, iz, role)
					end
				end
			end
		end
	end

	function grid:fillEllipsoid(
		cx: number,
		cy: number,
		cz: number,
		rx: number,
		ry: number,
		rz: number,
		role: string,
		predicate: ((number, number, number, number) -> string?)?
	)
		local x0, x1 = math.floor(cx - rx), math.ceil(cx + rx)
		local y0, y1 = math.floor(cy - ry), math.ceil(cy + ry)
		local z0, z1 = math.floor(cz - rz), math.ceil(cz + rz)
		local invRx = 1 / math.max(0.01, rx)
		local invRy = 1 / math.max(0.01, ry)
		local invRz = 1 / math.max(0.01, rz)

		for ix = x0, x1 do
			local dx = (ix - cx) * invRx
			local dx2 = dx * dx
			if dx2 > 1.02 then continue end
			for iy = y0, y1 do
				local dy = (iy - cy) * invRy
				local dxy2 = dx2 + dy * dy
				if dxy2 > 1.02 then continue end
				for iz = z0, z1 do
					local dz = (iz - cz) * invRz
					local dist2 = dxy2 + dz * dz
					if dist2 <= 1.0 then
						if predicate then
							local chosen = predicate(ix, iy, iz, dist2)
							if chosen ~= nil then
								self:set(ix, iy, iz, chosen)
							end
						else
							self:set(ix, iy, iz, role)
						end
					end
				end
			end
		end
	end

	function grid:drawLine(x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, role: string, mirrored: boolean?)
		local dx = x2 - x1
		local dy = y2 - y1
		local dz = z2 - z1
		local steps = math.max(1, math.ceil(math.max(math.abs(dx), math.abs(dy), math.abs(dz)) * 2))
		for i = 0, steps do
			local t = i / steps
			local px = x1 + dx * t
			local py = y1 + dy * t
			local pz = z1 + dz * t
			if mirrored then
				self:setMirrored(px, py, pz, role)
			else
				self:set(px, py, pz, role)
			end
		end
	end

	-- Swept vertical fin blade helper: baseYFn(u) -> root Y, tipYFn(u) -> outer Y along u in [0, 1]
	-- roleFn(u, v, y, z) receives u in [0,1] (front->back) and v in [0,1] (root->tip)
	function grid:drawFinBlade(
		zStart: number,
		zEnd: number,
		baseYFn: (number) -> number,
		tipYFn: (number) -> number,
		xOffset: number,
		roleFn: (number, number, number, number) -> string?,
		mirrored: boolean?
	)
		local span = math.max(1, math.abs(zEnd - zStart))
		local stepDir = if zEnd >= zStart then 1 else -1
		for i = 0, span do
			local z = zStart + i * stepDir
			local u = i / span
			local yBase = roundInt(baseYFn(u))
			local yTip = roundInt(tipYFn(u))
			local yDir = if yTip >= yBase then 1 else -1
			local yLen = math.abs(yTip - yBase)
			for j = 0, yLen do
				local y = yBase + j * yDir
				local v = if yLen == 0 then 1 else (j / yLen)
				local role = roleFn(u, v, y, z)
				if role ~= nil then
					if mirrored then
						self:setMirrored(xOffset, y, z, role)
					else
						self:set(xOffset, y, z, role)
					end
				end
			end
		end
	end

	-- 3D stepped conical voxel spike pointing along direction (dx, dy, dz) from (ox, oy, oz)
	function grid:drawConeSpike(
		ox: number,
		oy: number,
		oz: number,
		dx: number,
		dy: number,
		dz: number,
		length: number,
		baseRadius: number,
		baseRole: string,
		tipRole: string,
		mirrored: boolean?
	)
		local mag = math.sqrt(dx * dx + dy * dy + dz * dz)
		if mag < 0.001 then
			return
		end
		local ux, uy, uz = dx / mag, dy / mag, dz / mag
		local steps = math.max(2, math.ceil(length * 2.5))
		for i = 0, steps do
			local t = i / steps
			local cx = ox + ux * (length * t)
			local cy = oy + uy * (length * t)
			local cz = oz + uz * (length * t)
			local rad = baseRadius * (1 - t)
			local role = if t >= 0.42 then tipRole else baseRole
			if rad < 0.55 then
				if mirrored then
					self:setMirrored(cx, cy, cz, role)
				else
					self:set(cx, cy, cz, role)
				end
			else
				local ir = math.ceil(rad)
				for rx = -ir, ir do
					for ry = -ir, ir do
						for rz = -ir, ir do
							if rx * rx + ry * ry + rz * rz <= rad * rad + 0.15 then
								if mirrored then
									self:setMirrored(cx + rx, cy + ry, cz + rz, role)
								else
									self:set(cx + rx, cy + ry, cz + rz, role)
								end
							end
						end
					end
				end
			end
		end
	end

	-- Expressive MagicaVoxel eye cluster on +/-X cheek (facing outward along +X, mirrored to -X)
	function grid:drawExpressiveEye(
		cx: number,
		cy: number,
		cz: number,
		pupilRole: string,
		irisRole: string,
		sparkleRole: string?,
		large: boolean?,
		mirrored: boolean?
	)
		local place = function(px: number, py: number, pz: number, r: string)
			if mirrored ~= false then
				self:setMirrored(px, py, pz, r)
			else
				self:set(px, py, pz, r)
			end
		end

		if large then
			-- 3x3 expressive iris + bold 2x2 center pupil + crisp upper-front catchlight
			for dy = -1, 1 do
				for dz = -1, 1 do
					if math.abs(dy) + math.abs(dz) <= 2 then
						place(cx, cy + dy, cz + dz, irisRole)
					end
				end
			end
			place(cx + 1, cy, cz, pupilRole)
			place(cx + 1, cy + 1, cz, pupilRole)
			place(cx + 1, cy, cz - 1, pupilRole)
			place(cx + 1, cy - 1, cz, irisRole)
			place(cx + 1, cy, cz + 1, irisRole)
			if sparkleRole then
				place(cx + 1, cy + 1, cz - 1, sparkleRole)
			end
		else
			-- Crisp 2x2 expressive eye: iris ring + dark pupil + optional upper catchlight
			place(cx, cy, cz, pupilRole)
			place(cx, cy - 1, cz, irisRole)
			place(cx, cy, cz + 1, irisRole)
			place(cx, cy + 1, cz, irisRole)
			if sparkleRole then
				place(cx, cy + 1, cz - 1, sparkleRole)
			else
				place(cx, cy, cz - 1, irisRole)
			end
		end
	end

	return grid :: VoxelGrid
end

-- Transforms semantic color roles cleanly per mutation while keeping sculptural contrast intact!
function VoxelFishEngine.applyMutationPalette(basePalette: PaletteMap, mutationId: string?): PaletteMap
	if not mutationId then
		return basePalette
	end

	local out: PaletteMap = {}
	for role, style in pairs(basePalette) do
		local c = style.color
		local h, s, v = c:ToHSV()
		local mat = style.material
		local studs = style.studs
		local tr = style.transparency
		local refl = style.reflectance

		local isGlow = (mat == Enum.Material.Neon)
		local isDark = (v < 0.28)
		local isTeeth = (role == "teethWhite" or role == "mouthDark" or role == "mouthCrimson" or role == "mouthCoral" or role == "mortarDark")

		if mutationId == "Golden" then
			if isTeeth then
				out[role] = { color = c, material = Enum.Material.SmoothPlastic, studs = false, transparency = tr, reflectance = refl }
			elseif isGlow then
				out[role] = { color = Color3.fromRGB(255, 248, 178), material = Enum.Material.Neon, studs = false, transparency = tr }
			elseif isDark then
				out[role] = { color = Color3.fromRGB(112, 74, 16), material = Enum.Material.SmoothPlastic, studs = false, transparency = tr }
			else
				local goldV = math.clamp(0.58 + v * 0.42, 0.55, 1.0)
				out[role] = {
					color = Color3.fromHSV(0.125, math.clamp(0.75 + (1 - v) * 0.2, 0.6, 0.96), goldV),
					material = Enum.Material.Metal,
					studs = false,
					reflectance = 0.22,
					transparency = tr,
				}
			end
		elseif mutationId == "Shiny" then
			if isTeeth then
				out[role] = { color = c, material = Enum.Material.SmoothPlastic, studs = false, transparency = tr }
			elseif isGlow then
				out[role] = { color = Color3.fromRGB(220, 252, 255), material = Enum.Material.Neon, studs = false, transparency = tr }
			elseif isDark then
				out[role] = { color = Color3.fromHSV(h, math.clamp(s * 0.9, 0.2, 1), math.clamp(v + 0.14, 0, 1)), material = Enum.Material.SmoothPlastic, studs = false, transparency = tr }
			else
				local promoteGlow = (role == "armorGold" or role == "armorGoldBright" or role == "goldAccent" or role == "goldTrim" or role == "ceruleanLight" or role == "iceWhite" or role == "sunnyYellow")
				out[role] = {
					color = Color3.fromHSV(h, math.clamp(s * 0.72, 0.15, 0.95), math.clamp(v + 0.22, 0.45, 1)),
					material = if promoteGlow then Enum.Material.Neon else Enum.Material.SmoothPlastic,
					studs = false,
					reflectance = if promoteGlow then 0 else 0.16,
					transparency = tr,
				}
			end
		elseif mutationId == "Rainbow" then
			if isTeeth then
				out[role] = { color = c, material = Enum.Material.SmoothPlastic, studs = false, transparency = tr }
			elseif isGlow then
				out[role] = { color = Color3.fromRGB(110, 252, 255), material = Enum.Material.Neon, studs = false, transparency = tr }
			elseif isDark then
				out[role] = { color = Color3.fromRGB(48, 18, 86), material = Enum.Material.SmoothPlastic, studs = false, transparency = tr }
			else
				local shiftedH = (h + 0.42) % 1.0
				if role == "armorGold" or role == "armorGoldBright" or role == "goldAccent" or role == "goldTrim" then
					shiftedH = 0.14 -- vibrant prismatic gold
				elseif role == "ceruleanLight" or role == "iceWhite" or role == "cloudWhite" then
					shiftedH = 0.50 -- electric cyan
				elseif role == "oceanBlue" or role == "sharkGray" or role == "azureBlue" then
					shiftedH = 0.85 -- vivid magenta-pink
				elseif role == "deepBlue" or role == "deepNavy" then
					shiftedH = 0.72 -- royal violet
				end
				out[role] = {
					color = Color3.fromHSV(shiftedH, 0.85, math.clamp(v + 0.18, 0.55, 1)),
					material = if role == "armorGoldBright" then Enum.Material.Neon else Enum.Material.SmoothPlastic,
					studs = false,
					transparency = tr,
				}
			end
		elseif mutationId == "Glitched" then
			if isTeeth then
				out[role] = { color = Color3.fromRGB(255, 64, 210), material = Enum.Material.Neon, studs = false, transparency = tr }
			elseif isGlow then
				out[role] = { color = Color3.fromRGB(0, 255, 224), material = Enum.Material.Neon, studs = false, transparency = tr }
			elseif isDark then
				out[role] = { color = Color3.fromRGB(10, 12, 22), material = Enum.Material.SmoothPlastic, studs = false, transparency = tr }
			else
				local isAlt = (role == "armorGold" or role == "armorGoldBright" or role == "goldAccent" or role == "goldTrim" or role == "ceruleanLight" or role == "iceWhite" or role == "stripeWhite")
				out[role] = {
					color = if isAlt then Color3.fromRGB(255, 42, 180) else Color3.fromRGB(0, 228, 206),
					material = if isAlt then Enum.Material.Neon else Enum.Material.SmoothPlastic,
					studs = false,
					transparency = tr,
				}
			end
		else
			-- Giant or unknown mutation preserves exact base colors (forced clean MagicaVoxel SmoothPlastic unless Neon/Metal)
			local cleanMat = if mat == Enum.Material.Neon or mat == Enum.Material.Metal then mat else Enum.Material.SmoothPlastic
			out[role] = { color = c, material = cleanMat, studs = false, transparency = tr, reflectance = refl }
		end
	end
	return out
end

local function makeBrickPart(name: string, size: Vector3, pos: Vector3, style: RoleStyle): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = CFrame.new(pos)
	p.Color = style.color

	-- Unified MagicaVoxel look: always SmoothPlastic matte voxels (except Neon emissives & Metal mutations)
	local mat = style.material or Enum.Material.SmoothPlastic
	if mat == Enum.Material.Plastic then
		mat = Enum.Material.SmoothPlastic
	end
	p.Material = mat
	p.Transparency = style.transparency or 0
	p.Reflectance = style.reflectance or 0

	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.FrontSurface = Enum.SurfaceType.Smooth
	p.BackSurface = Enum.SurfaceType.Smooth
	p.LeftSurface = Enum.SurfaceType.Smooth
	p.RightSurface = Enum.SurfaceType.Smooth

	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = (mat ~= Enum.Material.Neon) and (math.max(size.X, size.Y, size.Z) > 1.2)
	return p
end

local function greedyMergeRegion(
	grid: VoxelGrid,
	palette: PaletteMap,
	zMin: number,
	zMax: number,
	scale: number,
	parent: Instance,
	prefix: string
): number
	if zMin > zMax or grid.minX > grid.maxX then
		return 0
	end

	local cells = grid.cells
	local visited: { [number]: boolean } = {}
	local step = grid.voxelSize * scale
	local count = 0

	for iy = grid.minY, grid.maxY do
		for iz = zMin, zMax do
			for ix = grid.minX, grid.maxX do
				local k = packKey(ix, iy, iz)
				local role = cells[k]
				if role == nil or visited[k] then
					continue
				end

				-- 1. Expand along +X
				local w = 1
				while ix + w <= grid.maxX do
					local nk = packKey(ix + w, iy, iz)
					if cells[nk] == role and not visited[nk] then
						w += 1
					else
						break
					end
				end

				-- 2. Expand along +Z
				local d = 1
				while iz + d <= zMax do
					local okZ = true
					for ox = 0, w - 1 do
						local nk = packKey(ix + ox, iy, iz + d)
						if cells[nk] ~= role or visited[nk] then
							okZ = false
							break
						end
					end
					if okZ then
						d += 1
					else
						break
					end
				end

				-- 3. Expand along +Y
				local h = 1
				while iy + h <= grid.maxY do
					local okY = true
					for oz = 0, d - 1 do
						for ox = 0, w - 1 do
							local nk = packKey(ix + ox, iy + h, iz + oz)
							if cells[nk] ~= role or visited[nk] then
								okY = false
								break
							end
						end
						if not okY then
							break
						end
					end
					if okY then
						h += 1
					else
						break
					end
				end

				-- Mark cuboid visited
				for oy = 0, h - 1 do
					for oz = 0, d - 1 do
						for ox = 0, w - 1 do
							visited[packKey(ix + ox, iy + oy, iz + oz)] = true
						end
					end
				end

				local style = palette[role]
				if style then
					count += 1
					local size = Vector3.new(w * step, h * step, d * step)
					local center = Vector3.new(
						(ix + (w - 1) * 0.5) * step,
						(iy + (h - 1) * 0.5) * step,
						(iz + (d - 1) * 0.5) * step
					)
					local part = makeBrickPart(prefix .. "_" .. role .. "_" .. tostring(count), size, center, style)
					part.Parent = parent
				end
			end
		end
	end

	return count
end

function VoxelFishEngine.compile(grid: VoxelGrid, palette: PaletteMap, options: CompileOptions): Model
	local scale = options.scale or 1.0
	local step = grid.voxelSize * scale

	local model = Instance.new("Model")
	model.Name = options.name

	-- Centered PrimaryPart at (0, 0, 0) so PivotTo & scaling match every game system seamlessly
	local core = Instance.new("Part")
	core.Name = "BodyCore"
	core.Size = Vector3.new(0.4 * scale, 0.4 * scale, 0.4 * scale)
	core.CFrame = CFrame.new(0, 0, 0)
	core.Material = Enum.Material.SmoothPlastic
	core.TopSurface = Enum.SurfaceType.Smooth
	core.BottomSurface = Enum.SurfaceType.Smooth
	core.Transparency = 1
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.Parent = model
	model.PrimaryPart = core

	local tailAxis = options.tailAxis or "Yaw"
	model:SetAttribute("TailAxis", tailAxis)

	local function buildSubSegment(pivotName: string, folderName: string, prefix: string, spec: ArticulatedPartSpec)
		local p = Instance.new("Part")
		p.Name = pivotName
		p.Size = Vector3.new(0.2 * scale, 0.2 * scale, 0.2 * scale)
		p.CFrame = CFrame.new(spec.pivotVoxel * step)
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = model

		local folder = Instance.new("Folder")
		folder.Name = folderName
		folder.Parent = model
		greedyMergeRegion(spec.grid, palette, spec.grid.minZ, spec.grid.maxZ, scale, folder, prefix)
	end

	if options.tailSplitZ ~= nil and options.tailSplitZ <= grid.maxZ then
		local splitZ = roundInt(options.tailSplitZ)
		greedyMergeRegion(grid, palette, grid.minZ, splitZ - 1, scale, model, "B")

		local pivotY = (options.tailPivotY or 0) * step
		local pivotZ = (splitZ - 0.5) * step
		local tailPivot = Instance.new("Part")
		tailPivot.Name = "TailPivot"
		tailPivot.Size = Vector3.new(0.2 * scale, 0.2 * scale, 0.2 * scale)
		tailPivot.CFrame = CFrame.new(0, pivotY, pivotZ)
		tailPivot.Material = Enum.Material.SmoothPlastic
		tailPivot.TopSurface = Enum.SurfaceType.Smooth
		tailPivot.BottomSurface = Enum.SurfaceType.Smooth
		tailPivot.Transparency = 1
		tailPivot.Anchored = true
		tailPivot.CanCollide = false
		tailPivot.CanQuery = false
		tailPivot.CanTouch = false
		tailPivot.CastShadow = false
		tailPivot:SetAttribute("TailAxis", tailAxis)
		tailPivot.Parent = model

		local tailFolder = Instance.new("Folder")
		tailFolder.Name = "TailSegment"
		tailFolder.Parent = model
		greedyMergeRegion(grid, palette, splitZ, grid.maxZ, scale, tailFolder, "T")
	else
		greedyMergeRegion(grid, palette, grid.minZ, grid.maxZ, scale, model, "B")
	end

	-- Optional Mythic Multi-Part Articulated Segments (Mouth/Jaw + Left & Right Pectoral Wings!)
	if options.jaw then
		buildSubSegment("JawPivot", "JawSegment", "J", options.jaw)
	end
	if options.leftWing then
		buildSubSegment("LeftWingPivot", "LeftWingSegment", "WL", options.leftWing)
	end
	if options.rightWing then
		buildSubSegment("RightWingPivot", "RightWingSegment", "WR", options.rightWing)
	end

	-- Clean matte MagicaVoxel finish (no black Highlight outlines; preserves crisp voxel color & saves GPU Highlight slots!)
	if options.glowColor then
		local light = Instance.new("PointLight")
		light.Color = options.glowColor
		light.Brightness = options.glowBrightness or 2.4
		light.Range = (options.glowRange or 11) * scale
		light.Parent = core
	end

	if options.sparkleRate and options.sparkleRate > 0 then
		local colA = options.sparkleColorA or options.glowColor or Color3.fromRGB(68, 232, 255)
		local colB = options.sparkleColorB or Color3.fromRGB(255, 240, 150)
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "RaritySparkles"
		sparkles.Color = ColorSequence.new(colA, colB)
		sparkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.34 * scale),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkles.Lifetime = NumberRange.new(0.5, 1.0)
		sparkles.Rate = options.sparkleRate
		sparkles.Speed = NumberRange.new(1.2, 3.6)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.LightEmission = 0.85
		sparkles.Parent = core
	end

	if options.bubbleRate and options.bubbleRate > 0 then
		local bubbles = Instance.new("ParticleEmitter")
		bubbles.Name = "PufferBubbles"
		bubbles.Color = ColorSequence.new(Color3.fromRGB(168, 240, 255), Color3.fromRGB(240, 252, 255))
		bubbles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14 * scale),
			NumberSequenceKeypoint.new(0.7, 0.22 * scale),
			NumberSequenceKeypoint.new(1, 0),
		})
		bubbles.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.8, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		bubbles.Lifetime = NumberRange.new(0.75, 1.35)
		bubbles.Rate = options.bubbleRate
		bubbles.Speed = NumberRange.new(0.6, 1.4)
		bubbles.EmissionDirection = Enum.NormalId.Top
		bubbles.SpreadAngle = Vector2.new(42, 42)
		bubbles.LightEmission = 0.35
		bubbles.Parent = core
	end

	if options.swimStyle then
		model:SetAttribute("SwimStyle", options.swimStyle)
	end

	return model
end

-- Drift-free articulated multi-part animator (Tail Pitch/Yaw + Mythic Jaw/Mouth + Left/Right Wings!)
-- Call AFTER model:PivotTo(...) each frame. Caches each sub-segment's offset from its pivot on first call.
export type ArticulatedPartCache = {
	pivot: BasePart,
	parts: { { part: BasePart, relCF: CFrame } },
}

export type TailWagState = {
	pivot: BasePart,
	parts: { { part: BasePart, relCF: CFrame } },
	tailAxis: string,
	jaw: ArticulatedPartCache?,
	leftWing: ArticulatedPartCache?,
	rightWing: ArticulatedPartCache?,
}

local function captureSubPart(model: Model, pivotName: string, segName: string): ArticulatedPartCache?
	local piv = model:FindFirstChild(pivotName)
	local seg = model:FindFirstChild(segName)
	if not piv or not piv:IsA("BasePart") or not seg then
		return nil
	end
	local list: { { part: BasePart, relCF: CFrame } } = {}
	local invPivot = piv.CFrame:Inverse()
	for _, desc in ipairs(seg:GetDescendants()) do
		if desc:IsA("BasePart") then
			table.insert(list, {
				part = desc,
				relCF = invPivot * desc.CFrame,
			})
		end
	end
	if #list == 0 then
		return nil
	end
	return {
		pivot = piv,
		parts = list,
	}
end

local function applySubPartAngles(cache: ArticulatedPartCache?, rotCF: CFrame)
	if not cache or not cache.pivot.Parent then
		return
	end
	local swung = cache.pivot.CFrame * rotCF
	for _, entry in ipairs(cache.parts) do
		if entry.part.Parent then
			entry.part.CFrame = swung * entry.relCF
		end
	end
end

function VoxelFishEngine.captureTailWagState(model: Model): TailWagState?
	local tail = captureSubPart(model, "TailPivot", "TailSegment")
	if not tail then
		return nil
	end
	local axisAttr = model:GetAttribute("TailAxis") or tail.pivot:GetAttribute("TailAxis")
	return {
		pivot = tail.pivot,
		parts = tail.parts,
		tailAxis = if tostring(axisAttr) == "Pitch" then "Pitch" else "Yaw",
		jaw = captureSubPart(model, "JawPivot", "JawSegment"),
		leftWing = captureSubPart(model, "LeftWingPivot", "LeftWingSegment"),
		rightWing = captureSubPart(model, "RightWingPivot", "RightWingSegment"),
	}
end

function VoxelFishEngine.applyTailWag(state: TailWagState?, angleRadians: number)
	if not state or not state.pivot.Parent then
		return
	end
	local rotCF = if state.tailAxis == "Pitch"
		then CFrame.Angles(angleRadians, 0, 0)
		else CFrame.Angles(0, angleRadians, 0)
	local swung = state.pivot.CFrame * rotCF
	for _, entry in ipairs(state.parts) do
		if entry.part.Parent then
			entry.part.CFrame = swung * entry.relCF
		end
	end
end

-- Drives full multi-part Mythic animations (Tail Pitch/Yaw + Jaw Open/Close + Symmetrical Wing Flapping!)
function VoxelFishEngine.applyFishAnimation(state: TailWagState?, tNow: number, phase: number, tailFreq: number?, tailAmpRad: number?)
	if not state or not state.pivot.Parent then
		return
	end
	local freq = tailFreq or (if state.tailAxis == "Pitch" then 3.2 else 6.5)
	local amp = tailAmpRad or (if state.tailAxis == "Pitch" then math.rad(19) else math.rad(16))
	VoxelFishEngine.applyTailWag(state, math.sin(tNow * freq + phase) * amp)

	-- Articulated Mythic Mouth/Jaw: smooth organic breathing / majestic open-close cycle (drops front -Z jaw tip downward!)
	if state.jaw then
		local breath = (0.5 - 0.5 * math.cos(tNow * 1.85 + phase * 1.3)) ^ 1.65
		local jawOpen = breath * math.rad(if state.tailAxis == "Pitch" then 22 else 25)
		applySubPartAngles(state.jaw, CFrame.Angles(-jawOpen, 0, 0))
	end

	-- Articulated Mythic Left & Right Pectoral Wings: sweeping symmetrical vertical flapping + gentle pitch feathering!
	if state.leftWing or state.rightWing then
		local wingFreq = if state.tailAxis == "Pitch" then 2.4 else 3.8
		local wingAmp = math.rad(if state.tailAxis == "Pitch" then 22 else 26)
		local flap = math.sin(tNow * wingFreq + phase - 0.75) * wingAmp
		local feather = math.cos(tNow * wingFreq + phase - 0.75) * math.rad(8)
		if state.leftWing then
			applySubPartAngles(state.leftWing, CFrame.Angles(feather, 0, -flap))
		end
		if state.rightWing then
			applySubPartAngles(state.rightWing, CFrame.Angles(feather, 0, flap))
		end
	end
end

-- Fast rigid-assembly rigging for swimming Aquarium fish & Ocean sharks:
-- Keeps ONLY BodyCore anchored; welds static body parts to BodyCore and binds articulated
-- Tail/Jaw/Wing segments via Motor6D so moving a 400-part fish takes 1-5 CFrame writes!
export type FastSwimRig = {
	root: BasePart,
	tailMotor: Motor6D?,
	tailBaseC0: CFrame?,
	tailAxis: string,
	jawMotor: Motor6D?,
	jawBaseC0: CFrame?,
	leftWingMotor: Motor6D?,
	leftWingBaseC0: CFrame?,
	rightWingMotor: Motor6D?,
	rightWingBaseC0: CFrame?,
}

function VoxelFishEngine.rigForFastSwimming(model: Model): FastSwimRig?
	local root = model.PrimaryPart or model:FindFirstChild("BodyCore") :: BasePart?
	if not root or not root:IsA("BasePart") then
		return nil
	end
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false

	local segPartSet: { [BasePart]: boolean } = {}
	local function rigSegment(pivotName: string, segName: string, motorName: string): (Motor6D?, CFrame?)
		local piv = model:FindFirstChild(pivotName)
		local seg = model:FindFirstChild(segName)
		if not piv or not piv:IsA("BasePart") or not seg then
			return nil, nil
		end
		segPartSet[piv] = true
		piv.Anchored = false
		piv.Massless = true
		piv.CanCollide = false
		piv.CanQuery = false
		piv.CanTouch = false
		piv.CastShadow = false

		local baseC0 = root.CFrame:ToObjectSpace(piv.CFrame)
		local motor = Instance.new("Motor6D")
		motor.Name = motorName
		motor.Part0 = root
		motor.Part1 = piv
		motor.C0 = baseC0
		motor.C1 = CFrame.new()
		motor.Parent = root

		local invPiv = piv.CFrame:Inverse()
		for _, d in ipairs(seg:GetDescendants()) do
			if d:IsA("BasePart") then
				segPartSet[d] = true
				d.Anchored = false
				d.Massless = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.CastShadow = false
				local w = Instance.new("Weld")
				w.Part0 = piv
				w.Part1 = d
				w.C0 = invPiv * d.CFrame
				w.Parent = d
			end
		end
		return motor, baseC0
	end

	local tailMotor, tailBaseC0 = rigSegment("TailPivot", "TailSegment", "FastTailMotor")
	local jawMotor, jawBaseC0 = rigSegment("JawPivot", "JawSegment", "FastJawMotor")
	local lwMotor, lwBaseC0 = rigSegment("LeftWingPivot", "LeftWingSegment", "FastLeftWingMotor")
	local rwMotor, rwBaseC0 = rigSegment("RightWingPivot", "RightWingSegment", "FastRightWingMotor")

	local invRoot = root.CFrame:Inverse()
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d ~= root and not segPartSet[d] then
			d.Anchored = false
			d.Massless = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			local w = Instance.new("Weld")
			w.Part0 = root
			w.Part1 = d
			w.C0 = invRoot * d.CFrame
			w.Parent = d
		end
	end

	local axisAttr = model:GetAttribute("TailAxis")
	local tailPiv = model:FindFirstChild("TailPivot")
	if not axisAttr and tailPiv then
		axisAttr = tailPiv:GetAttribute("TailAxis")
	end

	return {
		root = root,
		tailMotor = tailMotor,
		tailBaseC0 = tailBaseC0,
		tailAxis = if tostring(axisAttr) == "Pitch" then "Pitch" else "Yaw",
		jawMotor = jawMotor,
		jawBaseC0 = jawBaseC0,
		leftWingMotor = lwMotor,
		leftWingBaseC0 = lwBaseC0,
		rightWingMotor = rwMotor,
		rightWingBaseC0 = rwBaseC0,
	}
end

function VoxelFishEngine.stepFastSwim(
	rig: FastSwimRig?,
	cf: CFrame,
	tNow: number,
	phase: number,
	tailFreq: number?,
	tailAmpRad: number?,
	animateFullJoints: boolean?
)
	if not rig or not rig.root.Parent then
		return
	end
	rig.root.CFrame = cf

	if rig.tailMotor and rig.tailBaseC0 then
		local freq = tailFreq or (if rig.tailAxis == "Pitch" then 3.2 else 6.5)
		local amp = tailAmpRad or (if rig.tailAxis == "Pitch" then math.rad(19) else math.rad(16))
		local ang = math.sin(tNow * freq + phase) * amp
		local rotCF = if rig.tailAxis == "Pitch" then CFrame.Angles(ang, 0, 0) else CFrame.Angles(0, ang, 0)
		rig.tailMotor.C0 = rig.tailBaseC0 * rotCF
	end

	if animateFullJoints == false then
		return
	end

	if rig.jawMotor and rig.jawBaseC0 then
		local breath = (0.5 - 0.5 * math.cos(tNow * 1.85 + phase * 1.3)) ^ 1.65
		local jawOpen = breath * math.rad(if rig.tailAxis == "Pitch" then 22 else 25)
		rig.jawMotor.C0 = rig.jawBaseC0 * CFrame.Angles(-jawOpen, 0, 0)
	end

	if rig.leftWingMotor or rig.rightWingMotor then
		local wingFreq = if rig.tailAxis == "Pitch" then 2.4 else 3.8
		local wingAmp = math.rad(if rig.tailAxis == "Pitch" then 22 else 26)
		local flap = math.sin(tNow * wingFreq + phase - 0.75) * wingAmp
		local feather = math.cos(tNow * wingFreq + phase - 0.75) * math.rad(8)
		if rig.leftWingMotor and rig.leftWingBaseC0 then
			rig.leftWingMotor.C0 = rig.leftWingBaseC0 * CFrame.Angles(feather, 0, -flap)
		end
		if rig.rightWingMotor and rig.rightWingBaseC0 then
			rig.rightWingMotor.C0 = rig.rightWingBaseC0 * CFrame.Angles(feather, 0, flap)
		end
	end
end

return VoxelFishEngine
