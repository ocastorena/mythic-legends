--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/FootPlant
-- Solve the two R15 leg chains relative to the ready stance. All points are
-- in HumanoidRootPart space. The assembly and rig attachments never move.

export type Joint = { parent: CFrame, childInverse: CFrame }
export type Skeleton = { [string]: Joint }
type Pose = { [string]: CFrame }
type Leg = {
	hip: string,
	knee: string,
	ankle: string,
	socket: CFrame,
	thigh: Vector3,
	shin: Vector3,
	thighRotation: CFrame,
	shinRotation: CFrame,
	kneeOffset: CFrame,
	ankleOffset: CFrame,
	axis: Vector3,
	bend: number,
	reach: number,
	spanSquared: number,
	product: number,
	rest: CFrame,
}
export type Fit = {
	root: CFrame,
	ready: CFrame,
	bridge: CFrame,
	left: Leg,
	right: Leg,
	toe: CFrame,
	scale: number,
}

local FootPlant = {}
-- The original pose keys were measured in studs on this R15 hip-to-ankle span.
local REFERENCE_LEG_LENGTH = 1.611

local function measure(joints: Skeleton, pose: Pose, side: string): Leg?
	local hip, knee, ankle = side .. "Hip", side .. "Knee", side .. "Ankle"
	local socket = joints.Root.childInverse * joints[hip].parent
	local upper = joints[hip].childInverse * joints[knee].parent
	local lower = joints[knee].childInverse * joints[ankle].parent
	local a = joints.Root.parent * pose.Root * socket * pose[hip]
	local b = a * upper * pose[knee]
	local c = b * lower * pose[ankle]
	local thigh, shin = b.Position - a.Position, c.Position - b.Position
	local axis = thigh:Cross(shin)
	if axis.Magnitude < 1e-5 then
		return nil
	end
	local u, v = thigh.Magnitude, shin.Magnitude
	return {
		hip = hip,
		knee = knee,
		ankle = ankle,
		socket = socket,
		thigh = thigh,
		shin = shin,
		thighRotation = a.Rotation,
		shinRotation = b.Rotation,
		kneeOffset = upper.Rotation,
		ankleOffset = lower.Rotation,
		axis = axis.Unit,
		bend = thigh:Angle(shin),
		reach = u + v,
		spanSquared = u * u + v * v,
		product = 2 * u * v,
		rest = c,
	}
end

function FootPlant.Fit(joints: Skeleton, pose: Pose, boot: Vector3): Fit?
	local left, right = measure(joints, pose, "Left"), measure(joints, pose, "Right")
	if not left or not right then
		return nil
	end
	local toe = joints.RightAnkle.childInverse * Vector3.new(0, -boot.Y / 2, -boot.Z / 2)
	return {
		root = joints.Root.parent,
		ready = pose.Root,
		bridge = joints.Root.childInverse * joints.Waist.parent,
		left = left,
		right = right,
		toe = CFrame.new(toe),
		scale = (left.reach + right.reach) / (2 * REFERENCE_LEG_LENGTH),
	}
end

-- Leave a slight bend at full extension. Lower the pelvis just enough to
-- reach a planted boot on short-legged or unusually wide avatars.
local function drop(hip: Vector3, goal: Vector3, leg: Leg): number
	local d = hip - goal
	local reach = leg.reach * 0.998
	return math.max(0, d.Y - math.sqrt(math.max(0, reach * reach - d.X * d.X - d.Z * d.Z)))
end

local function solve(leg: Leg, socket: CFrame, goal: CFrame, pose: Pose, weight: number)
	local target = goal.Position - socket.Position
	local distance = target.Magnitude
	if distance < 1e-5 then
		return
	end
	-- First fold around this avatar's fitted knee axis. Then point the whole
	-- bent leg at the ankle, preserving the outward stance of the knee.
	local cosine = (distance * distance - leg.spanSquared) / leg.product
	local bend = CFrame.fromAxisAngle(leg.axis, math.acos(math.clamp(cosine, -1, 1)) - leg.bend)
	local span = leg.thigh + bend * leg.shin
	local aim = CFrame.fromRotationBetweenVectors(span.Unit, target.Unit)
	local thigh = aim * leg.thighRotation
	local shin = aim * bend * leg.shinRotation
	local hip = socket.Rotation:ToObjectSpace(thigh)
	local knee = (thigh * leg.kneeOffset):ToObjectSpace(shin)
	local ankle = (shin * leg.ankleOffset):ToObjectSpace(goal.Rotation)
	pose[leg.hip] = pose[leg.hip]:Lerp(hip, weight)
	pose[leg.knee] = pose[leg.knee]:Lerp(knee, weight)
	pose[leg.ankle] = pose[leg.ankle]:Lerp(ankle, weight)
end

local function plant(fit: Fit, pose: Pose, pelvis: CFrame, heel: number, weight: number): CFrame
	local rear = fit.right.rest
		* fit.toe
		* CFrame.Angles(0, heel * 0.7, 0)
		* CFrame.Angles(-heel, 0, 0)
		* fit.toe:Inverse()
	local front = fit.left.rest
	local hips = fit.root * pelvis
	local left, right = hips * fit.left.socket, hips * fit.right.socket
	local lower = math.max(
		drop(left.Position, front.Position, fit.left),
		drop(right.Position, rear.Position, fit.right)
	)
	local down = Vector3.yAxis * lower
	solve(fit.left, left - down, front, pose, weight)
	solve(fit.right, right - down, rear, pose, weight)
	return pelvis - fit.root:VectorToObjectSpace(down)
end

-- Keep the sampled chest and both hands fixed as the legs take the weight.
-- At full stride the Animator owns the pelvis as well as the legs.
function FootPlant.Apply(
	fit: Fit,
	pose: Pose,
	stride: CFrame,
	pelvis: CFrame,
	heel: number,
	weight: number
)
	local chest = pose.Root * fit.bridge * pose.Waist
	pose.Root = if weight > 0
		then stride:Lerp(plant(fit, pose, pelvis, heel, weight), weight)
		else stride
	pose.Waist = (pose.Root * fit.bridge):ToObjectSpace(chest)
end

return table.freeze(FootPlant)
