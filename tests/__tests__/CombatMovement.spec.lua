--!strict
-- ServerStorage/Tests/__tests__/CombatMovement.spec

local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local controller = StarterPlayer.StarterPlayerScripts.Controllers.CombatController
local CombatMovement = require(controller.CombatMovement)
local ReactionRig = require(controller.ReactionRig)
local SwordSweep = require(controller.SwordSweep)
local SharedTypes = require(game:GetService("ReplicatedStorage").Shared.Types)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

type Pose = { [string]: CFrame }

-- Measured joint-to-joint spans. Scale each limb, leaving the mounted sword full length.
local function rig(
	scale: Vector3,
	thigh: number
): (CombatMovement.Fit, CombatMovement.Skeleton, Vector3)
	local joints: CombatMovement.Skeleton = {}
	local function joint(name: string, x: number, y: number, z: number)
		joints[name] =
			{ parent = CFrame.new(scale * Vector3.new(x, y, z)), childInverse = CFrame.identity }
	end
	joint("Root", 0, -1, 0)
	joint("Waist", 0, 0.4, 0)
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

local function rest(): Pose
	local pose: Pose = { Root = CFrame.identity, Waist = CFrame.identity, Neck = CFrame.identity }
	for _, side in { "Left", "Right" } do
		for _, part in { "Hip", "Knee", "Ankle", "Shoulder", "Elbow", "Wrist" } do
			pose[side .. part] = CFrame.identity
		end
	end
	return pose
end

local function sword(pose: Pose, fit: CombatMovement.Fit, joints: CombatMovement.Skeleton): CFrame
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

local scales = { Vector3.one, Vector3.new(1.18, 0.8, 1.1), Vector3.new(0.75, 1.15, 0.85) }

describe("Combat locomotion", function()
	it(
		"plants both boots on the same plane across different limb ratios and keeps them still while breathing",
		function()
			for _, scale in scales do
				for _, thigh in { 0.81, 0.937, 1.04 } do
					local fit, joints, size = rig(scale, thigh)
					local state = CombatMovement.new()
					CombatMovement.Advance(state, Vector3.zero, 20, 0.6)
					local pose = rest()
					CombatMovement.Apply(state, fit, pose, false, 1, true, true)
					local feet: { [string]: CFrame } = {}
					for _, side in { "Left", "Right" } do
						local foot = CFrame.identity
						for _, name in { "Root", side .. "Hip", side .. "Knee", side .. "Ankle" } do
							foot *= joints[name].parent * pose[name] * joints[name].childInverse
						end
						feet[side] = foot
						expect(foot.UpVector.Y).toBeCloseTo(1, 4)
						expect(math.abs(ReactionRig.Sole(foot, size) + fit.height) < 0.01).toBe(
							true
						)
					end
					expect(feet.Left.Z < feet.Right.Z - 0.6 * scale.Y).toBe(true)
					expect(sword(pose, fit, joints).LookVector.Y > 0.8).toBe(true)
					CombatMovement.Advance(state, Vector3.zero, 20, 1.2)
					local nextPose = rest()
					CombatMovement.Apply(state, fit, nextPose, false, 1, true, true)
					expect(nextPose.Waist == pose.Waist).toBe(false)
					for name in fit.stance do
						expect(nextPose[name]).toBe(pose[name])
					end
				end
			end
		end
	)

	it(
		"drops the sword into a run without disturbing the avatar's stride or burying the tip",
		function()
			for _, scale in scales do
				local fit, joints = rig(scale, 0.937)
				local state = CombatMovement.new()
				CombatMovement.Advance(state, -Vector3.zAxis * 20, 20, 0.5)
				for _, step in { -1, 0, 1 } do
					local pose = rest()
					pose.RightHip = CFrame.Angles(0.7 * step, 0, 0)
					pose.LeftHip = pose.RightHip:Inverse()
					pose.Root = CFrame.new(0, -0.13, 0) * CFrame.Angles(-0.16, 0.12 * step, 0)
					local before = table.clone(pose)
					CombatMovement.Apply(state, fit, pose, false, 1, true, true)
					local grip = sword(pose, fit, joints)
					expect(grip.LookVector.Y < -0.25).toBe(true)
					expect((grip * CFrame.new(0, 0, -4.12)).Y + fit.height > 0.25).toBe(true)
					expect((pose.Root * pose.Waist).UpVector.Z < -0.4).toBe(true)
					for name in fit.stance do
						expect(pose[name]).toBe(before[name])
					end
				end
			end
		end
	)

	it(
		"banks into lateral motion, leaves an empty hand alone and softens stride accents",
		function()
			local fit = rig(Vector3.one, 0.937)
			local state = CombatMovement.new()
			CombatMovement.Advance(state, Vector3.xAxis * 20, 20, 0.5)
			local pose = rest()
			pose.LeftHip = CFrame.Angles(-0.8, 0, 0)
			local calm = table.clone(pose)
			CombatMovement.Apply(state, fit, pose, false, 1, true, false)
			CombatMovement.Apply(state, fit, calm, true, 1, true, false)
			expect(pose.Waist.UpVector.X > 0.1).toBe(true)
			expect(pose.LeftShoulder).toBe(CFrame.identity)
			expect(pose.LeftElbow).toBe(CFrame.identity)
			expect(calm.RightShoulder.LookVector.Y > pose.RightShoulder.LookVector.Y).toBe(true)
		end
	)

	it("removes all locomotion offsets before each standing cut's blade samples", function()
		local fit = rig(Vector3.one, 0.937)
		local state = CombatMovement.new()
		CombatMovement.Advance(state, Vector3.zero, 20, 0.5)
		local moves: { SharedTypes.SwordMove } = { "Opener", "Sweep", "Finisher" }
		for _, move in moves do
			local start, stop = SwordSweep.Window(move)
			for _, clock in { start - 1 / 20, start, stop } do
				local pose = rest()
				CombatMovement.Apply(
					state,
					fit,
					pose,
					false,
					CombatMovement.DrawWeight(clock),
					true,
					true
				)
				expect(pose).toEqual(rest())
			end
		end
	end)
end)
