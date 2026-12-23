--!strict
-- ServerStorage/Tests/__tests__/GuardFeedback.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local GuardFeedback =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.GuardFeedback)
local guard = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).guard
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
local launch = Vector3.zAxis * 40

describe("Shield pressure", function()
	it("warns only when the next full payment forces guard down", function()
		expect(GuardFeedback.LastBlock(70, 30, 30)).toBe(false)
		expect(GuardFeedback.LastBlock(40, 30, 30)).toBe(true)
		expect(GuardFeedback.LastBlock(10, 30, 30)).toBe(false)
		expect(GuardFeedback.LastBlock(50, 25, 25)).toBe(false)
		expect(GuardFeedback.LastBlock(25, 25, 25)).toBe(true)
		expect(GuardFeedback.LastBlock(0, 25, 25)).toBe(false)
	end)

	it("uses the equipped minimum even if it exceeds cost and Stamina is partial", function()
		expect(GuardFeedback.LastBlock(55, 20, 35)).toBe(false)
		expect(GuardFeedback.LastBlock(54.99, 20, 35)).toBe(true)
		expect(GuardFeedback.LastBlock(35, 20, 35)).toBe(true)
		expect(GuardFeedback.LastBlock(34.99, 20, 35)).toBe(false)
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
