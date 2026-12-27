--!strict
-- ServerStorage/Tests/__tests__/CraftedPotions.spec

local HttpService = game:GetService("HttpService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Inventory = game:GetService("StarterPlayer").StarterPlayerScripts.UI.Screens.Inventory
local Jest = require(script.Parent.Parent.DevPackages.JestGlobals)
local Types = require(Shared.Types)
local Potions = require(Shared.Configurations.CraftedPotions)
local Materials = require(Shared.Configurations.Materials)
local EquipmentRecipes = require(Shared.Configurations.EquipmentRecipes)
local Recipes = require(Shared.Configurations.CraftingRecipes)
local Projection = require(game:GetService("ServerScriptService").Services.DataService.Projection)
local Template = require(game:GetService("ServerStorage").Databases.PlayerDataTemplate)
local Stacks = require(Inventory.ConsumableStacks)
local Art = require(Inventory.PotionArt)
local it, expect = Jest.it, Jest.expect

it("offers one matching potion per element without adding potions to Equipment offers", function()
	local elements: { [string]: boolean } = {}
	for id, potion in Potions do
		local recipe = Recipes[id]
		expect(recipe.resultKind).toBe("Consumable")
		expect(recipe.resultDefinitionId).toBe(id)
		expect(recipe.resultFinishId).toBe(potion.element)
		expect(recipe.quantity).toBe(1)
		expect(recipe.goldCost).toBe(20)
		expect(recipe.durationSeconds).toBe(30)
		expect(recipe.materials).toEqual({ [potion.materialId] = 3 })
		local material = Materials[potion.materialId]
		expect(material.launchEnabled).toBe(true)
		expect(string.lower(material.element or "")).toBe(potion.element)
		expect(elements[potion.element]).toBeNil()
		elements[potion.element] = true
		expect(EquipmentRecipes[id]).toBeNil()
	end
	expect(elements).toEqual({
		fire = true,
		water = true,
		earth = true,
		air = true,
		light = true,
		dark = true,
	})
	for id, recipe in EquipmentRecipes do
		expect(Recipes[id]).toBe(recipe)
	end
end)

it("shows only collected quantities and keeps retained samples separate", function()
	local data: Types.PlayerDoc = HttpService:JSONDecode(HttpService:JSONEncode(Template))
	data.consumables = {
		studio_guard = { quantity = 4 },
		ember_tonic = { quantity = 90 },
	}
	data.discoveredRecipes = { ember_tonic = true }
	local before = Projection.Build(data)
	expect(before.craftedConsumables).toBeNil()
	expect(before.discoveredRecipes).toBeNil()
	expect(Stacks.Build({}, before.consumables, false)).toEqual({})

	local counts = { ember_tonic = 2 }
	data.craftedConsumables = counts
	local view = Projection.Build(data)
	expect(Stacks.Build(view.craftedConsumables, view.consumables, false)).toEqual({
		ember_tonic = { quantity = 2 },
	})
	expect(Stacks.Build(view.craftedConsumables, view.consumables, true)).toEqual({
		ember_tonic = { quantity = 2 },
		studio_guard = { quantity = 4 },
	})
	counts.ember_tonic += 1
	expect(view.craftedConsumables.ember_tonic).toBe(2)
	expect(Projection.Build(data).craftedConsumables.ember_tonic).toBe(3)
end)

it("replaces each potion preview and removes the art for an unrevealed slot", function()
	local image = Instance.new("ImageLabel")
	for id in Potions do
		Art.Render(image, id)
		local view = image:FindFirstChildOfClass("ViewportFrame")
		assert(view, "Crafted potion art missing")
		expect(view:FindFirstChildOfClass("WedgePart") ~= nil).toBe(true)
		Art.Render(image, id)
		expect(image:FindFirstChildOfClass("ViewportFrame")).toBe(view)
		expect(#image:GetChildren()).toBe(1)
	end
	Art.Render(image, nil)
	expect(#image:GetChildren()).toBe(0)
	image:Destroy()
end)
