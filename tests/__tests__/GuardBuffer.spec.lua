--!strict
-- ServerStorage/Tests/__tests__/GuardBuffer.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local EquipmentCatalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local guard = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).guard
local EquipmentSelection =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.EquipmentSelection)
local GuardBuffer =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.GuardBuffer)
local describe, expect, it, afterEach =
	JestGlobals.describe, JestGlobals.expect, JestGlobals.it, JestGlobals.afterEach

local cleanup: { Model } = {}

local function shield(): EquipmentSelection.Selection
	local character = Instance.new("Model")
	table.insert(cleanup, character)
	local model = Instance.new("Model")
	model.Parent = character
	local handle, hitbox, hand = Instance.new("Part"), Instance.new("Part"), Instance.new("Part")
	handle.Parent, hitbox.Parent, hand.Parent = model, model, character
	local motor = Instance.new("Motor6D")
	motor.Parent = hand
	return {
		character = character,
		hand = "Left",
		instanceId = "shield_copy",
		item = assert(EquipmentCatalog.Resolve("wooden_shield", nil)),
		model = model,
		hitbox = hitbox,
		motor = motor,
		limb = hand,
		primaryPart = handle,
	}
end

afterEach(function()
	for _, character in cleanup do
		character:Destroy()
	end
	table.clear(cleanup)
end)

describe("Shield input buffer", function()
	it("allows one bounded round trip for a completed raise to be confirmed", function()
		expect(GuardBuffer.ConfirmationTimeout(0.8, 0)).toBe(0.8)
		expect(GuardBuffer.ConfirmationTimeout(0.8, 0.4)).toBeCloseTo(1.2, 5)
		expect(GuardBuffer.ConfirmationTimeout(0.8, 5)).toBe(1.6)
	end)

	it("accepts a held press from the start of the recovery window", function()
		local unlockAt = 10
		local opensAt = unlockAt - guard.bufferSeconds
		expect(GuardBuffer.InWindow(opensAt - 0.001, unlockAt)).toBe(false)
		expect(GuardBuffer.InWindow(opensAt, unlockAt)).toBe(true)
		expect(GuardBuffer.InWindow(unlockAt, unlockAt)).toBe(true)
	end)

	it("accepts a hold during an incoming hit even before the swing window opens", function()
		local early = 10 - guard.bufferSeconds - 0.1
		expect(GuardBuffer.InWindow(early, 10, false)).toBe(false)
		expect(GuardBuffer.InWindow(early, 10, true)).toBe(true)
		expect(GuardBuffer.Recovered(10 - early, false, false, nil)).toBe(false)
	end)

	it("waits for both the local swing lock and the playing animation", function()
		expect(GuardBuffer.Recovered(0.01, false, false, 0)).toBe(false)
		expect(GuardBuffer.Recovered(0, true, false, 0)).toBe(false)
		expect(GuardBuffer.Recovered(0, false, false, 0)).toBe(true)
	end)

	it("uses the accepted swing deadline when the replicated lock is late", function()
		expect(GuardBuffer.Recovered(0, false, false, 0.01)).toBe(false)
		expect(GuardBuffer.Recovered(0, false, true, 0)).toBe(true)
		expect(GuardBuffer.Recovered(0, false, true, nil)).toBe(false)
		expect(GuardBuffer.Recovered(0, false, false, nil)).toBe(true)
	end)

	it("expires a held press without extending its deadline on repeated checks", function()
		local selection = shield()
		local pending = GuardBuffer.Queue(selection, 5)
		local timeout = 5 + guard.bufferTimeoutSeconds
		expect(GuardBuffer.CanWait(pending, timeout - 0.001, selection)).toBe(true)
		expect(GuardBuffer.CanWait(pending, timeout, selection)).toBe(false)
	end)

	it("preserves the hold through repeated launches and bounds the wait after recovery", function()
		local selection = shield()
		local pending = GuardBuffer.Queue(selection, 0)
		local recovery = 2 * guard.bufferTimeoutSeconds
		expect(GuardBuffer.CanWait(pending, 0.01, selection, true)).toBe(true)
		expect(GuardBuffer.CanWait(pending, recovery, selection, true)).toBe(true)
		expect(GuardBuffer.CanWait(pending, recovery + 0.1, selection, false)).toBe(true)
		local deadline = recovery + 0.1 + guard.bufferTimeoutSeconds
		expect(GuardBuffer.CanWait(pending, deadline - 0.001, selection, false)).toBe(true)
		expect(GuardBuffer.CanWait(pending, deadline, selection, false)).toBe(false)
	end)

	it("checks the mounted Shield throughout flight", function()
		local selection = shield()
		local pending = GuardBuffer.Queue(selection, 0)
		expect(GuardBuffer.CanWait(pending, 0, nil, true)).toBe(false)
		expect(GuardBuffer.CanWait(pending, 0, shield(), true)).toBe(false)
	end)

	it("drops the press when the shield disappears, changes copy or is remounted", function()
		local selection = shield()
		local pending = GuardBuffer.Queue(selection, 5)
		local current = table.clone(selection)
		expect(GuardBuffer.CanWait(pending, 5, current)).toBe(true)
		expect(GuardBuffer.CanWait(pending, 5, nil)).toBe(false)
		current.instanceId = "another_copy"
		expect(GuardBuffer.CanWait(pending, 5, current)).toBe(false)
		local remounted = table.clone(selection)
		remounted.model = Instance.new("Model")
		remounted.model.Parent = selection.character
		expect(GuardBuffer.CanWait(pending, 5, remounted)).toBe(false)
	end)
end)
