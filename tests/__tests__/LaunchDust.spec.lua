--!strict
-- ServerStorage/Tests/__tests__/LaunchDust.spec

local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local LaunchDust =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.LaunchDust)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("Launch smoke", function()
	it("spends distance once across sparse, dense and stationary updates", function()
		for _, steps in { 3, 9, 30, 60, 144 } do
			local puffs = 0
			local function emit(position: Vector3, direction: Vector3)
				puffs += 1
				expect(position.X).toBeCloseTo(puffs * 1.65, 4)
				expect(direction.X).toBeCloseTo(1, 5)
			end
			local remainder = 0
			local previous = Vector3.zero
			for i = 1, steps do
				local nextPoint = Vector3.xAxis * (20 * i / steps)
				remainder = LaunchDust.Sample(previous, nextPoint, 1.65, remainder, emit)
				remainder = LaunchDust.Sample(nextPoint, nextPoint, 1.65, remainder, emit)
				previous = nextPoint
			end
			expect(puffs).toBe(12)
			expect(remainder).toBeCloseTo(0.2, 4)
		end
	end)

	it("turns along the observed arc and discards gaps after a position correction", function()
		local points: { Vector3 } = {}
		local function emit(position: Vector3, _direction: Vector3)
			table.insert(points, position)
		end
		local apex = Vector3.new(0, 5, 0)
		local endPoint = Vector3.new(4, 5, 0)
		local remainder = LaunchDust.Sample(Vector3.zero, apex, 2, 0, emit)
		remainder = LaunchDust.Sample(apex, endPoint, 2, remainder, emit)
		expect(points[3]).toBe(Vector3.new(1, 5, 0))
		expect(remainder).toBe(1)
		local correction = Vector3.new(32, 5, 0)
		remainder = LaunchDust.Sample(endPoint, correction, 2, remainder, emit)
		expect(#points).toBe(4)
		expect(remainder).toBe(0)
		LaunchDust.Sample(correction, correction + Vector3.zAxis * 2, 2, remainder, emit)
		expect(points[5]).toBe(correction + Vector3.zAxis * 2)
	end)
end)
