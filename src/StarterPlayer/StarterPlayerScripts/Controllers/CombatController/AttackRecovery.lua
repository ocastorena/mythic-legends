--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/AttackRecovery
-- A fresh attack has its own input window. Only linked attacks can shorten cooldown.

local tuning =
	require(game:GetService("ReplicatedStorage").Shared.Configurations.CombatRuntime).attackRecovery

local AttackRecovery = {}

-- A queued opener has the same two available follow-ups as a playing opener.
function AttackRecovery.CanQueueCut(move: "Opener" | "Sweep", queuedCuts: number): boolean
	return queuedCuts < (if move == "Opener" then 2 else 1)
end

-- Keep an accepted tap through the matching voluntary release. A slow round
-- trip can outlast the normal input buffer even when the player tapped on time.
function AttackRecovery.QueueDeadline(now: number, loweringUntil: number?): number
	return math.max(now + tuning.maxWaitSeconds, loweringUntil or now)
end

function AttackRecovery.Decide(
	now: number,
	nextStartAt: number,
	ready: boolean,
	releasedAt: number?,
	landing: boolean?
): ("Start" | "Queue")?
	-- A single late tap may span both recovery clocks. The normal deadline
	-- and equipment checks still have to pass at dispatch.
	if landing then
		return if nextStartAt < now + tuning.maxWaitSeconds then "Queue" else nil
	end
	if now < nextStartAt - tuning.bufferSeconds then
		return nil
	end
	if ready then
		return if now >= nextStartAt then "Start" else "Queue"
	end
	-- Never bank an attack while holding guard or during a forced guard break.
	if releasedAt and now < releasedAt + tuning.maxWaitSeconds then
		return "Queue"
	end
	return nil
end

return table.freeze(AttackRecovery)
