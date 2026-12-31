--!strict
-- ReplicatedStorage/Shared/Configurations/Production

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

return FreezeUtil.DeepFreeze({
	batchIntervalSeconds = 1,
	baseXpPerSecond = 1,
	onlineCheckpointIntervalSeconds = 30,
	-- Check cached deadlines only. A profile write requires a due Material or regular checkpoint.
	deadlineCheckIntervalSeconds = 0.25,
})
