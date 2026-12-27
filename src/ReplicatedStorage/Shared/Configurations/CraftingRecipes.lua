--!strict
-- ReplicatedStorage/Shared/Configurations/CraftingRecipes
-- The Station shares one catalogue. Equipment-only consumers keep their original definitions.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)
local Types = require(script.Parent.Parent.Types)
local EquipmentRecipes = require(script.Parent.EquipmentRecipes)
local Potions = require(script.Parent.CraftedPotions)

local recipes: { [string]: Types.EquipmentRecipe } = table.clone(EquipmentRecipes)
for id, potion in Potions do
	assert(not recipes[id], `[CraftingRecipes] Duplicate recipe ID {id}`)
	recipes[id] = {
		craftingStationId = "basic_crafting_station",
		resultKind = "Consumable",
		resultDefinitionId = id,
		resultFinishId = potion.element,
		goldCost = 20,
		materials = { [potion.materialId] = 3 },
		quantity = 1,
		durationSeconds = 30,
	}
end

return FreezeUtil.DeepFreeze(recipes)
