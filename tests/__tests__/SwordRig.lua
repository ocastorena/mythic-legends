--!strict
-- ServerStorage/Tests/__tests__/SwordRig

local StarterPlayer = game:GetService("StarterPlayer")
local CombatMovement =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.CombatMovement)

local SwordRig = {}

type Pose = { [string]: CFrame }

-- Measured joint-to-joint spans. Scale each limb, leaving the mounted sword full length.
function SwordRig.Fit(
	scale: Vector3,
	thigh: number,
	waist: CFrame?
): (CombatMovement.Fit, CombatMovement.Skeleton, Vector3)
	local joints: CombatMovement.Skeleton = {}
	local function joint(name: string, x: number, y: number, z: number)
		joints[name] =
			{ parent = CFrame.new(scale * Vector3.new(x, y, z)), childInverse = CFrame.identity }
	end
	joint("Root", 0, -1, 0)
	joint("Waist", 0, 0.4, 0)
	if waist then
		joints.Waist.parent = waist
	end
	joint("RightShoulder", 1, 1.363, 0)
	joint("RightElbow", 0.5, -0.728, 0)
	joint("RightWrist", 0, -0.76, 0)
	joints.RightWrist.childInverse = CFrame.new(scale * Vector3.new(-0.117, -0.216, 0))
	for _, side in { "Left", "Right" } do
		local sign = if side == "Left" then -1 else 1
		joint(side .. "Hip", sign * 0.5, 0, 0)
		joint(side .. "Knee", 0, -thigh, 0)
		joint(side .. "Ankle", -sign * 0.047, thigh - 1.611, 0.011)
		joints[side .. "Ankle"].childInverse = CFrame.new(scale * Vector3.new(0, -0.046, -0.151))
	end
	local size = scale * Vector3.new(0.836, 0.628, 1.242)
	return CombatMovement.Fit(joints, 2.971 * scale.Y, size, size, 4.12), joints, size
end

function SwordRig.Rest(): Pose
	local pose: Pose = { Root = CFrame.identity, Waist = CFrame.identity, Neck = CFrame.identity }
	for _, side in { "Left", "Right" } do
		for _, part in { "Hip", "Knee", "Ankle", "Shoulder", "Elbow", "Wrist" } do
			pose[side .. part] = CFrame.identity
		end
	end
	return pose
end

function SwordRig.Grip(pose: Pose, fit: CombatMovement.Fit, joints: CombatMovement.Skeleton): CFrame
	return fit.root
		* pose.Root
		* fit.waist
		* pose.Waist
		* fit.shoulder
		* pose.RightShoulder
		* fit.elbow
		* pose.RightElbow
		* fit.wrist
		* pose.RightWrist
		* joints.RightWrist.childInverse
end

function SwordRig.Foot(pose: Pose, joints: CombatMovement.Skeleton, side: string): CFrame
	local foot = CFrame.identity
	for _, name in { "Root", side .. "Hip", side .. "Knee", side .. "Ankle" } do
		foot *= joints[name].parent * pose[name] * joints[name].childInverse
	end
	return foot
end

return table.freeze(SwordRig)
