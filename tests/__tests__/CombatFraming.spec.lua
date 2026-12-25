--!strict
-- ServerStorage/Tests/__tests__/CombatFraming.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Framing =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.CombatFraming)
local tuning = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).impactCamera.framing
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

local desktop = Vector2.new(1600, 900)
local home = Vector3.new(0, -1.4, -13)

local function actor(position: Vector3): Model
	local character = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Anchored = true
	root.Position = position
	root.Parent = character
	local humanoid = Instance.new("Humanoid")
	humanoid.HipHeight = 2
	humanoid.Parent = character
	character.Parent = workspace
	return character
end

local function visible(
	point: Vector3,
	height: number,
	offset: Vector3,
	fov: number,
	viewport: Vector2
): boolean
	local delta = point - offset
	local half = -delta.Z * math.tan(math.rad(fov / 2))
	return math.abs(delta.X) + height * 0.65 <= half * viewport.X / viewport.Y
		and math.abs(delta.Y) + height <= half
end

describe("Combat framing", function()
	it("fits the ascent and landing of either fighter on both sides", function()
		for _, screen in { desktop, Vector2.new(844, 390), Vector2.new(1024, 768) } do
			for _, sign in { -1, 1 } do
				for _, gap: Vector3 in
					{ Vector3.new(15, 8, 2), Vector3.new(26, 0, 0), Vector3.new(16, -8, 0) }
				do
					local away = home + gap * sign
					local pan, wide = Framing.Fit(screen, 70, home, away, 2.5, 4)
					expect(visible(home, 2.5, pan, 70 + wide, screen)).toBe(true)
					expect(visible(away, 4, pan, 70 + wide, screen)).toBe(true)
					expect(pan.X * sign > 0).toBe(true)
				end
			end
		end
	end)
	it(
		"makes room based on depth and avatar size, without pulling back on a close block",
		function()
			local close, still = Framing.Fit(desktop, 70, home, home + 4 * Vector3.xAxis, 3, 3)
			expect(close.Z).toBe(0)
			expect(still).toBe(0)
			local far = Framing.Fit(desktop, 70, home, Vector3.new(12, 4, -28), 3, 3)
			local near = Framing.Fit(desktop, 70, home, Vector3.new(12, 4, -6), 3, 3)
			local tall = Framing.Fit(desktop, 70, home, Vector3.new(12, 4, -6), 3, 5)
			expect(far.Z).toBe(0)
			expect(near.Z > far.Z and tall.Z > near.Z).toBe(true)
			local linedUp = Framing.Fit(desktop, 70, home, Vector3.new(0, -1.4, -25), 3, 3)
			expect(linedUp.X > 0 and linedUp.X <= tuning.shoulderStuds).toBe(true)
		end
	)
	it(
		"bounds travel and protects the local player when a portrait view cannot fit both",
		function()
			local portrait = Vector2.new(390, 844)
			local pan, wide = Framing.Fit(portrait, 70, home, Vector3.new(36, 14, -5), 3, 4)
			expect(visible(home, 3, pan, 70 + wide, portrait)).toBe(true)
			expect(pan.X <= tuning.maxSideStuds and pan.Y <= tuning.maxLiftStuds).toBe(true)
			expect(pan.Z <= tuning.maxPullbackStuds and wide <= tuning.maxWidenDegrees).toBe(true)
		end
	)
	it("ignores a missing viewport", function()
		local pan, wide = Framing.Fit(Vector2.zero, 70, home, Vector3.new(5, 8, -4), 3, 3)
		expect(pan).toBe(Vector3.zero)
		expect(wide).toBe(0)
	end)

	it("chooses one launch over a slide, prioritizing the local defender", function()
		local first, second = Instance.new("Model"), Instance.new("Model")
		local state = Framing.new()
		Framing.Contact(state, first, true, false)
		expect(state.hold).toBe(tuning.blockHoldSeconds)
		Framing.Contact(state, second, false, false)
		Framing.Contact(state, first, false, false)
		expect(state.opponent).toBe(second)
		Framing.Contact(state, first, true, true)
		Framing.Contact(state, second, false, false)
		expect(state.opponent).toBe(first)
		first:Destroy()
		second:Destroy()
	end)

	it("continues an incoming launch until the fighter passes the pulled-back camera", function()
		local character, opponent = actor(home), actor(Vector3.new(2, 0, 1))
		local camera = Instance.new("Camera")
		camera.CFrame = CFrame.identity
		local state = Framing.new()
		Framing.Contact(state, opponent, false, true)
		state.offset = Vector3.new(0, 0, 6)
		Framing.Step(state, character, camera, 1 / 60)
		expect(state.opponent).toBe(opponent)
		local root = opponent:FindFirstChild("HumanoidRootPart") :: BasePart
		root.Position = Vector3.new(2, 0, 12)
		Framing.Step(state, character, camera, 1 / 60)
		expect(state.opponent == nil).toBe(true)
		character:Destroy()
		opponent:Destroy()
		camera:Destroy()
	end)

	it("releases a removed fighter and resumes interrupted fades from the visible view", function()
		local character = actor(home)
		local camera = Instance.new("Camera")
		for _, rate in { 15, 60, 144 } do
			local opponent = actor(Vector3.new(20, 2, -12))
			local state = Framing.new()
			Framing.Contact(state, opponent, false, false)
			state.offset = Vector3.new(9, 1, 3)
			state.widen = 4
			opponent:Destroy()
			local pan, wide = Framing.Step(state, character, camera, tuning.returnSeconds / 2)
			expect(state.opponent == nil).toBe(true)
			expect(pan.X).toBe(4.5)
			expect(wide).toBe(2)
			local nextActor = Instance.new("Model")
			Framing.Contact(state, nextActor, true, true)
			expect(state.offset).toBe(pan)
			expect(state.widen).toBe(wide)
			for _ = 1, rate do
				pan, wide = Framing.Step(state, character, camera, 1 / rate)
			end
			expect(pan).toBe(Vector3.zero)
			expect(wide).toBe(0)
			nextActor:Destroy()
		end
		camera:Destroy()
		character:Destroy()
	end)
end)
