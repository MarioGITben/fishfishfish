--!strict

-- Auto-Discovering Modular Ocean Predator Shark Facade (MODULAR_MODELS_ARCHITECTURE.md §2):
-- • Auto-discovers every predator module under src/shared/Util/SharkModels/ (TigerShark, BullShark, AbyssalMako, ...)
-- • Bridges existing ocean predators GreatWhite (FishModels/GreatWhiteShark) & MessinaHammerhead (FishModels/MessinaHammerhead)
-- • Caches compiled templates per (speciesId, roundedScale) so runtime spawns take < 0.1ms via :Clone()!

local FishModelsFolder = script.Parent:FindFirstChild("FishModels")
local SharkModelsFolder = script.Parent:FindFirstChild("SharkModels")

export type SharkMetadata = {
	id: string,
	displayName: string,
	stalkerToast: string,
	warningToast: string,
	bumpTitle: string,
	chompTitle: string,
	wakeColorA: Color3,
	wakeColorB: Color3,
	patrolScale: number,
	stalkerScale: number,
	chargeScale: number,
	swimFreqMult: number,
}

local SharkModelBuilder = {}

local CUSTOM_BUILDERS: { [string]: (scale: number) -> Model } = {}
local templateCache: { [string]: Model } = {}

-- Built-in bridge for GreatWhite & MessinaHammerhead (keeps FishModels/ untouched)
if FishModelsFolder then
	local gwMod = FishModelsFolder:FindFirstChild("GreatWhiteShark")
	if gwMod and gwMod:IsA("ModuleScript") then
		local ok, mod = pcall(require, gwMod)
		if ok and type(mod) == "table" and type(mod.buildOceanShark) == "function" then
			CUSTOM_BUILDERS.GreatWhite = function(scale: number): Model
				return mod.buildOceanShark(scale, false)
			end
		end
	end
	local mhMod = FishModelsFolder:FindFirstChild("MessinaHammerhead")
	if mhMod and mhMod:IsA("ModuleScript") then
		local ok, mod = pcall(require, mhMod)
		if ok and type(mod) == "table" and type(mod.buildOceanShark) == "function" then
			CUSTOM_BUILDERS.MessinaHammerhead = function(scale: number): Model
				return mod.buildOceanShark(scale, false)
			end
		end
	end
end

-- Auto-discover every modular ocean shark under SharkModels/
if SharkModelsFolder then
	for _, child in ipairs(SharkModelsFolder:GetChildren()) do
		if child:IsA("ModuleScript") then
			local ok, mod = pcall(require, child)
			if ok and type(mod) == "table" and type(mod.buildOceanShark) == "function" then
				CUSTOM_BUILDERS[child.Name] = function(scale: number): Model
					return mod.buildOceanShark(scale)
				end
			end
		end
	end
end

local METADATA: { [string]: SharkMetadata } = {
	GreatWhite = {
		id = "GreatWhite",
		displayName = "Great White Shark",
		stalkerToast = "🦈 A Great White Shark is stalking your wake — stay on board!",
		warningToast = "⚠ GREAT WHITE NEARBY! Climb back onto your boat or shore!",
		bumpTitle = "SHARKS IN DARK WATER!",
		chompTitle = "CHOMP! EATEN BY A GREAT WHITE!",
		wakeColorA = Color3.fromRGB(228, 248, 255),
		wakeColorB = Color3.fromRGB(82, 206, 244),
		patrolScale = 1.0,
		stalkerScale = 1.18,
		chargeScale = 1.25,
		swimFreqMult = 1.0,
	},
	MessinaHammerhead = {
		id = "MessinaHammerhead",
		displayName = "Messina Hammerhead",
		stalkerToast = "🦈 A Messina Hammerhead is prowling beneath your keel — stay on board!",
		warningToast = "⚠ MESSINA HAMMERHEAD! Climb onto land or your boat!",
		bumpTitle = "MESSINA HAMMERHEADS!",
		chompTitle = "CHOMP! BITTEN BY A MESSINA HAMMERHEAD!",
		wakeColorA = Color3.fromRGB(255, 224, 184),
		wakeColorB = Color3.fromRGB(255, 132, 52),
		patrolScale = 1.05,
		stalkerScale = 1.18,
		chargeScale = 1.30,
		swimFreqMult = 1.05,
	},
	TigerShark = {
		id = "TigerShark",
		displayName = "Tropical Tiger Shark",
		stalkerToast = "🦈 A Striped Tiger Shark emerged from El Nido's deep channel — stay aboard!",
		warningToast = "⚠ TIGER SHARK! Swim back to your boat or lagoon beach!",
		bumpTitle = "TROPICAL TIGER SHARKS!",
		chompTitle = "CHOMP! BITTEN BY A TIGER SHARK!",
		wakeColorA = Color3.fromRGB(204, 255, 232),
		wakeColorB = Color3.fromRGB(58, 224, 158),
		patrolScale = 1.04,
		stalkerScale = 1.18,
		chargeScale = 1.26,
		swimFreqMult = 1.02,
	},
	BullShark = {
		id = "BullShark",
		displayName = "Reef Bull Shark",
		stalkerToast = "🦈 A heavy Bull Shark is shadowing your hull — keep out of the water!",
		warningToast = "⚠ BULL SHARK CHARGING! Get back on board or onto land!",
		bumpTitle = "SHOAL BULL SHARKS!",
		chompTitle = "CHOMP! BITTEN BY A BULL SHARK!",
		wakeColorA = Color3.fromRGB(255, 236, 204),
		wakeColorB = Color3.fromRGB(242, 148, 56),
		patrolScale = 1.02,
		stalkerScale = 1.16,
		chargeScale = 1.24,
		swimFreqMult = 1.06,
	},
	AbyssalMako = {
		id = "AbyssalMako",
		displayName = "Abyssal Mako Shark",
		stalkerToast = "🦈 An Abyssal Mako is racing through your Deep-Sea wake — stay aboard!",
		warningToast = "⚠ ABYSSAL MAKO! High-speed Deep-Sea predator incoming!",
		bumpTitle = "ABYSSAL MAKO PREDATOR!",
		chompTitle = "CHOMP! CAUGHT BY AN ABYSSAL MAKO!",
		wakeColorA = Color3.fromRGB(196, 246, 255),
		wakeColorB = Color3.fromRGB(48, 178, 255),
		patrolScale = 1.10,
		stalkerScale = 1.24,
		chargeScale = 1.32,
		swimFreqMult = 1.24,
	},
}

local function sanitizeTemplate(model: Model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.TopSurface = Enum.SurfaceType.Smooth
			d.BottomSurface = Enum.SurfaceType.Smooth
		elseif d:IsA("Highlight") then
			d:Destroy()
		end
	end
end

function SharkModelBuilder.getMetadata(speciesId: string?): SharkMetadata
	if speciesId and METADATA[speciesId] then
		return METADATA[speciesId]
	end
	return METADATA.GreatWhite
end

function SharkModelBuilder.listSpecies(): { string }
	local out: { string } = {}
	for id in pairs(CUSTOM_BUILDERS) do
		table.insert(out, id)
	end
	table.sort(out)
	return out
end

function SharkModelBuilder.build(speciesId: string?, scale: number?): Model
	local id = if speciesId and CUSTOM_BUILDERS[speciesId] then speciesId else "GreatWhite"
	local sc = math.floor((scale or 1.0) * 100 + 0.5) / 100
	local cacheKey = id .. "::" .. string.format("%.2f", sc)
	local cached = templateCache[cacheKey]
	if not cached then
		local builder = CUSTOM_BUILDERS[id] or CUSTOM_BUILDERS.GreatWhite
		local built = builder(sc)
		sanitizeTemplate(built)
		templateCache[cacheKey] = built
		cached = built
	end
	return cached:Clone()
end

function SharkModelBuilder.clearCache()
	for k, mdl in pairs(templateCache) do
		mdl:Destroy()
		templateCache[k] = nil
	end
end

return SharkModelBuilder
