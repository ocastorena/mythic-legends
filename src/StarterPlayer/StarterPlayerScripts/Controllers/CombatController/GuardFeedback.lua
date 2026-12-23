--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/GuardFeedback
-- Presentation only. A paid block and a guard break both come from Combat.Impact.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local guard = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).guard

local GuardFeedback = {}

export type Slide = {
	elapsed: number,
	age: number,
	duration: number,
	reduced: boolean,
}

function GuardFeedback.LastBlock(stamina: number, cost: number, minimum: number): boolean
	return stamina >= minimum and stamina - cost < minimum
end

function GuardFeedback.new(duration: number, reduced: boolean): Slide
	return { elapsed = 0, age = 0, duration = duration, reduced = reduced }
end

-- Remote motion often arrives after the sound and flash. Hold the brace until
-- the first forward sample, then catch up if several positions arrived at once.
function GuardFeedback.Advance(
	slide: Slide,
	dt: number,
	displacement: Vector3,
	velocity: Vector3,
	planar: Vector3
): boolean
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
	return slide.elapsed >= slide.duration
end

-- Spend the first part of the ripple on the clang, the rest on the skid.
function GuardFeedback.Ripple(slide: Slide): number
	local opening = math.min(1, slide.age / guard.rippleOpenSeconds)
	return 0.36 * opening + 0.64 * (slide.elapsed / slide.duration)
end

return table.freeze(GuardFeedback)
