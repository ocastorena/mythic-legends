--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwordSweep
-- A low-weight swing track carries the animation clock, including hit-stop, to observers.
-- Rotate the actual arm and sword together. Contact still comes from the mounted Hitbox.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local chain = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).swordChain

local SwordSweep = {}
SwordSweep.TrackWeight = 0.01

-- Sample the replicated target once when the track starts. The current
-- weight also dips during a regular opener's fade and cannot identify it.
function SwordSweep.IsSweep(track: AnimationTrack): boolean
	return math.abs(track.WeightTarget - SwordSweep.TrackWeight) < 0.005
end

type Pose = { [string]: CFrame }
local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Coil to the sword side, drive the elbow across at rib height, then
-- decelerate to the shield side. The wrist keeps the blade nearly level.
function SwordSweep.Sample(time: number): (Pose, number)
	local start, stop = chain.sweepStartSeconds, chain.sweepEndSeconds
	local t = math.clamp((time - start) / (stop - start), 0, 1)
	local angle = (t * 0.7 + smooth(t) * 0.3 - 0.5) * chain.sweepDegrees
	local wind = 1 - smooth(time / start)
	local finish = smooth((time - stop) / 0.095)
	local torso = angle * 0.68 + 13 - 9 * wind + 9 * finish
	local lift = 64 - 25 * wind - 19 * finish
	local bend = 17 + 34 * wind + 25 * finish
	local pitch = 5 + 32 * wind - 23 * finish
	local weight = smooth(time / 0.12) * (1 - smooth((time - stop - 0.035) / 0.125))
	return {
		Waist = turn(0, torso, 0),
		Neck = turn(0, -torso * 0.72, 0),
		RightShoulder = turn(0, angle + 13 - torso, 0) * turn(lift, 0, 0),
		RightElbow = turn(bend, 0, 0),
		RightWrist = turn(pitch - lift - bend, 0, -56),
		LeftShoulder = turn(24 - 49 * t, 0, -28 - 19 * t),
		LeftElbow = turn(27 - 13 * t, 0, 0),
	},
		weight
end

return table.freeze(SwordSweep)
