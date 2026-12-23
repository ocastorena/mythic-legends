--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/LaunchAnimation
-- Time the visual turn from motion on this client, independent of the hit receipt time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local timing = runtime.launchAnimation

local LaunchAnimation = {}

export type Flight = {
	axis: Vector3,
	planar: Vector3,
	airTime: number,
	travelTime: number,
	phase: number,
	descentSpeed: number,
	landed: boolean,
	hardLanding: boolean,
	posing: boolean,
	floorY: number?,
	reduced: boolean,
}

function LaunchAnimation.new(planar: Vector3, reduced: boolean): Flight
	return {
		axis = -planar.Unit:Cross(Vector3.yAxis),
		planar = planar,
		airTime = 0,
		travelTime = 0,
		phase = 0,
		descentSpeed = 0,
		landed = false,
		hardLanding = false,
		posing = false,
		floorY = nil,
		reduced = reduced,
	}
end

-- Remote avatars can remain still after a hit and then catch up in a few
-- frames. Sample that movement even when the reported velocity is stale.
function LaunchAnimation.ObserveStep(
	flight: Flight,
	dt: number,
	delta: Vector3,
	velocity: Vector3
): (number, Vector3)
	if dt <= 0 then
		return 0, velocity
	end
	local along = delta:Dot(flight.planar) / flight.planar:Dot(flight.planar)
	-- Compare total progress. A batch of replicated movement can include
	-- time we have already animated while waiting for the next sample.
	flight.travelTime = (if flight.airTime > 0 then flight.travelTime else 0) + along
	local observedY = delta.Y / dt
	if math.abs(velocity.Y) < 2 or (observedY < -2 and along > dt * 1.5) then
		velocity = Vector3.new(velocity.X, observedY, velocity.Z)
	end
	return math.max(dt, flight.travelTime - flight.airTime), velocity
end

function LaunchAnimation.HasLift(
	flight: Flight,
	velocity: Vector3,
	spin: Vector3,
	upY: number
): boolean
	-- Other bodies can cut the launch short or reverse the spin. A tipped
	-- torso can also be the first sample after the replicated apex.
	if upY < 0.97 and math.abs(velocity.Y) > 2 then
		return true
	end
	-- An ordinary jump before replication has neither tumble nor launch speed.
	return velocity.Y > 2
		and (
			spin:Dot(flight.axis) > 1
			or velocity:Dot(flight.planar) >= 0.8 * flight.planar:Dot(flight.planar)
		)
end

function LaunchAnimation.Advance(
	flight: Flight,
	dt: number,
	verticalSpeed: number,
	clearance: number?,
	gravity: number
)
	flight.airTime += dt
	-- The controller brakes before impact. The contact frame alone looks
	-- like a short drop even after a full-speed launch.
	flight.descentSpeed = math.max(flight.descentSpeed, -verticalSpeed)
	local phase = flight.airTime / timing.turnSeconds
	-- Unfold sooner over a raised floor. Never unwind if the floor drops away.
	if clearance and verticalSpeed < 0 and gravity > 0 then
		local speed = -verticalSpeed
		local distance = math.max(0, clearance)
		local remaining = 2 * distance / (speed + math.sqrt(speed * speed + 2 * gravity * distance))
		phase = math.max(phase, 1 - remaining / timing.turnSeconds)
	end
	flight.phase = math.clamp(phase, flight.phase, 1)
end

-- A local recovery can start on a moving support. End the pose and ribbon
-- there too, but only a fixed floor can place the dust and spatial cue.
function LaunchAnimation.TouchDown(
	flight: Flight,
	verticalSpeed: number,
	floorY: number?,
	confirmedHard: boolean?
): boolean
	if flight.landed then
		return false
	end
	if
		confirmedHard == nil and (floorY == nil or flight.descentSpeed <= 2 or verticalSpeed > 2)
	then
		return false
	end
	flight.landed = true
	flight.hardLanding = if confirmedHard ~= nil
		then confirmedHard
		else flight.descentSpeed >= runtime.landing.hardDescentSpeed
	flight.floorY = floorY
	return true
end

return table.freeze(LaunchAnimation)
