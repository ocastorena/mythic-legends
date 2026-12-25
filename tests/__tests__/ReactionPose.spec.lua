--!strict
-- ServerStorage/Tests/__tests__/ReactionPose.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local CombatController = StarterPlayer.StarterPlayerScripts.Controllers.CombatController
local GuardFeedback = require(CombatController.GuardFeedback)
local ReactionRig = require(CombatController.ReactionRig)
local ReactionPose = require(CombatController.ReactionPose)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("Launch reaction", function()
	it("opens sharply, holds the thrown silhouette and reaches before touchdown", function()
		local _, _, _, start = ReactionPose.Airborne(0)
		local _, _, _, release = ReactionPose.Airborne(0.23)
		local _, _, _, apex = ReactionPose.Airborne(0.55)
		local _, reach, blend, landing = ReactionPose.Airborne(1)
		expect(start).toBe(0)
		expect(release > 45 and apex >= release and apex < 90).toBe(true)
		expect(landing < release and blend == 1).toBe(true)
		expect(reach.RightHip.LookVector.Y > 0 and reach.LeftHip.LookVector.Y < 0).toBe(true)
	end)

	it("connects the torso, boots and blade across the airborne keys", function()
		for _, phase in { 0.23, 0.70 } do
			local _, before, t, bank = ReactionPose.Airborne(phase - 0.00001)
			local after, _, u, nextBank = ReactionPose.Airborne(phase)
			expect(t).toBeCloseTo(1, 4)
			expect(u).toBeCloseTo(0, 4)
			expect(bank).toBeCloseTo(nextBank, 4)
			for _, name in { "Waist", "LeftAnkle", "RightAnkle", "RightWrist" } do
				expect(before[name]).toBeDefined()
				expect(before[name]).toBe(after[name])
			end
		end
	end)

	it("ignores a vertical look and tracks the final heading without snapping", function()
		local vertical = CFrame.Angles(math.pi / 2, 0, 0)
		local goal = CFrame.Angles(0, math.pi - 0.01, 0)
		for _, fps in { 30, 60, 120 } do
			local dt = 1 / fps
			local heading = ReactionPose.Heading(CFrame.identity, vertical, dt)
			expect(heading).toBe(CFrame.identity)
			for _ = 1, math.ceil(0.4 * fps) do
				local nextHeading = ReactionPose.Heading(heading, goal, dt)
				local _, angle = heading:ToObjectSpace(nextHeading):ToAxisAngle()
				expect(angle < math.rad(1000) * dt).toBe(true)
				expect(nextHeading.UpVector.Y).toBeCloseTo(1, 5)
				heading = nextHeading
			end
			expect(heading.LookVector:Dot(goal.LookVector) > 0.999).toBe(true)
		end
	end)
end)

describe("Launch landing pose", function()
	it("plants the lower edge of a pitched boot, including the toe", function()
		local size = Vector3.new(0.8, 0.6, 1.2)
		local center = CFrame.new(0, 0.3, 0)
		expect(ReactionRig.Sole(center, size)).toBeCloseTo(0, 5)
		local pitch = math.pi / 6
		local expected = 0.3 - 0.3 * math.cos(pitch) - 0.6 * math.sin(pitch)
		for _, sign in { -1, 1 } do
			local boot = center * CFrame.Angles(sign * pitch, 0, 0)
			expect(ReactionRig.Sole(boot, size)).toBeCloseTo(expected, 5)
		end
	end)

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
