--!strict
-- ReplicatedStorage/Shared/Configurations/StudioPlaytest
-- Mock profile contents only. Live starting balances belong to PlayerData.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

return FreezeUtil.DeepFreeze({
	gold = 25_000,
	materialQuantity = 75,
	-- Show two full stacks and a partial stack while leaving room for collection.
	materialOverrides = { fire_material = 235 } :: { [string]: number },
	-- Sample released workers at different XP levels, including both evolution thresholds.
	mythlings = {
		{ typeId = "mythling_0001", level = 6, xp = 0 },
		{ typeId = "mythling_0004", level = 5, xp = 540 },
		{ typeId = "mythling_0007", level = 1, xp = 0 },
		{ typeId = "mythling_0010", level = 3, xp = 180 },
		{ typeId = "mythling_0013", level = 12, xp = 360 },
		{ typeId = "mythling_0016", level = 40, xp = 0 },
	},
	-- Candidates only. StudioSamples grants a result once its whole set is available.
	recipes = {
		"elemental_sword_shield_fire",
		"elemental_sword_shield_water",
		"elemental_sword_shield_earth",
		"elemental_sword_shield_air",
		"elemental_sword_shield_light",
		"elemental_sword_shield_dark",
	},
})
