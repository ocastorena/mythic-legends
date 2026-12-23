--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/AttackRecovery
-- A fresh opener has its own input window. Only the linked swipe can shorten cooldown.

local tuning =
	require(game:GetService("ReplicatedStorage").Shared.Configurations.CombatRuntime).attackRecovery

local AttackRecovery = {}

function AttackRecovery.Decide(
	now: number,
	nextStartAt: number,
	ready: boolean,
	releasedAt: number?,
	landing: boolean?
): ("Start" | "Queue")?
	-- A single late tap may span both recovery clocks. The normal deadline
	-- and equipment/Stamina checks still have to pass at dispatch.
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
