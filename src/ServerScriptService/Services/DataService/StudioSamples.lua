--!strict
-- ServerScriptService/Services/DataService/StudioSamples

local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local Samples = require(Shared.Configurations.StudioPlaytest)
local Potions = require(Shared.Configurations.StudioPotions)
local Recipes = require(Shared.Configurations.EquipmentRecipes)
local EquipmentReadiness = require(Shared.EquipmentReadiness)
local Materials = require(Shared.Configurations.Materials)
local MythlingAvailability =
	require(game:GetService("ServerScriptService").Shared.MythlingAvailability)

local StudioSamples = {}

function StudioSamples.Enabled(isStudio: boolean, override: unknown): boolean
	return isStudio and (override == nil or override == true)
end

-- Called only alongside the first starter grant. Each player gets independent mutable records.
function StudioSamples.Add(data: Types.PlayerDoc, now: number)
	data.currency.gold = Samples.gold
	-- Supply only mock stack quantities. Slot choices live in the Inventory preview.
	if data.consumables == nil then
		local items: { [string]: unknown } = {}
		for id, potion in Potions do
			items[id] = { quantity = potion.quantity }
		end
		data.consumables = items
	end
	for id, material in Materials do
		if material.launchEnabled then
			data.materials[id] =
				{ total = Samples.materialOverrides[id] or Samples.materialQuantity }
		end
	end
	for index, sample in Samples.mythlings do
		if not MythlingAvailability.IsAvailable(sample.typeId, "regular") then
			continue
		end
		data.mythlings[`studio_{sample.typeId}`] = {
			typeId = sample.typeId,
			variantId = "regular",
			claimedAt = math.max(0, math.floor(now) - index),
			level = sample.level,
			xp = sample.xp,
			pendingXp = 0,
		}
	end
	for _, id in Samples.recipes do
		local recipe = Recipes[id]
		if EquipmentReadiness.IsAvailable(recipe.resultDefinitionId, recipe.resultFinishId) then
			data.equipment[`studio_{id}`] = {
				definitionId = recipe.resultDefinitionId,
				finishId = recipe.resultFinishId,
			}
		end
	end
end

return table.freeze(StudioSamples)
