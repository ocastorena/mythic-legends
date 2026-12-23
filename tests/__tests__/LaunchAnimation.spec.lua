--!strict
-- ServerStorage/Tests/__tests__/LaunchAnimation.spec

local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local LaunchAnimation =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.LaunchAnimation)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("Launch animation", function()
	it("waits for launch motion when a remote jump arrives first", function()
		local flight = LaunchAnimation.new(Vector3.new(0, 0, -36), false)
		for _, speed in { 40, 15, -5, -33 } do
			local jump = Vector3.new(0, speed, -20)
			expect(LaunchAnimation.HasLift(flight, jump, Vector3.yAxis * 5, 1)).toBe(false)
		end
		expect(LaunchAnimation.HasLift(flight, Vector3.new(0, 20, -36), Vector3.zero, 1)).toBe(true)
	end)

	it("accepts a turning launch before full speed in either direction", function()
		for _, side in { -1, 1 } do
			local flight = LaunchAnimation.new(Vector3.new(36 * side, 0, 0), false)
			local spin = Vector3.new(0, 0, -5.5 * side)
			local lift = Vector3.yAxis * 8
			expect(LaunchAnimation.HasLift(flight, lift, spin, 1)).toBe(true)
			expect(LaunchAnimation.HasLift(flight, lift, -spin, 1)).toBe(false)
			expect(LaunchAnimation.HasLift(flight, -lift, spin, 1)).toBe(false)
		end
	end)

	it("recognizes a body-deflected flight even when only the descent replicates", function()
		local flight = LaunchAnimation.new(Vector3.new(36, 0, 0), false)
		local falling = Vector3.new(12, -14, 3)
		expect(LaunchAnimation.HasLift(flight, falling, Vector3.zero, 0.64)).toBe(true)
		expect(LaunchAnimation.HasLift(flight, falling, Vector3.zero, 1)).toBe(false)
	end)

	it("catches up from interpolated movement when a remote velocity sample is late", function()
		local flight = LaunchAnimation.new(Vector3.new(0, 0, -36), false)
		local step, velocity =
			LaunchAnimation.ObserveStep(flight, 0.05, Vector3.new(0, 2, -3.6), Vector3.zero)
		expect(step).toBeCloseTo(0.1, 5)
		expect(LaunchAnimation.HasLift(flight, velocity, Vector3.zero, 0.93)).toBe(true)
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

	it("finishes exactly one turn across uneven updates without a floor sample", function()
		local flight = LaunchAnimation.new(Vector3.xAxis * 36, false)
		for _, dt in { 0.03, 0.06, 0.23, 0.07, 0.4 } do
			LaunchAnimation.Advance(flight, dt, -10, nil, 196.2)
		end
		expect(flight.phase).toBe(1)
		LaunchAnimation.Advance(flight, 0.3, 0, 0, 0)
		expect(flight.phase).toBe(1)
	end)
end)
