--!strict
-- ReplicatedStorage/Shared/Configurations/Mythlings

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)
local Types = require(script.Parent.Parent.Types)
local waterCommon = require(script.Parent.MythlingForms).mythling_0004
local Mythlings: { [string]: Types.MythlingDef } = {
	axolotl = {
		displayName = "Stream Axolotl",
		rarity = "Legendary",
		sizeClass = "S",
		zoneRadius = 20,
		fillRate = 10.0,
		drainRate = 10.0,
		description = "A gentle, luminous creature of flowing water that thrives in currents and calms storms within the stream.",
		production = {
			materialId = "essence",
			materialsPerMinute = 1.20,
			baseCapacity = 420,
		},
		variants = {
			regular = {
				model = "Axolotl",
				thumbnail = "rbxassetid://98725818079532",
			},
		},
	},
	mythling_0001 = {
		displayName = "Salennu",
		rarity = "Common",
		sizeClass = "M",
		zoneRadius = 20,
		fillRate = 5.0, -- 20 eligible seconds; one second absent removes one second earned.
		drainRate = 5.0,
		description = "A small salamander-like Fire Mythling with a golden three-plate crest, an ember-orange underside, and a flame-plume tail.",
		production = {
			materialId = "crystal",
			materialsPerMinute = 0.70,
			baseCapacity = 300,
		},
		variants = {
			regular = {
				model = "Salennu",
				thumbnail = "rbxassetid://111265214611913",
				assetIds = {
					mesh = "rbxassetid://71749755955847",
					colorMap = "rbxassetid://85925298077007",
					roughnessMap = "rbxassetid://93154169276908",
					idleAnimation = "rbxassetid://132979692396272",
					walkingAnimation = "rbxassetid://128497795139195",
				},
			},
		},
	},
	mythling_0004 = {
		displayName = "Plipole",
		rarity = waterCommon.rarity,
		sizeClass = "S",
		zoneRadius = 20,
		fillRate = waterCommon.captureProgressPerSecond,
		drainRate = waterCommon.captureDecayPerSecond,
		description = "A little Water Mythling with round toes and a curling tail fin. It bounces twice when happy.",
		production = {
			materialId = "water_material",
			materialsPerMinute = waterCommon.baseYieldPerHour / 60,
			baseCapacity = 300,
		},
		variants = {
			regular = {
				model = "Plipole",
				thumbnail = "rbxthumb://type=Asset&id=82412616144668&w=420&h=420",
				assetIds = {
					model = "rbxassetid://82412616144668",
					mesh = "rbxassetid://101488596915007",
					colorMap = "rbxassetid://125375810803950",
					roughnessMap = "rbxassetid://71839992948014",
					idleAnimation = "rbxassetid://81542128163786",
					walkingAnimation = "rbxassetid://95635899115807",
					happyAnimation = "rbxassetid://139385000867883",
				},
			},
		},
	},
	satyr = {
		displayName = "Shadow Satyr",
		rarity = "Rare",
		sizeClass = "M",
		zoneRadius = 20,
		fillRate = 100 / 35,
		drainRate = 100 / 35,
		description = "A cunning dweller of twilight, dancing between shadows, unseen until its music echoes in silence.",
		production = {
			materialId = "shadow_dust",
			materialsPerMinute = 0.85,
			baseCapacity = 340,
		},
		variants = {
			regular = {
				model = "Satyr",
				thumbnail = "rbxassetid://121639359664798",
			},
		},
	},
}

return FreezeUtil.DeepFreeze(Mythlings)
