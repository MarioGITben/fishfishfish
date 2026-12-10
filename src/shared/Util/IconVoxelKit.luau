--!strict

-- IconVoxelKit: chunky MagicaVoxel sprite authoring for 3D HUD Icons (HudIconModels/).
-- Write an icon as an ASCII pixel sprite (rows[1] = top row), map each character to a palette
-- role, and the kit extrudes it into voxels (front face toward -Z / the camera), auto-darkens
-- silhouette edges (rim shading), then compiles via MagicaVoxelKit's greedy cuboid merger.
-- `finish` enforces icon guardrails (Anchored, non-collidable, no shadows, 0 Studs), re-centers
-- the pivot to the origin and normalizes every icon to the same on-screen size.
--
-- Lives in Util/ (NOT HudIconModels/) so HudIconBuilder auto-discovery never treats it as an icon.

local MagicaVoxelKit = require(script.Parent:WaitForChild("MagicaVoxelKit"))

export type Ramp = { dark: Color3, base: Color3, light: Color3, glint: Color3 }

export type SpriteOptions = {
	depth: number?, -- default voxel depth for every character (default 2)
	depthOf: { [string]: number }?, -- per-character depth override
	zOff: { [string]: number }?, -- per-character forward shift (negative = toward camera)
	rim: { [string]: string }?, -- role -> rim role (edge voxels touching empty space)
	z: number?, -- back-plane Z for this sprite layer (default 0)
	xOff: number?, -- horizontal shift of the whole sprite (voxels)
	yOff: number?, -- vertical shift of the whole sprite (voxels)
}

export type RoleStyle = { color: Color3, material: Enum.Material?, transparency: number? }

local IconVoxelKit = {}

IconVoxelKit.VIEW = Vector3.new(0.34, 0.24, -0.91).Unit
IconVoxelKit.MAX_PARTS = 48
IconVoxelKit.TARGET_SIZE = 2.6
IconVoxelKit.VOXEL = 0.2

function IconVoxelKit.ramp(c: Color3): Ramp
	local h, s, v = c:ToHSV()
	return {
		dark = Color3.fromHSV(h, math.min(1, s * 1.08), v * 0.62),
		base = c,
		light = Color3.fromHSV(h, s * 0.82, math.min(1, v * 1.18)),
		glint = Color3.fromHSV(h, s * 0.35, 1),
	}
end

function IconVoxelKit.grid(): MagicaVoxelKit.VoxelCanvas
	return MagicaVoxelKit.createGrid(IconVoxelKit.VOXEL)
end

local function isFilled(rows: { string }, legend: { [string]: string }, r: number, c: number): boolean
	local line = rows[r]
	if not line or c < 1 or c > #line then
		return false
	end
	return legend[line:sub(c, c)] ~= nil
end

-- Extrude an ASCII sprite into the grid. '.' / ' ' / any char missing from `legend` = empty.
function IconVoxelKit.sprite(g: MagicaVoxelKit.VoxelCanvas, rows: { string }, legend: { [string]: string }, opts: SpriteOptions?)
	local o: SpriteOptions = opts or {}
	local baseDepth = o.depth or 2
	local zBack = o.z or 0
	local xOff = o.xOff or 0
	local yOff = o.yOff or 0
	local h = #rows
	local w = 0
	for _, line in ipairs(rows) do
		w = math.max(w, #line)
	end
	local half = math.ceil(w / 2)

	for r, line in ipairs(rows) do
		for c = 1, #line do
			local ch = line:sub(c, c)
			local role = legend[ch]
			if role then
				-- Rim shading: silhouette-edge voxels take the darker rim role
				if o.rim and o.rim[role] then
					local edge = not isFilled(rows, legend, r - 1, c)
						or not isFilled(rows, legend, r + 1, c)
						or not isFilled(rows, legend, r, c - 1)
						or not isFilled(rows, legend, r, c + 1)
					if edge then
						role = o.rim[role]
					end
				end
				local d = (o.depthOf and o.depthOf[ch]) or baseDepth
				local zs = zBack + ((o.zOff and o.zOff[ch]) or 0)
				local x = c - half + xOff
				local y = h - r + yOff
				for k = 0, d - 1 do
					g:set(x, y, zs - k, role)
				end
			end
		end
	end
end

-- Compile + enforce icon guardrails + center + normalize size.
function IconVoxelKit.finish(
	g: MagicaVoxelKit.VoxelCanvas,
	palette: { [string]: RoleStyle },
	name: string,
	viewDir: Vector3?,
	zoom: number?
): (Model, Vector3, number)
	local vPalette: MagicaVoxelKit.VoxelPalette = {}
	for role, st in pairs(palette) do
		vPalette[role] = {
			color = st.color,
			material = st.material or Enum.Material.SmoothPlastic,
			transparency = st.transparency,
			canCollide = false,
			canQuery = false,
			castShadow = false,
			partNamePrefix = "Vx_" .. role,
		}
	end
	local m = MagicaVoxelKit.compile(g, vPalette, {
		name = name,
		tagAsRemodel = false,
		defaultCanCollide = false,
		defaultCanQuery = false,
	})

	local count = 0
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			count += 1
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.TopSurface = Enum.SurfaceType.Smooth
			d.BottomSurface = Enum.SurfaceType.Smooth
		end
	end
	if count > IconVoxelKit.MAX_PARTS then
		warn(string.format("[IconVoxelKit] %s uses %d parts (budget %d)", name, count, IconVoxelKit.MAX_PARTS))
	end

	if count > 0 then
		local _, size = m:GetBoundingBox()
		local maxDim = math.max(size.X, size.Y, size.Z)
		if maxDim > 0.01 then
			m:ScaleTo(m:GetScale() * IconVoxelKit.TARGET_SIZE / maxDim)
		end
		local cf = m:GetBoundingBox()
		m:PivotTo(m:GetPivot() - cf.Position)
	end

	return m, (viewDir or IconVoxelKit.VIEW).Unit, zoom or 1.12
end

return IconVoxelKit
