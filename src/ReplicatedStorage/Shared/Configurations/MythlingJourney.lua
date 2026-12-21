--!strict
-- ReplicatedStorage/Shared/Configurations/MythlingJourney

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

return FreezeUtil.DeepFreeze({
	-- Eight radial staircases. The first riser is 155 studs from the Arena center.
	entrances = 8,
	portalDistanceStuds = 153.5,
	walkStudsPerSecond = 4,
	turnSeconds = 0.32,
	accelerationSeconds = 0.4,
	openSeconds = 0.4,
	crossSeconds = 0.8,
	closeSeconds = 0.4,
	sparkSeconds = 0.45,
	whoosh = "rbxassetid://9125646918",
})
