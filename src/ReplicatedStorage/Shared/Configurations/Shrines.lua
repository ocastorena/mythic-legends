--!strict
-- ReplicatedStorage/Shared/Configurations/Shrines
-- Shrine definitions deliberately have no dependency on prototype models or Mythling names.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)
local Types = require(script.Parent.Parent.Types)

-- Level 1 consumes the Shrine's own Material. Higher levels have separate upgrade costs.
local BUILD_MATERIAL_QUANTITY = 10
local sharedLevels: { [number]: Types.ShrineLevelDef } = {
	[1] = { capacity = 300, workerSlots = 1 },
	[2] = {
		capacity = 1_200,
		workerSlots = 2,
		upgradeCost = { gold = 1_000, materialQuantity = 400 },
	},
	[3] = {
		capacity = 3_600,
		workerSlots = 3,
		upgradeCost = { gold = 21_000, materialQuantity = 1_000 },
	},
}

local Shrines: { [string]: Types.ShrineDef } = {
	fire_shrine = {
		launchEnabled = true,
		displayName = "Fire Shrine",
		lore = "Before the first bridge, Fire Mythlings lit this flame to guide travelers home.",
		element = "Fire",
		materialId = "fire_material",
		buildMaterialQuantity = BUILD_MATERIAL_QUANTITY,
		initialLevel = 1,
		maxLevel = 3,
		levels = sharedLevels,
	},
	water_shrine = {
		launchEnabled = true,
		displayName = "Water Shrine",
		lore = "A single drop from the sea below still feeds this spring above the clouds.",
		element = "Water",
		materialId = "water_material",
		buildMaterialQuantity = BUILD_MATERIAL_QUANTITY,
		initialLevel = 1,
		maxLevel = 3,
		levels = sharedLevels,
	},
	earth_shrine = {
		launchEnabled = true,
		displayName = "Earth Shrine",
		lore = "Earth Mythlings laid the first stone here. The island grew around it.",
		element = "Earth",
		materialId = "earth_material",
		buildMaterialQuantity = BUILD_MATERIAL_QUANTITY,
		initialLevel = 1,
		maxLevel = 3,
		levels = sharedLevels,
	},
	air_shrine = {
		launchEnabled = true,
		displayName = "Air Shrine",
		lore = "Listen closely and you can hear the wind naming every island it has visited.",
		element = "Air",
		materialId = "air_material",
		buildMaterialQuantity = BUILD_MATERIAL_QUANTITY,
		initialLevel = 1,
		maxLevel = 3,
		levels = sharedLevels,
	},
	light_shrine = {
		launchEnabled = false,
		displayName = "Light Shrine",
		lore = "At dusk, Light Mythlings tuck the last ray of sunlight away for morning.",
		element = "Light",
		materialId = "light_material",
		buildMaterialQuantity = BUILD_MATERIAL_QUANTITY,
		initialLevel = 1,
		maxLevel = 3,
		levels = sharedLevels,
	},
	dark_shrine = {
		launchEnabled = false,
		displayName = "Dark Shrine",
		lore = "On moonless nights, lost stars rest in the shadows of this Shrine.",
		element = "Dark",
		materialId = "dark_material",
		buildMaterialQuantity = BUILD_MATERIAL_QUANTITY,
		initialLevel = 1,
		maxLevel = 3,
		levels = sharedLevels,
	},
}

return FreezeUtil.DeepFreeze(Shrines)
