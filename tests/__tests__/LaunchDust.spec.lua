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

	it("keeps the same clusters and gaps at different frame rates and thins on descent", function()
		local function collect(steps: number, involved: boolean): { number }
			local points: { number } = {}
			local remainder, traveled = 0, 0
			local function spacing(): number
				return LaunchDust.Spacing(traveled, #points, involved)
			end
			local function emit(position: Vector3, _flight: Vector3)
				traveled += spacing()
				table.insert(points, position.Z)
			end
			local previous = Vector3.zero
			for i = 1, steps do
				local nextPoint = Vector3.zAxis * (30 * i / steps)
				remainder = LaunchDust.Sample(previous, nextPoint, spacing, remainder, emit)
				remainder = LaunchDust.Sample(nextPoint, nextPoint, spacing, remainder, emit)
				previous = nextPoint
			end
			expect(traveled + remainder).toBeCloseTo(30, 4)
			return points
		end
		local dense = collect(144, true)
		local sparse = collect(4, true)
		expect(#sparse).toBe(#dense)
		for i, x in dense do
			expect(sparse[i]).toBeCloseTo(x, 4)
		end
		local startCount, endCount = 0, 0
		for _, x in dense do
			if x <= 8 then
				startCount += 1
			elseif x >= 22 then
				endCount += 1
			end
		end
		expect(startCount).toBeGreaterThan(endCount)
		expect(math.abs((dense[3] - dense[2]) - (dense[2] - dense[1]))).toBeGreaterThan(0.1)
		expect(#collect(30, false)).toBeLessThan(#dense)
	end)

	it("clears the view from either end of a steered launch without dimming a side view", function()
		local heading = Vector3.new(3, 0, 4).Unit
		local flight = (heading + Vector3.yAxis).Unit
		local side = heading:Cross(Vector3.yAxis)
		for _, sign in { -1, 1 } do
			expect(LaunchDust.ViewFade(flight * 14 * sign, flight, heading)).toBeGreaterThan(0.9)
			expect(LaunchDust.ViewFade(heading * 10 * sign, flight, heading)).toBeGreaterThan(0.9)
			expect(LaunchDust.ViewFade(side * 10 * sign, flight, heading)).toBe(0)
		end
		local diagonal = LaunchDust.ViewFade(heading + side, flight, heading)
		expect(diagonal > 0 and diagonal < 0.9).toBe(true)
		expect(LaunchDust.ViewFade(Vector3.zero, flight, heading)).toBe(1)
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
