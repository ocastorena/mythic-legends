--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwingAnimation
-- Additive upper-body keys around the wooden sword's authored contact arc.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local trailStart =
	require(ReplicatedStorage.Shared.Configurations.CombatRuntime).bladeTrail.startSeconds
local sword = require(ReplicatedStorage.Shared.Configurations.Equipment).profiles.wooden_sword
local markers = assert(sword.hitMarkers, "The wooden swing requires its contact markers")

type Pose = { [string]: CFrame }
export type State = { endSample: number? }

local SwingAnimation = {}
local REST: Pose = {}
local SETTLE_SECONDS = 0.525

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Lead the draw with the chest, then bring the sword elbow up behind it.
-- Counterturn the neck to keep sight of the opponent throughout the coil.
local DRAW: Pose = {
	Waist = turn(-4, -19, -4),
	Neck = turn(3, 15, 3),
	RightShoulder = turn(-4, -3, 8),
	RightElbow = turn(8, 0, 0),
	RightWrist = turn(4, 0, -3),
	LeftShoulder = turn(22, -2, -14),
	LeftElbow = turn(17, 0, 0),
}
local COIL: Pose = {
	Waist = turn(6, -33, -10),
	Neck = turn(-5, 26, 7),
	RightShoulder = turn(-13, -8, 26),
	RightElbow = turn(22, 0, 0),
	RightWrist = turn(12, 1, -10),
	LeftShoulder = turn(34, -6, -21),
	LeftElbow = turn(25, 2, 0),
}

-- Finish across the body. The shield arm swings clear, then the torso
-- recovers ahead of the wrist so the blade trails the return to idle.
local FOLLOW: Pose = {
	Waist = turn(-14, 29, 8),
	Neck = turn(10, -23, -6),
	RightShoulder = turn(8, 14, -12),
	RightElbow = turn(7, 0, 0),
	RightWrist = turn(-17, 1, 8),
	LeftShoulder = turn(-22, -5, -31),
	LeftElbow = turn(11, 0, 0),
}
local SETTLE: Pose = {
	Waist = turn(-3, 6, 1),
	Neck = turn(2, -5, 0),
	RightShoulder = turn(4, 9, -5),
	RightElbow = turn(13, 0, 0),
	RightWrist = turn(-14, 0, 4),
	LeftShoulder = turn(-7, -1, -12),
	LeftElbow = turn(6, 0, 0),
}

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- The same turn must be present on both samples straddling HitEnd.
function SwingAnimation.AimWeight(state: State, t: number): number
	local finish = state.endSample
	if t < trailStart then
		return smooth(math.max(0, t / trailStart))
	elseif not finish or t <= finish then
		return 1
	elseif t >= SETTLE_SECONDS then
		return 0
	end
	return smooth((SETTLE_SECONDS - t) / (SETTLE_SECONDS - finish))
end

function SwingAnimation.Sample(state: State, t: number): (Pose, Pose, number)
	-- Clear the draw before TrailStart (frame 6). No offsets on either
	-- endpoint of the segment that crosses HitEnd, even on a slow frame.
	if t <= 0 then
		return REST, REST, 0
	elseif t < 0.055 then
		return REST, DRAW, smooth(t / 0.055)
	elseif t < 0.115 then
		return DRAW, COIL, smooth((t - 0.055) / 0.06)
	elseif t < 0.19 then
		return COIL, REST, smooth((t - 0.115) / 0.075)
	elseif t < markers.endSeconds then
		return REST, REST, 0
	end

	-- Timing stays in clip space. The pose holds while hit-stop pauses
	-- the track and settles before the final key at frame 16.
	local start = state.endSample or t
	state.endSample = start
	if t <= start or t >= SETTLE_SECONDS then
		return REST, REST, 0
	end
	local phase = (t - start) / (SETTLE_SECONDS - start)
	if phase < 0.24 then
		return REST, FOLLOW, smooth(phase / 0.24)
	elseif phase < 0.44 then
		return FOLLOW, FOLLOW, 0
	elseif phase < 0.78 then
		return FOLLOW, SETTLE, smooth((phase - 0.44) / 0.34)
	end
	return SETTLE, REST, smooth((phase - 0.78) / 0.22)
end

return table.freeze(SwingAnimation)
