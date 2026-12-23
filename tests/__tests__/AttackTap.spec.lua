--!strict
-- ServerStorage/Tests/__tests__/AttackTap.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local AttackTap = require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.AttackTap)
local tuning = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).attackTap
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

local origin = Vector3.new(300, 220, 0)
local near = origin + Vector3.new(3, -2, 0)
local far = origin + Vector3.new(0, tuning.maxTravelPixels + 1, 0)

describe("Tap to attack", function()
	it("accepts one short playfield tap with normal finger drift exactly once", function()
		local touches: AttackTap.Touches<number> = {}
		AttackTap.Begin(touches, 1, origin, 0, true)
		AttackTap.Move(touches, 1, near)
		expect(AttackTap.Finish(touches, 1, near, 0.07)).toBe(true)
		expect(AttackTap.Finish(touches, 1, near, 0.08)).toBe(false)
	end)

	it("ignores movement and release from an untracked control finger", function()
		local touches: AttackTap.Touches<number> = {}
		AttackTap.Begin(touches, 1, origin, 0, true)
		AttackTap.Move(touches, 2, far)
		expect(AttackTap.Finish(touches, 2, near, 0.06)).toBe(false)
		expect(AttackTap.Finish(touches, 1, near, 0.07)).toBe(true)
	end)

	it("discards a camera drag even if it returns to the original pixel", function()
		local touches: AttackTap.Touches<number> = {}
		AttackTap.Begin(touches, 1, origin, 0, true)
		AttackTap.Move(touches, 1, far)
		AttackTap.Move(touches, 1, origin)
		expect(AttackTap.Finish(touches, 1, origin, 0.1)).toBe(false)
		AttackTap.Begin(touches, 2, origin, 1, true)
		expect(AttackTap.Finish(touches, 2, far, 1.1)).toBe(false)
	end)

	it("rejects long holds and presses begun while combat was unavailable", function()
		local touches: AttackTap.Touches<number> = {}
		AttackTap.Begin(touches, 1, origin, 0, true)
		expect(AttackTap.Finish(touches, 1, origin, tuning.maxSeconds + 0.01)).toBe(false)
		AttackTap.Begin(touches, 2, origin, 1, false)
		expect(AttackTap.Finish(touches, 2, origin, 1.06)).toBe(false)
	end)

	it("cancels overlapping world fingers until the pinch ends", function()
		local touches: AttackTap.Touches<number> = {}
		AttackTap.Begin(touches, 1, origin, 0, true)
		AttackTap.Begin(touches, 2, far, 0.01, true)
		expect(AttackTap.Finish(touches, 2, far, 0.06)).toBe(false)
		AttackTap.Begin(touches, 3, far, 0.07, true)
		expect(AttackTap.Finish(touches, 1, origin, 0.08)).toBe(false)
		expect(AttackTap.Finish(touches, 3, far, 0.11)).toBe(false)
		AttackTap.Begin(touches, 4, origin, 0.12, true)
		expect(AttackTap.Finish(touches, 4, origin, 0.17)).toBe(true)
	end)
end)
