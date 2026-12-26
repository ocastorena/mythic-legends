--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/CombatMovement
-- Grounded R15 poses. The Animator still supplies the walk cycle and foot timing.

local FootPlant = require(script.Parent.FootPlant)
local ReactionRig = require(script.Parent.ReactionRig)

type Pose = { [string]: CFrame }
export type Joint = FootPlant.Joint
export type Skeleton = FootPlant.Skeleton
export type Fit = {
	stance: Pose,
	feet: FootPlant.Fit?,
	height: number,
	root: CFrame,
	waist: CFrame,
	shoulder: CFrame,
	elbow: CFrame,
	wrist: CFrame,
	handOffset: number,
	bladeLength: number,
}
export type State = {
	weight: number,
	travel: number,
	speed: number,
	direction: Vector3,
	breath: number,
}

local CombatMovement = {}

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

local PIVOT = -18
local function plantedLeg(stance: Pose, side: string, flex: number)
	local front = side == "Left"
	local yaw, spread = if front then 9 else -32, if front then -14 else 20
	local lift = (if front then 41 else 0) + flex * 0.5
	local bend = (if front then 43 else 42) + flex
	stance[side .. "Hip"] = turn(0, yaw - PIVOT, spread) * turn(lift, 0, 0)
	stance[side .. "Knee"] = turn(-bend, 0, 0)
	stance[side .. "Ankle"] = turn(bend - lift, 0, -spread)
end

local function foot(stance: Pose, joints: Skeleton, side: string): CFrame
	local frame = CFrame.identity
	for _, name in { "Root", side .. "Hip", side .. "Knee", side .. "Ankle" } do
		local joint = joints[name]
		frame *= joint.parent * stance[name] * joint.childInverse
	end
	return frame
end

-- Refit on scale or rig changes. Compute in root space without moving the
-- assembly, touching HipHeight, or sampling a boot partway through a stride.
function CombatMovement.Fit(
	joints: Skeleton,
	height: number,
	left: Vector3,
	right: Vector3,
	bladeLength: number
): Fit
	local stance: Pose = { Root = turn(0, PIVOT, 0) }
	plantedLeg(stance, "Left", 0)
	plantedLeg(stance, "Right", 0)
	local a = ReactionRig.Sole(foot(stance, joints, "Left"), left)
	local b = ReactionRig.Sole(foot(stance, joints, "Right"), right)
	local sole = math.min(a, b)
	-- Different thigh/shin ratios can leave one boot suspended. Flex the
	-- longer reach, splitting the angle between hip and ankle to keep it flat.
	if math.abs(a - b) > 0.005 then
		local side = if a < b then "Left" else "Right"
		local size = if a < b then left else right
		local target = math.max(a, b)
		local low, high = 0, 22
		for _ = 1, 7 do
			local flex = (low + high) * 0.5
			plantedLeg(stance, side, flex)
			local y = ReactionRig.Sole(foot(stance, joints, side), size)
			sole = math.min(y, target)
			if y < target then
				low = flex
			else
				high = flex
			end
		end
	end
	local offset = math.clamp(-height - sole, -0.25 * height, 0.1 * height)
	stance.Root = CFrame.new(joints.Root.parent.Rotation:Inverse() * (Vector3.yAxis * offset))
		* stance.Root
	return {
		stance = stance,
		feet = FootPlant.Fit(joints, stance, right),
		height = height,
		root = joints.Root.parent,
		waist = joints.Root.childInverse * joints.Waist.parent,
		shoulder = joints.Waist.childInverse * joints.RightShoulder.parent,
		elbow = joints.RightShoulder.childInverse * joints.RightElbow.parent,
		wrist = joints.RightElbow.childInverse * joints.RightWrist.parent,
		handOffset = joints.RightWrist.childInverse.Position.Magnitude,
		bladeLength = bladeLength,
	}
end

function CombatMovement.new(): State
	return { weight = 0, travel = 0, speed = 0, direction = Vector3.zero, breath = 0 }
end

function CombatMovement.Advance(state: State, velocity: Vector3, walkSpeed: number, dt: number)
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = flat.Magnitude
	local fraction = math.min(1, speed / math.max(walkSpeed, 1))
	-- Return the feet to the avatar's stride even at a slow thumbstick walk.
	local travel = smooth((speed - 0.25) / 1.5)
	state.travel += math.clamp(travel - state.travel, -dt / 0.14, dt / 0.085)
	state.speed += math.clamp(fraction - state.speed, -dt / 0.17, dt / 0.12)
	state.direction = state.direction:Lerp(flat / math.max(speed, 1), 1 - math.exp(-dt * 19))
	state.breath = (state.breath + dt * 2.4) % (math.pi * 2)
	state.weight = math.min(1, state.weight + dt / 0.13)
end

-- The standing plant must give way to the same stride as the ready pose.
function CombatMovement.Support(state: State): number
	return smooth(state.weight) * (1 - smooth(state.travel))
end

-- Drop the ready pose during the initial draw. The pelvis is an additive
-- channel on standing cuts and must have its original base before contact.
function CombatMovement.DrawWeight(time: number): number
	return 1 - smooth(time / 0.1)
end

-- A fixed-length sword needs a shallower downward angle on shorter rigs.
-- Bound the drop from the posed wrist with room for the hand and blade edge.
local function aimBlade(fit: Fit, pose: Pose, heading: number, elevation: number): CFrame
	local wrist = fit.root
		* pose.Root
		* fit.waist
		* pose.Waist
		* fit.shoulder
		* pose.RightShoulder
		* fit.elbow
		* pose.RightElbow
		* fit.wrist
	local clearance = math.max(0, fit.height + wrist.Y - fit.handOffset - 0.65)
	local lowest = -math.deg(math.asin(math.min(1, clearance / fit.bladeLength)))
	local direction = (turn(0, heading, 0) * turn(math.max(lowest, elevation), 0, 0)).LookVector
	return CFrame.fromRotationBetweenVectors(-Vector3.zAxis, wrist.Rotation:Inverse() * direction)
end

-- Read the gait from the animated thighs so the shoulders never get a
-- second, independent step clock. Counter the pelvis to keep the eyes level.
function CombatMovement.Apply(
	state: State,
	fit: Fit,
	pose: Pose,
	reduced: boolean,
	weight: number,
	sword: boolean,
	shield: boolean
)
	local alpha = smooth(state.weight) * weight
	if alpha <= 0 then
		return
	end
	local travel = smooth(state.travel)
	local run = smooth(state.speed)
	local accent = if reduced then 0.35 else 1
	local breath = math.sin(state.breath) * (1 - travel) * accent
	local step = math.clamp((pose.RightHip.LookVector.Y - pose.LeftHip.LookVector.Y) * 0.85, -1, 1)
		* travel
		* accent
	local side = state.direction.X * run
	local forward = math.max(0, -state.direction.Z) * run
	local load = (1 - math.abs(step)) * run * accent
	local plant = CombatMovement.Support(state) * weight
	if plant > 0 then
		for name, key in fit.stance do
			pose[name] = pose[name]:Lerp(key, plant)
		end
	end
	local pitch = -8 + 1.6 * breath - 22 * forward - 4 * load
	local yaw = -34 + 18 * travel - 9 * step
	local bank = -3 - 10 * side + 2 * step
	local chest = turn(pitch, 0, bank) * turn(0, yaw, 0)
	local pelvis = (fit.root * pose.Root * fit.waist).Rotation
	local function apply(name: string, target: CFrame)
		local base = pose[name]
		pose[name] = base:Lerp(CFrame.new(base.Position) * target, alpha)
	end
	apply("Waist", pelvis:ToObjectSpace(chest))
	apply("Neck", chest:ToObjectSpace(turn(-4 - 5 * forward, -4, -side * 3)))
	if shield then
		-- Lead with the shoulder. Keep the shield offset from the chest so
		-- active guard still reads as a separate, fully extended pose.
		local lift = math.clamp((3 - fit.height) * 22, 0, 18)
		apply("LeftShoulder", turn(32 + 26 * run + 7 * step + lift + breath, -4, -18))
		apply("LeftElbow", turn(48 + 6 * run - 3 * step, 4, 6))
		apply("LeftWrist", turn(-20 - 10 * run, 9, 24 - 11 * run))
	end
	if sword then
		-- In the ready stance the elbow hangs beside the ribs and the forearm
		-- carries the blade high. Ease back into the trailing arm on the first step.
		apply(
			"RightShoulder",
			turn(
				-5 - 17 * travel - 16 * run - 10 * step - breath,
				12 - 20 * travel,
				8 + 12 * travel + 4 * run
			)
		)
		apply(
			"RightElbow",
			turn(84 - 21 * travel - 30 * run + 6 * step + 2 * breath, 0, -3 - 3 * travel)
		)
		local wrist = aimBlade(
			fit,
			pose,
			-46 - 55 * travel + 88 * run,
			66 + 2 * breath - 10 * travel - 99 * run + 3 * step
		)
		apply("RightWrist", wrist)
	end
end

return table.freeze(CombatMovement)
