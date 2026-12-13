--!strict

-- Hybrid auto-discovery facade for modular 3D Inventory Items (src/shared/Util/ItemModels/<ItemId>.luau).

local ItemModelBuilder = {}

local CUSTOM_MODULES: { [string]: any } = {}
local modelsFolder = script.Parent:FindFirstChild("ItemModels")
if modelsFolder then
	for _, child in ipairs(modelsFolder:GetChildren()) do
		if child:IsA("ModuleScript") then
			local ok, mod = pcall(require, child)
			if ok and type(mod) == "table" then
				CUSTOM_MODULES[child.Name] = mod
			end
		end
	end
end

local showcaseTemplateCache: { [string]: Model } = {}

function ItemModelBuilder.hasModel(itemId: string): boolean
	return CUSTOM_MODULES[itemId] ~= nil
end

function ItemModelBuilder.buildShowcaseModel(itemId: string): Model
	local cached = showcaseTemplateCache[itemId]
	if cached then
		return cached:Clone()
	end
	local mod = CUSTOM_MODULES[itemId]
	local model: Model
	if mod and type(mod.buildShowcaseModel) == "function" then
		model = mod.buildShowcaseModel()
	else
		model = Instance.new("Model")
		model.Name = "FallbackItem_" .. tostring(itemId)
		local p = Instance.new("Part")
		p.Name = "Body"
		p.Size = Vector3.new(1, 1, 1)
		p.Color = Color3.fromRGB(255, 168, 62)
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = model
		model.PrimaryPart = p
	end
	showcaseTemplateCache[itemId] = model
	return model:Clone()
end

function ItemModelBuilder.buildItemTool(itemId: string): Tool
	local mod = CUSTOM_MODULES[itemId]
	if mod and type(mod.buildTool) == "function" then
		local tool: Tool = mod.buildTool()
		tool:SetAttribute("ItemId", itemId)
		return tool
	end
	local fallback = Instance.new("Tool")
	fallback.Name = itemId
	fallback.CanBeDropped = false
	fallback.RequiresHandle = true
	fallback:SetAttribute("ItemId", itemId)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.6, 0.6, 0.6)
	handle.Color = Color3.fromRGB(255, 168, 62)
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = fallback
	return fallback
end

return ItemModelBuilder
