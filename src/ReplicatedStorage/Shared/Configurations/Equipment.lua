--!strict
-- ReplicatedStorage/Shared/Configurations/Equipment

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)
local Types = require(script.Parent.Parent.Types)
local ElementalSwordEffects = require(script.Parent.ElementalSwordEffects)
-- Canonical static metadata for Model-based Arena combat equipment.

-- Client fallbacks and the prototype wooden profiles share one set of tuning values.
local PRESENTATION_DEFAULTS = {
	cooldownSeconds = 1,
	swingDurationSeconds = 0.60,
	-- Cosmetic arm motion only. Guard protects immediately on acceptance.
	raiseSeconds = 0.12,
	lowerSeconds = 0.10,
	lowerTimeoutSeconds = 0.8,
	hitStartFallbackSeconds = 0.22,
	contactWindowSeconds = 0.22,
	launchControlSeconds = 0.1,
	maximumReactionSeconds = 3.5,
	landingRecoverySeconds = 0.2,
}

local Equipment: Types.EquipmentConfiguration = {
	presentationDefaults = PRESENTATION_DEFAULTS,
	combat = {
		-- Time with guard fully lowered to recover one block.
		shieldRechargeSeconds = 3,
		knockbackImmunitySeconds = 0.65,
		arenaHeightAllowanceStuds = 20,
	},

	profiles = {
		wooden_sword = {
			displayName = "Wooden Sword",
			description = "A dependable starter sword for non-lethal Arena knockback.",
			rarity = "Common",
			kind = "PrimaryWeapon",
			equipmentType = "Sword",
			handsRequired = 1,
			modelName = "WoodenSword",
			thumbnail = "",

			cooldownSeconds = PRESENTATION_DEFAULTS.cooldownSeconds,
			swingDurationSeconds = PRESENTATION_DEFAULTS.swingDurationSeconds,
			animationId = "rbxassetid://126682224103556",
			-- Source frames for HitStart and HitEnd. Leave unset for an unmarked clip.
			hitMarkers = { startSeconds = 8 / 30, endSeconds = 10 / 30 },
			hitStartFallbackSeconds = PRESENTATION_DEFAULTS.hitStartFallbackSeconds,
			contactWindowSeconds = PRESENTATION_DEFAULTS.contactWindowSeconds,
			reachStuds = 5.25,
			serverToleranceStuds = 6,
			requireLineOfSight = true,
			planarKnockback = 36,
			verticalKnockback = 48,
			launchControlSeconds = PRESENTATION_DEFAULTS.launchControlSeconds,
			maximumReactionSeconds = PRESENTATION_DEFAULTS.maximumReactionSeconds,
			landingRecoverySeconds = PRESENTATION_DEFAULTS.landingRecoverySeconds,
			airTrailSeconds = 3.5,
			impactSoundId = "rbxassetid://7171761940",
		},

		wooden_shield = {
			displayName = "Wooden Shield",
			description = "A sturdy starter shield that recharges while lowered.",
			rarity = "Common",
			kind = "Shield",
			equipmentType = "Shield",
			modelName = "WoodenShield",
			thumbnail = "",

			shieldCapacity = 3,
			lowerSeconds = PRESENTATION_DEFAULTS.lowerSeconds,
			lowerTimeoutSeconds = PRESENTATION_DEFAULTS.lowerTimeoutSeconds,
			blockArcDegrees = 360,
			raiseAnimationId = "rbxassetid://14022926289",
			holdAnimationId = "rbxassetid://13382364012",
			lowerAnimationId = "rbxassetid://13382274130",
		},
	},
	definitions = {},
}

-- Existing combat consumers still see only the wooden profiles. The complete catalogue is
-- separate until finish-aware combat and authored crafted models are integrated deliberately.
-- These objects add static classification to the same wooden profiles, not replacement copies.
local woodenSword = Equipment.profiles.wooden_sword :: Types.EquipmentDefinition
local woodenShield = Equipment.profiles.wooden_shield :: Types.EquipmentDefinition
local elementalSword: Types.EquipmentDefinition = table.clone(woodenSword)
elementalSword.displayName = "Elemental Sword"
elementalSword.description = "A crafted one-handed sword with a fixed elemental effect."
elementalSword.rarity = "Rare"
elementalSword.stage = 1
elementalSword.modelName = ""
elementalSword.thumbnail = ""
elementalSword.sale = { gold = 25 }
elementalSword.finishes = {
	fire = {
		displayName = "Vulcan Sword",
		description = ElementalSwordEffects.fire_burn.description,
		rarity = "Rare",
		element = "Fire",
		effectId = "fire_burn",
	},
	water = {
		displayName = "Triton Sword",
		description = ElementalSwordEffects.water_slow.description,
		rarity = "Rare",
		element = "Water",
		effectId = "water_slow",
	},
	earth = {
		displayName = "Atlas Sword",
		description = ElementalSwordEffects.earth_root.description,
		rarity = "Rare",
		element = "Earth",
		effectId = "earth_root",
	},
	air = {
		displayName = "Aura Sword",
		description = ElementalSwordEffects.air_knockback.description,
		rarity = "Rare",
		element = "Air",
		effectId = "air_knockback",
	},
	light = {
		displayName = "Sol Sword",
		description = ElementalSwordEffects.light_weaken.description,
		rarity = "Rare",
		element = "Light",
		effectId = "light_weaken",
	},
	dark = {
		displayName = "Nyx Sword",
		description = ElementalSwordEffects.dark_refund.description,
		rarity = "Rare",
		element = "Dark",
		effectId = "dark_refund",
	},
}

local elementalShield: Types.EquipmentDefinition = table.clone(woodenShield)
elementalShield.displayName = "Elemental Shield"
elementalShield.description = "A crafted shield with extra strength for blocking hits."
elementalShield.rarity = "Rare"
elementalShield.stage = 1
elementalShield.modelName = ""
elementalShield.thumbnail = ""
elementalShield.sale = { gold = 25 }
elementalShield.shieldCapacity = 4
elementalShield.finishes = {
	fire = {
		displayName = "Vulcan Shield",
		description = elementalShield.description,
		rarity = "Rare",
		element = "Fire",
	},
	water = {
		displayName = "Triton Shield",
		description = elementalShield.description,
		rarity = "Rare",
		element = "Water",
	},
	earth = {
		displayName = "Atlas Shield",
		description = elementalShield.description,
		rarity = "Rare",
		element = "Earth",
	},
	air = {
		displayName = "Aura Shield",
		description = elementalShield.description,
		rarity = "Rare",
		element = "Air",
	},
	light = {
		displayName = "Sol Shield",
		description = elementalShield.description,
		rarity = "Rare",
		element = "Light",
	},
	dark = {
		displayName = "Nyx Shield",
		description = elementalShield.description,
		rarity = "Rare",
		element = "Dark",
	},
}

Equipment.definitions.wooden_sword = woodenSword
Equipment.definitions.wooden_shield = woodenShield
Equipment.definitions.elemental_sword = elementalSword
Equipment.definitions.elemental_shield = elementalShield

-- One inventory identity points to both existing combat profiles. The finish selects
-- the matching sword and shield together, without introducing another combat tuning table.
-- Release each finish only after its full set is approved. Shared model bindings alone
-- must never enable the other finishes.
local enabledElementalSets: { [string]: boolean } = {
	fire = false,
	water = false,
	earth = false,
	air = false,
	light = false,
	dark = false,
}

local function swordAndShield(
	swordId: string,
	shieldId: string,
	description: string
): Types.EquipmentDefinition
	local sword = Equipment.definitions[swordId]
	local shield = Equipment.definitions[shieldId]
	local set = table.clone(sword)
	set.equipmentType = "Sword & Shield"
	set.components = { sword = swordId, shield = shieldId }
	set.displayName = sword.displayName .. " & Shield"
	set.description = description
	set.modelName = ""
	if sword.sale and shield.sale then
		set.sale = { gold = sword.sale.gold + shield.sale.gold }
	end
	if sword.finishes then
		local finishes: { [string]: Types.EquipmentFinishDef } = {}
		for id, finish in sword.finishes do
			local variant = table.clone(finish)
			variant.displayName = finish.displayName .. " & Shield"
			variant.launchEnabled = enabledElementalSets[id] == true
			finishes[id] = variant
		end
		set.finishes = finishes
	end
	return set
end

Equipment.definitions.wooden_sword_shield = swordAndShield(
	"wooden_sword",
	"wooden_shield",
	"A dependable starter sword and shield for attacking and guarding in the Arena."
)
Equipment.definitions.wooden_sword_shield.launchEnabled = true
Equipment.definitions.elemental_sword_shield = swordAndShield(
	"elemental_sword",
	"elemental_shield",
	"An elemental sword and a matching shield with extra strength for blocking hits."
)

return FreezeUtil.DeepFreeze(Equipment)
