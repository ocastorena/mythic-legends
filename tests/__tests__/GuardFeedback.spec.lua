--!strict
-- ServerStorage/Tests/__tests__/GuardFeedback.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local ShieldPressure = require(ReplicatedStorage.Shared.ShieldPressure)
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local GuardFeedback =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.GuardFeedback)
local guard = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).guard
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
local GuardShell =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.GuardShell)
local Trove = require(ReplicatedStorage.Packages.Trove)

describe("Shield pressure", function()
	it("counts only complete blocks and keeps the final warning until another is ready", function()
		expect(ShieldPressure.Level(3, 3)).toBe(0)
		expect(ShieldPressure.Level(2.99, 3)).toBe(0.5)
		expect(ShieldPressure.Level(1.99, 3)).toBe(1)
		expect(ShieldPressure.Level(1, 3)).toBe(1)
		expect(ShieldPressure.Level(0.99, 3)).toBe(0)
	end)

	it("splits pressure across the crafted Shield's four charges", function()
		expect(ShieldPressure.Level(4, 4)).toBe(0)
		expect(ShieldPressure.Level(3.2, 4)).toBeCloseTo(1 / 3)
		expect(ShieldPressure.Level(2, 4)).toBeCloseTo(2 / 3)
		expect(ShieldPressure.Level(1, 4)).toBe(1)
	end)

	it("handles an absent shield and a single-charge shield", function()
		expect(ShieldPressure.Level(0, 0)).toBe(0)
		expect(ShieldPressure.Level(1, 1)).toBe(1)
	end)
end)

describe("Stationary Shield impact", function()
	it(
		"uses contact before attacker position and handles a missing or coincident source",
		function()
			local center = CFrame.new(7, 0, -4)
			local point = center.Position - Vector3.xAxis + Vector3.yAxis
			local attacker = center.Position + Vector3.zAxis
			expect(GuardFeedback.Direction(center, point, attacker)).toBe(Vector3.xAxis)
			expect(GuardFeedback.Direction(center, nil, attacker)).toBe(-Vector3.zAxis)
			expect(GuardFeedback.Direction(center, center.Position, center.Position)).toBe(
				Vector3.zAxis
			)
			expect(GuardFeedback.Direction(CFrame.Angles(math.pi / 2, 0, 0), nil, nil)).toBe(
				Vector3.zAxis
			)
		end
	)

	it("finishes the arm recoil on time without any displacement or velocity", function()
		for _, reduced in { false, true } do
			local recoil = GuardFeedback.new(reduced)
			expect(GuardFeedback.Advance(recoil, guard.blockRecoilSeconds * 0.5, false)).toBe(false)
			expect(GuardFeedback.Advance(recoil, guard.blockRecoilSeconds * 0.5, false)).toBe(true)
			expect(recoil.elapsed).toBe(recoil.duration)
		end
	end)

	it("settles a released guard at rest and yields immediately to movement", function()
		for _, moving in { false, true } do
			local recoil = GuardFeedback.new(false)
			expect(GuardFeedback.Advance(recoil, recoil.duration, true)).toBe(false)
			expect(GuardFeedback.Advance(recoil, 0.05, true)).toBe(false)
			expect(recoil.settle > 0 and recoil.settle < 1).toBe(true)
			expect(GuardFeedback.Advance(recoil, if moving then 0.01 else 0.15, not moving)).toBe(
				true
			)
		end
	end)
end)

describe("Shield shell", function()
	local owner = Trove.new()
	JestGlobals.afterEach(function()
		owner:Clean()
	end)
	local function setup(): Model
		local character = owner:Add(Instance.new("Model"))
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Parent = character
		GuardShell.Bind(owner, character)
		return character
	end
	local function shell(character: Model): BasePart?
		return GuardShell.Impact(character, true, Vector3.xAxis)
	end

	it("shows a full purely cosmetic field on press and keeps it through confirmation", function()
		local character = setup()
		GuardShell.Predict(character, 1)
		local field = assert(shell(character))
		expect(field.Size).toBe(Vector3.one * guard.diameterStuds)
		expect(field.CanQuery or field.CanTouch or field.CanCollide).toBe(false)
		expect(field.Massless).toBe(true)
		expect(character:FindFirstChild("ShieldBubble")).toBeNil()
		expect(character:GetAttribute("ShieldGuarding")).toBeNil()
		character:SetAttribute("GuardSequence", 1)
		character:SetAttribute("ShieldGuarding", true)
		task.wait()
		expect(shell(character)).toBe(field)
		GuardShell.Predict(character, nil)
		expect(shell(character)).toBe(field)
		character:SetAttribute("ShieldGuarding", false)
		task.wait()
		expect(shell(character)).toBeNil()
	end)

	it("cancels stale, rejected and broken predictions without removing a later hold", function()
		local character = setup()
		GuardShell.Predict(character, 1)
		GuardShell.Predict(character, nil)
		expect(shell(character)).toBeNil()
		character:SetAttribute("GuardSequence", 1)
		character:SetAttribute("ShieldGuarding", true)
		task.wait()
		expect(shell(character)).toBeNil()
		GuardShell.Predict(character, 2)
		character:SetAttribute("GuardRejectedSequence", 2)
		task.wait()
		expect(shell(character)).toBeNil()
		GuardShell.Predict(character, 3)
		GuardShell.Exhaust(character, 3)
		expect(shell(character)).toBeNil()
		GuardShell.Predict(character, 4)
		GuardShell.Exhaust(character, 3)
		expect(shell(character) ~= nil).toBe(true)
	end)
end)
