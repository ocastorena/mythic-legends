--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/LandingRecovery
-- Prediction opens the input window. Only observed support advances recovery.

local landing =
	require(game:GetService("ReplicatedStorage").Shared.Configurations.CombatRuntime).landing

local LandingRecovery = {}
export type Phase = "Flight" | "Landing"
export type State = {
	phase: Phase,
	hard: boolean,
	contactTime: number?,
	recoverySeconds: number,
}

function LandingRecovery.New(recoverySeconds: number): State
	return {
		phase = "Flight",
		hard = false,
		contactTime = nil,
		recoverySeconds = math.max(0, recoverySeconds),
	}
end

function LandingRecovery.LookAhead(verticalSpeed: number, gravity: number): number
	if verticalSpeed >= 0 then
		return 0
	end
	local time = landing.bufferSeconds
	return -verticalSpeed * time + 0.5 * gravity * time * time
end

-- A fast descent is braked before contact. Remember its severity even if the
-- post-simulation velocity is already zero or the character briefly rebounds.
function LandingRecovery.Step(
	state: State,
	dt: number,
	verticalSpeed: number,
	approaching: boolean,
	supported: boolean
): boolean
	if not state.contactTime and verticalSpeed <= -landing.hardDescentSpeed then
		state.hard = true
	end
	if not supported then
		-- A skid over an edge invalidates the old input, even if another floor is close.
		state.phase = if approaching and not state.contactTime then "Landing" else "Flight"
		state.contactTime = nil
		return false
	end
	state.phase = "Landing"
	local elapsed = if state.contactTime then state.contactTime + math.max(dt, 0) else 0
	state.contactTime = elapsed
	local duration = if state.hard
		then math.max(landing.settleSeconds, state.recoverySeconds)
		else math.min(landing.lightRecoverySeconds, state.recoverySeconds)
	return elapsed >= duration
end

return table.freeze(LandingRecovery)
