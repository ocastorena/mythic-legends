--!strict
-- ServerStorage/Tests/__tests__/ImpactBurst.spec

local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local ImpactBurst =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.ImpactBurst)
local HitFreeze = require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.HitFreeze)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

local function direction(move: string, view: CFrame): Vector2
	local angle = assert(ImpactBurst.CutAngle(move, -Vector3.zAxis, view))
	return Vector2.new(math.cos(angle), math.sin(angle))
end

describe("Confirmed sword impact", function()
	it(
		"shows a far hand strike in front of the torso without shifting the contact pixel",
		function()
			local fighter = Instance.new("Model")
			local body = Instance.new("Part")
			body.Name = "HumanoidRootPart"
			body.Size = Vector3.new(2, 2, 1)
			body.Position = Vector3.zero
			body.Parent = fighter
			local hand = Vector3.new(0.4, 0, -1.5)
			local eye = Vector3.zAxis * 14
			local point =
				ImpactBurst.VisiblePoint(CFrame.new(hand), Vector3.one, hand, eye, fighter)
			expect(point.Z > 1 and point.Z < 3).toBe(true)
			expect((hand - eye).Unit:Dot((point - eye).Unit)).toBeCloseTo(1, 4)
			fighter:Destroy()
		end
	)

	it("keeps a block on the shell at the blade's screen position", function()
		local eye = Vector3.new(1, 2, 12)
		local point = Vector3.new(1, 1, -2)
		local hit = assert(ImpactBurst.ShieldPoint(Vector3.zero, 4.5, point, eye))
		expect(hit.Magnitude).toBeCloseTo(4.5, 4)
		expect((point - eye).Unit:Dot((hit - eye).Unit)).toBeCloseTo(1, 4)
		expect(hit.Z > 0).toBe(true)
		expect(ImpactBurst.ShieldPoint(Vector3.zero, 4.5, point, Vector3.zero)).toBeNil()
	end)
	it("clears the struck limb along the contact pixel from either side", function()
		local pose = CFrame.new(5, 3, -2) * CFrame.Angles(0.3, -0.6, 1)
		local size = Vector3.new(1, 2, 0.5)
		local point = pose * Vector3.new(-0.4, 0.9, 0.1)
		for _, eye in
			{ Vector3.new(6, 7, 14), Vector3.new(-4, 2, -10), pose * Vector3.new(-0.4, 0.9, 9) }
		do
			local visible = ImpactBurst.VisiblePoint(pose, size, point, eye)
			local localPoint = pose:PointToObjectSpace(visible):Abs() / (size * 0.5)
			expect(math.max(localPoint.X, localPoint.Y, localPoint.Z) > 1).toBe(true)
			expect((point - eye).Unit:Dot((visible - eye).Unit)).toBeCloseTo(1, 5)
			expect((visible - eye).Magnitude < (point - eye).Magnitude).toBe(true)
		end
		expect(ImpactBurst.VisiblePoint(pose, size, point, point)).toBe(point)
	end)

	it("gives the sweep a long tail and the finisher the strongest release", function()
		local open = ImpactBurst.Profile("Opener")
		local sweep = ImpactBurst.Profile("Sweep")
		local finish = ImpactBurst.Profile("Finisher")
		expect(open.reachStuds < sweep.reachStuds and sweep.reachStuds < finish.reachStuds).toBe(
			true
		)
		expect(sweep.tailStuds > math.max(open.tailStuds, finish.tailStuds)).toBe(true)
		expect(
			finish.widthStuds > sweep.widthStuds and finish.durationSeconds > sweep.durationSeconds
		).toBe(true)
		expect(
			finish.fillTransparency < sweep.fillTransparency
				and sweep.fillTransparency < open.fillTransparency
		).toBe(true)
	end)

	it(
		"holds the core until the existing pause ends and clears before the effect expires",
		function()
			for _, move in { "Opener", "Sweep", "Finisher" } do
				local hold = HitFreeze.Duration(move, false)
					/ ImpactBurst.Profile(move).durationSeconds
				for _, t in { 0, hold * 0.5, hold } do
					local _, release, body, core = ImpactBurst.StrikeWeights(t, hold)
					expect(release).toBe(0)
					expect(body).toBe(1)
					expect(core).toBe(1)
				end
				local spread, drift, points, center = ImpactBurst.StrikeWeights(0.38, hold)
				expect(spread).toBe(1)
				expect(drift > 0 and points > center and center > 0).toBe(true)
				local _, endDrift, endBody, endCore = ImpactBurst.StrikeWeights(1, hold)
				expect(endDrift).toBe(1)
				expect(endBody + endCore).toBe(0)
			end
		end
	)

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
