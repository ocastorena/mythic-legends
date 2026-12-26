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

local SwordRig = require(script.Parent.SwordRig)

local scales = { Vector3.one, Vector3.new(1.18, 0.8, 1.1), Vector3.new(0.75, 1.15, 0.85) }

describe("Combat locomotion", function()
	it(
		"rests the sword forward with a tucked elbow and relaxed wrist through each breath",
		function()
			for _, scale in scales do
				local fit, joints = SwordRig.Fit(scale, 0.937)
				local state = CombatMovement.new()
				CombatMovement.Advance(state, Vector3.zero, 20, 0.5)
				for _, phase in { -math.pi / 2, 0, math.pi / 2 } do
					state.breath = phase
					local pose = SwordRig.Rest()
					CombatMovement.Apply(state, fit, pose, false, 1, true, true)
					local shoulder = fit.root * pose.Root * fit.waist * pose.Waist * fit.shoulder
					local elbow = shoulder * pose.RightShoulder * fit.elbow
					local grip = SwordRig.Grip(pose, fit, joints)
					expect(elbow.Y).toBeLessThan(shoulder.Y - 0.5 * scale.Y)
					expect(grip.Z).toBeLessThan(shoulder.Z - 0.25 * scale.Y)
					expect(grip.X).toBeGreaterThan(shoulder.X)
					expect(grip.LookVector.X > 0 and grip.LookVector.Z < 0).toBe(true)
					expect(-pose.RightWrist.LookVector.Z).toBeGreaterThan(math.cos(math.rad(25)))
				end
			end
		end
	)

	it(
		"plants both boots on the same plane across different limb ratios and keeps them still while breathing",
		function()
			for _, scale in scales do
				for _, thigh in { 0.81, 0.937, 1.04 } do
					local fit, joints, size = SwordRig.Fit(scale, thigh)
					local state = CombatMovement.new()
					CombatMovement.Advance(state, Vector3.zero, 20, 0.6)
					local pose = SwordRig.Rest()
					CombatMovement.Apply(state, fit, pose, false, 1, true, true)
					local feet: { [string]: CFrame } = {}
					for _, side in { "Left", "Right" } do
						local foot = SwordRig.Foot(pose, joints, side)
						feet[side] = foot
						expect(foot.UpVector.Y).toBeCloseTo(1, 4)
						expect(math.abs(ReactionRig.Sole(foot, size) + fit.height) < 0.01).toBe(
							true
						)
					end
					expect(feet.Left.Z < feet.Right.Z - 0.6 * scale.Y).toBe(true)
					expect(SwordRig.Grip(pose, fit, joints).LookVector.Y > 0.8).toBe(true)
					CombatMovement.Advance(state, Vector3.zero, 20, 1.2)
					local nextPose = SwordRig.Rest()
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
				local fit, joints = SwordRig.Fit(scale, 0.937)
				local state = CombatMovement.new()
				CombatMovement.Advance(state, -Vector3.zAxis * 20, 20, 0.5)
				for _, step in { -1, 0, 1 } do
					local pose = SwordRig.Rest()
					pose.RightHip = CFrame.Angles(0.7 * step, 0, 0)
					pose.LeftHip = pose.RightHip:Inverse()
					pose.Root = CFrame.new(0, -0.13, 0) * CFrame.Angles(-0.16, 0.12 * step, 0)
					local before = table.clone(pose)
					CombatMovement.Apply(state, fit, pose, false, 1, true, true)
					local grip = SwordRig.Grip(pose, fit, joints)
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
			local fit = SwordRig.Fit(Vector3.one, 0.937)
			local state = CombatMovement.new()
			CombatMovement.Advance(state, Vector3.xAxis * 20, 20, 0.5)
			local pose = SwordRig.Rest()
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
		local fit = SwordRig.Fit(Vector3.one, 0.937)
		local state = CombatMovement.new()
		CombatMovement.Advance(state, Vector3.zero, 20, 0.5)
		local moves: { SharedTypes.SwordMove } = { "Opener", "Sweep", "Finisher" }
		for _, move in moves do
			local start, stop = SwordSweep.Window(move)
			for _, clock in { start - 1 / 20, start, stop } do
				local pose = SwordRig.Rest()
				CombatMovement.Apply(
					state,
					fit,
					pose,
					false,
					CombatMovement.DrawWeight(clock),
					true,
					true
				)
				expect(pose).toEqual(SwordRig.Rest())
			end
		end
	end)
end)
