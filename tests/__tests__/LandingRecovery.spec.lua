--!strict
-- ServerStorage/Tests/__tests__/LandingRecovery.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Controller = StarterPlayer.StarterPlayerScripts.Controllers.CombatController
local Recovery = require(Controller.LandingRecovery)
local Config = ReplicatedStorage.Shared.Configurations
local landing = require(Config.CombatRuntime).landing
local duration = require(Config.Equipment).presentationDefaults.landingRecoverySeconds
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("Launch landing control", function()
	it("carries a fast descent to boot height within the upcoming step", function()
		for _, dt in { 1 / 30, 1 / 60, 1 / 144 } do
			local clearance = 36 * dt + landing.supportAllowanceStuds / 2
			local approach = Recovery.Descent(-54, clearance, dt, 196.2)
			local remaining = clearance + approach * dt - 98.1 * dt ^ 2
			expect(remaining).toBeCloseTo(landing.supportAllowanceStuds / 2, 4)
			expect(Recovery.Descent(-54, 8, dt, 196.2)).toBe(-54)
			expect(Recovery.Descent(-54, 0, dt, 196.2)).toBe(-landing.contactDescentSpeed)
			expect(Recovery.Descent(2, 0, dt, 196.2)).toBe(2)
		end
	end)

	it("tapers only the end of a supported hard skid and stops braking over a ledge", function()
		for _, dt in { 1 / 30, 1 / 60, 1 / 144 } do
			local state = Recovery.New(duration)
			Recovery.Step(state, dt, -40, true, false)
			expect(Recovery.SkidScale(state, dt)).toBe(1)
			Recovery.Step(state, dt, -4, true, true)
			expect(Recovery.SkidScale(state, dt)).toBe(1)
			local speed = 36
			repeat
				speed *= Recovery.SkidScale(state, dt)
			until Recovery.Step(state, dt, 0, false, true)
			expect(speed).toBeCloseTo(0, 4)
			Recovery.Step(state, dt, -1, false, false)
			expect(Recovery.SkidScale(state, dt)).toBe(1)
		end
		local light = Recovery.New(duration)
		Recovery.Step(light, 0, -4, true, true)
		expect(Recovery.SkidScale(light, duration)).toBe(1)
	end)
	it("predicts descending input range without advancing recovery on a predicted floor", function()
		local horizon = landing.bufferSeconds
		expect(Recovery.LookAhead(1, 196.2)).toBe(0)
		expect(Recovery.LookAhead(0, 196.2)).toBe(0)
		expect(Recovery.LookAhead(-36, 196.2)).toBeCloseTo(36 * horizon + 98.1 * horizon ^ 2, 5)
		local state = Recovery.New(duration)
		expect(state.phase).toBe("Flight")
		expect(Recovery.Step(state, duration, -36, true, false)).toBe(false)
		expect(state.phase).toBe("Landing")
		expect(state.contactTime).toBeNil()
		expect(Recovery.Step(state, duration, -40, false, false)).toBe(false)
		expect(state.phase).toBe("Flight")
	end)

	it("counts hard settling inside recovery and remembers the speed before braking", function()
		for _, dt in { 1 / 30, 1 / 60, 1 / 120, 0.043 } do
			local state = Recovery.New(duration)
			Recovery.Step(state, dt, -landing.hardDescentSpeed, true, false)
			expect(Recovery.Step(state, dt, -landing.contactDescentSpeed, false, true)).toBe(false)
			expect(state.hard).toBe(true)
			local elapsed = 0
			repeat
				elapsed += dt
				local done = Recovery.Step(state, dt, 0, false, true)
				expect(done).toBe(elapsed >= duration)
			until elapsed >= duration
			expect(elapsed).toBeLessThan(duration + dt + 0.0001)
		end
	end)

	it("returns control sooner on short drops without counting the airborne step", function()
		local state = Recovery.New(duration)
		expect(Recovery.Step(state, duration, -10, false, true)).toBe(false)
		expect(state.hard).toBe(false)
		expect(state.phase).toBe("Landing")
		-- Rotation can briefly pull the root down faster after the feet touch.
		expect(Recovery.Step(state, landing.lightRecoverySeconds, -30, false, true)).toBe(true)
		expect(state.hard).toBe(false)
		expect(landing.lightRecoverySeconds).toBeLessThan(duration)
	end)

	it("keeps the buffered input while the torso bounces against the same floor", function()
		local state = Recovery.New(duration)
		Recovery.Step(state, 0, -40, true, false)
		Recovery.Step(state, 0, -4, false, true)
		for _, speed in { -16, -23, 8, -10, 3 } do
			expect(Recovery.Step(state, duration / 6, speed, false, true)).toBe(false)
			expect(state.phase).toBe("Landing")
		end
		expect(Recovery.Step(state, duration / 5, 0, false, true)).toBe(true)
	end)

	it("discards the previous landing window and partial recovery on leaving a ledge", function()
		local state = Recovery.New(duration)
		Recovery.Step(state, 0.02, -40, false, true)
		Recovery.Step(state, duration * 0.75, 0, false, true)
		expect(Recovery.Step(state, 0.02, -5, true, false)).toBe(false)
		expect(state.phase).toBe("Flight")
		expect(state.contactTime).toBeNil()
		expect(Recovery.Step(state, 0.02, -12, false, true)).toBe(false)
		expect(Recovery.Step(state, duration * 0.5, 0, false, true)).toBe(false)
		expect(Recovery.Step(state, duration * 0.5, 0, false, true)).toBe(true)
	end)
end)
