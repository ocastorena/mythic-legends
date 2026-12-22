--!strict
-- ReplicatedStorage/Shared/Configurations/StudioPlaytest
-- Mock profile contents only. Live starting balances belong to PlayerData.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

return FreezeUtil.DeepFreeze({
	gold = 25_000,
	materialQuantity = 75,
	-- Show two full stacks and a partial stack while leaving room for collection.
	materialOverrides = { fire_material = 235 } :: { [string]: number },
	-- A mix of new, nearly ready, and evolution-ready workers with authored portraits.
	mythlings = {
		{ typeId = "mythling_0001", level = 6, xp = 0 },
		{ typeId = "mythling_0004", level = 5, xp = 540 },
		{ typeId = "mythling_0007", level = 1, xp = 0 },
		{ typeId = "mythling_0010", level = 3, xp = 180 },
		{ typeId = "mythling_0013", level = 12, xp = 360 },
		{ typeId = "mythling_0016", level = 40, xp = 0 },
	},
	-- Reuse recipe results without spending ingredients or starting jobs.
	recipes = {
		"elemental_sword_fire",
		"elemental_sword_water",
		"elemental_sword_earth",
		"elemental_sword_air",
		"elemental_sword_light",
		"elemental_sword_dark",
		"elemental_shield_fire",
		"elemental_shield_water",
	},
})
