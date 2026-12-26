--!strict
-- ServerStorage/Tests/__tests__/ReactionPose.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local CombatController = StarterPlayer.StarterPlayerScripts.Controllers.CombatController
local GuardFeedback = require(CombatController.GuardFeedback)
local LandingRecovery = require(CombatController.LandingRecovery)
local LaunchAnimation = require(CombatController.LaunchAnimation)
local ReactionRig = require(CombatController.ReactionRig)
local ReactionPose = require(CombatController.ReactionPose)
local SwordSweep = require(CombatController.SwordSweep)
local Equipment = require(ReplicatedStorage.Shared.Configurations.Equipment)
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
local moves: { SharedTypes.SwordMove } = { "Opener", "Sweep", "Finisher" }

describe("Launch reaction", function()
	it("keeps a trading blade visible through contact and takes over during recovery", function()
		local sword = assert(Equipment.profiles.wooden_sword.animationId, "Missing sword clip")
		for _, move in moves do
			local weight = SwordSweep.Weight(move)
			local start, finish = SwordSweep.Window(move)
			expect(ReactionPose.WaitForBlade(sword, weight, 0)).toBe(true)
			expect(ReactionPose.WaitForBlade(sword, weight, start)).toBe(true)
			expect(ReactionPose.WaitForBlade(sword, weight, finish - 0.001)).toBe(true)
			expect(ReactionPose.WaitForBlade(sword, weight, finish)).toBe(false)
			expect(ReactionPose.WaitForBlade(sword, weight, finish + 0.1)).toBe(false)
		end
		local guard =
			assert(Equipment.profiles.wooden_shield.raiseAnimationId, "Missing guard clip")
		expect(ReactionPose.WaitForBlade(guard, 1, 0)).toBe(false)
	end)

	it("folds down, twists across or opens upward on the accepted cut", function()
		local function recoil(move: unknown)
			local flight = LaunchAnimation.new(Vector3.xAxis * 36, false, move)
			LaunchAnimation.Advance(flight, 1 / 30, 35, nil, 196.2)
			local first, second, blend = ReactionPose.Airborne(flight.phase, flight.move)
			return first.Waist:Lerp(second.Waist, blend)
		end
		local down, across, up = recoil("Opener"), recoil("Sweep"), recoil("Finisher")
		expect(down.LookVector.Y < across.LookVector.Y and up.LookVector.Y > 0).toBe(true)
		expect(down.UpVector.X > 0 and across.UpVector.X < 0).toBe(true)
		expect(recoil(nil)).toBe(up)
		expect(recoil("invalid")).toBe(up)
	end)

	it("keeps the first two recoils compact and levels both boots before landing", function()
		local _, _, _, opener = ReactionPose.Airborne(0.25, "Opener")
		local _, _, _, sweep = ReactionPose.Airborne(0.25, "Sweep")
		expect(opener > 0 and opener < sweep and sweep < 20).toBe(true)
		local shortCuts: { SharedTypes.SwordMove } = { "Opener", "Sweep" }
		for _, move in shortCuts do
			local _, plant, finish, bank = ReactionPose.Airborne(1, move)
			expect(finish).toBe(1)
			expect(bank).toBe(0)
			for _, side in { "Left", "Right" } do
				local boot = plant[side .. "Hip"] * plant[side .. "Knee"] * plant[side .. "Ankle"]
				expect(boot.UpVector.Y).toBeCloseTo(1, 5)
			end
			local lastBlend, lastBank = 0, 20
			for _, phase in { 0.25, 0.4, 0.65, 0.9, 1 } do
				local _, target, blend, lean = ReactionPose.Airborne(phase, move)
				expect(target).toBe(plant)
				expect(blend >= lastBlend and lean <= lastBank and lean >= 0).toBe(true)
				lastBlend, lastBank = blend, lean
			end
		end
	end)

	it("opens sharply on the finisher and reaches before touchdown", function()
		local _, _, _, start = ReactionPose.Airborne(0, "Finisher")
		local _, _, _, release = ReactionPose.Airborne(0.23, "Finisher")
		local _, _, _, apex = ReactionPose.Airborne(0.55, "Finisher")
		local _, reach, blend, landing = ReactionPose.Airborne(1, "Finisher")
		expect(start).toBe(0)
		expect(release > 45 and apex >= release and apex < 90).toBe(true)
		expect(landing < release and blend == 1).toBe(true)
		expect(reach.LeftHip.LookVector.Y > 0 and reach.RightHip.LookVector.Y < 0).toBe(true)
	end)

	it("connects the torso, boots and blade across the airborne keys", function()
		for _, phase in { 0.23, 0.70 } do
			local _, before, t, bank = ReactionPose.Airborne(phase - 0.00001, "Finisher")
			local after, _, u, nextBank = ReactionPose.Airborne(phase, "Finisher")
			expect(t).toBeCloseTo(1, 4)
			expect(u).toBeCloseTo(0, 4)
			expect(bank).toBeCloseTo(nextBank, 4)
			for _, name in { "Waist", "LeftAnkle", "RightAnkle", "RightWrist" } do
				expect(before[name]).toBeDefined()
				expect(before[name]).toBe(after[name])
			end
		end
	end)

	it("leans along the launch while keeping the original facing through landing", function()
		local facing = CFrame.Angles(0, 1.1, 0)
		for i = 0, 7 do
			local push = CFrame.Angles(0, i * math.pi / 4, 0) * facing.LookVector
			local axis = -push:Cross(Vector3.yAxis)
			for _, move in moves do
				for _, phase in { 0, 0.06, 0.13, 0.2, 0.23, 0.56, 0.70, 0.85, 1 } do
					local first, second, t, bank = ReactionPose.Airborne(phase, move)
					local pose = ReactionPose.Lean(facing, axis, bank)
					local flat = pose.LookVector * Vector3.new(1, 0, 1)
					expect(flat.Unit:Dot(facing.LookVector)).toBeCloseTo(1, 5)
					expect(pose.UpVector:Dot(push)).toBeCloseTo(math.sin(math.rad(bank)), 5)
					local waist = first.Waist:Lerp(second.Waist, t)
					local neck = first.Neck:Lerp(second.Neck, t)
					expect((pose * waist * neck).LookVector:Dot(facing.LookVector) > 0).toBe(true)
				end
			end
			local landed = ReactionPose.Lean(facing, axis, 0)
			expect(landed.LookVector:Dot(facing.LookVector)).toBeCloseTo(1, 5)
			expect(landed.UpVector.Y).toBeCloseTo(1, 5)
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

	it("keeps the shield boot forward and rises with each cut's actual recovery", function()
		local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
		local defaults = Equipment.presentationDefaults
		for _, move in moves do
			local lightDip = 0
			local seconds = defaults.landingRecoverySeconds
				* runtime.swordReaction[move].recoveryScale
			for _, hard in { false, true } do
				local flight = LaunchAnimation.new(Vector3.xAxis * 36, false, move)
				LaunchAnimation.TouchDown(flight, 0, 0, hard)
				local recovery = LandingRecovery.New(seconds)
				local speed = if hard then -runtime.landing.hardDescentSpeed else -4
				LandingRecovery.Step(recovery, 0, speed, true, true)
				local duration = flight.recoverySeconds
				expect(LandingRecovery.Step(recovery, duration - 0.001, 0, true, true)).toBe(false)
				expect(LandingRecovery.Step(recovery, 0.001, 0, true, true)).toBe(true)
				local _, _, _, start = ReactionPose.Landing(flight, 0)
				local plant, blend, weight, dip = ReactionPose.Landing(flight, duration / 2)
				local _, _, final, endDip = ReactionPose.Landing(flight, duration)
				expect(start).toBe(0)
				expect(blend).toBe(1)
				expect(weight > final and final > 0 and final < 0.2).toBe(true)
				expect(dip > endDip and dip > lightDip).toBe(true)
				lightDip = dip
				local sole = plant.LeftHip * plant.LeftKnee * plant.LeftAnkle
				expect(sole.UpVector.Y).toBeCloseTo(1, 5)
				expect(plant.LeftHip.LookVector.Y > plant.RightHip.LookVector.Y).toBe(true)
			end
		end
	end)
end)

describe("Shield reaction pose", function()
	it("braces through hit-stop, absorbs the blow in place and returns to guard", function()
		local recoil = GuardFeedback.new(false)
		local _, held = ReactionPose.BlockWeights(recoil, false)
		expect(held).toBe(0)
		recoil.elapsed = 0.04
		local catch, weight = ReactionPose.BlockWeights(recoil, false)
		expect(weight).toBe(1)
		expect(catch).toBe(0)
		recoil.elapsed = recoil.duration * 0.5
		local rebound, braced = ReactionPose.BlockWeights(recoil, false)
		expect(rebound > 0 and braced > 0).toBe(true)
		recoil.elapsed = recoil.duration
		for _, exhausted in { false, true } do
			local _, final, dip = ReactionPose.BlockWeights(recoil, exhausted)
			expect(final).toBe(0)
			expect(dip).toBe(0)
		end
	end)

	it("opens the arms and sinks deeper when the final block breaks the Shield", function()
		local recoil = GuardFeedback.new(false)
		recoil.elapsed = 0.08
		local normal, _, dip = ReactionPose.BlockWeights(recoil, false)
		local stagger, _, deep = ReactionPose.BlockWeights(recoil, true)
		expect(stagger > normal and deep > dip).toBe(true)
	end)

	it("softens both reactions without changing their timing under Reduce Motion", function()
		local recoil = GuardFeedback.new(false)
		recoil.elapsed = 0.1
		for _, exhausted in { false, true } do
			recoil.reduced = false
			local phase, weight, dip = ReactionPose.BlockWeights(recoil, exhausted)
			recoil.reduced = true
			local calmPhase, calmWeight, calmDip = ReactionPose.BlockWeights(recoil, exhausted)
			expect(calmPhase).toBe(phase)
			expect(calmWeight > 0 and calmWeight < weight).toBe(true)
			expect(calmDip > 0 and calmDip < dip).toBe(true)
		end
	end)
end)
