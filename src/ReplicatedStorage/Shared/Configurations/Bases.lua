--!strict
-- ReplicatedStorage/Shared/Configurations/Bases

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)
local UpgradeMaterials = require(script.Parent.UpgradeMaterials)

return FreezeUtil.DeepFreeze({
	initialShrineSlots = 2,
	-- Sequential purchased expansions; the permanent Station never uses these slots.
	buildSlotGrants = { 1, 1, 1, 1 },
	buildSlotUpgradeCosts = {
		{ gold = 10_000, materialQuantity = 50 },
		{ gold = 50_000, materialQuantity = 100 },
		{ gold = 150_000, materialQuantity = 150 },
		{ gold = 500_000, materialQuantity = 200 },
	},
	-- Every expansion pays the same fixed mix, irrespective of the player's Shrine layout.
	expansionMaterialIds = UpgradeMaterials,
	craftingStationId = "basic_crafting_station",
	interactionAnchorPath = { "Collision", "CentralAltar", "BasePromptAttachment" },
	interactionDistanceStuds = 4,
	-- Templates in ServerStorage.ServerAssets.Shrines face local -Z with a ground-level pivot.
	shrineTemplates = { fire_shrine = "FireShrineLevel1" } :: { [string]: string },
	foundationDiameterStuds = 18,
	foundationHeightStuds = 0.16,
})
