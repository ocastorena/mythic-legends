--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/LaunchAnimation
-- Time the recoil from motion on this client, independent of the hit receipt time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local timing = runtime.launchAnimation

local LaunchAnimation = {}

export type Flight = {
	move: SharedTypes.SwordMove,
	axis: Vector3,
	planar: Vector3,
	airTime: number,
	travelTime: number,
	stillTime: number,
	phase: number,
	descentSpeed: number,
	landed: boolean,
	hardLanding: boolean,
	posing: boolean,
	floorY: number?,
	reduced: boolean,
}

function LaunchAnimation.new(planar: Vector3, reduced: boolean, move: unknown?): Flight
	return {
		move = if move == "Opener" or move == "Sweep" then move else "Finisher",
		axis = -planar.Unit:Cross(Vector3.yAxis),
		planar = planar,
		airTime = 0,
		travelTime = 0,
		stillTime = 0,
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
	-- A batched jump can cover several frames of walking in one update.
	-- Include the stationary frames when estimating its speed from position.
	local interval = flight.stillTime + dt
	flight.stillTime = if flight.airTime == 0 and delta.Magnitude < 0.001 then interval else 0
	local observedY = delta.Y / dt
	if flight.airTime == 0 and velocity.Magnitude < 2 then
		velocity = delta / interval
	elseif math.abs(velocity.Y) < 2 or (observedY < -2 and along > dt * 1.5) then
		velocity = Vector3.new(velocity.X, observedY, velocity.Z)
	end
	return math.max(dt, flight.travelTime - flight.airTime), velocity
end

function LaunchAnimation.HasLift(flight: Flight, velocity: Vector3, platformStand: boolean): boolean
	-- The launch controller can lift a defender pinned against another body.
	-- If its state hasn't replicated yet, require outgoing launch speed to
	-- distinguish a preceding jump. The first sample can be past the apex.
	return math.abs(velocity.Y) > 2
		and (platformStand or velocity:Dot(flight.planar) >= 0.8 * flight.planar:Dot(flight.planar))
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
	-- A short flinch starts on release. Remote interpolation can skip its
	-- entire lift, so don't estimate its progress from walking distance.
	if flight.move ~= "Finisher" then
		flight.phase = math.min(1, flight.airTime / timing.recoilSeconds)
		return
	end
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
	if confirmedHard == nil then
		if floorY == nil or verticalSpeed > 2 then
			return false
		end
		-- Replication can skip the entire low arc. Once the flinch has
		-- played, a stationary defender on a floor can release the pose.
		local settled = flight.move ~= "Finisher"
			and flight.phase == 1
			and math.abs(verticalSpeed) <= 2
		if flight.descentSpeed <= 2 and not settled then
			return false
		end
	end
	flight.landed = true
	flight.hardLanding = if confirmedHard ~= nil
		then confirmedHard
		else flight.descentSpeed >= runtime.landing.hardDescentSpeed
	flight.floorY = floorY
	return true
end

return table.freeze(LaunchAnimation)
