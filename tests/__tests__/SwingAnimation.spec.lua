--!strict
-- ServerStorage/Tests/__tests__/SwingAnimation.spec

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

local MeleeHitbox = require(controller.MeleeHitbox)
local bridge = CFrame.new(0, 0.4, 0)

-- Measured R15 attachment offsets and the wooden guard and tip positions
-- in hand space. Include the upper arm, forearm and hand in the sweep.
local function grip(state: SwingAnimation.State, move: Move, time: number, yaw: number): CFrame
	local pose: Pose = {
		Root = CFrame.new(0, -0.09, 0),
		Waist = CFrame.identity,
		RightShoulder = CFrame.identity,
		RightElbow = CFrame.identity,
		RightWrist = CFrame.identity,
	}
	SwingAnimation.Apply(state, pose, move, time, bridge, 1, false, yaw)
	return CFrame.new(0, -1, 0)
		* pose.Root
		* bridge
		* pose.Waist
		* CFrame.new(1, 1.363, 0)
		* pose.RightShoulder
		* CFrame.new(0.5, -0.728, 0)
		* pose.RightElbow
		* CFrame.new(0, -0.76, 0)
		* pose.RightWrist
		* CFrame.new(-0.117, -0.216, 0)
end

-- Reuse the live marker clipping and oriented-box contact routines. Include
-- the partial frames on both ends, even when a step crosses both markers.
local function touches(
	move: Move,
	rate: number,
	target: CFrame,
	yaw: number,
	size: Vector3?
): boolean
	local first, last = SwordSweep.Window(move)
	local speed = runtime.swordPlaybackSpeed
	local state: SwingAnimation.State = {}
	local t = 0
	local previous = grip(state, move, t, yaw)
	while t < last do
		local drawing = move == "Opener" and t < runtime.swordOpener.drawEndSeconds
		local dt = speed * (if drawing then runtime.swordOpener.drawSpeed else 1) / rate
		local current = grip(state, move, t + dt, yaw)
		local a, b = MeleeHitbox.ClipSweep(previous, current, t, t + dt, first, last)
		if a and b then
			local samples = math.ceil(6 * speed)
			for i = 0, samples do
				local blade = a:Lerp(b, i / samples) * CFrame.new(0, 0, -2.285)
				if
					MeleeHitbox.SampleContact(
						blade,
						Vector3.new(0.8, 0.8, 3.67),
						nil,
						target,
						size or Vector3.new(2, 2, 1),
						1,
						nil
					)
				then
					return true
				end
			end
		end
		previous = current
		t += dt
	end
	return false
end

describe("Mounted sword trajectories", function()
	it("drives the opener diagonally through the center and under the shield arm", function()
		local first, last = SwordSweep.Window("Opener")
		local function tip(time: number): Vector3
			return grip({}, "Opener", time, 0) * Vector3.new(0, 0, -4.12)
		end
		local draw = tip(runtime.bladeTrail.startSeconds)
		local high, middle, low = tip(first), tip((first + last) / 2), tip(last)
		expect(draw.X > 2 and high.X > 0 and high.Y > 3).toBe(true)
		expect(math.abs(middle.X) < 0.5 and middle.Z < -5).toBe(true)
		expect(low.X < -1 and low.Y < -1 and low.Y > -3).toBe(true)
	end)

	it(
		"reaches a frontal opponent on all three cuts without hitting a distant or rear target",
		function()
			for _, move in cuts do
				for _, rate in { 15, 24, 30, 60, 144 } do
					expect(touches(move, rate, CFrame.new(0, 0, -4.5), 0)).toBe(true)
					expect(touches(move, rate, CFrame.new(0, 0, -7), 0)).toBe(false)
					expect(touches(move, rate, CFrame.new(0, 0, 4), 0)).toBe(false)
				end
			end
		end
	)

	it("intercepts a falling opponent's foot before dropping to torso height", function()
		-- The left foot of the facing Studio rig during the 3.5-stud jump trial.
		local foot = CFrame.new(0.6, 2.4, -3.3)
		local size = Vector3.new(0.84, 0.63, 1.24)
		for _, rate in { 30, 60, 144 } do
			expect(touches("Opener", rate, foot, 0, size)).toBe(true)
		end
	end)

	it("preserves aimed openers and reserves wide-side hits for the reverse sweep", function()
		for _, side in { -1, 1 } do
			local yaw = -side * math.rad(runtime.swordOpener.maxYawDegrees)
			local wide = CFrame.new(side * 3.6, 0, -2.6)
			for _, rate in { 30, 60 } do
				expect(touches("Opener", rate, CFrame.new(side * 2.45, 0, -4.5), yaw)).toBe(true)
				expect(touches("Opener", rate, wide, 0)).toBe(false)
				expect(touches("Sweep", rate, wide, 0)).toBe(true)
			end
		end
	end)

	it("holds the sampled hand through hit-stop, including an aimed end crossing", function()
		for _, move in cuts do
			local state: SwingAnimation.State = {}
			local _, last = SwordSweep.Window(move)
			local held = grip(state, move, last + 0.03, 0.3)
			expect(grip(state, move, last + 0.03, 0.3)).toBe(held)
			expect(grip(state, move, last + 0.10, 0.3) == held).toBe(false)
		end
	end)
end)
