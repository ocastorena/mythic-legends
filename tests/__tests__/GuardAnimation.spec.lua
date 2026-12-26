--!strict
-- ServerStorage/Tests/__tests__/GuardAnimation.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local guard = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).guard
local controller = StarterPlayer.StarterPlayerScripts.Controllers.CombatController
local GuardAnimation = require(controller.GuardAnimation)
local ReactionRig = require(controller.ReactionRig)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

type Pose = GuardAnimation.Pose

-- Measured Studio R15 joint offsets and wooden Shield centre in left hand space.
local function pelvis(pose: Pose): CFrame
	return CFrame.new(0, -1, 0) * pose.Root * CFrame.new(0, 0.13, -0.1)
end

local function shield(pose: Pose): Vector3
	local hand = pelvis(pose)
		* CFrame.new(0, 0.27, 0.1)
		* pose.Waist
		* CFrame.new(-1, 1.363, 0)
		* pose.LeftShoulder
		* CFrame.new(-0.5, -0.728, 0)
		* pose.LeftElbow
		* CFrame.new(0, -0.76, 0)
		* pose.LeftWrist
	return hand * Vector3.new(-0.229, -0.361, 0.002)
end

local function boot(pose: Pose, side: string, sign: number): CFrame
	return pelvis(pose)
		* CFrame.new(sign * 0.5, -0.13, 0.1)
		* pose[side .. "Hip"]
		* CFrame.new(0, -0.937, 0)
		* pose[side .. "Knee"]
		* CFrame.new(-sign * 0.047, -0.674, 0.011)
		* pose[side .. "Ankle"]
		* CFrame.new(0, -0.046, -0.151)
end

describe("Shield guard animation", function()
	it("joins raise to hold at the marker and lowers from the last displayed pose", function()
		local _, raised, finish = GuardAnimation.Sample("Raise", guard.raiseMarkerSeconds, 0, {})
		local start, held, weight = GuardAnimation.Sample("Hold", 0, 0, {})
		expect(finish).toBe(1)
		expect(weight).toBe(0)
		expect(start).toBe(raised)
		local brace = GuardAnimation.Block(false)
		expect(held).toBe(brace)
		local _, lift = GuardAnimation.Sample("Raise", guard.raiseMarkerSeconds / 4, 0, {})
		assert(lift, "Missing intermediate guard pose")
		local from, _, progress = GuardAnimation.Sample("Lower", 0, 0, lift)
		expect(from).toBe(lift)
		expect(progress).toBe(0)
	end)

	it("keeps the face of the Shield up while the arm folds and drives back out", function()
		local brace, catch, drive = GuardAnimation.Block(false)
		for _, pose in { brace, catch, drive } do
			local center = shield(pose)
			expect(center.Y > 0 and math.abs(center.X) < 0.5 and center.Z < -1.5).toBe(true)
		end
		expect(shield(catch).Z > shield(brace).Z + 0.4).toBe(true)
		expect(shield(drive).Z < shield(brace).Z).toBe(true)
		local _, _, broken, recover = GuardAnimation.Block(true)
		expect(shield(broken).X < -2).toBe(true)
		expect(shield(recover).Y < 0).toBe(true)
	end)

	it("plants both boots in a split stance through the block and the final break", function()
		local size = Vector3.new(0.836, 0.628, 1.242)
		local brace, catch, drive = GuardAnimation.Block(false)
		local _, _, broken, recover = GuardAnimation.Block(true)
		for _, pose in { brace, catch, drive, broken, recover } do
			expect(pose.Root.X).toBe(0)
			expect(pose.Root.Z).toBe(0)
			local front = boot(pose, "Left", -1)
			local back = boot(pose, "Right", 1)
			expect(front.Z < back.Z - 0.6).toBe(true)
			for _, foot in { front, back } do
				expect(math.abs(ReactionRig.Sole(foot, size) + 2.97) < 0.05).toBe(true)
				expect(foot.UpVector.Y > 0.99).toBe(true)
			end
		end
		expect(catch.Root.Y < brace.Root.Y).toBe(true)
		expect(broken.Root.Y < catch.Root.Y).toBe(true)
	end)
end)
