--!strict
-- ReplicatedStorage/Shared/Configurations/Bases

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

return FreezeUtil.DeepFreeze({
	initialShrineSlots = 1,
	-- Only the first pair is available for new Bases. Keep larger saved layouts usable.
	shrineSlotsByStage = { 2, 4, 6 },
	-- Sequential purchased expansions; the permanent Station never uses these slots.
	buildSlotGrants = { 1, 1, 1, 1, 1 },
	-- Gold per additional slot, in purchase order.
	buildSlotUpgradeCosts = { 10_000, 10_000, 50_000, 150_000, 500_000 },
	craftingStationId = "basic_crafting_station",
	-- Shared by the main altar, individual Shrines and the Crafting Station.
	menuPromptHoldSeconds = 1,
	interactionAnchorPath = { "Collision", "CentralAltar", "BasePromptAttachment" },
	interactionDistanceStuds = 4,
	-- Templates in ServerStorage.ServerAssets.Shrines face local -Z with a ground-level pivot.
	shrineTemplates = {
		fire_shrine = "FireShrineLevel1",
		water_shrine = "WaterShrineLevel1",
		earth_shrine = "EarthShrineLevel1",
		air_shrine = "AirShrineLevel1",
	} :: { [string]: string },
	-- ShrineWorkerPads positions and perch dimensions were measured at this model scale.
	shrinePadReferenceScale = 12,
	foundationDiameterStuds = 18,
	foundationHeightStuds = 0.16,
})
