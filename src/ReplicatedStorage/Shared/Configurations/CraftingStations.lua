--!strict
-- ReplicatedStorage/Shared/Configurations/CraftingStations

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

local definitions: {
	[string]: {
		displayName: string,
		modelName: string,
		interactionAnchorPath: { string },
		promptPosition: Vector3,
		interactionDistanceStuds: number,
	},
} =
	{
		basic_crafting_station = {
			displayName = "Crafting Station",
			modelName = "PB_CraftingStation_Root",
			interactionAnchorPath = {
				"PB_CraftingStation",
				"PB_CraftingStation_Mesh",
				"CraftingPromptAttachment",
			},
			interactionDistanceStuds = 4,
			-- Local to the authored forge mesh, just in front of the work surface.
			promptPosition = Vector3.new(0, -1.5, -2.8),
		},
	}

return FreezeUtil.DeepFreeze(definitions)
