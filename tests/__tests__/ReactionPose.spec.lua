--!strict
-- ServerStorage/Tests/__tests__/ReactionPose.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local CombatController = StarterPlayer.StarterPlayerScripts.Controllers.CombatController
local GuardFeedback = require(CombatController.GuardFeedback)
local ReactionPose = require(CombatController.ReactionPose)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("Launch landing pose", function()
	it("compresses lightly on short falls and rises inside both recovery intervals", function()
		local config = ReplicatedStorage.Shared.Configurations
		local runtime = require(config.CombatRuntime)
		local heavySeconds = require(config.Equipment).presentationDefaults.landingRecoverySeconds
		local lightSeconds = runtime.landing.lightRecoverySeconds
		local _, _, start = ReactionPose.LandingWeights(false, 0)
		local _, _, first = ReactionPose.LandingWeights(false, 1 / 30)
		local _, _, shallow = ReactionPose.LandingWeights(false, lightSeconds / 2)
		local _, _, deep =
			ReactionPose.LandingWeights(true, runtime.launchAnimation.compressSeconds)
		expect(start).toBe(0)
		expect(first > start and first <= shallow).toBe(true)
		expect(deep > shallow).toBe(true)
		local _, _, softEnd = ReactionPose.LandingWeights(false, lightSeconds)
		local _, _, hardEnd = ReactionPose.LandingWeights(true, heavySeconds)
		expect(softEnd < shallow and hardEnd < deep).toBe(true)
	end)
end)

describe("Shield reaction pose", function()
	it("braces on confirmation and waits for the visible slide before rebounding", function()
		local slide = GuardFeedback.new(0.32, false)
		local _, initial = ReactionPose.BlockWeights(slide, 0.04, false)
		slide.age = 0.45
		local waiting, held = ReactionPose.BlockWeights(slide, 0, false)
		expect(initial > held and held > 0).toBe(true)
		expect(waiting).toBe(0)

		slide.elapsed = slide.duration * 0.5
		slide.age += slide.elapsed
		local rebound, braced = ReactionPose.BlockWeights(slide, 0, false)
		expect(rebound > 0 and braced > 0).toBe(true)
		slide.elapsed = slide.duration
		for _, exhausted in { false, true } do
			local _, weight, dip = ReactionPose.BlockWeights(slide, 0, exhausted)
			expect(weight).toBe(0)
			expect(dip).toBe(0)
		end
	end)

	it("opens the arms and sinks deeper when the final block breaks the Shield", function()
		local slide = GuardFeedback.new(0.32, false)
		slide.age = 0.15
		local normal, _, dip = ReactionPose.BlockWeights(slide, 0, false)
		local stagger, _, deep = ReactionPose.BlockWeights(slide, 0, true)
		expect(stagger > normal and deep > dip).toBe(true)
	end)

	it("softens both reactions without changing their timing under Reduce Motion", function()
		local slide = GuardFeedback.new(0.32, false)
		slide.elapsed = 0.1
		slide.age = 0.1
		for _, exhausted in { false, true } do
			slide.reduced = false
			local phase, weight, dip = ReactionPose.BlockWeights(slide, 0, exhausted)
			slide.reduced = true
			local calmPhase, calmWeight, calmDip = ReactionPose.BlockWeights(slide, 0, exhausted)
			expect(calmPhase).toBe(phase)
			expect(calmWeight > 0 and calmWeight < weight).toBe(true)
			expect(calmDip > 0 and calmDip < dip).toBe(true)
		end
	end)
end)
