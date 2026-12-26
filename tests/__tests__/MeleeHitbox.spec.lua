--!strict
-- ServerStorage/Tests/__tests__/MeleeHitbox.spec

local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local MeleeHitbox =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.MeleeHitbox)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("MeleeHitbox.IsCloser", function()
	local closer = MeleeHitbox.IsCloser

	it("keeps the first contact when a later sample reaches a closer opponent", function()
		local first = { sample = 1, distance = 2, rootDistance = 6, userId = 4 }
		local later = { sample = 2, distance = 0.1, rootDistance = 3, userId = 1 }
		expect(closer(first, nil)).toBe(true)
		expect(closer(first, later)).toBe(true)
		expect(closer(later, first)).toBe(false)
	end)

	it(
		"breaks simultaneous ties by contact distance, root distance and user ID in either order",
		function()
			local ranked = {
				{ sample = 3, distance = 0.2, rootDistance = 4, userId = -2 },
				{ sample = 3, distance = 0.2, rootDistance = 4, userId = -1 },
				{ sample = 3, distance = 0.2, rootDistance = 5, userId = -3 },
				{ sample = 3, distance = 0.3, rootDistance = 3, userId = -4 },
			}
			for i = 2, #ranked do
				expect(closer(ranked[i - 1], ranked[i])).toBe(true)
				expect(closer(ranked[i], ranked[i - 1])).toBe(false)
			end
		end
	)
end)

describe("MeleeHitbox.IsEligible", function()
	local character: Model
	JestGlobals.beforeEach(function()
		character = Instance.new("Model")
	end)
	JestGlobals.afterEach(function()
		character:Destroy()
	end)

	it("requires Arena readiness even when the target has no immunity", function()
		expect(MeleeHitbox.IsEligible(character, 10)).toBe(false)
		character:SetAttribute("CombatReady", true)
		expect(MeleeHitbox.IsEligible(character, 10)).toBe(true)
		character:SetAttribute("KnockbackImmuneUntil", 0)
		expect(MeleeHitbox.IsEligible(character, 10)).toBe(true)
		character:SetAttribute("CombatReady", false)
		expect(MeleeHitbox.IsEligible(character, 10)).toBe(false)
	end)

	it("opens only the linked blade sample while aim and other players still skip", function()
		local eligible = MeleeHitbox.IsEligible
		character:SetAttribute("CombatReady", true)
		character:SetAttribute("KnockbackImmuneUntil", 10)
		character:SetAttribute("KnockbackFollowUpUserId", 17)
		character:SetAttribute("KnockbackFollowUpSequence", 3)
		expect(eligible(character, 9.5, 17, 3)).toBe(false)
		character:SetAttribute("KnockbackFollowUpAt", 9.5)
		expect(eligible(character, 9.49, 17, 3)).toBe(false)
		expect(eligible(character, 9.5, 17, 3)).toBe(true)
		expect(eligible(character, 9.5)).toBe(false)
		expect(eligible(character, 9.5, 18, 3)).toBe(false)
		expect(eligible(character, 9.5, 17, 2)).toBe(false)
		expect(eligible(character, 10, 18, 3)).toBe(true)
		character:SetAttribute("CombatReady", false)
		expect(eligible(character, 9.5, 17, 3)).toBe(false)
	end)

	it("skips an immune target until the exact server deadline", function()
		character:SetAttribute("CombatReady", true)
		character:SetAttribute("KnockbackImmuneUntil", 10)
		expect(MeleeHitbox.IsEligible(character, 9.99)).toBe(false)
		expect(MeleeHitbox.IsEligible(character, 10)).toBe(true)
		expect(MeleeHitbox.IsEligible(character, 10.01)).toBe(true)
	end)
end)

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

describe("MeleeHitbox.SampleContact", function()
	local sample = MeleeHitbox.SampleContact
	local blade = Vector3.new(0.9, 0.9, 3.77)
	local limb = Vector3.one * 0.6

	it("keeps a moving limb clear when it follows the blade at a constant gap", function()
		local from, to = CFrame.new(0, -0.9, 0), CFrame.new(0, -0.1, 0)
		for _, alpha in { 0, 0.5, 1 } do
			local pose = CFrame.new(0, 0.8 * alpha, 0)
			expect(sample(pose, blade, from, to, limb, alpha)).toBeNil()
		end
	end)

	it("catches a jump between frames and excludes a jump just beside the blade", function()
		local from, to = CFrame.new(0, -1, 0), CFrame.new(0, 1, 0)
		expect(sample(CFrame.identity, blade, from, to, limb, 0)).toBeNil()
		expect(sample(CFrame.identity, blade, from, to, limb, 0.625)).toBe(Vector3.new(0, 0.25, 0))
		expect(sample(CFrame.identity, blade, from, to, limb, 1)).toBeNil()
		expect(sample(CFrame.new(0.76, 0, 0), blade, from, to, limb, 0.5)).toBeNil()
	end)

	it("separates skew thin boxes along the axis perpendicular to both long edges", function()
		local thin = Vector3.new(0.2, 0.2, 4)
		local roll = CFrame.Angles(0, 0, math.pi / 4)
		local rotation = roll * CFrame.Angles(0, math.pi / 2, 0) * roll
		local clear = CFrame.new(0.22, -0.22, 0) * rotation
		local touching = CFrame.new(0.18, -0.18, 0) * rotation
		expect(sample(CFrame.identity, thin, clear, clear, thin, 1)).toBeNil()
		expect(sample(CFrame.identity, thin, touching, touching, thin, 1)).toBe(touching.Position)
	end)

	it("checks only the current pose after a teleport or missing observation", function()
		local to = CFrame.identity
		local far = CFrame.new(0, 5, 0)
		local limit = CFrame.new(0, 4, 0)
		expect(sample(to, blade, limit, to, limb, 0.875)).toBe(Vector3.new(0, 0.5, 0))
		expect(sample(to, blade, far, to, limb, 0.9)).toBeNil()
		expect(sample(to, blade, nil, to, limb, 0.9)).toBeNil()
		expect(sample(to, blade, far, to, limb, 1)).toBe(Vector3.zero)
		expect(sample(to, blade, nil, to, limb, 1)).toBe(Vector3.zero)
	end)

	it("uses a round Shield at the sampled expansion radius even while turning", function()
		local size = Vector3.one * 9
		local turn = CFrame.Angles(0, math.pi / 2, 0)
		local outside = CFrame.new(5.5, 0, 0)
		local inside = CFrame.new(4, 0, 0)
		expect(sample(outside, blade, CFrame.identity, turn, size, 0.5, 4.5)).toBeNil()
		expect(sample(inside, blade, CFrame.identity, turn, size, 0.5, 0.5)).toBeNil()
		expect(sample(inside, blade, CFrame.identity, turn, size, 1, 0.5)).toBe(Vector3.zero)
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
		local first, middle, startAlpha, middleAlpha = interval(0.25, 0.3)
		local nextStart, last, nextAlpha, endAlpha = interval(0.3, 0.35)
		assert(first and middle and nextStart and last, "Expected both clipped sweeps")
		expect(first.X).toBeCloseTo(8 / 30, 5)
		expect(middle.X).toBeCloseTo(0.3, 5)
		expect(nextStart.X).toBeCloseTo(0.3, 5)
		expect(last.X).toBeCloseTo(10 / 30, 5)
		expect(startAlpha).toBeCloseTo(1 / 3, 5)
		expect(middleAlpha).toBe(1)
		expect(nextAlpha).toBe(0)
		expect(endAlpha).toBeCloseTo(2 / 3, 5)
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
