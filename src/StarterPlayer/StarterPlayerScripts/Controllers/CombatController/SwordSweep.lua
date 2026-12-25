--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwordSweep
-- A low-weight swing track carries the animation clock, including hit-stop, to observers.
-- Rotate the actual arm and sword together. Contact still comes from the mounted Hitbox.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local chain = runtime.swordChain

export type Cut = "Sweep" | "Finisher" | "Slam"
local cuts: { Cut } = { "Sweep", "Finisher", "Slam" }
local weights = { Opener = 1, Sweep = 0.01, Finisher = 0.03, Slam = 0.05 }

local SwordSweep = {}

function SwordSweep.Weight(move: SharedTypes.SwordMove): number
	return weights[move]
end

-- Sample the replicated target once when the track starts. The current
-- weight also dips during a regular opener's fade and cannot identify it.
function SwordSweep.Move(target: number): SharedTypes.SwordMove
	for _, move in cuts do
		if math.abs(target - weights[move]) < 0.005 then
			return move
		end
	end
	return "Opener"
end

function SwordSweep.Window(move: Cut): (number, number)
	if move == "Slam" then
		return runtime.swordSlam.startSeconds, runtime.swordSlam.endSeconds
	elseif move == "Finisher" then
		return chain.finisherStartSeconds, chain.finisherEndSeconds
	end
	return chain.sweepStartSeconds, chain.sweepEndSeconds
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
local function horizontal(time: number, start: number, stop: number): (Pose, number)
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

-- Return from the shield side on a rising diagonal. Extend the elbow as
-- the blade crosses the centerline, then draw it back above the sword arm.
local function rising(time: number, start: number, stop: number): (Pose, number)
	local t = math.clamp((time - start) / (stop - start), 0, 1)
	local u = 0.65 * t + 0.35 * smooth(t)
	local extension = math.sin(math.pi * u)
	local wind = 1 - smooth(time / start)
	local finish = smooth((time - stop) / 0.095)
	local heading = 59 - 93 * u - 13 * wind - 10 * finish
	local torso = 0.65 * heading + 5
	local lift = 31 + 64 * u + 9 * extension - 14 * wind - 18 * finish
	local bend = 21 - 7 * extension + 24 * wind + 16 * finish
	local pitch = -27 + 72 * u + 31 * wind + 10 * finish
	local weight = smooth(time / 0.12) * (1 - smooth((time - stop - 0.035) / 0.125))
	return {
		Waist = turn(0, torso, 0),
		Neck = turn(0, -torso * 0.72, 0),
		RightShoulder = turn(0, heading - torso, 0) * turn(lift, 0, 0),
		RightElbow = turn(bend, 0, 0),
		RightWrist = turn(pitch - lift - bend, 0, 40),
		LeftShoulder = turn(-25 + 43 * u, 0, -47 + 19 * u),
		LeftElbow = turn(14 + 16 * u, 0, 0),
	},
		weight
end

-- Drive down in the first part of the window, then brace with the tip
-- low as the character descends. Leave the root and jump motion alone.
local function slam(time: number, start: number, stop: number): (Pose, number)
	local u = smooth((time - start) / ((stop - start) * 0.4))
	local wind = 1 - smooth(time / start)
	local finish = smooth((time - stop) / 0.12)
	local lean = 8 - 22 * u + 14 * finish
	local lift = 132 - 79 * u - 40 * wind - 17 * finish
	local bend = 19 - 11 * u + 23 * wind + 18 * finish
	local pitch = 80 - 122 * u - 30 * wind + 50 * finish
	return {
		Waist = turn(0, 13, 0) * turn(lean, 0, 0),
		Neck = turn(-lean, -10, 0),
		RightShoulder = turn(lift, 0, 0),
		RightElbow = turn(bend, 0, 0),
		RightWrist = turn(pitch - lean - lift - bend, 0, -8),
		LeftShoulder = turn(26 - 51 * u, 0, -34),
		LeftElbow = turn(20, 0, 0),
	},
		(1 - wind) * (1 - finish)
end

function SwordSweep.Sample(time: number, move: Cut): (Pose, number)
	local start, stop = SwordSweep.Window(move)
	if move == "Slam" then
		return slam(time, start, stop)
	elseif move == "Finisher" then
		return rising(time, start, stop)
	end
	return horizontal(time, start, stop)
end

return table.freeze(SwordSweep)
