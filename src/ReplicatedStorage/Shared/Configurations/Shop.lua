--!strict
-- ReplicatedStorage/Shared/Configurations/Shop
-- Publish catalogue/tuning changes at a shared scheduled boundary, never during a period.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

local Shop = {
	epochSeconds = 0,
	refreshSeconds = 3_600,
	materials = {
		{ materialId = "fire_material", stockLimit = 10 },
		{ materialId = "water_material", stockLimit = 10 },
		{ materialId = "earth_material", stockLimit = 10 },
		{ materialId = "air_material", stockLimit = 10 },
		{ materialId = "light_material", stockLimit = 10 },
		{ materialId = "dark_material", stockLimit = 10 },
	},
	rotation = {
		{
			element = "Fire",
			featured = {
				definitionId = "elemental_sword_shield",
				finishId = "fire",
				recipeId = "elemental_sword_shield_fire",
				unitGold = 300,
				stockLimit = 1,
			},
		},
		{
			element = "Water",
			featured = {
				definitionId = "elemental_sword_shield",
				finishId = "water",
				recipeId = "elemental_sword_shield_water",
				unitGold = 300,
				stockLimit = 1,
			},
		},
		{
			element = "Earth",
			featured = {
				definitionId = "elemental_sword_shield",
				finishId = "earth",
				recipeId = "elemental_sword_shield_earth",
				unitGold = 300,
				stockLimit = 1,
			},
		},
		{
			element = "Air",
			featured = {
				definitionId = "elemental_sword_shield",
				finishId = "air",
				recipeId = "elemental_sword_shield_air",
				unitGold = 300,
				stockLimit = 1,
			},
		},
		{
			element = "Light",
			featured = {
				definitionId = "elemental_sword_shield",
				finishId = "light",
				recipeId = "elemental_sword_shield_light",
				unitGold = 300,
				stockLimit = 1,
			},
		},
		{
			element = "Dark",
			featured = {
				definitionId = "elemental_sword_shield",
				finishId = "dark",
				recipeId = "elemental_sword_shield_dark",
				unitGold = 300,
				stockLimit = 1,
			},
		},
	},
}

return FreezeUtil.DeepFreeze(Shop)
