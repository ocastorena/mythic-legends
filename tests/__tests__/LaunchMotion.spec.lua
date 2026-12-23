--!strict
-- ServerStorage/Tests/__tests__/LaunchMotion.spec

local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local LaunchMotion =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.LaunchMotion)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

local framePatterns = { { 1 / 60 }, { 1 / 30 }, { 0.013, 0.057, 0.041 }, { 0.4 } }

describe("LaunchMotion.LaunchStep", function()
	local step = LaunchMotion.LaunchStep
	local target = Vector3.new(0, 48, -36)

	it("reaches the same launch velocity across frame rates and partial final steps", function()
		for _, pattern in framePatterns do
			local velocity = Vector3.new(16, -27, 8)
			local delta = target - velocity
			local elapsed, index = 0, 1
			while elapsed < 0.1 do
				local dt = pattern[index]
				local applied = step(delta, velocity.Y, target.Y, elapsed, 0.1, dt, 80)
				-- Remove gravity only over the pulse to compare velocity at its exact end.
				velocity += applied - Vector3.yAxis * 80 * math.min(dt, 0.1 - elapsed)
				elapsed += dt
				index = index % #pattern + 1
			end
			expect((velocity - target).Magnitude).toBeCloseTo(0, 3)
		end
	end)

	it("eases into the launch and preserves horizontal push after a floor rebound", function()
		local delta = Vector3.new(0, 80, -36)
		local first = step(delta, -32, 48, 0, 0.1, 0.025, 0)
		expect(first.Y).toBeCloseTo(80 * (1 - math.sqrt(0.5)) / 2, 4)
		local second = step(delta, 30, 48, 0.05, 0.1, 0.08, 80)
		expect(second.Y).toBeCloseTo(18 + 80 * 0.05, 4)
		expect(second.Z).toBeCloseTo(-18, 4)
		expect(step(delta, 52, 48, 0.05, 0.1, 0.05, 0).Y).toBe(0)
	end)

	it("applies no impulse or gravity correction outside an active step", function()
		for _, dt in { 0, -0.01 } do
			expect(step(target, 0, 48, 0, 0.1, dt, 80)).toBe(Vector3.zero)
		end
		expect(step(target, 0, 48, 0.1, 0.1, 0.02, 80)).toBe(Vector3.zero)
	end)
end)

describe("LaunchMotion.SlideScale", function()
	local scale = LaunchMotion.SlideScale

	it("covers 9.92 studs at 40 studs per second across uneven frames and braking", function()
		for _, pattern in framePatterns do
			local elapsed, index, distance = 0, 1, 0
			while elapsed < 0.32 do
				local dt = pattern[index]
				distance += 40 * dt * scale(elapsed, 0.32, dt, 0.55)
				elapsed += dt
				index = index % #pattern + 1
			end
			expect(distance).toBeCloseTo(9.92, 5)
		end
	end)

	it("holds full speed before braking and stops at the deadline", function()
		expect(scale(0, 0.32, 0.16, 0.55)).toBeCloseTo(1, 5)
		expect(scale(0.32, 0.32, 0.02, 0.55)).toBe(0)
		expect(scale(0, 0.32, 0, 0.55)).toBe(0)
		expect(scale(0, 0.32, -0.01, 0.55)).toBe(0)
	end)
end)
