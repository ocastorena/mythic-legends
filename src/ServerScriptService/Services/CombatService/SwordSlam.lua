--!strict
-- ServerScriptService/Services/CombatService/SwordSlam
-- Track one takeoff and its first supported landing independently of input arrival.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local tuning = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).swordSlam
local EarthLanding = require(script.Parent.EarthLanding)

local SwordSlam = {}

export type Jump = { used: boolean, landedAt: number?, position: Vector3? }
export type State = {
	jump: Jump?,
	launchUntil: number?,
	launchAirborne: boolean?,
	airHeight: number?,
	airTime: number?,
}

function SwordSlam.Launched(state: State, deadline: number)
	-- Launch physics arrive from the owning client after the accepted hit.
	state.jump = nil
	state.launchUntil = deadline
	state.launchAirborne = false
	state.airHeight, state.airTime = nil, nil
end

function SwordSlam.IsRising(
	state: State,
	now: number,
	motion: Enum.HumanoidStateType,
	height: number,
	velocityY: number
): boolean
	local airborne = motion == Enum.HumanoidStateType.Jumping
		or motion == Enum.HumanoidStateType.Freefall
	if state.launchUntil or not airborne then
		state.airHeight, state.airTime = nil, nil
		return state.launchUntil ~= nil and velocityY >= tuning.minRiseSpeed
	end

	-- The server can see the root climbing while replicated velocity is still zero.
	-- Compare only consecutive airborne samples, never the step off a ledge.
	local lastHeight, lastTime = state.airHeight, state.airTime
	state.airHeight, state.airTime = height, now
	if velocityY ~= 0 or not lastHeight or not lastTime then
		return velocityY >= tuning.minRiseSpeed
	end
	local elapsed = now - lastTime
	return elapsed > 0
		and elapsed <= tuning.replicationGraceSeconds
		and height - lastHeight >= tuning.minRiseSpeed * elapsed
end

function SwordSlam.IsSupported(
	sample: EarthLanding.Observation,
	motion: Enum.HumanoidStateType
): boolean
	-- A replicated landing can settle upward for several frames after the
	-- floor probe and Humanoid agree. Do not wait for an exact zero velocity.
	return sample.supported
		or (
			not sample.airborne
			and (
				motion == Enum.HumanoidStateType.Running
				or motion == Enum.HumanoidStateType.Landed
			)
		)
end

function SwordSlam.Observe(
	state: State,
	now: number,
	rising: boolean,
	supported: boolean,
	position: Vector3
)
	if state.launchUntil then
		if rising then
			state.launchAirborne = true
		elseif supported and (state.launchAirborne or now >= state.launchUntil) then
			state.launchUntil = nil
		end
		return
	end

	local jump = state.jump
	if rising then
		if not jump or jump.landedAt then
			state.jump = { used = false }
		end
	elseif jump then
		if jump.landedAt then
			-- Allow a reliable request to trail its replicated physics briefly.
			if now > jump.landedAt + tuning.replicationGraceSeconds then
				state.jump = nil
			end
		elseif supported then
			jump.landedAt = now
			jump.position = position
		end
	end
end

function SwordSlam.CanStart(jump: Jump, now: number): boolean
	return not jump.used
		and (jump.landedAt == nil or now <= jump.landedAt + tuning.replicationGraceSeconds)
end

function SwordSlam.InRange(position: Vector3, target: Vector3): boolean
	local offset = target - position
	return math.abs(offset.Y) <= tuning.heightToleranceStuds
		and offset.X ^ 2 + offset.Z ^ 2 <= tuning.radiusStuds ^ 2
end

return table.freeze(SwordSlam)
