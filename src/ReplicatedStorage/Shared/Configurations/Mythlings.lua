--!strict
-- ReplicatedStorage/Shared/Configurations/Mythlings

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)
local Types = require(script.Parent.Parent.Types)
local forms = require(script.Parent.MythlingForms)
local fireCommon = forms.mythling_0001
local fireRare = forms.mythling_0002
local waterCommon = forms.mythling_0004
local earthCommon = forms.mythling_0007
local airCommon = forms.mythling_0010
local lightCommon = forms.mythling_0013
local darkCommon = forms.mythling_0016

local Mythlings: { [string]: Types.MythlingDef } = {
	mythling_0001 = {
		launchEnabled = true,
		displayName = "Sparcub",
		rarity = fireCommon.rarity,
		sizeClass = "S",
		zoneRadius = 20,
		fillRate = fireCommon.captureProgressPerSecond,
		drainRate = fireCommon.captureDecayPerSecond,
		description = "A golden Fire Mythling with a swept-back flame crest and a blazing tail. It lifts both front paws when it celebrates.",
		-- Preserve the prototype stand output for existing Fire copies.
		production = {
			materialId = "crystal",
			materialsPerMinute = 0.70,
			baseCapacity = 300,
		},
		variants = {
			regular = {
				model = "Sparcub",
				thumbnail = "rbxassetid://109710528155472",
				assetIds = {
					model = "rbxassetid://125702061327887",
					mesh = "rbxassetid://95618830786657",
					colorMap = "rbxassetid://84823387080865",
					roughnessMap = "rbxassetid://125211552475926",
					idleAnimation = "rbxassetid://88414098505391",
					walkingAnimation = "rbxassetid://137003539492005",
					happyAnimation = "rbxassetid://79556686274187",
				},
			},
		},
	},
	mythling_0002 = {
		launchEnabled = true,
		displayName = "Flarecrest",
		rarity = fireRare.rarity,
		sizeClass = "S",
		zoneRadius = 20,
		fillRate = fireRare.captureProgressPerSecond,
		drainRate = fireRare.captureDecayPerSecond,
		description = "A scarlet Fire Mythling with a sweeping golden crest. Its tail flame flickers as it leaps for joy.",
		production = {
			materialId = "fire_material",
			materialsPerMinute = fireRare.baseYieldPerHour / 60,
			baseCapacity = 300,
		},
		variants = {
			regular = {
				model = "Flarecrest",
				thumbnail = "rbxassetid://139216530449371",
				assetIds = {
					model = "rbxassetid://72158414359508",
					mesh = "rbxassetid://115621825049032",
					colorMap = "rbxassetid://140407223453329",
					roughnessMap = "rbxassetid://119261253465357",
					idleAnimation = "rbxassetid://113601385018341",
					walkingAnimation = "rbxassetid://93285978340025",
					happyAnimation = "rbxassetid://130853846546184",
				},
			},
		},
	},
	mythling_0004 = {
		launchEnabled = true,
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
				thumbnail = "rbxassetid://102066414331960",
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
	mythling_0007 = {
		launchEnabled = true,
		displayName = "Spriglet",
		rarity = earthCommon.rarity,
		sizeClass = "S",
		zoneRadius = 20,
		fillRate = earthCommon.captureProgressPerSecond,
		drainRate = earthCommon.captureDecayPerSecond,
		description = "A spotted Earth Mythling with two leafy sprouts and long, floppy ears. Its ears lift when it leaps for joy.",
		production = {
			materialId = "earth_material",
			materialsPerMinute = earthCommon.baseYieldPerHour / 60,
			baseCapacity = 300,
		},
		variants = {
			regular = {
				model = "Spriglet",
				thumbnail = "rbxassetid://132468869704491",
				assetIds = {
					model = "rbxassetid://86023085079510",
					mesh = "rbxassetid://74492141673691",
					colorMap = "rbxassetid://93759725890624",
					roughnessMap = "rbxassetid://100965268084838",
					idleAnimation = "rbxassetid://114352461446696",
					walkingAnimation = "rbxassetid://123996658410857",
					happyAnimation = "rbxassetid://94982580733283",
				},
			},
		},
	},
	mythling_0010 = {
		launchEnabled = true,
		displayName = "Fiffi",
		rarity = airCommon.rarity,
		sizeClass = "S",
		zoneRadius = 20,
		fillRate = airCommon.captureProgressPerSecond,
		drainRate = airCommon.captureDecayPerSecond,
		description = "A sky-blue Air Mythling with a spiral tail. Its striped fins fan out when it celebrates.",
		production = {
			materialId = "air_material",
			materialsPerMinute = airCommon.baseYieldPerHour / 60,
			baseCapacity = 300,
		},
		variants = {
			regular = {
				model = "Fiffi",
				thumbnail = "rbxassetid://135329432087218",
				assetIds = {
					model = "rbxassetid://85719309337351",
					mesh = "rbxassetid://102385173669720",
					colorMap = "rbxassetid://130775147567232",
					roughnessMap = "rbxassetid://95014339920367",
					idleAnimation = "rbxassetid://138177960497727",
					walkingAnimation = "rbxassetid://121113639365547",
					happyAnimation = "rbxassetid://123319733467902",
				},
			},
		},
	},
	mythling_0013 = {
		launchEnabled = true,
		displayName = "Glimpup",
		rarity = lightCommon.rarity,
		sizeClass = "S",
		zoneRadius = 20,
		fillRate = lightCommon.captureProgressPerSecond,
		drainRate = lightCommon.captureDecayPerSecond,
		description = "A golden Light Mythling with leaf patterns on its ears. The curled tips bounce with every step.",
		production = {
			materialId = "light_material",
			materialsPerMinute = lightCommon.baseYieldPerHour / 60,
			baseCapacity = 300,
		},
		variants = {
			regular = {
				model = "Glimpup",
				thumbnail = "rbxassetid://122040175497483",
				assetIds = {
					model = "rbxassetid://90928460021705",
					mesh = "rbxassetid://82715772189269",
					colorMap = "rbxassetid://119100171817713",
					roughnessMap = "rbxassetid://73433192116457",
					idleAnimation = "rbxassetid://80394242768111",
					walkingAnimation = "rbxassetid://104989419938459",
					happyAnimation = "rbxassetid://73852776609225",
				},
			},
		},
	},
	mythling_0016 = {
		launchEnabled = true,
		displayName = "Mewisp",
		rarity = darkCommon.rarity,
		sizeClass = "S",
		zoneRadius = 20,
		fillRate = darkCommon.captureProgressPerSecond,
		drainRate = darkCommon.captureDecayPerSecond,
		description = "A violet Dark Mythling with a golden crescent on its forehead. Both tail tips flick as it jumps for joy.",
		production = {
			materialId = "dark_material",
			materialsPerMinute = darkCommon.baseYieldPerHour / 60,
			baseCapacity = 300,
		},
		variants = {
			regular = {
				model = "Mewisp",
				thumbnail = "rbxassetid://109974789605166",
				assetIds = {
					model = "rbxassetid://78143694072315",
					mesh = "rbxassetid://72441213397013",
					colorMap = "rbxassetid://121242175195639",
					roughnessMap = "rbxassetid://124757202010122",
					idleAnimation = "rbxassetid://76655800178649",
					walkingAnimation = "rbxassetid://132934162143233",
					happyAnimation = "rbxassetid://93649699648449",
				},
			},
		},
	},
	-- Retain legacy Inventory and production metadata for saved copies without enabling spawns.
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
