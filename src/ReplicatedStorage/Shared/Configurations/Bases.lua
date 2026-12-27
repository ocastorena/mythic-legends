--!strict
-- ReplicatedStorage/Shared/Configurations/Bases

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

return FreezeUtil.DeepFreeze({
	initialShrineSlots = 2,
	-- Sequential purchased expansions; the permanent Station never uses these slots.
	buildSlotGrants = { 1, 1, 1, 1 },
	-- Gold per additional slot, in purchase order.
	buildSlotUpgradeCosts = { 10_000, 50_000, 150_000, 500_000 },
	craftingStationId = "basic_crafting_station",
	interactionAnchorPath = { "Collision", "CentralAltar", "BasePromptAttachment" },
	interactionDistanceStuds = 4,
	-- Templates in ServerStorage.ServerAssets.Shrines face local -Z with a ground-level pivot.
	shrineTemplates = {
		fire_shrine = "FireShrineLevel1",
		water_shrine = "WaterShrineLevel1",
	} :: { [string]: string },
	foundationDiameterStuds = 18,
	foundationHeightStuds = 0.16,
})
