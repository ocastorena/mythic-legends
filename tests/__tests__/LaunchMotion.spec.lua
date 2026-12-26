--!strict
-- ServerStorage/Tests/__tests__/LaunchMotion.spec

local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local LaunchMotion =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.LaunchMotion)
local runtime = require(game:GetService("ReplicatedStorage").Shared.Configurations.CombatRuntime)
local influence = runtime.directionalInfluence
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

local framePatterns = { { 1 / 60 }, { 1 / 30 }, { 0.013, 0.057, 0.041 }, { 0.4 } }

describe("LaunchMotion.Facing", function()
	it("keeps the heading at impact while discarding position, pitch and roll", function()
		for _, angle in { 0, 0.47, math.pi / 2, math.pi, -2.1 } do
			local yaw = CFrame.Angles(0, angle, 0)
			for _, pitch in { 0, 0.8, -0.9, math.pi / 2, -math.pi / 2 } do
				local roll = if math.abs(pitch) < 1 then 0.5 else 0
				local frame = CFrame.new(4, 7, -3) * yaw * CFrame.Angles(pitch, 0, roll)
				local facing = LaunchMotion.Facing(frame)
				expect(facing.Position).toBe(Vector3.zero)
				expect(facing.UpVector.Y).toBeCloseTo(1, 5)
				expect(facing.LookVector:Dot(yaw.LookVector)).toBeCloseTo(1, 5)
			end
		end
	end)
end)

describe("LaunchMotion.Takeoff", function()
	it("releases toward the hit at the same speed from a run, sidestep or standstill", function()
		for _, reaction in runtime.swordReaction do
			local target = Vector3.new(0, 48 * reaction.liftScale, -36 * reaction.planarScale)
			for _, run in { Vector3.zero, Vector3.zAxis, -Vector3.zAxis, Vector3.xAxis } do
				local start = run * 20 - Vector3.yAxis * 30
				local impulse, pulse = LaunchMotion.Takeoff(start, target, reaction.takeoffFraction)
				local released = start + impulse
				expect(released.Y).toBe(start.Y)
				expect(released.X).toBe(0)
				expect(released.Z).toBeLessThan(0)
				expect(released.Z).toBeCloseTo(target.Z * reaction.takeoffFraction, 4)
				expect((released + pulse - target).Magnitude).toBeCloseTo(0, 4)
			end
		end
	end)

	it("never drives the finisher back through a collision during lift", function()
		local impulse, pulse = LaunchMotion.Takeoff(
			Vector3.new(0, 0, 20),
			Vector3.new(0, 48, -36),
			runtime.swordReaction.Finisher.takeoffFraction
		)
		expect(impulse.Z).toBeCloseTo(-56, 4)
		expect(pulse).toBe(Vector3.yAxis * 48)
	end)

	it("still bounds the total correction for extreme incoming velocity", function()
		local impulse, pulse =
			LaunchMotion.Takeoff(Vector3.new(90, -200, 0), Vector3.new(0, 48, -36), 1)
		expect(impulse).toBe(Vector3.zero)
		expect(pulse.Magnitude).toBeCloseTo(180, 3)
	end)
end)

describe("LaunchMotion.Skid", function()
	it("slows only outgoing motion and preserves the steered heading and vertical speed", function()
		local target = Vector3.new(0, 48, -36)
		local slide = Vector3.new(6, 3, -24)
		expect(LaunchMotion.Skid(target, slide, 0.5)).toBe(Vector3.new(3, 3, -12))
		for _, v in { Vector3.zero, -slide, Vector3.xAxis * 12 } do
			expect(LaunchMotion.Skid(target, v, 0)).toBe(v)
		end
	end)
end)

describe("LaunchMotion.LaunchStep", function()
	local step = LaunchMotion.LaunchStep
	local target = Vector3.new(0, 48, -36)

	it("reaches the same launch velocity across frame rates and partial final steps", function()
		for _, pattern in framePatterns do
			local velocity = Vector3.new(16, -27, 8)
			local delta = target - velocity
			local elapsed, index = 0, 1
			while elapsed < 0.1 do
				local dt = pattern[index]
				local applied = step(delta, velocity.Y, target.Y, elapsed, 0.1, dt, 80)
				-- Remove gravity only over the pulse to compare velocity at its exact end.
				velocity += applied - Vector3.yAxis * 80 * math.min(dt, 0.1 - elapsed)
				elapsed += dt
				index = index % #pattern + 1
			end
			expect((velocity - target).Magnitude).toBeCloseTo(0, 3)
		end
	end)

	it("eases into the launch and preserves horizontal push after a floor rebound", function()
		local delta = Vector3.new(0, 80, -36)
		local first = step(delta, -32, 48, 0, 0.1, 0.025, 0)
		expect(first.Y).toBeCloseTo(80 * (1 - math.sqrt(0.5)) / 2, 4)
		local second = step(delta, 30, 48, 0.05, 0.1, 0.08, 80)
		expect(second.Y).toBeCloseTo(18 + 80 * 0.05, 4)
		expect(second.Z).toBeCloseTo(-18, 4)
		expect(step(delta, 52, 48, 0.05, 0.1, 0.05, 0).Y).toBe(0)
	end)

	it("applies no impulse or gravity correction outside an active step", function()
		for _, dt in { 0, -0.01 } do
			expect(step(target, 0, 48, 0, 0.1, dt, 80)).toBe(Vector3.zero)
		end
		expect(step(target, 0, 48, 0.1, 0.1, 0.02, 80)).toBe(Vector3.zero)
	end)
end)

describe("LaunchMotion.InfluenceInput", function()
	it("keeps the same thumb direction through a camera turn until release", function()
		local read = LaunchMotion.InfluenceInput
		local view = CFrame.Angles(0, math.pi, 0) * CFrame.Angles(-0.65, 0, 0)
		local stick = Vector3.xAxis * 0.75
		local _, held = read(stick, CFrame.identity, nil)
		local right = read(-stick, view, held)
		local reversed = read(stick, view, held)
		expect((right - stick).Magnitude).toBeCloseTo(0, 4)
		expect((reversed + stick).Magnitude).toBeCloseTo(0, 4)
		local idle, released = read(Vector3.zero, view, held)
		expect(idle).toBe(Vector3.zero)
		expect(released).toBeNil()
		local fresh = read(-stick, view, released)
		expect((fresh + stick).Magnitude).toBeCloseTo(0, 4)
	end)
end)

describe("LaunchMotion.InfluenceStep", function()
	local step = LaunchMotion.InfluenceStep
	local launch = Vector3.new(0, 48, -36)
	local window = influence.durationSeconds
	local limit = math.rad(influence.maxDegrees)

	it("turns equally in both directions across frame rates and clips the last step", function()
		for _, pattern in framePatterns do
			for _, sign in { -1, 1 } do
				local velocity, elapsed, index = launch, 0, 1
				while elapsed < window do
					local dt = pattern[index]
					velocity += step(launch, velocity, Vector3.xAxis * sign, elapsed, dt)
					elapsed += dt
					index = index % #pattern + 1
				end
				expect(velocity.X).toBeCloseTo(sign * 36 * math.sin(limit), 4)
				expect(velocity.Z).toBeCloseTo(-36 * math.cos(limit), 4)
				expect(velocity.Y).toBe(launch.Y)
			end
		end
	end)

	it("ignores stick drift, neutral, forward, back, and late input", function()
		for _, input in
			{
				Vector3.zero,
				Vector3.xAxis * (influence.deadZone * 0.5),
				Vector3.zAxis,
				-Vector3.zAxis,
			}
		do
			expect(step(launch, launch, input, 0, window)).toBe(Vector3.zero)
		end
		expect(step(launch, launch, Vector3.xAxis, window, 0.1)).toBe(Vector3.zero)
		expect(step(launch, launch, Vector3.xAxis, 0, 0)).toBe(Vector3.zero)
		expect(step(Vector3.yAxis, launch, Vector3.xAxis, 0, window)).toBe(Vector3.zero)
	end)

	it(
		"scales partial stick travel and spends only the remaining time after a direction change",
		function()
			local half = Vector3.xAxis * ((1 + influence.deadZone) * 0.5)
			local partial = launch + step(launch, launch, half, 0, window)
			local early = launch + step(launch, launch, Vector3.xAxis, 0, window / 2)
			expect((partial - early).Magnitude).toBeCloseTo(0, 4)
			expect(partial.X).toBeCloseTo(36 * math.sin(limit / 2), 4)
			local corrected = early + step(launch, early, -Vector3.xAxis, window / 2, window)
			expect((corrected - launch).Magnitude).toBeCloseTo(0, 4)
		end
	)

	it(
		"preserves actual speed and vertical descent after a collision or elemental launch",
		function()
			for _, speed in { 36 * 0.8, 36 * 1.15, 6 } do
				local velocity = Vector3.new(speed, -21, 0)
				local steered = velocity
					+ step(Vector3.xAxis * 36, velocity, Vector3.zAxis, 0, window)
				expect(steered.Y).toBe(-21)
				expect(steered.Magnitude).toBeCloseTo(velocity.Magnitude, 4)
				expect(steered.Z).toBeCloseTo(speed * math.sin(limit), 4)
			end
			for _, velocity in
				{ Vector3.zero, Vector3.yAxis, Vector3.zAxis, Vector3.new(10, 2, -1) }
			do
				expect(step(launch, velocity, Vector3.xAxis, 0, window)).toBe(Vector3.zero)
			end
		end
	)
end)
