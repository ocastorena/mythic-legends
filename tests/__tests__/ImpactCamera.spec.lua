--!strict
-- ServerStorage/Tests/__tests__/ImpactCamera.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local ImpactCamera =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.ImpactCamera)
local tuning = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).impactCamera
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("Impact camera", function()
	it("increases contact weight through the chain without moving in depth", function()
		local strength = 0
		for _, cue: "hit" | "sweepHit" | "finisherHit" in { "hit", "sweepHit", "finisherHit" } do
			local state: ImpactCamera.State = {}
			ImpactCamera.Play(state, cue, Vector3.xAxis, false)
			local offset = ImpactCamera.Step(state, CFrame.identity, 0)
			expect(offset.Magnitude > strength).toBe(true)
			expect(offset.Z).toBe(0)
			strength = offset.Magnitude
		end
	end)

	it("projects recoil onto the current view and keeps head-on hits centered", function()
		local function impact(view: CFrame): Vector3
			local state: ImpactCamera.State = {}
			ImpactCamera.Play(state, "hit", Vector3.xAxis, false)
			local offset = ImpactCamera.Step(state, view, 0)
			return offset
		end
		local front = impact(CFrame.identity)
		local back = impact(CFrame.Angles(0, math.pi, 0))
		local straight = impact(CFrame.lookAt(Vector3.zero, Vector3.xAxis))
		expect(front.X < 0 and back.X > 0).toBe(true)
		expect(math.abs(straight.X) < 0.001 and straight.Y < 0).toBe(true)
		expect(straight.Z).toBe(0)
	end)

	it("retains a hit through simultaneous blocks and lift without stacking leads", function()
		local state: ImpactCamera.State = {}
		ImpactCamera.Play(state, "block", Vector3.xAxis, false)
		ImpactCamera.Play(state, "hit", -Vector3.xAxis, false)
		ImpactCamera.Play(state, "exhausted", Vector3.xAxis, false)
		ImpactCamera.Play(state, "launch", -Vector3.xAxis, false)
		local offset = ImpactCamera.Step(state, CFrame.identity, tuning.launch.riseSeconds)
		expect(offset.X > 0).toBe(true)
		expect(offset.Z).toBe(0)
		ImpactCamera.Play(state, "launch", Vector3.xAxis, false)
		local lead = ImpactCamera.Step(state, CFrame.identity, 0)
		expect(lead.X < 0 and lead.Y > 0).toBe(true)
		expect(lead.Z).toBe(0)
	end)

	it("waits for lift even when the impact has completely settled", function()
		local state: ImpactCamera.State = {}
		ImpactCamera.Play(state, "hit", Vector3.xAxis, true)
		ImpactCamera.Step(state, CFrame.identity, 0.4)
		local idle = ImpactCamera.Step(state, CFrame.identity, 0.1)
		expect(idle).toBe(Vector3.zero)
		ImpactCamera.Play(state, "launch", Vector3.xAxis, true)
		ImpactCamera.Step(state, CFrame.identity, tuning.launch.riseSeconds)
		local lag = ImpactCamera.Step(state, CFrame.identity, 0)
		expect(lag.X < 0 and lag.Y > 0).toBe(true)
		expect(lag.Z).toBe(0)
	end)

	it("dips vertically on landing", function()
		local state: ImpactCamera.State = {}
		ImpactCamera.Play(state, "land", Vector3.xAxis, true)
		local offset = ImpactCamera.Step(state, CFrame.identity, 0)
		expect(offset.Y < 0 and offset.X == 0 and offset.Z == 0).toBe(true)
	end)

	it("limits repeated launches and settles at low and high frame rates", function()
		for _, rate in { 15, 30, 60, 144 } do
			local state: ImpactCamera.State = {}
			for frame = 1, rate do
				if frame <= 3 then
					ImpactCamera.Play(state, "hit", Vector3.xAxis, false)
					ImpactCamera.Play(state, "launch", Vector3.xAxis, false)
				end
				local offset = ImpactCamera.Step(state, CFrame.identity, 1 / rate)
				expect(offset.Z).toBe(0)
				if frame == rate then
					expect(offset).toBe(Vector3.zero)
				end
			end
		end
	end)
end)
