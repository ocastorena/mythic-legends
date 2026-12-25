--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwordSweep
-- The shared swing track carries the animation clock, including hit-stop, to observers.
-- Rotate the actual arm and sword together. Contact still comes from the mounted Hitbox.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local chain = runtime.swordChain
local stance = require(script.Parent.SwordStance)
local sword = require(ReplicatedStorage.Shared.Configurations.Equipment).profiles.wooden_sword
local markers = assert(sword.hitMarkers, "Missing wooden sword contact markers")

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

function SwordSweep.Window(move: SharedTypes.SwordMove): (number, number)
	if move == "Opener" then
		return markers.startSeconds, markers.endSeconds
	elseif move == "Slam" then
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

-- Heading turns toward the shield, elevation lifts the tip, and roll
-- presents the cutting edge. The mounted blade points along hand-local -Z.
local function orient(heading: number, elevation: number, roll: number): CFrame
	return turn(0, heading, 0) * turn(elevation, 0, roll)
end

-- Store the desired blade attitude with the pose. Solving the wrist after
-- interpolation lets the elbow lead without steering the blade off its arc.
local function key(
	legs: Pose,
	chest: CFrame,
	arm: CFrame,
	bend: number,
	blade: CFrame,
	shield: CFrame,
	brace: number
): Pose
	local pose = table.clone(legs)
	pose.Waist = chest
	pose.Neck = CFrame.new():Lerp(chest:Inverse(), 0.84)
	pose.RightShoulder = arm
	pose.RightElbow = turn(bend, 0, 0)
	pose.RightWrist = blade
	pose.LeftShoulder = shield
	pose.LeftElbow = turn(brace, 0, 0)
	pose.LeftWrist = CFrame.identity
	return pose
end

-- A high draw passes down through the centerline. The shield clears the
-- returning hand before the blade wraps low across the front knee.
local highDraw = key(
	stance.Load,
	orient(-40, 3, -10),
	orient(-14, 95, 18),
	73,
	orient(-95, 68, -40),
	turn(41, 0, -28),
	35
)
local lowLeft = key(
	stance.Plant,
	orient(56, -19, 7),
	orient(21, 48, -1),
	21,
	orient(68, -22, -55),
	turn(-37, 0, -52),
	16
)
local opener = {
	highDraw,
	key(
		stance.Drive,
		orient(0, -8, -6),
		orient(14, 107, 5),
		33,
		orient(10, 51, -42),
		turn(18, 0, -36),
		27
	),
	key(
		stance.Strike,
		orient(15, -13, -4),
		orient(9, 78, 4),
		20,
		orient(14, 8, -40),
		turn(-6, 0, -43),
		23
	),
	key(
		stance.Sink,
		orient(36, -17, 2),
		orient(17, 58, 2),
		21,
		orient(34, -23, -43),
		turn(-27, 0, -50),
		18
	),
	lowLeft,
}

-- Open the chest on the backhand. Bias the heading slightly left so the
-- middle of the sweep passes in front of the body despite the right-hand grip.
local center = 13
local half = chain.sweepDegrees / 2
local lowRight = key(
	stance.Coil,
	orient(-49, -6, -8),
	orient(-31, 63, 19),
	38,
	orient(-77, -3, -100),
	turn(38, 0, -26),
	35
)
local sweep = {
	lowLeft,
	key(
		stance.Reverse,
		orient(51, -13, 5),
		orient(19, 59, 1),
		30,
		orient(center + half, -6, -80),
		turn(-29, 0, -51),
		17
	),
	key(
		stance.Pivot,
		orient(11, -9, 0),
		orient(9, 71, 2),
		17,
		orient(center, 2, -80),
		turn(-2, 0, -40),
		24
	),
	key(
		stance.Open,
		orient(-36, -5, -4),
		orient(-22, 76, 12),
		17,
		orient(center - half, 7, -80),
		turn(28, 0, -33),
		31
	),
	lowRight,
}

-- Sink on the sword side, extend through the opponent and let the elbow
-- fold above the shield shoulder as the back heel comes off the floor.
local finisher = {
	lowRight,
	key(
		stance.Low,
		orient(-31, -14, -5),
		orient(-12, 53, 10),
		29,
		orient(-42, -22, -119),
		turn(29, 0, -32),
		30
	),
	key(
		stance.Push,
		orient(13, -8, 0),
		orient(8, 74, 2),
		19,
		orient(14, 5, -122),
		turn(-7, 0, -42),
		22
	),
	key(
		stance.Rise,
		orient(48, -2, 8),
		orient(17, 105, 0),
		16,
		orient(62, 45, -122),
		turn(-29, 0, -48),
		16
	),
	key(
		stance.High,
		orient(62, 1, 12),
		orient(19, 109, -3),
		33,
		orient(107, 55, -112),
		turn(-35, 0, -42),
		20
	),
}

local function blend(a: Pose, b: Pose, alpha: number): Pose
	local pose: Pose = {}
	for name, frame in a do
		pose[name] = frame:Lerp(b[name], alpha)
	end
	local forearm = pose.Waist * pose.RightShoulder * pose.RightElbow
	pose.RightWrist = forearm:ToObjectSpace(pose.RightWrist)
	return pose
end

-- End each cut on the next one's first key. Only the entry from locomotion
-- fades in. The action writer releases the visible finish if no press follows.
local function standing(
	time: number,
	move: SharedTypes.SwordMove,
	start: number,
	stop: number
): (Pose, number)
	local keys = if move == "Opener" then opener elseif move == "Sweep" then sweep else finisher
	local load = if move == "Opener" then runtime.swordOpener.drawEndSeconds else 0
	if time < start then
		local u = math.clamp((time - load) / (start - load), 0, 1)
		return blend(keys[1], keys[2], u * u), smooth(time / 0.135)
	elseif time < stop then
		local u = (time - start) / (stop - start)
		-- Carry speed through the center. Give the broad return cuts more
		-- acceleration than the short, already moving opener.
		if move ~= "Opener" then
			u = 0.38 * u + 0.62 * smooth(u)
		end
		if u < 0.5 then
			return blend(keys[2], keys[3], 2 * u), 1
		end
		return blend(keys[3], keys[4], 2 * u - 1), 1
	end
	local u = math.clamp((time - stop) / (0.51 - stop), 0, 1)
	return blend(keys[4], keys[5], u * (2 - u)), 1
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

function SwordSweep.Sample(time: number, move: SharedTypes.SwordMove): (Pose, number)
	local start, stop = SwordSweep.Window(move)
	if move == "Slam" then
		return slam(time, start, stop)
	end
	return standing(time, move, start, stop)
end

return table.freeze(SwordSweep)
