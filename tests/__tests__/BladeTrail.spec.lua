--!strict
-- ServerStorage/Tests/__tests__/BladeTrail.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local BladeTrail =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.BladeTrail)
local tuning = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).bladeTrail
local sword = require(ReplicatedStorage.Shared.Configurations.Equipment).profiles.wooden_sword
local markers = assert(sword.hitMarkers, "The wooden swing requires its contact markers")
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

local start = tuning.startSeconds
local stop = markers.endSeconds
local tip = Vector3.new(0, 0, -4)

local function grip(t: number): CFrame
	return CFrame.new(12 * t, 2, 0) * CFrame.Angles(0, t * 5, 0)
end

local function advance(samples: { BladeTrail.Sample }, before: number, after: number)
	BladeTrail.Sample(samples, start, stop, before, after, grip(before), grip(after))
end

describe("Sword trail", function()
	it("samples the same arc from TrailStart through HitEnd at different frame rates", function()
		for _, rate in { 15, 24, 30, 60, 144 } do
			local samples: { BladeTrail.Sample } = {}
			for frame = 1, math.ceil(stop * rate) + 2 do
				advance(samples, (frame - 1) / rate, frame / rate)
			end
			expect(#samples).toBe(tuning.segments + 1)
			for i, sample in samples do
				local t = start + (stop - start) * ((i - 1) / tuning.segments)
				expect(sample.time).toBe(t)
				expect((sample.grip * tip - grip(t) * tip).Magnitude < 0.001).toBe(true)
			end
		end
	end)

	it("clips both ends when a slow frame spans the entire cut", function()
		local samples: { BladeTrail.Sample } = {}
		advance(samples, 0.18, 0.37)
		expect(#samples).toBe(tuning.segments + 1)
		expect((samples[1].grip * tip - grip(start) * tip).Magnitude < 0.001).toBe(true)
		expect((samples[#samples].grip * tip - grip(stop) * tip).Magnitude < 0.001).toBe(true)
	end)

	it("keeps the moving endpoint at the blade tip between fixed samples", function()
		local samples: { BladeTrail.Sample } = {}
		advance(samples, 0, 0.17)
		expect(#samples).toBe(0)
		local previous = 0.17
		for _, t in { 0.205, 0.209, 0.273, 0.298 } do
			advance(samples, previous, t)
			expect(samples[#samples].time).toBe(t)
			expect((samples[#samples].grip * tip - grip(t) * tip).Magnitude < 0.001).toBe(true)
			previous = t
		end
	end)

	it("adds no travel during hit-stop or the recovery pose", function()
		local samples: { BladeTrail.Sample } = {}
		advance(samples, 0.17, 0.35)
		local last = samples[#samples]
		BladeTrail.Sample(samples, start, stop, 0.35, 0.35, grip(0.35), grip(0.4))
		advance(samples, 0.35, 0.5)
		expect(#samples).toBe(tuning.segments + 1)
		expect(samples[#samples] == last).toBe(true)
	end)
end)
