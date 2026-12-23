--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/LaunchMotion
-- Integrate the commanded motion over each simulation step, including a partial last step.

local LaunchMotion = {}

function LaunchMotion.LaunchStep(
	delta: Vector3,
	currentY: number,
	targetY: number,
	elapsed: number,
	duration: number,
	dt: number,
	gravity: number
): Vector3
	if dt <= 0 or elapsed >= duration then
		return Vector3.zero
	end
	local finish = math.min(elapsed + dt, duration)
	local startAngle = math.pi * elapsed / duration
	local endAngle = math.pi * finish / duration
	local change = delta * (0.5 * (math.cos(startAngle) - math.cos(endAngle)))
	-- The floor can cancel a fall partway through the launch. Do not pay
	-- back that downward speed again or undo horizontal body collisions.
	local lift = math.min(change.Y, math.max(0, targetY - currentY))
	return Vector3.new(change.X, lift + gravity * (finish - elapsed), change.Z)
end

-- Integral of full speed followed by a smoothstep brake, in normalized time.
local function slideDistance(t: number, fullFraction: number): number
	if t <= fullFraction then
		return t
	end
	local u = (t - fullFraction) / (1 - fullFraction)
	return fullFraction + (1 - fullFraction) * (u - u ^ 3 + 0.5 * u ^ 4)
end

function LaunchMotion.SlideScale(
	elapsed: number,
	duration: number,
	dt: number,
	fullFraction: number
): number
	if dt <= 0 or elapsed >= duration then
		return 0
	end
	local from = slideDistance(elapsed / duration, fullFraction)
	local to = slideDistance(math.min(1, (elapsed + dt) / duration), fullFraction)
	return (to - from) * duration / dt
end

return table.freeze(LaunchMotion)
