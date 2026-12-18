--!strict
-- ReplicatedStorage/Shared/Configurations/Mythlings

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)
local Types = require(script.Parent.Parent.Types)
local forms = require(script.Parent.MythlingForms)
local fireCommon = forms.mythling_0001
local waterCommon = forms.mythling_0004
local earthCommon = forms.mythling_0007

local Mythlings: { [string]: Types.MythlingDef } = {
	mythling_0001 = {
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
				thumbnail = "rbxthumb://type=Asset&id=125702061327887&w=420&h=420",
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
	mythling_0007 = {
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
				thumbnail = "rbxthumb://type=Asset&id=86023085079510&w=420&h=420",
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
}

return FreezeUtil.DeepFreeze(Mythlings)
