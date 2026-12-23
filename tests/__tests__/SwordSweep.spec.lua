--!strict
-- ServerStorage/Tests/__tests__/SwordSweep.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local SwordSweep =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.SwordSweep)
local chain = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).swordChain
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

-- On the mounted wooden sword, the blade points down the right hand's local -Z.
local function blade(time: number): Vector3
	local keys, weight = SwordSweep.Sample(time)
	expect(weight).toBe(1)
	return (keys.Waist * keys.RightShoulder * keys.RightElbow * keys.RightWrist).LookVector
end

describe("Horizontal follow-up", function()
	it("travels across the front at a level pitch for the entire active window", function()
		local first, last = chain.sweepStartSeconds, chain.sweepEndSeconds
		local right = blade(first)
		expect(right.X > 0.7).toBe(true)
		local previous = right
		for i = 1, 20 do
			local direction = blade(first + (last - first) * i / 20)
			expect(direction.X < previous.X).toBe(true)
			expect(math.abs(direction.Y - right.Y) < 0.001).toBe(true)
			expect(math.abs(direction.Y) < 0.15).toBe(true)
			previous = direction
		end
		expect(previous.X < -0.7).toBe(true)
		local xz = Vector3.new(1, 0, 1)
		local degrees = math.deg(math.acos((right * xz).Unit:Dot((previous * xz).Unit)))
		expect(math.abs(degrees - chain.sweepDegrees) < 0.01).toBe(true)
	end)

	it("preserves the held pose through hit-stop and blends out before the clip ends", function()
		local _, start = SwordSweep.Sample(0)
		local a = SwordSweep.Sample(chain.sweepEndSeconds)
		local b = SwordSweep.Sample(chain.sweepEndSeconds)
		local _, finish = SwordSweep.Sample(16 / 30)
		expect(start).toBe(0)
		expect(finish).toBe(0)
		expect(a.RightWrist).toBe(b.RightWrist)
		expect(a.Root).toBeNil()
		expect(a.RightHip).toBeNil()
	end)
end)
