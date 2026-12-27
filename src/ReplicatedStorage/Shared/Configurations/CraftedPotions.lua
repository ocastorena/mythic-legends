--!strict
-- ReplicatedStorage/Shared/Configurations/CraftedPotions
-- Collectible potion metadata. Effect descriptions are for Info, not activation rules.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

export type Potion = {
	name: string,
	element: string,
	materialId: string,
	rarity: string,
	color: string,
	effect: string,
	description: string,
}

local potions: { [string]: Potion } = {
	ember_tonic = {
		name = "Ember Tonic",
		element = "fire",
		materialId = "fire_material",
		rarity = "Common",
		color = "ff6925",
		effect = "Briefly speeds up Stamina recovery.",
		description = "Warm even in the heart of winter.",
	},
	tide_elixir = {
		name = "Tide Elixir",
		element = "water",
		materialId = "water_material",
		rarity = "Common",
		color = "24b9ff",
		effect = "Restores a little Stamina.",
		description = "A drop of the ocean beneath the islands.",
	},
	moss_brew = {
		name = "Moss Brew",
		element = "earth",
		materialId = "earth_material",
		rarity = "Common",
		color = "38c979",
		effect = "Briefly strengthens your guard.",
		description = "Brewed from the dew that gathers on the oldest stones.",
	},
	gale_flask = {
		name = "Gale Flask",
		element = "air",
		materialId = "air_material",
		rarity = "Common",
		color = "a9d8f7",
		effect = "Gives your next jump extra height.",
		description = "A tiny breeze whistles inside the bottle.",
	},
	dawn_tonic = {
		name = "Dawn Tonic",
		element = "light",
		materialId = "light_material",
		rarity = "Common",
		color = "ffd452",
		effect = "Lights the path ahead for a short time.",
		description = "The morning sun, sealed in glass.",
	},
	dusk_elixir = {
		name = "Dusk Elixir",
		element = "dark",
		materialId = "dark_material",
		rarity = "Common",
		color = "b157ff",
		effect = "Leaves a short trail of violet sparks.",
		description = "A swirl of mist from the edge of night.",
	},
}

return FreezeUtil.DeepFreeze(potions)
