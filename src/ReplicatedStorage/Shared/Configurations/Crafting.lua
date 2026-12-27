--!strict
-- ReplicatedStorage/Shared/Configurations/Crafting

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

return FreezeUtil.DeepFreeze({
	receiptVersion = 1,
	maxQueue = 3,
	-- Keep unclaimed output bounded without ever discarding a paid job.
	maxInbox = 60,
	maxResolvedJobs = 32,
	resolutionIntervalSeconds = 1,
})
