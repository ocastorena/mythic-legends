--!strict
-- ServerStorage/Tests/__tests__/SwordSweep.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local SwordSweep =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.SwordSweep)
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local chain = runtime.swordChain
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

-- On the mounted wooden sword, the blade points down the right hand's local -Z.
local function blade(move: SwordSweep.Cut, time: number): Vector3
	local keys, weight = SwordSweep.Sample(time, move)
	expect(weight).toBe(1)
	return (keys.Waist * keys.RightShoulder * keys.RightElbow * keys.RightWrist).LookVector
end

describe("Sword poses", function()
	it(
		"identifies each swing by replicated target weight, including small rounding errors",
		function()
			local moves: { SharedTypes.SwordMove } = { "Opener", "Sweep", "Finisher", "Slam" }
			for _, move in moves do
				local weight = SwordSweep.Weight(move)
				expect(SwordSweep.Move(weight)).toBe(move)
				expect(SwordSweep.Move(math.round(weight * 255) / 255)).toBe(move)
			end
			expect(SwordSweep.Weight("Opener")).toBe(1)
			expect(SwordSweep.Move(0)).toBe("Opener")
		end
	)

	it("sweeps back from the shield side through the configured arc at waist height", function()
		local first, last = chain.sweepStartSeconds, chain.sweepEndSeconds
		local left = blade("Sweep", first)
		expect(left.X < -0.7).toBe(true)
		local previous = left
		for i = 1, 20 do
			local direction = blade("Sweep", first + (last - first) * i / 20)
			expect(direction.X > previous.X).toBe(true)
			expect(math.abs(direction.Y) < 0.15).toBe(true)
			previous = direction
		end
		expect(previous.X > 0.7).toBe(true)
		local xz = Vector3.new(1, 0, 1)
		local degrees = math.deg(math.acos((left * xz).Unit:Dot((previous * xz).Unit)))
		expect(math.abs(degrees - chain.sweepDegrees) < 0.01).toBe(true)
	end)

	it("cuts diagonally up and back across the front on the third swing", function()
		local first, last = chain.finisherStartSeconds, chain.finisherEndSeconds
		local direction = blade("Finisher", first)
		expect(direction.X > 0.6 and direction.Y < -0.35).toBe(true)
		for i = 1, 20 do
			local nextDirection = blade("Finisher", first + (last - first) * i / 20)
			-- As the tip rises its horizontal projection shortens. Measure the
			-- turn around the player independently of that change in elevation.
			local yaw = math.atan2(-direction.X, -direction.Z)
			local nextYaw = math.atan2(-nextDirection.X, -nextDirection.Z)
			expect(nextYaw > yaw and nextDirection.Y > direction.Y).toBe(true)
			expect(nextDirection.Z < 0).toBe(true)
			direction = nextDirection
		end
		expect(direction.X < -0.55 and direction.Y > 0.65).toBe(true)
		expect(blade("Finisher", (first + last) / 2).Z < -0.95).toBe(true)
	end)

	it("drives the overhead blade down, then holds it through the descent", function()
		local first, last = runtime.swordSlam.startSeconds, runtime.swordSlam.endSeconds
		local direction = blade("Slam", first)
		expect(direction.Y > 0.95).toBe(true)
		local brace = first + (last - first) * 0.4
		for i = 1, 12 do
			local nextDirection = blade("Slam", first + (brace - first) * i / 12)
			expect(nextDirection.Y < direction.Y and nextDirection.Z < 0).toBe(true)
			direction = nextDirection
		end
		expect(direction.Y < -0.6 and direction.Z < -0.7).toBe(true)
		expect((direction - blade("Slam", last)).Magnitude < 0.001).toBe(true)
	end)

	it("preserves the held pose through hit-stop and leaves the slam independent", function()
		local cuts: { SwordSweep.Cut } = { "Sweep", "Finisher", "Slam" }
		for _, move in cuts do
			local first, last = SwordSweep.Window(move)
			local _, start = SwordSweep.Sample(0, move)
			local a = SwordSweep.Sample((first + last) / 2, move)
			local b = SwordSweep.Sample((first + last) / 2, move)
			local _, finish = SwordSweep.Sample(16 / 30, move)
			expect(start).toBe(0)
			expect(finish).toBe(if move == "Slam" then 0 else 1)
			expect(a.RightWrist).toBe(b.RightWrist)
			expect(a.Root ~= nil).toBe(move ~= "Slam")
			expect(a.RightHip ~= nil).toBe(move ~= "Slam")
		end
	end)
end)
