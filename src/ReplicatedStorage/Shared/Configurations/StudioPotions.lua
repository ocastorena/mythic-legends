--!strict
-- ReplicatedStorage/Shared/Configurations/StudioPotions
-- Inventory design samples. No recipe, price, combat computation or live definition uses these.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

export type Potion = {
	name: string,
	rarity: string,
	color: string,
	effect: string,
	value: string,
	durationSeconds: number,
	cooldownSeconds: number,
	description: string,
	quantity: number,
	slot: number?,
}

local samples: { [string]: Potion } = {
	studio_stamina = {
		name = "Stamina Potion",
		rarity = "Rare",
		color = "33df8d",
		effect = "Stamina Recovery",
		value = "+20%",
		durationSeconds = 15,
		cooldownSeconds = 30,
		quantity = 12,
		slot = 1,
		description = "Recover Stamina faster while your Shield is lowered.",
	},
	studio_force = {
		name = "Force Potion",
		rarity = "Epic",
		color = "ff5265",
		effect = "Sword Knockback",
		value = "+15%",
		durationSeconds = 10,
		cooldownSeconds = 40,
		quantity = 5,
		description = "Push opponents farther with each unblocked sword hit.",
	},
	studio_speed = {
		name = "Speed Potion",
		rarity = "Rare",
		color = "24cff2",
		effect = "Move Speed",
		value = "+10%",
		durationSeconds = 12,
		cooldownSeconds = 35,
		quantity = 8,
		description = "Move faster while running between Capture Rings.",
	},
	studio_guard = {
		name = "Guard Potion",
		rarity = "Rare",
		color = "558bff",
		effect = "Block Cost",
		value = "−15%",
		durationSeconds = 15,
		cooldownSeconds = 45,
		quantity = 6,
		slot = 2,
		description = "Spend less Stamina when your Shield blocks a hit.",
	},
	studio_recovery = {
		name = "Recovery Potion",
		rarity = "Common",
		color = "ffc036",
		effect = "Stamina per Second",
		value = "+3",
		durationSeconds = 8,
		cooldownSeconds = 30,
		quantity = 10,
		description = "Regain a small amount of Stamina every second.",
	},
	studio_resistance = {
		name = "Resistance Potion",
		rarity = "Epic",
		color = "bd6cff",
		effect = "Knockback Taken",
		value = "−10%",
		durationSeconds = 10,
		cooldownSeconds = 45,
		quantity = 4,
		description = "Reduce how far you slide when struck in the Arena.",
	},
}

return FreezeUtil.DeepFreeze(samples)
