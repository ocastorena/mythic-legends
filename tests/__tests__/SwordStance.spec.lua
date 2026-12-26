--!strict
-- ServerStorage/Tests/__tests__/SwordStance.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local controller = StarterPlayer.StarterPlayerScripts.Controllers.CombatController
local CombatMovement = require(controller.CombatMovement)
local SwingAnimation = require(controller.SwingAnimation)
local SwordSweep = require(controller.SwordSweep)
local SwordRig = require(script.Parent.SwordRig)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

type Pose = { [string]: CFrame }
type Move = SharedTypes.SwordMove
local cuts: { Move } = { "Opener", "Sweep", "Finisher" }
local scales = { Vector3.one, Vector3.new(1.18, 0.8, 1.1), Vector3.new(0.75, 1.15, 0.85) }
local fit, joints, size = SwordRig.Fit(Vector3.one, 0.937)

local function sample(move: Move, time: number, state: SwingAnimation.State?): Pose
	local pose = SwordRig.Rest()
	SwingAnimation.Apply(state or {}, pose, move, time, fit, 1, false, 0)
	return pose
end

local function same(a: CFrame, b: CFrame)
	expect((a.Position - b.Position).Magnitude < 0.0001).toBe(true)
	expect((a.LookVector - b.LookVector).Magnitude < 0.0001).toBe(true)
	expect((a.UpVector - b.UpVector).Magnitude < 0.0001).toBe(true)
end

describe("Sword stance", function()
	it("uses the same pose for the outgoing finish and incoming wind-up", function()
		for i = 1, 2 do
			local prior, move = cuts[i], cuts[i + 1]
			local finish, _, pelvis, heel = SwordSweep.Sample(16 / 30, prior)
			local draw, _, entry, lift = SwordSweep.Sample(0, move)
			for name, key in finish do
				same(draw[name], key)
			end
			same(entry, pelvis)
			expect(lift).toBeCloseTo(heel, 5)
		end
	end)

	it(
		"starts linked cuts from the last visible pose and clears the blend before contact",
		function()
			for i = 1, 2 do
				local prior, move = cuts[i], cuts[i + 1]
				local previous: SwingAnimation.State = {}
				local outgoing = sample(prior, 0.45, previous)
				local state = SwingAnimation.Begin(prior, move, outgoing, previous.heel)
				local linked = sample(move, 0, state)
				for name, key in outgoing do
					same(linked[name], key)
				end
				local first = SwordSweep.Window(move)
				local active = sample(move, first, state)
				for name, key in sample(move, first) do
					same(active[name], key)
				end
				expect(state.from).toBeNil()
				expect(SwingAnimation.Begin(prior, "Opener", outgoing).from).toBeNil()
			end
			expect(SwingAnimation.Begin("Finisher", "Opener", {}).from).toBeNil()
		end
	)

	it("plants the lead boot and back toe from idle through linked cuts and release", function()
		for _, scale in scales do
			for _, thigh in { 0.81, 0.937, 1.04 } do
				local avatar, skeleton, boot = SwordRig.Fit(scale, thigh)
				local movement = CombatMovement.new()
				CombatMovement.Advance(movement, Vector3.zero, 20, 0.5)
				local function ready(weight: number): Pose
					local pose = SwordRig.Rest()
					pose.Root = CFrame.new(0, -0.09, 0)
					CombatMovement.Apply(movement, avatar, pose, false, weight, true, true)
					return pose
				end
				local prior = ready(1)
				local toe = Vector3.new(0, -boot.Y / 2, -boot.Z / 2)
				local front = SwordRig.Foot(prior, skeleton, "Left")
				local rear = SwordRig.Foot(prior, skeleton, "Right") * toe
				local function checkFeet(pose: Pose)
					local left = SwordRig.Foot(pose, skeleton, "Left")
					local right = SwordRig.Foot(pose, skeleton, "Right")
					expect((left.Position - front.Position).Magnitude).toBeLessThan(0.01)
					expect(left.UpVector.Y).toBeGreaterThan(0.999)
					expect((right * toe - rear).Magnitude).toBeLessThan(0.01)
					expect(right.LookVector.Y).toBeLessThan(0.001)
				end
				local heel = 0
				for i, move in cuts do
					local state = SwingAnimation.Begin(cuts[i - 1], move, prior, heel)
					-- Include the fast opener draw as the ready stance fades out.
					for frame = 0, 32 do
						local t = frame / 60
						prior = ready(CombatMovement.DrawWeight(t))
						SwingAnimation.Apply(state, prior, move, t, avatar, 1, false, 0)
						checkFeet(prior)
					end
					heel = state.heel or 0
					for step = 0, 5 do
						local release = ready(1)
						SwingAnimation.Release(release, prior, step / 5, 1, avatar, 1, heel)
						checkFeet(release)
					end
				end
			end
		end
	end)

	it("loads the front foot, reverses the pivot and pushes up through the finisher", function()
		local load = sample("Opener", 0.16)
		local plant = sample("Opener", 0.51)
		local coil = sample("Sweep", 0.51)
		local first, last = SwordSweep.Window("Finisher")
		local low, rise = sample("Finisher", first), sample("Finisher", last)
		expect(plant.Root.Z).toBeLessThan(load.Root.Z)
		expect(plant.Root.X).toBeLessThan(load.Root.X)
		expect(coil.Root.X).toBeGreaterThan(plant.Root.X)
		expect(plant.Root.LookVector.X).toBeLessThan(coil.Root.LookVector.X)
		expect(rise.Root.Y).toBeGreaterThan(low.Root.Y + 0.12)
		local heel = Vector3.new(0, -size.Y / 2, size.Z / 2)
		local function rearHeight(pose: Pose): number
			return (SwordRig.Foot(pose, joints, "Right") * heel).Y + fit.height
		end
		expect(rearHeight(plant)).toBeGreaterThan(rearHeight(coil) + 0.05)
		expect(rearHeight(rise)).toBeGreaterThan(rearHeight(low) + 0.05)
	end)

	it("preserves the authored chest and hand path across proportions and Reduce Motion", function()
		local bridge = CFrame.new(0.05, 0.4, -0.12) * CFrame.Angles(0.18, -0.25, 0.1)
		local base = CFrame.new(0, -0.09, 0) * CFrame.Angles(-0.06, 0.07, 0)
		for _, scale in scales do
			local avatar = SwordRig.Fit(scale, 0.937, bridge)
			for _, move in cuts do
				local first, last = SwordSweep.Window(move)
				for _, time in { first, (first + last) / 2, last } do
					local keys = SwordSweep.Sample(time, move)
					local expected = base * CFrame.new(keys.Root.Position) * bridge * keys.Waist
					for _, reduced in { false, true } do
						local pose = SwordRig.Rest()
						pose.Root = base
						SwingAnimation.Apply({}, pose, move, time, avatar, 1, reduced, 0)
						same(pose.Root * avatar.waist * pose.Waist, expected)
						for _, joint in { "RightShoulder", "RightElbow", "RightWrist" } do
							same(pose[joint], keys[joint])
						end
					end
				end
			end
		end
	end)

	it("holds the fitted lower body through repeated hit-stop samples", function()
		for _, move in cuts do
			local first, last = SwordSweep.Window(move)
			local state: SwingAnimation.State = {}
			local t = (first + last) / 2
			local held = sample(move, t, state)
			local repeatPose = sample(move, t, state)
			for name in fit.stance do
				same(held[name], repeatPose[name])
			end
		end
	end)

	it("leaves running and jumping legs free through contact, linked draws and release", function()
		local stride = SwordRig.Rest()
		stride.RightHip = CFrame.Angles(0.7, 0, 0)
		stride.LeftHip = stride.RightHip:Inverse()
		stride.LeftKnee = CFrame.Angles(-0.3, 0, 0)
		for _, plant in { 0, 0.15 } do
			local function checkStride(pose: Pose)
				for name in fit.stance do
					same(pose[name], stride[name])
				end
			end
			for i, move in cuts do
				local previous: SwingAnimation.State = {}
				local prior = cuts[i - 1]
				local outgoing = if prior then sample(prior, 0.45, previous) else stride
				local state = SwingAnimation.Begin(prior, move, outgoing, previous.heel)
				local linked = table.clone(stride)
				SwingAnimation.Apply(state, linked, move, 0, fit, plant, false, 0, 0)
				checkStride(linked)
				same(linked.RightWrist, outgoing.RightWrist)

				local first = SwordSweep.Window(move)
				local active = table.clone(stride)
				SwingAnimation.Apply(state, active, move, first, fit, plant, false, 0, 0)
				checkStride(active)
				same(active.RightWrist, sample(move, first).RightWrist)
				local keys = SwordSweep.Sample(first, move)
				local motion = CFrame.new(keys.Root.Position * plant)
				same(
					active.Root * fit.waist * active.Waist,
					stride.Root * motion * fit.waist * keys.Waist
				)

				local release = table.clone(stride)
				local finish = sample(move, 0.51, previous)
				SwingAnimation.Release(release, finish, 0.5, plant, fit, 0, previous.heel or 0)
				checkStride(release)
				same(release.RightWrist, finish.RightWrist:Lerp(stride.RightWrist, 0.5))
			end
		end
	end)
end)
