--!strict
-- ServerStorage/Tests/__tests__/AttackRecovery.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local CombatRuntime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local Equipment = require(ReplicatedStorage.Shared.Configurations.Equipment)
local AttackRecovery =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.AttackRecovery)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
local recovery = CombatRuntime.attackRecovery

describe("Sword attack recovery", function()
	it("reserves one tap for each remaining cut and never queues a fourth", function()
		expect(AttackRecovery.CanQueueCut("Opener", 0)).toBe(true)
		expect(AttackRecovery.CanQueueCut("Opener", 1)).toBe(true)
		expect(AttackRecovery.CanQueueCut("Opener", 2)).toBe(false)
		expect(AttackRecovery.CanQueueCut("Sweep", 0)).toBe(true)
		expect(AttackRecovery.CanQueueCut("Sweep", 1)).toBe(false)
	end)

	it("holds landing taps for recovery without skipping or waiting out a full cooldown", function()
		expect(AttackRecovery.Decide(0, 0, false, nil, true)).toBe("Queue")
		expect(AttackRecovery.Decide(0, 0, false, nil, false)).toBeNil()
		expect(AttackRecovery.Decide(0, recovery.maxWaitSeconds, false, nil, true)).toBeNil()
		expect(AttackRecovery.Decide(0, 0.2, false, nil, true)).toBe("Queue")
		expect(AttackRecovery.Decide(0.2, 0.2, true, nil, false)).toBe("Start")
	end)

	it("buffers only the end of the cooldown and starts at the deadline", function()
		local nextStartAt = recovery.bufferSeconds
		expect(AttackRecovery.Decide(0, nextStartAt + 0.001, true, nil)).toBeNil()
		expect(AttackRecovery.Decide(0, nextStartAt, true, nil)).toBe("Queue")
		expect(AttackRecovery.Decide(nextStartAt, nextStartAt, true, nil)).toBe("Start")
	end)

	it("waits for a manually released Shield without bypassing the sword cooldown", function()
		local nextStartAt = recovery.bufferSeconds / 2
		expect(AttackRecovery.Decide(0, recovery.bufferSeconds + 0.001, false, 0)).toBeNil()
		expect(AttackRecovery.Decide(0, nextStartAt, false, 0)).toBe("Queue")
		expect(AttackRecovery.Decide(nextStartAt, nextStartAt, false, 0)).toBe("Queue")
		expect(AttackRecovery.Decide(nextStartAt + 0.01, nextStartAt, true, 0)).toBe("Start")
	end)

	it("rejects a blocked attack without a recent manual release", function()
		expect(AttackRecovery.Decide(1, 1, false, nil)).toBeNil()
		expect(AttackRecovery.Decide(1, 1 + recovery.bufferSeconds / 2, false, nil)).toBeNil()
		expect(AttackRecovery.Decide(recovery.maxWaitSeconds - 0.001, 0, false, 0)).toBe("Queue")
		expect(AttackRecovery.Decide(recovery.maxWaitSeconds, 0, false, 0)).toBeNil()
	end)

	it("keeps a timely counter through delayed lowering without extending other inputs", function()
		local tap = 0.065
		local lowered = 0.614
		local timeout = Equipment.presentationDefaults.lowerTimeoutSeconds
		expect(AttackRecovery.Decide(tap, 0, false, 0)).toBe("Queue")
		expect(AttackRecovery.QueueDeadline(tap, timeout)).toBe(timeout)
		expect(AttackRecovery.QueueDeadline(tap, nil) < lowered).toBe(true)
		expect(AttackRecovery.QueueDeadline(tap, timeout) > lowered).toBe(true)
		expect(AttackRecovery.Decide(lowered, 0, false, 0)).toBeNil()
		expect(AttackRecovery.Decide(lowered, 0, true, 0)).toBe("Start")
	end)

	it("finishes both blade contact windows before the swing lock and cooldown end", function()
		local sword = Equipment.profiles.wooden_sword
		local markers = assert(sword.hitMarkers, "Missing wooden sword contact markers")
		local chain = CombatRuntime.swordChain
		local lock = assert(sword.swingDurationSeconds, "Missing wooden sword swing duration")
		local cooldown = assert(sword.cooldownSeconds, "Missing wooden sword cooldown")
		expect(markers.startSeconds < markers.endSeconds).toBe(true)
		expect(markers.endSeconds < lock).toBe(true)
		expect(chain.sweepStartSeconds < chain.sweepEndSeconds).toBe(true)
		expect(chain.sweepEndSeconds < lock).toBe(true)
		expect(lock < cooldown).toBe(true)
	end)
end)
