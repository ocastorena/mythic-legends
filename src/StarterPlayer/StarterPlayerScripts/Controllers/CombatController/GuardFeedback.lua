--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/GuardFeedback
-- Presentation only. A paid block and a guard break both come from Combat.Impact.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local guard = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).guard

local GuardFeedback = {}

export type Recoil = {
	elapsed: number,
	settle: number,
	duration: number,
	reduced: boolean,
}

function GuardFeedback.new(reduced: boolean): Recoil
	return { elapsed = 0, settle = 0, duration = guard.blockRecoilSeconds, reduced = reduced }
end

-- A stationary block has zero launch velocity. Use the incoming side of
-- the field for sparks and rim flex, even if the attacker has moved away.
function GuardFeedback.Direction(center: CFrame, contact: Vector3?, attacker: Vector3?): Vector3
	local flat = Vector3.new(1, 0, 1)
	if contact then
		local inward = (center.Position - contact) * flat
		if inward.Magnitude > 0.01 then
			return inward.Unit
		end
	end
	if attacker then
		local incoming = (center.Position - attacker) * flat
		if incoming.Magnitude > 0.01 then
			return incoming.Unit
		end
	end
	local back = -center.LookVector * flat
	return if back.Magnitude > 0.01 then back.Unit else Vector3.zAxis
end

-- The arm recoils after hit-stop regardless of the defender's position.
-- Only a released guard at rest needs a short blend back to idle.
function GuardFeedback.Advance(recoil: Recoil, dt: number, releasedAtRest: boolean): boolean
	if recoil.elapsed >= recoil.duration then
		recoil.settle = math.min(1, recoil.settle + dt / (recoil.duration * 0.5))
		return not releasedAtRest or recoil.settle >= 1
	end
	recoil.elapsed = math.min(recoil.duration, recoil.elapsed + dt)
	return recoil.elapsed >= recoil.duration and not releasedAtRest
end

return table.freeze(GuardFeedback)
