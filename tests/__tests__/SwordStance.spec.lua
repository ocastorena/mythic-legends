--!strict
-- ServerStorage/Tests/__tests__/SwordStance.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local controller = StarterPlayer.StarterPlayerScripts.Controllers.CombatController
local SwingAnimation = require(controller.SwingAnimation)
local SwordSweep = require(controller.SwordSweep)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

type Pose = { [string]: CFrame }
type Move = SharedTypes.SwordMove
local cuts: { Move } = { "Opener", "Sweep", "Finisher" }

local bridge = CFrame.new(0.05, 0.4, -0.12) * CFrame.Angles(0.18, -0.25, 0.1)

local function sample(
	move: Move,
	time: number,
	plant: number,
	reduced: boolean,
	state: SwingAnimation.State?
): Pose
	local pose: Pose = {
		Root = CFrame.identity,
		Waist = CFrame.identity,
		Neck = CFrame.identity,
		RightShoulder = CFrame.identity,
		RightElbow = CFrame.identity,
		RightWrist = CFrame.identity,
		LeftShoulder = CFrame.identity,
		LeftElbow = CFrame.identity,
		LeftWrist = CFrame.identity,
		RightHip = CFrame.identity,
		RightKnee = CFrame.identity,
		RightAnkle = CFrame.identity,
		LeftHip = CFrame.identity,
		LeftKnee = CFrame.identity,
		LeftAnkle = CFrame.identity,
	}
	SwingAnimation.Apply(
		state or {},
		pose,
		move,
		time,
		bridge,
		plant,
		reduced,
		math.rad(runtime.swordOpener.maxYawDegrees)
	)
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
			local finish = SwordSweep.Sample(16 / 30, prior)
			local draw = SwordSweep.Sample(0, move)
			for name, key in finish do
				same(draw[name], key)
			end
		end
	end)

	it(
		"starts linked cuts from the last visible pose and clears the blend before contact",
		function()
			for i = 1, 2 do
				local prior, move = cuts[i], cuts[i + 1]
				local outgoing = sample(prior, 0.45, 1, false)
				local state = SwingAnimation.Begin(prior, move, outgoing)
				local linked = sample(move, 0, 1, false, state)
				for name, key in outgoing do
					same(linked[name], key)
				end
				local first = SwordSweep.Window(move)
				local active = sample(move, first, 1, false, state)
				for name, key in sample(move, first, 1, false) do
					same(active[name], key)
				end
				expect(state.from).toBeNil()
				expect(SwingAnimation.Begin(prior, "Opener", outgoing).from).toBeNil()
			end
			expect(SwingAnimation.Begin("Finisher", "Opener", {}).from).toBeNil()
		end
	)

	it("pivots on a level lead foot, then drives up through the finisher", function()
		-- Distances between the R15 hip, knee and ankle attachments.
		local function foot(pose: Pose): CFrame
			return pose.Root
				* CFrame.new(0.5, 0, 0)
				* pose.RightHip
				* CFrame.new(0, -0.937, 0)
				* pose.RightKnee
				* CFrame.new(-0.047, -0.674, 0.011)
				* pose.RightAnkle
		end
		local planted = sample("Opener", 0.51, 1, false)
		local anchor = foot(planted)
		for _, move in cuts do
			local first, last = SwordSweep.Window(move)
			for i = 0, 8 do
				local pose = sample(move, first + (last - first) * i / 8, 1, false)
				local sole = foot(pose)
				expect((sole.Position - anchor.Position).Magnitude < 0.09).toBe(true)
				expect(sole.UpVector.Y > 0.995).toBe(true)
			end
		end
		local rear = planted.Root * planted.LeftHip * planted.LeftKnee * planted.LeftAnkle
		expect(rear.LookVector.Y < -0.15).toBe(true)
		expect(sample("Finisher", 0.36, 1, false).Root.Y > planted.Root.Y + 0.14).toBe(true)
	end)

	it("keeps the same blade path when Reduce Motion softens the pivot", function()
		for _, move in cuts do
			local first, last = SwordSweep.Window(move)
			for _, time in { first, (first + last) / 2, last } do
				local full = sample(move, time, 1, false)
				local soft = sample(move, time, 1, true)
				same(full.Root * bridge * full.Waist, soft.Root * bridge * soft.Waist)
				for _, hip in { "LeftHip", "RightHip" } do
					same(full.Root * full[hip], soft.Root * soft[hip])
				end
				for _, joint in { "RightShoulder", "RightElbow", "RightWrist" } do
					same(full[joint], soft[joint])
				end
			end
		end
	end)

	it("softens a running stride and leaves the jump animation on the legs", function()
		for _, move in cuts do
			local time = SwordSweep.Window(move)
			local full = sample(move, time, 1, false)
			local run = sample(move, time, 0.15, false)
			expect(run.Root.Position.Magnitude < full.Root.Position.Magnitude).toBe(true)
			local airborne = sample(move, time, 0, false)
			same(airborne.RightKnee, CFrame.identity)
			same(airborne.Root, CFrame.identity)
			same(airborne.RightWrist, full.RightWrist)
		end
	end)

	it("keeps jumping legs free through a linked draw and release", function()
		for i = 1, 2 do
			local prior, move = cuts[i], cuts[i + 1]
			local outgoing = sample(prior, 0.45, 1, false)
			local state = SwingAnimation.Begin(prior, move, outgoing)
			local linked = sample(move, 0, 0, false, state)
			same(linked.RightWrist, outgoing.RightWrist)
			same(linked.Root, CFrame.identity)
			same(linked.LeftHip, CFrame.identity)
			same(linked.RightKnee, CFrame.identity)
			local first = SwordSweep.Window(move)
			local active = sample(move, first, 0, false, state)
			same(active.RightWrist, sample(move, first, 0, false).RightWrist)

			local jump = CFrame.Angles(0.6, 0, 0)
			local release = { LeftHip = jump, RightWrist = CFrame.identity }
			SwingAnimation.BlendFrom(release, outgoing, 0.5, 0)
			same(release.LeftHip, jump)
			same(release.RightWrist, outgoing.RightWrist:Lerp(CFrame.identity, 0.5))
		end
	end)
end)
