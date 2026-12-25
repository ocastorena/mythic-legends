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

-- Lift the rim clear of the hip while the knees open and the sword draws back.
local LIFT: Pose = {
	Root = CFrame.new(0, -0.14, 0) * turn(0, -9, 0),
	Waist = turn(-7, -5, -4),
	Neck = turn(5, 11, 3),
	LeftShoulder = turn(34, -8, -19),
	LeftElbow = turn(39, 4, 7),
	LeftWrist = turn(1, 6, 23),
	RightShoulder = turn(-18, -10, 13),
	RightElbow = turn(31, 3, -6),
	RightWrist = turn(-8, -3, -4),
	LeftHip = turn(32, 6, -16),
	LeftKnee = turn(-37, 0, 0),
	LeftAnkle = turn(5, 3, 9),
	RightHip = turn(10, 8, 13),
	RightKnee = turn(-39, 0, 0),
	RightAnkle = turn(29, 0, -14),
}

-- Plant the shield-side boot forward. Keep the chin just behind the rim.
local BRACE: Pose = {
	Root = CFrame.new(0, -0.35, 0) * turn(0, -21, 0),
	Waist = turn(-16, -7, -4),
	Neck = turn(11, 25, 3),
	LeftShoulder = turn(74, -4, -7),
	LeftElbow = turn(55, 7, 13),
	LeftWrist = turn(-22, 15, 57),
	RightShoulder = turn(-34, -19, 21),
	RightElbow = turn(62, 6, -14),
	RightWrist = turn(-18, -8, -10),
	LeftHip = turn(54, 11, -24),
	LeftKnee = turn(-57, 0, 0),
	LeftAnkle = turn(5, 6, 7),
	RightHip = turn(8, 24, 19),
	RightKnee = turn(-59, 0, 0),
	RightAnkle = turn(51, 0, -22),
}

-- The raise reaches its extension on GuardRaised, then settles at the elbow.
local EXTEND = table.clone(BRACE)
EXTEND.Waist = turn(-20, -10, -3)
EXTEND.Neck = turn(14, 29, 3)
EXTEND.LeftShoulder = turn(94, -2, -4)
EXTEND.LeftElbow = turn(38, 6, 14)
EXTEND.LeftWrist = turn(-22, 11, 61)
EXTEND.RightShoulder = turn(-40, -18, 20)
EXTEND.RightElbow = turn(73, 6, -14)

local INHALE = table.clone(BRACE)
INHALE.Waist = turn(-14, -7, -4)
INHALE.Neck = turn(10, 25, 3)
INHALE.LeftShoulder = turn(72, -4, -7)
INHALE.RightElbow = turn(59, 6, -14)

-- Absolute block keys keep the forced slide from picking up a running stride.
-- The elbow folds back under the blow while the rear leg takes the weight.
local CATCH = table.clone(BRACE)
CATCH.Root = CFrame.new(0, -0.57, 0.14) * turn(0, -27, 0)
CATCH.Waist = turn(-5, -9, -8)
CATCH.Neck = turn(-6, 28, 6)
CATCH.LeftShoulder = turn(51, -1, -10)
CATCH.LeftElbow = turn(81, 3, 12)
CATCH.LeftWrist = turn(-34, 15, 64)
CATCH.RightShoulder = turn(-48, -20, 33)
CATCH.RightElbow = turn(67, 3, -9)
CATCH.LeftHip = turn(66, 7, -27)
CATCH.LeftKnee = turn(-81, 0, 0)
CATCH.LeftAnkle = turn(15, 4, 6)
CATCH.RightHip = turn(24, 24, 25)
CATCH.RightKnee = turn(-83, 0, 0)
CATCH.RightAnkle = turn(55, -3, -32)

-- Stay low as the arm drives the shield forward again and the skid brakes.
local DRIVE = table.clone(EXTEND)
DRIVE.Root = CFrame.new(0, -0.44, 0) * turn(0, -23, 0)
DRIVE.Waist = turn(-23, -9, -3)
DRIVE.Neck = turn(16, 28, 2)
DRIVE.LeftHip = turn(59, 9, -28)
DRIVE.LeftKnee = turn(-69, 0, 0)
DRIVE.LeftAnkle = turn(9, 7, 9)
DRIVE.RightHip = turn(11, 21, 19)
DRIVE.RightKnee = turn(-71, 0, 0)
DRIVE.RightAnkle = turn(59, -2, -22)

-- Losing the final charge opens the arms and rocks the chest back.
local BREAK = table.clone(CATCH)
BREAK.Root = CFrame.new(0, -0.63, 0.21) * turn(0, -9, 0)
BREAK.Waist = turn(21, -11, 8)
BREAK.Neck = turn(-8, 16, -5)
BREAK.LeftShoulder = turn(15, 8, -62)
BREAK.LeftElbow = turn(23, 7, 0)
BREAK.LeftWrist = turn(-6, 10, 14)
BREAK.RightShoulder = turn(-20, -11, 57)
BREAK.RightElbow = turn(18, 0, 0)
BREAK.LeftHip = turn(75, 4, -21)
BREAK.LeftKnee = turn(-80, 0, 0)
BREAK.LeftAnkle = turn(9, 2, 5)
BREAK.RightHip = turn(20, 7, 31)
BREAK.RightKnee = turn(-91, 0, 0)
BREAK.RightAnkle = turn(62, -9, -30)

-- Catch the weight with a lowered shield before relaxing back to idle.
local RECOVER = table.clone(LIFT)
RECOVER.LeftShoulder = turn(12, 2, -26)
RECOVER.LeftElbow = turn(18, 0, 0)
RECOVER.LeftWrist = turn(0, 0, 9)
RECOVER.RightShoulder = turn(-14, -4, 21)
RECOVER.RightElbow = turn(19, 0, 0)

function GuardAnimation.Block(exhausted: boolean): (Pose, Pose, Pose, Pose)
	return BRACE, CATCH, if exhausted then BREAK else DRIVE, RECOVER
end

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
