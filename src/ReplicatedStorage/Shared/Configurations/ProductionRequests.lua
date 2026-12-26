--!strict
-- ReplicatedStorage/Shared/Configurations/ProductionRequests
-- Shrine collection has its own budget, independent of Base requests.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

return FreezeUtil.DeepFreeze({
	requestBurst = 12,
	requestRefillPerSecond = 4,
})
