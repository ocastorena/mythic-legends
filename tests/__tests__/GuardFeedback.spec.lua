--!strict
-- ServerStorage/Tests/__tests__/GuardFeedback.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local ShieldPressure = require(ReplicatedStorage.Shared.ShieldPressure)
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local GuardFeedback =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.GuardFeedback)
local guard = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).guard
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
local launch = Vector3.zAxis * 40

describe("Shield pressure", function()
	it("counts only complete blocks and keeps the final warning until another is ready", function()
		expect(ShieldPressure.Level(3, 3)).toBe(0)
		expect(ShieldPressure.Level(2.99, 3)).toBe(0.5)
		expect(ShieldPressure.Level(1.99, 3)).toBe(1)
		expect(ShieldPressure.Level(1, 3)).toBe(1)
		expect(ShieldPressure.Level(0.99, 3)).toBe(0)
	end)

	it("splits pressure across the crafted Shield's four charges", function()
		expect(ShieldPressure.Level(4, 4)).toBe(0)
		expect(ShieldPressure.Level(3.2, 4)).toBeCloseTo(1 / 3)
		expect(ShieldPressure.Level(2, 4)).toBeCloseTo(2 / 3)
		expect(ShieldPressure.Level(1, 4)).toBe(1)
	end)

	it("handles an absent shield and a single-charge shield", function()
		expect(ShieldPressure.Level(0, 0)).toBe(0)
		expect(ShieldPressure.Level(1, 1)).toBe(1)
	end)
end)

describe("Shield slide presentation", function()
	it("opens on contact and waits through unrelated motion for the visible slide", function()
		local slide = GuardFeedback.new(0.32, false)
		GuardFeedback.Advance(slide, 0.18, Vector3.xAxis, -launch, launch)
		local open = GuardFeedback.Ripple(slide)
		expect(open > 0 and open < 1).toBe(true)
		GuardFeedback.Advance(slide, 0.18, Vector3.yAxis, Vector3.zero, launch)
		expect(GuardFeedback.Ripple(slide)).toBe(open)
		expect(slide.elapsed).toBe(0)
		GuardFeedback.Advance(slide, 1 / 60, launch * 0.15, Vector3.zero, launch)
		expect(math.abs(slide.elapsed - 0.15) < 0.001).toBe(true)
		expect(GuardFeedback.Ripple(slide) > open).toBe(true)
		expect(GuardFeedback.Advance(slide, 0.2, Vector3.zero, Vector3.zero, launch)).toBe(true)
		expect(GuardFeedback.Ripple(slide)).toBe(1)
	end)

	it("lets the released pose settle without extending the ripple or holding movement", function()
		local function advance(slide: GuardFeedback.Slide, dt: number, atRest: boolean): boolean
			return GuardFeedback.Advance(slide, dt, Vector3.zero, launch, launch, atRest)
		end
		for _, moving in { false, true } do
			local slide = GuardFeedback.new(0.32, false)
			expect(advance(slide, 0.32, true)).toBe(false)
			expect(slide.elapsed).toBe(slide.duration)
			expect(advance(slide, 0.05, true)).toBe(false)
			expect(slide.settle > 0 and slide.settle < 1).toBe(true)
			expect(GuardFeedback.Ripple(slide)).toBe(1)
			expect(advance(slide, if moving then 0.01 else 0.15, not moving)).toBe(true)
		end
	end)

	it("starts on local velocity and continues through a stall without reversing", function()
		local slide = GuardFeedback.new(0.32, true)
		GuardFeedback.Advance(slide, 0.05, Vector3.zero, launch, launch)
		expect(slide.elapsed).toBe(0.05)
		GuardFeedback.Advance(slide, 0.05, -launch, Vector3.zero, launch)
		expect(slide.elapsed).toBe(0.1)
	end)

	it("releases a blocked slide against a wall within a bounded time", function()
		local slide = GuardFeedback.new(0.32, false)
		for _ = 1, math.ceil((guard.slideWaitSeconds + slide.duration) * 30) + 1 do
			GuardFeedback.Advance(slide, 1 / 30, Vector3.zero, Vector3.zero, launch)
		end
		expect(slide.elapsed).toBe(slide.duration)
		expect(GuardFeedback.Ripple(slide)).toBe(1)
	end)
end)
