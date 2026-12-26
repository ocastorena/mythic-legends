--!strict
-- ServerStorage/Tests/__tests__/LaunchAnimation.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local config = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local landing = config.landing
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local LaunchAnimation =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.LaunchAnimation)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("Launch animation", function()
	it("paces low flinches independently of a missed takeoff or raised floor", function()
		local seconds = config.launchAnimation.recoilSeconds
		for _, move in { "Opener", "Sweep" } do
			local flight = LaunchAnimation.new(Vector3.xAxis * 3, false, move)
			LaunchAnimation.Advance(flight, seconds * 0.5, -3, 0, 196.2)
			expect(flight.phase).toBeCloseTo(0.5)
			LaunchAnimation.Advance(flight, seconds, -30, nil, 196.2)
			expect(flight.phase).toBe(1)
			expect(flight.landed).toBe(false)
			expect(LaunchAnimation.TouchDown(flight, 0, 12, nil)).toBe(true)
			expect(flight.hardLanding).toBe(true)
		end
	end)

	it("releases a settled remote after a missed low arc only with support", function()
		for _, move in { "Opener", "Sweep", "Finisher" } do
			local flight = LaunchAnimation.new(Vector3.xAxis * 3, false, move)
			expect(LaunchAnimation.TouchDown(flight, 0, 1, nil)).toBe(false)
			LaunchAnimation.Advance(flight, 0.6, 0, 0, 196.2)
			expect(LaunchAnimation.TouchDown(flight, 0, nil, nil)).toBe(false)
			expect(LaunchAnimation.TouchDown(flight, 3, 1, nil)).toBe(false)
			expect(LaunchAnimation.TouchDown(flight, 0, 1, nil)).toBe(move ~= "Finisher")
			expect(flight.hardLanding).toBe(false)
		end
	end)

	it("waits for launch motion when a remote jump arrives first", function()
		for _, speed in { 28.8, 36, 41.4 } do
			local flight = LaunchAnimation.new(Vector3.new(0, 0, -speed), false)
			for _, vertical in { 40, 15, -5, -33 } do
				local jump = Vector3.new(0, vertical, -20)
				expect(LaunchAnimation.HasLift(flight, jump, false)).toBe(false)
			end
			expect(LaunchAnimation.HasLift(flight, Vector3.new(0, 20, speed), false)).toBe(false)
			expect(LaunchAnimation.HasLift(flight, Vector3.new(0, 20, -speed), false)).toBe(true)
		end
	end)

	it("waits for vertical motion and accepts an obstructed launch under control", function()
		local flight = LaunchAnimation.new(Vector3.xAxis * 36, false)
		for _, controlled in { true, false } do
			expect(LaunchAnimation.HasLift(flight, Vector3.zero, controlled)).toBe(false)
			expect(LaunchAnimation.HasLift(flight, flight.planar, controlled)).toBe(false)
		end
		expect(LaunchAnimation.HasLift(flight, Vector3.yAxis * 8, true)).toBe(true)
		expect(LaunchAnimation.HasLift(flight, Vector3.yAxis * 8, false)).toBe(false)
	end)

	it("recognizes a launch when the first replicated sample is on descent", function()
		local flight = LaunchAnimation.new(Vector3.new(36, 0, 0), false)
		local falling = Vector3.new(12, -14, 3)
		expect(LaunchAnimation.HasLift(flight, falling, true)).toBe(true)
		expect(LaunchAnimation.HasLift(flight, falling, false)).toBe(false)
		expect(LaunchAnimation.HasLift(flight, Vector3.new(35, -14, 6), false)).toBe(true)
	end)

	it("distinguishes a batched jump from the following launch with stale velocity", function()
		local flight = LaunchAnimation.new(Vector3.xAxis * 36, false)
		local dt = 1 / 60
		for _, speed in { 20, 36 } do
			for _ = 1, 2 do
				LaunchAnimation.ObserveStep(flight, dt, Vector3.zero, Vector3.zero)
			end
			local delta = Vector3.new(speed, 30, 0) * (3 * dt)
			local _, velocity = LaunchAnimation.ObserveStep(flight, dt, delta, Vector3.zero)
			expect(LaunchAnimation.HasLift(flight, velocity, false)).toBe(speed == 36)
		end
	end)

	it("catches up from interpolated movement when a remote velocity sample is late", function()
		local flight = LaunchAnimation.new(Vector3.new(0, 0, -36), false)
		local step, velocity =
			LaunchAnimation.ObserveStep(flight, 0.05, Vector3.new(0, 2, -3.6), Vector3.zero)
		expect(step).toBeCloseTo(0.1, 5)
		expect(LaunchAnimation.HasLift(flight, velocity, false)).toBe(true)
		local _, falling =
			LaunchAnimation.ObserveStep(flight, 0.05, Vector3.new(0, -1, -4), Vector3.yAxis * 4)
		expect(falling.Y).toBe(-20)
		local _, stopped = LaunchAnimation.ObserveStep(flight, 0, Vector3.yAxis, Vector3.zero)
		expect(stopped).toBe(Vector3.zero)
	end)

	it("does not count a stalled frame twice when replicated movement catches up", function()
		local flight = LaunchAnimation.new(Vector3.xAxis * 36, false)
		LaunchAnimation.Advance(flight, 0.1, 20, nil, 196.2)
		local step = LaunchAnimation.ObserveStep(flight, 0.05, Vector3.xAxis * 5.4, Vector3.zero)
		expect(step).toBeCloseTo(0.05, 5)
	end)

	it("opens early above a raised floor and never reverses over a ledge", function()
		local flight = LaunchAnimation.new(Vector3.new(0, 0, -36), false)
		LaunchAnimation.Advance(flight, 0.3, 8, 0, 196.2)
		expect(flight.phase < 0.7).toBe(true)
		LaunchAnimation.Advance(flight, 0.03, -22, 1, 196.2)
		local open = flight.phase
		expect(open > 0.9).toBe(true)
		LaunchAnimation.Advance(flight, 0.02, -27, 10, 196.2)
		expect(flight.phase).toBe(open)
		LaunchAnimation.Advance(flight, 0.02, -30, -0.1, 196.2)
		expect(flight.phase).toBe(1)
		expect(flight.landed).toBe(false)
	end)

	it("does not reach early when a finisher catches a falling defender", function()
		local flight = LaunchAnimation.new(Vector3.xAxis * 36, false)
		LaunchAnimation.Advance(flight, 1 / 30, -20, 1, 196.2)
		LaunchAnimation.Advance(flight, 1 / 30, 8, nil, 196.2)
		expect(flight.phase < LaunchAnimation.APEX_PHASE).toBe(true)
	end)

	it("holds the tuck through ascent and reaches just before a level landing", function()
		local flight = LaunchAnimation.new(Vector3.xAxis * 36, false)
		LaunchAnimation.Advance(flight, 0.34, 2, nil, 196.2)
		expect(flight.phase <= LaunchAnimation.APEX_PHASE).toBe(true)
		LaunchAnimation.Advance(flight, 0.03, -4, 8, 196.2)
		expect(flight.phase >= LaunchAnimation.APEX_PHASE and flight.phase < 0.8).toBe(true)
		LaunchAnimation.Advance(flight, 0.17, -37, 4.7, 196.2)
		expect(flight.phase > 0.8 and flight.phase < 1).toBe(true)
		LaunchAnimation.Advance(flight, 0.08, -53, 0.9, 196.2)
		expect(flight.phase).toBe(1)
		expect(flight.landed).toBe(false)
	end)

	it("loosens the tuck on long falls and saves the full reach for a visible floor", function()
		local flight = LaunchAnimation.new(Vector3.xAxis * 36, false)
		LaunchAnimation.Advance(flight, 0.34, 0, nil, 196.2)
		for _, dt in { 0.06, 0.23, 0.07, 0.4 } do
			local previous = flight.phase
			LaunchAnimation.Advance(flight, dt, -10, nil, 196.2)
			expect(flight.phase > previous and flight.phase < 1).toBe(true)
		end
		local previous = flight.phase
		LaunchAnimation.Advance(flight, 0.3, 0, 0, 0)
		expect(flight.phase).toBe(previous)
		LaunchAnimation.Advance(flight, 0.03, -60, 1, 196.2)
		expect(flight.phase).toBe(1)
	end)

	it("banks with steering and keeps the last valid heading through a rebound", function()
		local initial = Vector3.xAxis * 36
		local flight = LaunchAnimation.new(initial, false)
		local turn = math.rad(config.directionalInfluence.maxDegrees)
		local steered = CFrame.Angles(0, turn, 0) * initial
		LaunchAnimation.FollowHeading(flight, steered)
		local axis = flight.axis
		expect(axis:Dot(-steered.Unit:Cross(Vector3.yAxis))).toBeCloseTo(1, 5)
		expect(flight.planar).toBe(initial)
		for _, velocity in { Vector3.zero, -initial, Vector3.zAxis * 15 } do
			LaunchAnimation.FollowHeading(flight, velocity)
			expect(flight.axis).toBe(axis)
		end
		LaunchAnimation.TouchDown(flight, 0, 0, true)
		LaunchAnimation.FollowHeading(flight, initial)
		expect(flight.axis).toBe(axis)
	end)

	it("remembers the descent before braking and signals floor contact only once", function()
		for _, hard in { false, true } do
			local flight = LaunchAnimation.new(Vector3.xAxis * 36, false)
			local speed = landing.hardDescentSpeed - (if hard then 0 else 1)
			LaunchAnimation.Advance(flight, 1 / 30, -speed, 2, 196.2)
			expect(LaunchAnimation.TouchDown(flight, -speed, nil, nil)).toBe(false)
			LaunchAnimation.Advance(flight, 1 / 30, -landing.contactDescentSpeed, 0, 196.2)
			expect(LaunchAnimation.TouchDown(flight, -landing.contactDescentSpeed, 12, nil)).toBe(
				true
			)
			expect(flight.hardLanding).toBe(hard)
			expect(LaunchAnimation.TouchDown(flight, 0, 14, true)).toBe(false)
			expect(flight.floorY).toBe(12)
		end
	end)

	it("ignores takeoff and upward motion even when close to a floor", function()
		local flight = LaunchAnimation.new(Vector3.zAxis * 36, false)
		expect(LaunchAnimation.TouchDown(flight, 0, 4, nil)).toBe(false)
		LaunchAnimation.Advance(flight, 1 / 30, -14, 2, 196.2)
		expect(LaunchAnimation.TouchDown(flight, 8, 4, nil)).toBe(false)
		expect(flight.landed).toBe(false)
	end)

	it("uses the local controller's classification when the rendered speed differs", function()
		for _, hard in { false, true } do
			local flight = LaunchAnimation.new(Vector3.zAxis * 36, false)
			local speed = if hard then -4 else -50
			LaunchAnimation.Advance(flight, 1 / 15, speed, 0, 196.2)
			expect(LaunchAnimation.TouchDown(flight, 0, 8, hard)).toBe(true)
			expect(flight.hardLanding).toBe(hard)
		end
	end)

	it("ends a confirmed recovery on moving support without inventing a floor", function()
		local flight = LaunchAnimation.new(Vector3.zAxis * 36, true)
		expect(LaunchAnimation.TouchDown(flight, 0, nil, true)).toBe(true)
		expect(flight.landed).toBe(true)
		expect(flight.floorY).toBeNil()
		expect(LaunchAnimation.TouchDown(flight, -30, 4, nil)).toBe(false)
	end)
end)
