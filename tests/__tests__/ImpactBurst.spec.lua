--!strict
-- ServerStorage/Tests/__tests__/ImpactBurst.spec

local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local ImpactBurst =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.ImpactBurst)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

local function direction(move: string, view: CFrame): Vector2
	local angle = assert(ImpactBurst.CutAngle(move, -Vector3.zAxis, view))
	return Vector2.new(math.cos(angle), math.sin(angle))
end

describe("Confirmed sword impact", function()
	it("cuts down, across and up from the attacker's view", function()
		local opener = direction("Opener", CFrame.identity)
		local sweep = direction("Sweep", CFrame.identity)
		local finish = direction("Finisher", CFrame.identity)
		expect(opener.X < 0 and opener.Y < -0.5).toBe(true)
		expect(sweep.X > 0 and math.abs(sweep.Y) < 0.2).toBe(true)
		expect(finish.X < 0 and finish.Y > 0.5).toBe(true)
	end)

	it("mirrors the stroke for the defender and keeps a diagonal silhouette side-on", function()
		for _, move in { "Opener", "Sweep", "Finisher" } do
			local back = direction(move, CFrame.identity)
			local front = direction(move, CFrame.Angles(0, math.pi, 0))
			local side = direction(move, CFrame.Angles(0, math.pi / 2, 0))
			expect(front.X).toBeCloseTo(-back.X)
			expect(front.Y).toBeCloseTo(back.Y)
			expect(math.abs(side.X) > 0.3 and side.Y * back.Y > 0).toBe(true)
		end
	end)

	it("retains the radial burst for an unknown or missing move", function()
		expect(ImpactBurst.CutAngle("Unknown", Vector3.xAxis, CFrame.identity)).toBeNil()
		expect(ImpactBurst.CutAngle(nil, Vector3.xAxis, CFrame.identity)).toBeNil()
	end)
end)
