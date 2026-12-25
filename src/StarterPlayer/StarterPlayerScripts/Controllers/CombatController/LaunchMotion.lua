--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/LaunchMotion
-- Integrate the commanded motion over each simulation step, including a partial last step.

local influence =
	require(game:GetService("ReplicatedStorage").Shared.Configurations.CombatRuntime).directionalInfluence
local maxTurn = math.rad(influence.maxDegrees)

local LaunchMotion = {}

-- Take the horizontal heading at impact, independent of the direction of travel.
-- When looking straight up or down the right axis still gives us a heading.
function LaunchMotion.Facing(frame: CFrame): CFrame
	local forward = frame.LookVector * Vector3.new(1, 0, 1)
	if forward.Magnitude < 0.001 then
		forward = -frame.RightVector:Cross(Vector3.yAxis)
	end
	return CFrame.lookAlong(Vector3.zero, forward.Unit)
end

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

-- Roblox reports world-space intent. Keep a held stick relative to the view
-- at the start of the hold, even if the follow camera swings around mid-flight.
function LaunchMotion.InfluenceInput(move: Vector3, view: CFrame, held: CFrame?): (Vector3, CFrame?)
	if move.Magnitude <= influence.deadZone then
		return Vector3.zero, nil
	end
	local right = Vector3.new(view.RightVector.X, 0, view.RightVector.Z)
	if right.Magnitude < 0.001 then
		return Vector3.zero, held
	end
	local current = CFrame.fromMatrix(Vector3.zero, right.Unit, Vector3.yAxis)
	local reference = held or current
	return reference:VectorToWorldSpace(current:VectorToObjectSpace(move)), reference
end

-- Return a horizontal velocity change, never a replacement launch. Project the
-- stick against the original launch so pushing straight back cannot brake it.
function LaunchMotion.InfluenceStep(
	launch: Vector3,
	velocity: Vector3,
	input: Vector3,
	elapsed: number,
	dt: number
): Vector3
	local step = math.min(dt, influence.durationSeconds - elapsed)
	local forward = Vector3.new(launch.X, 0, launch.Z)
	if step <= 0 or forward.Magnitude < 0.001 then
		return Vector3.zero
	end
	forward = forward.Unit
	local right = forward:Cross(Vector3.yAxis)
	local axis = input:Dot(right)
	local amount =
		math.clamp((math.abs(axis) - influence.deadZone) / (1 - influence.deadZone), 0, 1)
	if amount <= 0 then
		return Vector3.zero
	end

	-- Preserve collisions. A stopped, reflected or deflected body must not
	-- get pushed back onto its old path or accelerate through a wall.
	local planar = Vector3.new(velocity.X, 0, velocity.Z)
	local along = planar:Dot(forward)
	if along <= 0 then
		return Vector3.zero
	end
	local angle = math.atan2(planar:Dot(right), along)
	if math.abs(angle) > maxTurn then
		return Vector3.zero
	end
	local turn = math.sign(axis) * amount * maxTurn * step / influence.durationSeconds
	turn = math.clamp(angle + turn, -maxTurn, maxTurn) - angle
	return planar * (math.cos(turn) - 1) + planar:Cross(Vector3.yAxis) * math.sin(turn)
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
