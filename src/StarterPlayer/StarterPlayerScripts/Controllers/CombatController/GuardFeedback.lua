--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/GuardFeedback
-- Presentation only. A paid block and a guard break both come from Combat.Impact.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local guard = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).guard

local GuardFeedback = {}

export type Slide = {
	elapsed: number,
	settle: number,
	age: number,
	duration: number,
	reduced: boolean,
}

function GuardFeedback.new(duration: number, reduced: boolean): Slide
	return { elapsed = 0, settle = 0, age = 0, duration = duration, reduced = reduced }
end

-- Remote motion often arrives after the sound and flash. Hold the brace until
-- the first forward sample, then catch up if several positions arrived at once.
function GuardFeedback.Advance(
	slide: Slide,
	dt: number,
	displacement: Vector3,
	velocity: Vector3,
	planar: Vector3,
	releasedAtRest: boolean?
): boolean
	-- The Animator takes a few frames to leave its run cycle after a skid.
	-- Only a stationary, lowered guard needs this visual handoff.
	if slide.elapsed >= slide.duration then
		slide.settle = math.min(1, slide.settle + dt / (slide.duration * 0.5))
		return not releasedAtRest or slide.settle >= 1
	end
	slide.age += dt
	local speed = planar.Magnitude
	local along = displacement:Dot(planar.Unit)
	if
		slide.elapsed > 0
		or along > 0.2
		or velocity:Dot(planar.Unit) > speed * 0.5
		or slide.age >= guard.slideWaitSeconds
	then
		slide.elapsed = math.min(slide.duration, math.max(slide.elapsed + dt, along / speed))
	end
	return slide.elapsed >= slide.duration and not releasedAtRest
end

-- Spend the first part of the ripple on the clang, the rest on the skid.
function GuardFeedback.Ripple(slide: Slide): number
	local opening = math.min(1, slide.age / guard.rippleOpenSeconds)
	return 0.36 * opening + 0.64 * (slide.elapsed / slide.duration)
end

return table.freeze(GuardFeedback)
