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

function LandingRecovery.Duration(recoverySeconds: number, hard: boolean): number
	return if hard
		then math.max(landing.settleSeconds, recoverySeconds)
		else math.min(landing.lightRecoverySeconds, recoverySeconds)
end

-- Slow only as much as the distance to the floor allows. Snapping to the
-- contact speed a whole step above the ground makes fast falls hang in the air.
function LandingRecovery.Descent(
	speed: number,
	clearance: number,
	dt: number,
	gravity: number
): number
	if dt <= 0 then
		return speed
	end
	local distance = clearance - landing.supportAllowanceStuds * 0.5
	local approach = distance / dt - 0.5 * gravity * dt
	return math.max(speed, -math.max(landing.contactDescentSpeed, approach))
end

-- Fade the remaining slide over the tail of a supported hard landing.
-- Use a ratio so friction and contacts that have already slowed it are preserved.
function LandingRecovery.SkidScale(state: State, dt: number): number
	local elapsed = state.contactTime
	local tail = landing.skidBrakeSeconds
	if not state.hard or not elapsed or dt <= 0 or tail <= 0 then
		return 1
	end
	local remaining = LandingRecovery.Duration(state.recoverySeconds, true) - elapsed
	if remaining <= 0 then
		return 0
	end
	local function weight(seconds: number): number
		local t = math.clamp(seconds / tail, 0, 1)
		return t * t * (3 - 2 * t)
	end
	return weight(remaining - dt) / weight(remaining)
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
	return elapsed >= LandingRecovery.Duration(state.recoverySeconds, state.hard)
end

return table.freeze(LandingRecovery)
