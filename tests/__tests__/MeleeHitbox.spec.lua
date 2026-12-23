--!strict
-- ServerStorage/Tests/__tests__/MeleeHitbox.spec

local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local MeleeHitbox =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.MeleeHitbox)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("MeleeHitbox.ContactPoint", function()
	local blade = CFrame.new(7, 2, -5) * CFrame.Angles(0.4, 1.2, -0.5)
	local size = Vector3.new(0.2, 0.4, 4)

	it("puts the glint on the sampled blade beside the contacted limb", function()
		local center = blade * Vector3.new(0.7, -0.4, 1.2)
		local point = MeleeHitbox.ContactPoint(blade, size, center)
		local expected = blade * Vector3.new(0.1, -0.2, 1.2)
		expect((point - expected).Magnitude).toBeCloseTo(0, 5)
	end)

	it("keeps contact within the guard and tip even at the edge of the query", function()
		for _, side in { -1, 1 } do
			local center = blade * Vector3.new(0, 0, side * 2.05)
			local point = MeleeHitbox.ContactPoint(blade, size, center)
			expect((point - blade * Vector3.new(0, 0, side * 2)).Magnitude).toBeCloseTo(0, 5)
		end
	end)
end)

describe("MeleeHitbox.ClipSweep", function()
	local function interval(from: number, to: number)
		local function pose(t: number): CFrame
			return CFrame.new(t, 0, 0) * CFrame.Angles(0, t * math.pi, 0)
		end
		return MeleeHitbox.ClipSweep(pose(from), pose(to), from, to, 8 / 30, 10 / 30)
	end

	it("excludes the wind-up, follow-through and frozen frames", function()
		local before = interval(0.22, 0.26)
		local after = interval(10 / 30, 0.44)
		local stopped = interval(0.3, 0.3)
		expect(before).toBeNil()
		expect(after).toBeNil()
		expect(stopped).toBeNil()
	end)

	it("includes the active part of both boundary frames", function()
		local first, middle = interval(0.25, 0.3)
		local nextStart, last = interval(0.3, 0.35)
		assert(first and middle and nextStart and last, "Expected both clipped sweeps")
		expect(first.X).toBeCloseTo(8 / 30, 5)
		expect(middle.X).toBeCloseTo(0.3, 5)
		expect(nextStart.X).toBeCloseTo(0.3, 5)
		expect(last.X).toBeCloseTo(10 / 30, 5)
	end)

	it("retains the swing arc when one slow frame spans both markers", function()
		local first, last = interval(0.24, 0.36)
		local tip = Vector3.new(0, 0, 4.12)
		local function expectedTip(time: number)
			return Vector3.new(
				time + tip.Z * math.sin(time * math.pi),
				0,
				tip.Z * math.cos(time * math.pi)
			)
		end
		assert(first and last, "Expected a sweep spanning both markers")
		expect((first * tip - expectedTip(8 / 30)).Magnitude).toBeCloseTo(0, 4)
		expect((last * tip - expectedTip(10 / 30)).Magnitude).toBeCloseTo(0, 4)
	end)
end)
