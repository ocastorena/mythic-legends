--!strict
-- ServerStorage/Tests/__tests__/SwordStance.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local sword = require(ReplicatedStorage.Shared.Configurations.Equipment).profiles.wooden_sword
local SwordStance =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.SwordStance)
local SwordSweep =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.SwordSweep)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

type Pose = { [string]: CFrame }
local cuts: { SwordStance.Cut } = { "Opener", "Sweep", "Finisher" }
local markers = assert(sword.hitMarkers, "The wooden sword requires its contact markers")
local bridge = CFrame.new(0.05, 0.68, -0.12) * CFrame.Angles(0.18, -0.25, 0.1)

local function window(move: SwordStance.Cut): (number, number)
	if move == "Opener" then
		return markers.startSeconds, markers.endSeconds
	end
	return SwordSweep.Window(move)
end

local function stride(): Pose
	return {
		Root = CFrame.new(0.03, 0.02, 0.01) * CFrame.Angles(-0.12, 0.3, 0.04),
		Waist = CFrame.Angles(0, math.rad(runtime.swordOpener.maxYawDegrees), 0),
		RightShoulder = CFrame.Angles(1, 0.2, -0.1),
		RightElbow = CFrame.Angles(0.3, 0, 0),
		RightWrist = CFrame.Angles(-0.8, 0, 0.4),
		LeftHip = CFrame.Angles(0.4, 0, 0),
		RightHip = CFrame.Angles(-0.4, 0, 0),
		LeftKnee = CFrame.Angles(-0.3, 0, 0),
		RightKnee = CFrame.Angles(-0.1, 0, 0),
		LeftAnkle = CFrame.identity,
		RightAnkle = CFrame.identity,
	}
end

-- Include the reach of each arm segment so a pivot error also moves the tip.
local function blade(pose: Pose): CFrame
	return pose.Root
		* bridge
		* pose.Waist
		* CFrame.new(1, 0.5, 0)
		* pose.RightShoulder
		* CFrame.new(0, -0.8, 0)
		* pose.RightElbow
		* CFrame.new(0, -0.7, 0)
		* pose.RightWrist
		* CFrame.new(0, 0, -4)
end

local function expectSameFrame(actual: CFrame, expected: CFrame)
	expect((actual.Position - expected.Position).Magnitude < 0.0001).toBe(true)
	expect((actual.LookVector - expected.LookVector).Magnitude < 0.0001).toBe(true)
	expect((actual.UpVector - expected.UpVector).Magnitude < 0.0001).toBe(true)
end

local function finish(move: SwordStance.Cut): Pose
	local pose = stride()
	local _, last = window(move)
	SwordStance.Apply(pose, move, 16 / 30, last, bridge, 1, false, nil)
	return pose
end

describe("Sword stance", function()
	it("keeps the aimed blade and both samples bracketing contact on the original path", function()
		for _, move in cuts do
			local first, last = window(move)
			local step = runtime.swordPlaybackSpeed / 15
			local crossing = last + step / 2
			local previous = if move == "Sweep" then "Opener" else "Sweep"
			local link = SwordStance.Link(previous, move, finish(previous))
			for _, t in { first - step, first, (first + last) / 2, last - step / 2, crossing } do
				local base = stride()
				if move ~= "Opener" then
					local draw = SwordStance.DrawTime(link, t, step)
					expect(draw).toBe(t)
					local keys, weight = SwordSweep.Sample(draw, move)
					for name, key in keys do
						base[name] = (base[name] or CFrame.identity):Lerp(key, weight)
					end
				end
				for _, reduced in { false, true } do
					for _, plant in { 0.15, 1 } do
						local pose = table.clone(base)
						local endSample = if t >= last then t else nil
						SwordStance.Apply(pose, move, t, endSample, bridge, plant, reduced, link)
						expectSameFrame(blade(pose), blade(base))
					end
				end
			end
		end
	end)

	it("holds the first sample beyond the end marker until playback advances", function()
		for _, move in cuts do
			local _, last = window(move)
			local crossing = last + 0.03
			local held = stride()
			SwordStance.Apply(held, move, crossing, crossing, bridge, 1, false, nil)
			expectSameFrame(blade(held), blade(stride()))
			local replay = stride()
			SwordStance.Apply(replay, move, crossing, crossing, bridge, 1, false, nil)
			for name, transform in held do
				expectSameFrame(replay[name], transform)
			end
			expect((blade(finish(move)).Position - blade(held).Position).Magnitude > 0.1).toBe(true)
		end
	end)

	it("carries the previous finish into only the next grounded cut, then releases it", function()
		expect(SwordStance.Link(nil, "Opener", {})).toBeNil()
		expect(SwordStance.Link("Finisher", "Opener", {})).toBeNil()
		expect(SwordStance.Link("Opener", "Finisher", {})).toBeNil()
		for i = 1, 2 do
			local prior, move = cuts[i], cuts[i + 1]
			local previous = finish(prior)
			expect(SwordStance.Link(prior, "Slam", previous)).toBeNil()
			local link = assert(SwordStance.Link(prior, move, previous))
			local first = window(move)
			local draw = SwordStance.DrawTime(link, 0, runtime.swordPlaybackSpeed / 30)
			expect(draw > first / 2 and draw < first).toBe(true)
			local pose = stride()
			SwordStance.Apply(pose, move, 0, nil, bridge, 1, false, link)
			for name, transform in previous do
				expectSameFrame(pose[name], transform)
			end
			local early = stride()
			SwordStance.Apply(early, move, first / 4, nil, bridge, 1, false, link)
			local reach = (previous.Root.Position - stride().Root.Position).Magnitude
			local shift = (early.Root.Position - previous.Root.Position).Magnitude
			expect(shift > 0 and shift < reach).toBe(true)
			local linked, fresh = stride(), stride()
			SwordStance.Apply(linked, move, first, nil, bridge, 1, false, link)
			SwordStance.Apply(fresh, move, first, nil, bridge, 1, false, nil)
			for name, transform in fresh do
				expectSameFrame(linked[name], transform)
			end
		end
	end)

	it(
		"softens the plant while moving or reducing motion, leaving airborne strides alone",
		function()
			for _, move in cuts do
				local first = window(move)
				local base = stride()
				local function sample(plant: number, reduced: boolean, joint: CFrame?): Pose
					local pose = table.clone(base)
					SwordStance.Apply(pose, move, first, nil, joint, plant, reduced, nil)
					return pose
				end
				local planted = sample(1, false, bridge)
				local full = (planted.Root.Position - base.Root.Position).Magnitude
				local softened: { Pose } = { sample(0.15, false, bridge), sample(1, true, bridge) }
				for _, soft in softened do
					local shift = (soft.Root.Position - base.Root.Position).Magnitude
					expect(shift > 0 and shift < full).toBe(true)
				end
				local unplanted: { Pose } = { sample(0, false, bridge), sample(1, false, nil) }
				for _, free in unplanted do
					for name, transform in base do
						expectSameFrame(free[name], transform)
					end
				end
			end
		end
	)

	it("loads the lead foot, lifts the back heel and settles upright on both feet", function()
		local base = stride().Root
		local high = base:ToObjectSpace(finish("Finisher").Root)
		for _, move in cuts do
			local pose = finish(move)
			local pelvis = base:ToObjectSpace(pose.Root)
			if move ~= "Finisher" then
				expect(pelvis.Y < high.Y).toBe(true)
			end
			for _, side in { "Left", "Right" } do
				local foot = pelvis
					* pose[side .. "Hip"]
					* pose[side .. "Knee"]
					* pose[side .. "Ankle"]
				if side == "Left" and move ~= "Finisher" then
					expect(foot.LookVector.Y < -0.1).toBe(true)
				else
					expect((foot.UpVector - Vector3.yAxis).Magnitude < 0.0001).toBe(true)
				end
			end
		end
	end)
end)
