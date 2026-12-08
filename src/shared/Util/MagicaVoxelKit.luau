--!strict

-- Shared MagicaVoxel Matte Voxel Architecture & Prop Compiler
-- • True MagicaVoxel finish: crisp SmoothPlastic stepped voxel blocks, rich color-value ramps,
--   recessed dark seams, translucent Glass, and glowing Neon lanterns/crystals/windows.
-- • Exact 3D greedy cuboid brick merger (compresses hundreds of voxels into lean brick Parts).
-- • Clean single-box collision support (detailed decorative voxels stay CanCollide=false, CanQuery=false).
-- • Automatic "NightLantern" tagging for Night-Tide reactive warm diorama lighting!

local CollectionService = game:GetService("CollectionService")

export type VoxelRoleStyle = {
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	reflectance: number?,
	canCollide: boolean?,
	canQuery: boolean?,
	castShadow: boolean?,
	nightLantern: boolean?,
	partNamePrefix: string?,
}

export type VoxelPalette = { [string]: VoxelRoleStyle }

export type CompileOptions = {
	name: string,
	originCF: CFrame?,
	parent: Instance?,
	defaultCanCollide: boolean?,
	defaultCanQuery: boolean?,
	tagAsRemodel: boolean?,
	lightColor: Color3?,
	lightOffset: Vector3?,
	lightRange: number?,
	lightDayBrightness: number?,
	lightNightBrightness: number?,
	colliderBox: { size: Vector3, offset: Vector3? }?,
}

export type VoxelCanvas = {
	voxelSize: number,
	cells: { [number]: string },
	minX: number,
	maxX: number,
	minY: number,
	maxY: number,
	minZ: number,
	maxZ: number,
	set: (self: VoxelCanvas, x: number, y: number, z: number, role: string?) -> (),
	setMirrored: (self: VoxelCanvas, x: number, y: number, z: number, role: string?) -> (),
	get: (self: VoxelCanvas, x: number, y: number, z: number) -> string?,
	clear: (self: VoxelCanvas, x: number, y: number, z: number) -> (),
	fillBox: (self: VoxelCanvas, x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, role: string, mirrored: boolean?) -> (),
	fillCylinder: (self: VoxelCanvas, cx: number, cz: number, y1: number, y2: number, radius: number, role: string, innerRadius: number?) -> (),
	fillEllipsoid: (self: VoxelCanvas, cx: number, cy: number, cz: number, rx: number, ry: number, rz: number, role: string, predicate: ((number, number, number) -> string?)?) -> (),
	fillPitchedRoof: (self: VoxelCanvas, x1: number, x2: number, z1: number, z2: number, baseY: number, axis: "X" | "Z", roofRole: string, trimRole: string?, ridgeRole: string?) -> (),
	drawLine: (self: VoxelCanvas, x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, role: string, mirrored: boolean?) -> (),
	drawThickLine: (self: VoxelCanvas, x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, radius: number, role: string, mirrored: boolean?) -> (),
}

local MagicaVoxelKit = {}

local OFFSET = 256
local STRIDE_Y = 512
local STRIDE_Z = 512 * 512

local function packKey(x: number, y: number, z: number): number
	return (x + OFFSET) + (y + OFFSET) * STRIDE_Y + (z + OFFSET) * STRIDE_Z
end

local function rInt(n: number): number
	return math.floor(n + 0.5)
end

function MagicaVoxelKit.createGrid(voxelSize: number): VoxelCanvas
	local g: any = {
		voxelSize = voxelSize,
		cells = {},
		minX = 9999,
		maxX = -9999,
		minY = 9999,
		maxY = -9999,
		minZ = 9999,
		maxZ = -9999,
	}

	function g:set(x: number, y: number, z: number, role: string?)
		local ix, iy, iz = rInt(x), rInt(y), rInt(z)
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

	function g:setMirrored(x: number, y: number, z: number, role: string?)
		local ix = rInt(x)
		self:set(ix, y, z, role)
		if ix ~= 0 then
			self:set(-ix, y, z, role)
		end
	end

	function g:get(x: number, y: number, z: number): string?
		return self.cells[packKey(rInt(x), rInt(y), rInt(z))]
	end

	function g:clear(x: number, y: number, z: number)
		self.cells[packKey(rInt(x), rInt(y), rInt(z))] = nil
	end

	function g:fillBox(x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, role: string, mirrored: boolean?)
		local ax, bx = math.min(rInt(x1), rInt(x2)), math.max(rInt(x1), rInt(x2))
		local ay, by = math.min(rInt(y1), rInt(y2)), math.max(rInt(y1), rInt(y2))
		local az, bz = math.min(rInt(z1), rInt(z2)), math.max(rInt(z1), rInt(z2))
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

	function g:fillCylinder(cx: number, cz: number, y1: number, y2: number, radius: number, role: string, innerRadius: number?)
		local ay, by = math.min(rInt(y1), rInt(y2)), math.max(rInt(y1), rInt(y2))
		local rMax = math.ceil(radius)
		local r2 = radius * radius
		local in2 = if innerRadius then (innerRadius * innerRadius) else -1
		for iy = ay, by do
			for ix = math.floor(cx - rMax), math.ceil(cx + rMax) do
				local dx = ix - cx
				for iz = math.floor(cz - rMax), math.ceil(cz + rMax) do
					local dz = iz - cz
					local d2 = dx * dx + dz * dz
					if d2 <= r2 and d2 >= in2 then
						self:set(ix, iy, iz, role)
					end
				end
			end
		end
	end

	function g:fillEllipsoid(cx: number, cy: number, cz: number, rx: number, ry: number, rz: number, role: string, predicate: ((number, number, number) -> string?)?)
		local x0, x1 = math.floor(cx - rx), math.ceil(cx + rx)
		local y0, y1 = math.floor(cy - ry), math.ceil(cy + ry)
		local z0, z1 = math.floor(cz - rz), math.ceil(cz + rz)
		local invRx, invRy, invRz = 1 / math.max(0.01, rx), 1 / math.max(0.01, ry), 1 / math.max(0.01, rz)
		for ix = x0, x1 do
			local dx = (ix - cx) * invRx
			if dx * dx > 1.02 then continue end
			for iy = y0, y1 do
				local dy = (iy - cy) * invRy
				if dx * dx + dy * dy > 1.02 then continue end
				for iz = z0, z1 do
					local dz = (iz - cz) * invRz
					if dx * dx + dy * dy + dz * dz <= 1.0 then
						if predicate then
							local chosen = predicate(ix, iy, iz)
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

	-- Stepped MagicaVoxel pitched gable roof with optional fascia trim & ridge cap!
	function g:fillPitchedRoof(x1: number, x2: number, z1: number, z2: number, baseY: number, axis: "X" | "Z", roofRole: string, trimRole: string?, ridgeRole: string?)
		local ax, bx = math.min(rInt(x1), rInt(x2)), math.max(rInt(x1), rInt(x2))
		local az, bz = math.min(rInt(z1), rInt(z2)), math.max(rInt(z1), rInt(z2))
		local span = if axis == "X" then (bx - ax) else (bz - az)
		local half = math.floor(span / 2)
		for step = 0, half do
			local y = rInt(baseY) + step
			local isRidge = (step == half)
			if axis == "X" then
				local lx, rx = ax + step, bx - step
				for iz = az, bz do
					local isEdge = (iz == az or iz == bz)
					local role = if isRidge and ridgeRole then ridgeRole elseif isEdge and trimRole then trimRole else roofRole
					self:set(lx, y, iz, role)
					self:set(rx, y, iz, role)
					if isRidge and rx - lx == 1 then
						self:set(lx, y + 1, iz, ridgeRole or role)
					end
				end
			else
				local lz, rz = az + step, bz - step
				for ix = ax, bx do
					local isEdge = (ix == ax or ix == bx)
					local role = if isRidge and ridgeRole then ridgeRole elseif isEdge and trimRole then trimRole else roofRole
					self:set(ix, y, lz, role)
					self:set(ix, y, rz, role)
				end
			end
		end
	end

	function g:drawLine(x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, role: string, mirrored: boolean?)
		local dx, dy, dz = x2 - x1, y2 - y1, z2 - z1
		local steps = math.max(1, math.ceil(math.max(math.abs(dx), math.abs(dy), math.abs(dz)) * 2))
		for i = 0, steps do
			local t = i / steps
			if mirrored then
				self:setMirrored(x1 + dx * t, y1 + dy * t, z1 + dz * t, role)
			else
				self:set(x1 + dx * t, y1 + dy * t, z1 + dz * t, role)
			end
		end
	end

	function g:drawThickLine(x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, radius: number, role: string, mirrored: boolean?)
		local dx, dy, dz = x2 - x1, y2 - y1, z2 - z1
		local steps = math.max(1, math.ceil(math.max(math.abs(dx), math.abs(dy), math.abs(dz)) * 2))
		local rCeil = math.ceil(radius)
		local r2 = radius * radius
		for i = 0, steps do
			local t = i / steps
			local cx, cy, cz = x1 + dx * t, y1 + dy * t, z1 + dz * t
			for ox = -rCeil, rCeil do
				for oy = -rCeil, rCeil do
					for oz = -rCeil, rCeil do
						if ox * ox + oy * oy + oz * oz <= r2 then
							if mirrored then
								self:setMirrored(cx + ox, cy + oy, cz + oz, role)
							else
								self:set(cx + ox, cy + oy, cz + oz, role)
							end
						end
					end
				end
			end
		end
	end

	return g :: VoxelCanvas
end

function MagicaVoxelKit.compile(grid: VoxelCanvas, palette: VoxelPalette, options: CompileOptions): Model
	local originCF = options.originCF or CFrame.new()
	local step = grid.voxelSize
	local defaultCollide = options.defaultCanCollide == true
	local defaultQuery = if options.defaultCanQuery ~= nil then options.defaultCanQuery else defaultCollide

	local model = Instance.new("Model")
	model.Name = options.name

	if options.tagAsRemodel ~= false then
		CollectionService:AddTag(model, "MagicaVoxelArt")
	end

	local cells = grid.cells
	local visited: { [number]: boolean } = {}
	local partCount = 0
	local firstPart: Part? = nil

	if grid.minX <= grid.maxX then
		for iy = grid.minY, grid.maxY do
			for iz = grid.minZ, grid.maxZ do
				for ix = grid.minX, grid.maxX do
					local k = packKey(ix, iy, iz)
					local role = cells[k]
					if role == nil or visited[k] then
						continue
					end

					-- 1. Expand +X
					local w = 1
					while ix + w <= grid.maxX do
						local nk = packKey(ix + w, iy, iz)
						if cells[nk] == role and not visited[nk] then
							w += 1
						else
							break
						end
					end

					-- 2. Expand +Z
					local d = 1
					while iz + d <= grid.maxZ do
						local okZ = true
						for ox = 0, w - 1 do
							local nk = packKey(ix + ox, iy, iz + d)
							if cells[nk] ~= role or visited[nk] then
								okZ = false
								break
							end
						end
						if okZ then d += 1 else break end
					end

					-- 3. Expand +Y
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
							if not okY then break end
						end
						if okY then h += 1 else break end
					end

					for oy = 0, h - 1 do
						for oz = 0, d - 1 do
							for ox = 0, w - 1 do
								visited[packKey(ix + ox, iy + oy, iz + oz)] = true
							end
						end
					end

					local style = palette[role]
					if style then
						partCount += 1
						local size = Vector3.new(w * step, h * step, d * step)
						local localPos = Vector3.new(
							(ix + (w - 1) * 0.5) * step,
							(iy + (h - 1) * 0.5) * step,
							(iz + (d - 1) * 0.5) * step
						)
						local p = Instance.new("Part")
						local prefix = style.partNamePrefix or ("MV_" .. role)
						p.Name = prefix .. "_" .. tostring(partCount)
						p.Size = size
						p.CFrame = originCF * CFrame.new(localPos)
						p.Color = style.color
						p.Material = style.material or Enum.Material.SmoothPlastic
						p.Transparency = style.transparency or 0
						p.Reflectance = style.reflectance or 0
						p.TopSurface = Enum.SurfaceType.Smooth
						p.BottomSurface = Enum.SurfaceType.Smooth
						p.FrontSurface = Enum.SurfaceType.Smooth
						p.BackSurface = Enum.SurfaceType.Smooth
						p.LeftSurface = Enum.SurfaceType.Smooth
						p.RightSurface = Enum.SurfaceType.Smooth
						p.Anchored = true
						p.CanCollide = if style.canCollide ~= nil then style.canCollide else defaultCollide
						p.CanQuery = if style.canQuery ~= nil then style.canQuery else defaultQuery
						p.CanTouch = false
						local maxDim = math.max(size.X, size.Y, size.Z)
						local vol = size.X * size.Y * size.Z
						local autoShadow = (p.Material ~= Enum.Material.Neon and p.Transparency < 0.5)
							and (maxDim >= 1.6 and vol >= 0.8)
						p.CastShadow = if style.castShadow ~= nil then style.castShadow else autoShadow
						p.Parent = model

						if style.nightLantern then
							CollectionService:AddTag(p, "NightLantern")
							p:SetAttribute("DayColor", style.color)
						end
						if not firstPart then
							firstPart = p
						end
					end
				end
			end
		end
	end

	-- Optional single clean invisible box collider for complex buildings/landmarks!
	if options.colliderBox then
		local col = Instance.new("Part")
		col.Name = "MV_Collider"
		col.Size = options.colliderBox.size
		col.CFrame = originCF * CFrame.new(options.colliderBox.offset or Vector3.new(0, options.colliderBox.size.Y * 0.5, 0))
		col.Transparency = 1
		col.TopSurface = Enum.SurfaceType.Smooth
		col.BottomSurface = Enum.SurfaceType.Smooth
		col.Anchored = true
		col.CanCollide = true
		col.CanQuery = true
		col.CanTouch = false
		col.CastShadow = false
		col.Parent = model
		model.PrimaryPart = col
	elseif firstPart then
		model.PrimaryPart = firstPart
	end

	-- Optional Night-Tide reactive warm lantern PointLight (1 per landmark for crisp mobile performance!)
	if options.lightColor then
		local host = Instance.new("Part")
		host.Name = "MV_LanternLight"
		host.Size = Vector3.new(0.4, 0.4, 0.4)
		host.CFrame = originCF * CFrame.new(options.lightOffset or Vector3.new(0, 4, 0))
		host.Transparency = 1
		host.TopSurface = Enum.SurfaceType.Smooth
		host.BottomSurface = Enum.SurfaceType.Smooth
		host.Anchored = true
		host.CanCollide = false
		host.CanQuery = false
		host.CanTouch = false
		host.CastShadow = false
		host.Parent = model

		local light = Instance.new("PointLight")
		light.Color = options.lightColor
		light.Range = options.lightRange or 22
		light.Brightness = options.lightDayBrightness or 0.45
		light.Shadows = false
		light:SetAttribute("DayBrightness", options.lightDayBrightness or 0.45)
		light:SetAttribute("NightBrightness", options.lightNightBrightness or 2.4)
		light.Parent = host
		CollectionService:AddTag(light, "NightLanternLight")
	end

	if options.parent then
		model.Parent = options.parent
	end

	return model
end

return MagicaVoxelKit
