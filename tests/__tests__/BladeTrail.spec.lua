--!strict
-- ServerStorage/Tests/__tests__/BladeTrail.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local BladeTrail =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.BladeTrail)
local SwordSweep =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.SwordSweep)
local SharedTypes = require(ReplicatedStorage.Shared.Types)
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
	it(
		"starts sound and trail together before opener contact and on each procedural cut",
		function()
			local first, last = BladeTrail.Window("Opener", sword)
			expect(first).toBe(tuning.startSeconds)
			expect(first < markers.startSeconds).toBe(true)
			expect(last).toBe(markers.endSeconds)
			local moves: { SharedTypes.SwordMove } = { "Sweep", "Finisher" }
			for _, move in moves do
				local a, b = BladeTrail.Window(move, sword)
				local open, close = SwordSweep.Window(move)
				expect(a).toBe(open)
				expect(b).toBe(close)
			end
		end
	)

	it("uses the weapon's fallback window when a clip has no markers", function()
		local plain = table.clone(sword)
		plain.hitMarkers = nil
		plain.hitStartFallbackSeconds = 0.17
		plain.contactWindowSeconds = 0.09
		local first, last = BladeTrail.Window("Opener", plain)
		expect(first).toBe(0.17)
		expect(last).toBeCloseTo(0.26)
	end)

	local moves: { SharedTypes.SwordMove } = { "Opener", "Sweep", "Finisher" }

	it("shows the moving edge early and pinches both ends when each arc closes", function()
		for _, move in moves do
			expect(BladeTrail.Taper(0, 1, 0, move)).toBe(0)
			expect(BladeTrail.Taper(1, 1, 0, move)).toBe(0)
			expect(BladeTrail.Taper(0.62, 1, 0, move)).toBeCloseTo(1)
			for _, head in { 0.10, 0.25, 0.5, 0.75 } do
				expect(BladeTrail.Taper(head, head, 0, move)).toBeGreaterThan(0.6)
			end
		end
	end)

	it("gives the sweep the longest crest and the finisher the broadest white blade", function()
		local function crest(move: SharedTypes.SwordMove): number
			return BladeTrail.Taper(0.34, 1, 0, move)
		end
		expect(crest("Sweep")).toBeGreaterThan(crest("Opener"))
		expect(crest("Opener")).toBeGreaterThan(crest("Finisher"))
		local function white(move: SharedTypes.SwordMove): number
			return tuning.shapes[move].width * tuning.shapes[move].core
		end
		expect(white("Sweep")).toBeLessThan(white("Opener"))
		expect(white("Opener")).toBeLessThan(white("Finisher"))
	end)

	it("holds one frame through duplicate blade samples on a paused remote", function()
		local samples: { BladeTrail.Sample } = {}
		for i, x in { -2, 0, 0, 0, 1 } do
			table.insert(samples, { time = i / 30, grip = CFrame.new(x, x, 0) })
		end
		for i = 2, 4 do
			local frame = BladeTrail.TipFrame(samples, i, tip, tip.Unit)
			expect(frame.Position).toBe(tip)
			expect(frame.RightVector:Dot(Vector3.new(1, 1, 0).Unit)).toBeCloseTo(1, 5)
			expect(frame.UpVector:Dot(tip.Unit)).toBeCloseTo(1, 5)
		end
	end)

	it("dissolves from the tail without widening during recovery", function()
		for _, move in moves do
			for i = 0, tuning.segments do
				local t = i / tuning.segments
				local last = 1
				for step = 0, 10 do
					local size = BladeTrail.Taper(t, 1, step / 10, move)
					expect(size >= 0 and size <= last).toBe(true)
					last = size
				end
				expect(last).toBe(0)
			end
		end
	end)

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
