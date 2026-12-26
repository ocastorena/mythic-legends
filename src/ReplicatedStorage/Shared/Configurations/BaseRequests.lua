--!strict
-- ReplicatedStorage/Shared/Configurations/BaseRequests
-- Shared admission for Base and Shrine views and actions.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

return FreezeUtil.DeepFreeze({
	requestBurst = 12,
	requestRefillPerSecond = 4,
})
