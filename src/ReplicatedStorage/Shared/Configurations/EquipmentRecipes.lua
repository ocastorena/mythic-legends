--!strict
-- ReplicatedStorage/Shared/Configurations/EquipmentRecipes
-- Fixed launch recipes; active jobs will retain their agreed costs, result IDs, and deadline.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)
local Types = require(script.Parent.Parent.Types)

local EquipmentRecipes: { [string]: Types.EquipmentRecipe } = {
	elemental_sword_shield_fire = {
		craftingStationId = "basic_crafting_station",
		goldCost = 100,
		materials = { fire_material = 10 },
		resultDefinitionId = "elemental_sword_shield",
		resultFinishId = "fire",
		quantity = 1,
		durationSeconds = 60,
	},
	elemental_sword_shield_water = {
		craftingStationId = "basic_crafting_station",
		goldCost = 100,
		materials = { water_material = 10 },
		resultDefinitionId = "elemental_sword_shield",
		resultFinishId = "water",
		quantity = 1,
		durationSeconds = 60,
	},
	elemental_sword_shield_earth = {
		craftingStationId = "basic_crafting_station",
		goldCost = 100,
		materials = { earth_material = 10 },
		resultDefinitionId = "elemental_sword_shield",
		resultFinishId = "earth",
		quantity = 1,
		durationSeconds = 60,
	},
	elemental_sword_shield_air = {
		craftingStationId = "basic_crafting_station",
		goldCost = 100,
		materials = { air_material = 10 },
		resultDefinitionId = "elemental_sword_shield",
		resultFinishId = "air",
		quantity = 1,
		durationSeconds = 60,
	},
	elemental_sword_shield_light = {
		craftingStationId = "basic_crafting_station",
		goldCost = 100,
		materials = { light_material = 10 },
		resultDefinitionId = "elemental_sword_shield",
		resultFinishId = "light",
		quantity = 1,
		durationSeconds = 60,
	},
	elemental_sword_shield_dark = {
		craftingStationId = "basic_crafting_station",
		goldCost = 100,
		materials = { dark_material = 10 },
		resultDefinitionId = "elemental_sword_shield",
		resultFinishId = "dark",
		quantity = 1,
		durationSeconds = 60,
	},
}

return FreezeUtil.DeepFreeze(EquipmentRecipes)
