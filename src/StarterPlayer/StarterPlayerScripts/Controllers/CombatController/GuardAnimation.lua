--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/GuardAnimation
-- Absolute R15 joint keys in local joint space. Only the pelvis translates.

local guard =
	require(game:GetService("ReplicatedStorage").Shared.Configurations.CombatRuntime).guard

export type Pose = { [string]: CFrame }
export type Clip = "Raise" | "Hold" | "Lower"

local GuardAnimation = {}

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Open the elbow outside the torso first so the shield rim clears the hip.
local LIFT: Pose = {
	Root = CFrame.new(0, -0.11, 0) * turn(0, -6, 0),
	Waist = turn(-4, -3, -2),
	Neck = turn(3, 8, 2),
	LeftShoulder = turn(28, -7, -19),
	LeftElbow = turn(29, 4, 7),
	LeftWrist = turn(1, 6, 16),
	RightShoulder = turn(-13, -7, 9),
	RightElbow = turn(29, 3, -6),
	RightWrist = turn(-3, -2, -3),
	LeftHip = turn(26, 4, -12),
	LeftKnee = turn(-34, 0, 0),
	LeftAnkle = turn(8, 1, 9),
	RightHip = turn(13, 5, 10),
	RightKnee = turn(-31, 0, 0),
	RightAnkle = turn(18, 0, -10),
}

-- Feet stay on the ground as weight shifts into the bent front knee.
local BRACE: Pose = {
	Root = CFrame.new(0, -0.19, 0) * turn(0, -17, 0),
	Waist = turn(-10, -5, -2),
	Neck = turn(7, 19, 2),
	LeftShoulder = turn(49, -19, -6),
	LeftElbow = turn(44, 6, 14),
	LeftWrist = turn(5, 16, 45),
	RightShoulder = turn(-25, -15, 13),
	RightElbow = turn(55, 4, -12),
	RightWrist = turn(-6, -3, -6),
	LeftHip = turn(39, 10, -15),
	LeftKnee = turn(-43, 0, 0),
	LeftAnkle = turn(4, 3, 4),
	RightHip = turn(9, 14, 14),
	RightKnee = turn(-43, 0, 0),
	RightAnkle = turn(34, 0, -13),
}

-- GuardRaised lands on the forward extension. Absorb it through the elbow,
-- keeping the shield face upright as the sword arm settles behind the body.
local EXTEND = table.clone(BRACE)
EXTEND.Waist = turn(-13, -6, -2)
EXTEND.Neck = turn(10, 20, 2)
EXTEND.LeftShoulder = turn(61, -20, -4)
EXTEND.LeftElbow = turn(35, 5, 15)
EXTEND.LeftWrist = turn(4, 15, 44)
EXTEND.RightShoulder = turn(-29, -17, 14)

local INHALE = table.clone(BRACE)
INHALE.Waist = turn(-8.5, -5, -2)
INHALE.Neck = turn(6, 19, 2)
INHALE.LeftShoulder = turn(48, -19, -6)
INHALE.RightElbow = turn(53, 4, -12)

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

-- A nil endpoint samples the underlying avatar pose, including the current stride.
function GuardAnimation.Sample(
	clip: Clip,
	timePosition: number,
	age: number,
	from: Pose
): (Pose?, Pose?, number)
	if clip == "Raise" then
		local progress = math.clamp(timePosition / guard.raiseMarkerSeconds, 0, 1)
		if progress < 1 / 3 then
			local t = 3 * progress
			return nil, LIFT, t * t * (2 - t)
		end
		local remaining = (1 - progress) * 1.5
		return LIFT, EXTEND, 1 - remaining * remaining
	elseif clip == "Hold" then
		if age < guard.settleSeconds then
			return EXTEND, BRACE, smooth(age / guard.settleSeconds)
		end
		local breath = math.sin((age - guard.settleSeconds) * math.pi / 2.4)
		return BRACE, INHALE, breath * breath
	end
	-- An interrupted raise returns from its last visible pose, never a full brace.
	return from, nil, smooth(timePosition / guard.lowerMarkerSeconds)
end

return table.freeze(GuardAnimation)
