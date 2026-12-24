--!strict
-- ServerStorage/Tests/__tests__/CombatState.spec

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local ShieldPressure = require(game:GetService("ReplicatedStorage").Shared.ShieldPressure)
local CombatState =
	require(game:GetService("ServerScriptService").Services.CombatService.CombatState)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local ATTACK = { cooldownSeconds = 1, durationSeconds = 0.5 }

local function newState(strength: number?, capacity: number?): CombatState.State
	local state = CombatState.New(0, { capacity = capacity or 3, rechargeSeconds = 3 })
	state.strength = strength or state.capacity
	return state
end

local function shield(): CombatState.ShieldTuning
	return {
		raiseSeconds = 0.25,
		raiseTimeoutSeconds = 1,
		lowerSeconds = 0.25,
		lowerTimeoutSeconds = 0.75,
	}
end

local function raise(
	state: CombatState.State,
	at: number,
	sequence: number,
	tuning: CombatState.ShieldTuning
)
	expect(CombatState.BeginGuard(state, at, sequence, tuning)).toBe(true)
	expect(CombatState.Marker(state, at + tuning.raiseSeconds, sequence, "Raised")).toBe(true)
	expect(state.protecting).toBe(true)
end

describe("CombatState shield charges", function()
	it("allows sustained swings at normal cooldown even with an empty shield", function()
		local state = newState(0)
		for second = 0, 20 do
			expect(CombatState.TryAttack(state, second, ATTACK)).toBe(true)
			expect(state.strength).toBeCloseTo(math.min(3, second / 3))
			expect(CombatState.TryAttack(state, second + 0.99, ATTACK)).toBe(false)
		end
	end)

	it("restores one complete charge per three lowered seconds without double credit", function()
		local state = newState(0)
		CombatState.Advance(state, 1.5)
		CombatState.Advance(state, 1)
		CombatState.Advance(state, 1.5)
		expect(state.lastUpdatedAt).toBe(1.5)
		expect(state.strength).toBe(0.5)
		for i = 16, 90 do
			CombatState.Advance(state, i / 10)
			if i % 30 == 0 then
				expect(state.strength).toBe(i / 30)
			end
		end
		CombatState.Advance(state, 100)
		expect(state.strength).toBe(3)
	end)

	it(
		"banks partial recharge through repeated raises and long holds without idle drain",
		function()
			local state = newState()
			raise(state, 0, 1, shield())
			local paid = CombatState.Block(state, 1)
			expect(paid).toBe(true)
			CombatState.ReleaseGuard(state, 2, 1, false)
			expect(CombatState.Marker(state, 2.25, 1, "Lowered")).toBe(true)
			raise(state, 3.75, 2, shield())
			CombatState.Advance(state, 60)
			expect(state.strength).toBe(2.5)
			local again, pressure = CombatState.Block(state, 61)
			expect(again).toBe(true)
			expect(pressure).toBe(0.5)
			expect(state.strength).toBe(1.5)
			CombatState.ReleaseGuard(state, 62, 2, false)
			expect(CombatState.Marker(state, 62.25, 2, "Lowered")).toBe(true)
			CombatState.Advance(state, 63.75)
			expect(state.strength).toBe(2)
		end
	)

	it("sets capacity on first equip and carries damage through gear changes", function()
		local state = CombatState.New(0, { rechargeSeconds = 3 })
		expect(state.strength).toBe(0)
		CombatState.SetCapacity(state, 1, 3)
		expect(state.strength).toBe(3)
		state.strength = 1.5
		CombatState.SetCapacity(state, 1, 4)
		expect(state.strength).toBe(2)
		CombatState.SetCapacity(state, 1, 3)
		expect(state.strength).toBe(1.5)
		state.strength = 0
		CombatState.SetCapacity(state, 1, 4)
		expect(state.strength).toBe(0)
		CombatState.SetCapacity(state, 2.5, 4)
		expect(state.strength).toBe(0.5)
	end)

	it("protects for three wooden hits, with progressively longer slides", function()
		local state = newState()
		raise(state, 0, 1, shield())
		for hit, speed in { 32, 36, 40 } do
			local blocked, pressure = CombatState.Block(state, hit)
			expect(blocked).toBe(true)
			expect(40 * ShieldPressure.SlideScale(pressure)).toBeCloseTo(speed)
			expect(state.strength).toBe(3 - hit)
		end
		expect(state.phase).toBe("Lowering")
		expect(state.protecting).toBe(false)
		local rejected, pressure = CombatState.Block(state, 3)
		expect(rejected).toBe(false)
		expect(pressure).toBe(0)
		expect(state.strength).toBe(0)
	end)

	it("blocks four crafted hits at the same cost per impact", function()
		local state = newState(4, 4)
		raise(state, 0, 1, shield())
		for hit, pressure in { 0, 1 / 3, 2 / 3, 1 } do
			local blocked, level = CombatState.Block(state, hit)
			expect(blocked).toBe(true)
			expect(level).toBeCloseTo(pressure)
			expect(state.strength).toBe(4 - hit)
		end
		expect(state.phase).toBe("Lowering")
		expect(state.protecting).toBe(false)
	end)

	it("requires a full charge and a fresh press after a rejected hold", function()
		local state = newState(0)
		expect(CombatState.BeginGuard(state, 2.99, 1, shield())).toBe(false)
		expect(CombatState.BeginGuard(state, 3, 1, shield())).toBe(false)
		raise(state, 3, 2, shield())
		local blocked, pressure = CombatState.Block(state, 4)
		expect(blocked).toBe(true)
		expect(pressure).toBe(1)
		expect(state.strength).toBe(0)
		expect(state.protecting).toBe(false)
	end)

	it("rechecks strength before a hit and never spends an incomplete charge", function()
		local state = newState(1)
		raise(state, 0, 1, shield())
		state.strength = 0.9
		local blocked = CombatState.Block(state, 1)
		expect(blocked).toBe(false)
		expect(state.strength).toBe(0.9)
		expect(state.protecting).toBe(false)
		expect(state.phase).toBe("Lowering")
	end)

	it("snapshots transition timing for the accepted guard", function()
		local tuning = shield()
		local state = newState()
		expect(CombatState.BeginGuard(state, 0, 1, tuning)).toBe(true)
		tuning.raiseSeconds = 0
		tuning.lowerTimeoutSeconds = 0
		expect(CombatState.Marker(state, 0, 1, "Raised")).toBe(true)
		expect(state.protecting).toBe(false)
		CombatState.Advance(state, 0.25)
		local blocked = CombatState.Block(state, 1)
		expect(blocked).toBe(true)
		expect(state.strength).toBe(2)
		CombatState.ReleaseGuard(state, 1, nil, true)
		CombatState.Advance(state, 1.5)
		expect(state.phase).toBe("Lowering")
	end)
end)

describe("CombatState action exclusion and cleanup", function()
	it("keeps the complete swing lock independent of cooldown or hit authorization", function()
		local state = newState()
		local longSwing = { cooldownSeconds = 1, durationSeconds = 2 }
		expect(CombatState.TryAttack(state, 0, longSwing)).toBe(true)
		expect(CombatState.TryAttack(state, 1, ATTACK)).toBe(false)
		expect(CombatState.BeginGuard(state, 1, 1, shield())).toBe(false)
		expect(state.swingEndsAt).toBe(2)
		expect(state.nextAttackAt).toBe(1)
		expect(CombatState.BeginGuard(state, 2, 1, shield())).toBe(false)
		expect(CombatState.BeginGuard(state, 2, 2, shield())).toBe(true)
	end)

	it("rejects attacks throughout raising, guarding, and unprotected lowering", function()
		local state = newState()
		expect(CombatState.BeginGuard(state, 0, 1, shield())).toBe(true)
		expect(CombatState.TryAttack(state, 0.125, ATTACK)).toBe(false)
		expect(CombatState.Marker(state, 0.25, 1, "Raised")).toBe(true)
		expect(CombatState.TryAttack(state, 1, ATTACK)).toBe(false)
		CombatState.ReleaseGuard(state, 1, nil, true)
		expect(state.protecting).toBe(false)
		expect(CombatState.TryAttack(state, 1.5, ATTACK)).toBe(false)
		expect(state.strength).toBe(3)
		expect(CombatState.TryAttack(state, 1.75, ATTACK)).toBe(true)
	end)

	it("normal release retains protection until the lower marker's minimum time", function()
		local state = newState()
		raise(state, 0, 1, shield())
		CombatState.ReleaseGuard(state, 1, 1, false)
		expect(state.protecting).toBe(true)
		expect(CombatState.Marker(state, 1, 1, "Lowered")).toBe(true)
		CombatState.Advance(state, 1.125)
		expect(state.protecting).toBe(true)
		local blocked = CombatState.Block(state, 1.125)
		expect(blocked).toBe(true)
		CombatState.Advance(state, 1.25)
		expect(state.phase).toBe("Lowered")
		expect(state.protecting).toBe(false)
		expect(state.strength).toBe(2)
	end)

	it(
		"bounds a missing raise marker and credits only time after both cleanup deadlines",
		function()
			local state = newState(1)
			expect(CombatState.BeginGuard(state, 0, 1, shield())).toBe(true)
			CombatState.Advance(state, 4)
			expect(state.phase).toBe("Lowered")
			expect(state.protecting).toBe(false)
			expect(state.strength).toBe(1.75)
			expect(CombatState.Marker(state, 4, 1, "Raised")).toBe(false)
		end
	)

	it("bounds a missing lower marker and recovers immediately after its deadline", function()
		local state = newState(2)
		raise(state, 0, 1, shield())
		CombatState.ReleaseGuard(state, 1, 1, false)
		CombatState.Advance(state, 3)
		expect(state.phase).toBe("Lowered")
		expect(state.strength).toBe(2 + 1.25 / 3)
	end)

	it(
		"queues an early raise marker and rejects stale markers and stale release requests",
		function()
			local state = newState()
			expect(CombatState.BeginGuard(state, 0, 2, shield())).toBe(true)
			expect(CombatState.Marker(state, 0, 1, "Raised")).toBe(false)
			expect(CombatState.Marker(state, 0, 2, "Lowered")).toBe(false)
			expect(CombatState.Marker(state, 0, 2, "Raised")).toBe(true)
			CombatState.ReleaseGuard(state, 0.125, 1, false)
			expect(state.phase).toBe("Raising")
			expect(state.protecting).toBe(false)
			CombatState.Advance(state, 0.25)
			expect(state.phase).toBe("Guarding")
			expect(state.protecting).toBe(true)
		end
	)

	it("does not let a late raise marker resurrect guard after its timeout", function()
		local state = newState()
		expect(CombatState.BeginGuard(state, 0, 1, shield())).toBe(true)
		expect(CombatState.Marker(state, 1, 1, "Raised")).toBe(false)
		expect(state.phase).toBe("Lowering")
		expect(state.protecting).toBe(false)
	end)

	it("does not restart or shorten lowering on repeated Arena or Equipment cleanup", function()
		local state = newState(2)
		raise(state, 0, 1, shield())
		CombatState.ReleaseGuard(state, 1, 1, false)
		CombatState.ReleaseGuard(state, 1.125, nil, true)
		expect(state.protecting).toBe(false)
		expect(state.phaseStartedAt).toBe(1)
		CombatState.ReleaseGuard(state, 1.5, nil, true)
		expect(state.phase).toBe("Lowering")
		expect(state.phaseStartedAt).toBe(1)
		CombatState.Advance(state, 1.75)
		expect(state.phase).toBe("Lowered")
		expect(state.strength).toBe(2)
		CombatState.Advance(state, 2)
		expect(state.strength).toBe(2 + 0.25 / 3)
	end)

	it("preserves attack timing and shield charges during Equipment or Arena cleanup", function()
		local state = newState()
		expect(CombatState.TryAttack(state, 0, ATTACK)).toBe(true)
		CombatState.ReleaseGuard(state, 0.125, nil, true)
		expect(state.strength).toBe(3)
		expect(state.swingEndsAt).toBe(0.5)
		expect(state.nextAttackAt).toBe(1)
		expect(CombatState.BeginGuard(state, 0.25, 1, shield())).toBe(false)
		expect(CombatState.TryAttack(state, 0.75, ATTACK)).toBe(false)
		expect(CombatState.TryAttack(state, 1, ATTACK)).toBe(true)
	end)

	it("requires a fresh guard after depletion without restoring a block allowance", function()
		local state = newState()
		raise(state, 0, 1, shield())
		for hit = 1, 3 do
			local blocked = CombatState.Block(state, hit)
			expect(blocked).toBe(true)
		end
		CombatState.Advance(state, 6.75)
		expect(state.strength).toBe(1)
		expect(CombatState.BeginGuard(state, 6.75, 1, shield())).toBe(false)
		raise(state, 6.75, 2, shield())
		local blocked, pressure = CombatState.Block(state, 7)
		expect(blocked).toBe(true)
		expect(pressure).toBe(1)
		expect(state.strength).toBe(0)
		expect(state.protecting).toBe(false)
	end)
end)
