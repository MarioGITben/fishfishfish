--!strict

-- Shared helper kit for reusable MagicaVoxel Harbor Prop Models (World Plots + 3D UI Previews)

local PropKit = {}

export type PartProps = {
	name: string,
	size: Vector3,
	cf: CFrame?,
	color: Color3,
	mat: Enum.Material?,
	shape: Enum.PartType?,
	parent: Instance?,
	canCollide: boolean?,
	studs: boolean?,
	transparency: number?,
	castShadow: boolean?,
}

function PropKit.makePart(props: PartProps): Part
	local p = Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.CFrame = props.cf or CFrame.new()
	p.Color = props.color
	p.Material = if props.studs then Enum.Material.Plastic else (props.mat or Enum.Material.SmoothPlastic)
	p.Shape = props.shape or Enum.PartType.Block
	p.Transparency = props.transparency or 0
	p.TopSurface = if props.studs then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.FrontSurface = Enum.SurfaceType.Smooth
	p.BackSurface = Enum.SurfaceType.Smooth
	p.LeftSurface = Enum.SurfaceType.Smooth
	p.RightSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = if props.canCollide ~= nil then props.canCollide else false
	p.CanQuery = false
	p.CanTouch = false
	local sz = props.size
	local maxAx = math.max(sz.X, sz.Y, sz.Z)
	local minAx = math.min(sz.X, sz.Y, sz.Z)
	local autoShadow = (p.Transparency < 0.5)
		and (maxAx >= 1.8)
		and (minAx >= 0.20)
		and not (maxAx < 3.6 and minAx < 0.26)
	p.CastShadow = if props.castShadow ~= nil then props.castShadow else autoShadow
	p.Parent = props.parent
	return p
end

function PropKit.sanitizeForPreview(model: Model): Model
	for _, d in ipairs(model:GetDescendants()) do
		if
			d:IsA("BillboardGui")
			or d:IsA("ProximityPrompt")
			or d:IsA("ParticleEmitter")
			or d:IsA("PointLight")
			or d:IsA("SurfaceGui")
		then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			if d.TopSurface == Enum.SurfaceType.Studs then
				d.TopSurface = Enum.SurfaceType.Smooth
			end
			if d.Name == "ChestPromptAnchor" or d.Name == "BucketBody" then
				d.Transparency = 1
			end
		end
	end
	return model
end

return PropKit
