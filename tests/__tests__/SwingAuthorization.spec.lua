--!strict
-- ServerStorage/Tests/__tests__/SwingAuthorization.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local EquipmentCatalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local Types = require(ReplicatedStorage.Shared.Types)
local CombatState = require(ServerScriptService.Services.CombatService.CombatState)
local SwingAuthorization = require(ServerScriptService.Services.CombatService.SwingAuthorization)
local SwordSlam = require(ServerScriptService.Services.CombatService.SwordSlam)
local config = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local chain = config.swordChain
local slam = config.swordSlam
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("SwingAuthorization", function()
	local sword = assert(
		EquipmentCatalog.Resolve("wooden_sword"),
		"[SwingAuthorization.spec] Missing wooden sword"
	)
	local equipped = { instanceId = "starter", item = sword }
	local claim = SwingAuthorization.ClaimTarget

	describe("sword chain and jump attacks", function()
		local character: Model
		local attacks: SwingAuthorization.Attacks
		local state: CombatState.State
		local tuning = { durationSeconds = 0.72, cooldownSeconds = 1 }
		local ready = chain.followUpSeconds
		local grace = chain.arrivalGraceSeconds
		local function currentSwing(): SwingAuthorization.Swing
			return assert(attacks.current, "Expected a current sword swing")
		end
		local function attack(
			time: number,
			sequence: number,
			previous: number?,
			copy: string?,
			isSlam: boolean?,
			jump: SwordSlam.Jump?
		): boolean
			local selection = { instanceId = copy or equipped.instanceId, item = sword }
			local request: Types.CombatAttackRequest = {
				sequence = sequence,
				character = character,
				previousSequence = previous,
				slam = isSlam,
			}
			CombatState.Advance(state, time)
			return SwingAuthorization.TryStart(
				attacks,
				state,
				time,
				request,
				selection,
				tuning,
				0.97,
				jump
			)
		end

		JestGlobals.beforeEach(function()
			character = Instance.new("Model")
			attacks = { lastSequence = 0 }
			state = CombatState.New(0, { capacity = 3, rechargeSeconds = 3 })
		end)
		JestGlobals.afterEach(function()
			character:Destroy()
		end)

		it("chains after misses and requires normal recovery after the third cut", function()
			expect(attack(0, 1)).toBe(true)
			expect(currentSwing().move).toBe("Opener")
			expect(attack(ready, 2, 1)).toBe(true)
			expect(currentSwing().move).toBe("Sweep")
			expect(state.strength).toBe(3)
			expect(state.swingEndsAt).toBe(ready + tuning.durationSeconds)
			expect(attack(ready * 2, 3, 1)).toBe(false)
			expect(attack(ready * 2, 3)).toBe(false)
			expect(attack(ready * 2, 3, 2)).toBe(true)
			expect(currentSwing().move).toBe("Finisher")
			expect(state.strength).toBe(3)
			expect(state.swingEndsAt).toBe(ready * 2 + tuning.durationSeconds)
			expect(attack(ready * 3, 4, 3)).toBe(false)
			expect(attack(ready * 3, 4)).toBe(false)
			expect(attack(ready * 2 + 1, 4)).toBe(true)
			expect(currentSwing().move).toBe("Opener")
		end)

		it("validates the third cut against the second cut's own deadline and loadout", function()
			expect(attack(0, 1)).toBe(true)
			expect(attack(ready, 2, 1)).toBe(true)
			expect(attack(ready * 2, 3, 2, "other")).toBe(false)
			local late = ready + chain.expiresSeconds + grace + 0.01
			expect(attack(late, 3, 2)).toBe(false)
			expect(attack(late, 3)).toBe(true)
			expect(currentSwing().move).toBe("Opener")
		end)

		it("accepts one slam per jump and terminates the chain even when linked", function()
			local jump: SwordSlam.Jump = { used = false }
			expect(attack(0, 1)).toBe(true)
			expect(attack(ready, 2, 1, nil, true, jump)).toBe(true)
			expect(currentSwing().move).toBe("Slam")
			expect(state.strength).toBe(3)
			expect(attack(ready * 2, 3, 2)).toBe(false)
			expect(attack(ready + 1, 3, nil, nil, true, jump)).toBe(false)
			expect(attack(ready + 1, 3, nil, nil, true, { used = false })).toBe(true)
			expect(currentSwing().move).toBe("Slam")
		end)

		it(
			"waits briefly for a jump without granting grounded requests or spending cooldown",
			function()
				expect(attack(0, 1, nil, nil, true)).toBe(false)
				expect(SwingAuthorization.Advance(attacks, slam.replicationGraceSeconds + 0.01)).toBeNil()
				expect(attacks.pending).toBeNil()
				expect(attacks.current).toBeNil()
				expect(state.nextAttackAt).toBe(0)
				local jump: SwordSlam.Jump = { used = false }
				expect(attack(1, 2, nil, nil, true)).toBe(false)
				local at = 1 + slam.replicationGraceSeconds * 0.5
				local pending =
					assert(SwingAuthorization.Advance(attacks, at, jump), "Expected a pending slam")
				expect(pending.request.slam).toBe(true)
				expect(attack(at, pending.request.sequence, nil, nil, true, jump)).toBe(true)
				expect(state.nextAttackAt).toBe(at + tuning.cooldownSeconds)
			end
		)

		it("budgets equal hit freezes during a plunge without extending other deadlines", function()
			local jump: SwordSlam.Jump = { used = false }
			expect(attack(0, 1, nil, nil, true, jump)).toBe(true)
			local swing = currentSwing()
			local deadline = assert(swing.landingDeadline, "Missing landing deadline")
			local expiry, recovery, cooldown =
				swing.expiresAt, state.swingEndsAt, state.nextAttackAt
			expect(config.hitStop.durationSeconds).toBe(0.05)
			for i = 1, 7 do
				SwingAuthorization.ConfirmImpact(swing, 0.15)
				expect(swing.landingDeadline).toBeCloseTo(deadline + 0.05 * math.min(i, 2), 5)
			end
			expect(swing.expiresAt).toBe(expiry)
			expect(state.swingEndsAt).toBe(recovery)
			expect(state.nextAttackAt).toBe(cooldown)
			jump.position = Vector3.zero
			expect(SwingAuthorization.TakeLanding(swing, deadline + 0.09)).toBe(Vector3.zero)
		end)

		it("never revives an expired slam with a late confirmation", function()
			local jump: SwordSlam.Jump = { used = false }
			expect(attack(0, 1, nil, nil, true, jump)).toBe(true)
			local swing = currentSwing()
			local deadline = assert(swing.landingDeadline, "Missing landing deadline")
			SwingAuthorization.ConfirmImpact(swing, deadline + 0.01)
			expect(swing.landingDeadline).toBe(deadline)
		end)

		it("shares one claim per opponent between the descending blade and landing", function()
			local air: SwordSlam.State = {}
			local position = Vector3.new(3, 4, 5)
			SwordSlam.Observe(air, 0, true, false, position)
			expect(attack(0, 1, nil, nil, true, air.jump)).toBe(true)
			local swing = currentSwing()
			expect(claim(swing, 1, equipped, 8, 0.15)).toBe(true)
			expect(SwingAuthorization.TakeLanding(swing, 0.15)).toBeNil()
			SwordSlam.Observe(air, 0.2, false, true, position)
			expect(SwingAuthorization.TakeLanding(swing, 0.2)).toBe(position)
			expect(SwingAuthorization.TakeLanding(swing, 0.21)).toBeNil()
			expect(claim(swing, 1, equipped, 8, 0.2)).toBe(false)
			expect(claim(swing, 1, equipped, 9, 0.2)).toBe(true)
			expect(claim(swing, 1, equipped, 9, 0.25)).toBe(false)
		end)

		it(
			"accepts grounded settling without treating an ascent or freefall as a landing",
			function()
				local bounce = { airborne = false, supported = false }
				local air = { airborne = true, supported = false }
				local states = Enum.HumanoidStateType
				expect(SwordSlam.IsSupported(bounce, states.Running)).toBe(true)
				expect(SwordSlam.IsSupported(bounce, states.Landed)).toBe(true)
				expect(SwordSlam.IsSupported(bounce, states.Jumping)).toBe(false)
				expect(SwordSlam.IsSupported(bounce, states.Freefall)).toBe(false)
				expect(SwordSlam.IsSupported(air, states.Running)).toBe(false)
			end
		)

		it("keeps the first supported landing only briefly for late requests", function()
			local air: SwordSlam.State = {}
			SwordSlam.Observe(air, 0, true, false, Vector3.yAxis)
			SwordSlam.Observe(air, 0.2, false, true, Vector3.zero)
			SwordSlam.Observe(air, 0.21, false, true, Vector3.xAxis)
			local jump = assert(air.jump, "Expected a recorded jump")
			local at = 0.2 + slam.replicationGraceSeconds * 0.5
			expect(attack(at, 1, nil, nil, true, jump)).toBe(true)
			expect(SwingAuthorization.TakeLanding(currentSwing(), at)).toBe(Vector3.zero)
			SwordSlam.Observe(air, 0.21 + slam.replicationGraceSeconds, false, true, Vector3.zero)
			expect(air.jump).toBeNil()
			expect(SwordSlam.CanStart({ used = false, landedAt = 0 }, at)).toBe(false)
		end)

		it(
			"does not pulse on a long fall or borrow a later jump to fulfill a pending link",
			function()
				local jump: SwordSlam.Jump = { used = false }
				expect(attack(0, 1)).toBe(true)
				expect(attack(ready - 0.05, 2, 1, nil, true, jump)).toBe(false)
				expect(SwingAuthorization.Advance(attacks, ready, { used = false })).toBeNil()
				expect(jump.used).toBe(false)
				expect(attack(ready, 2, 1, nil, true, jump)).toBe(true)
				local at = ready + slam.endSeconds + slam.replicationGraceSeconds + 0.01
				jump.landedAt = at
				jump.position = Vector3.zero
				expect(SwingAuthorization.TakeLanding(currentSwing(), at)).toBeNil()
			end
		)

		it(
			"cancels pending and active slams on launch without resetting normal recovery",
			function()
				expect(attack(0, 1)).toBe(true)
				expect(attack(ready, 2, 1, nil, true)).toBe(false)
				SwingAuthorization.InterruptSlam(attacks)
				expect(attacks.pending).toBeNil()
				expect(currentSwing().move).toBe("Opener")
				expect(attack(ready, 2, 1, nil, true, { used = false })).toBe(true)
				SwingAuthorization.InterruptSlam(attacks)
				expect(attacks.current).toBeNil()
				expect(state.nextAttackAt).toBe(ready + 1)
			end
		)

		it("accepts only a fresh link to the same equipped sword", function()
			expect(attack(0, 1, 1)).toBe(false)
			expect(attack(0, 1)).toBe(true)
			local tooEarly = ready - chain.earlyArrivalSeconds - 0.001
			expect(attack(tooEarly, 2, 1)).toBe(false)
			expect(attacks.pending).toBeNil()
			expect(attack(ready, 2)).toBe(false)
			expect(attack(ready, 1, 1)).toBe(false)
			expect(attack(ready, 2, 3)).toBe(false)
			expect(attack(ready, 2, 1, "other")).toBe(false)
			expect(state.strength).toBe(3)
			expect(attack(ready, 2, 1)).toBe(true)
			local second = assert(attacks.current, "Expected an authorized follow-up")
			expect(claim(second, 1, equipped, 12, ready)).toBe(false)
			expect(claim(second, 2, equipped, 12, ready)).toBe(true)
			expect(claim(second, 2, equipped, 12, ready)).toBe(false)
		end)

		it("keeps the expiry of hit reports independent of the link window", function()
			expect(attack(0, 1)).toBe(true)
			local at = chain.expiresSeconds + grace * 0.5
			SwingAuthorization.Advance(attacks, at)
			local opener = assert(attacks.current, "Expected an authorized opener")
			expect(claim(opener, 1, equipped, 12, at)).toBe(false)
			expect(attack(at, 2, 1)).toBe(true)
		end)

		it("rejects late links without turning them into openers", function()
			expect(attack(0, 1)).toBe(true)
			local late = chain.expiresSeconds + grace + 0.01
			expect(attack(late, 2, 1)).toBe(false)
			expect(attacks.lastSequence).toBe(1)
			SwingAuthorization.Advance(attacks, late)
			expect(attacks.current).toBeNil()
			expect(attack(late, 3)).toBe(true)
		end)

		it("holds a follow-up delivered 117 ms early without shortening the interval", function()
			expect(attack(0, 1)).toBe(true)
			expect(attack(ready - 0.117, 2, 1)).toBe(false)
			expect(SwingAuthorization.Advance(attacks, ready - 0.001)).toBeNil()
			expect(attacks.lastSequence).toBe(1)
			local pending =
				assert(SwingAuthorization.Advance(attacks, ready), "Expected a pending cut")
			expect(attack(ready, pending.request.sequence, pending.request.previousSequence)).toBe(
				true
			)
			expect(state.strength).toBe(3)
		end)

		it("keeps the first fast contact per opponent only for its pending cut", function()
			local first, second = Instance.new("Model"), Instance.new("Model")
			first.Parent, second.Parent = character, character
			local function report(
				sequence: number,
				userId: number,
				target: Model
			): Types.CombatHitReport
				return {
					sequence = sequence,
					character = character,
					targetUserId = userId,
					targetCharacter = target,
				}
			end
			expect(attack(0, 1)).toBe(true)
			SwingAuthorization.QueueReport(attacks, equipped, report(2, 1, first))
			expect(attack(ready - 0.117, 2, 1)).toBe(false)
			local waiting = assert(attacks.pending, "Expected the early cut")
			SwingAuthorization.QueueReport(attacks, equipped, report(1, 1, first))
			SwingAuthorization.QueueReport(attacks, equipped, report(3, 1, first))
			SwingAuthorization.QueueReport(
				attacks,
				{ instanceId = "other", item = sword },
				report(2, 1, first)
			)
			local stale = report(2, 1, first)
			stale.character = second
			SwingAuthorization.QueueReport(attacks, equipped, stale)
			expect(#waiting.reports).toBe(0)
			SwingAuthorization.QueueReport(attacks, equipped, report(2, 7, first))
			SwingAuthorization.QueueReport(attacks, equipped, report(2, 7, second))
			SwingAuthorization.QueueReport(attacks, equipped, report(2, 8, second))
			expect(SwingAuthorization.Advance(attacks, ready - 0.01)).toBeNil()
			expect(currentSwing().reported[7]).toBeNil()
			local pending =
				assert(SwingAuthorization.Advance(attacks, ready), "Expected queued reports")
			expect(#pending.reports).toBe(2)
			expect(pending.reports[1].targetCharacter).toBe(first)
			expect(pending.reports[2].targetCharacter).toBe(second)
			expect(attack(ready, 2, 1)).toBe(true)
			for _, hit in pending.reports do
				expect(claim(currentSwing(), hit.sequence, equipped, hit.targetUserId, ready)).toBe(
					true
				)
			end
			expect(claim(currentSwing(), 2, equipped, 7, ready)).toBe(false)
		end)

		it("drops pending contacts with an expired or interrupted jump request", function()
			local target = Instance.new("Model")
			target.Parent = character
			local report =
				{ sequence = 1, character = character, targetUserId = 7, targetCharacter = target }
			expect(attack(0, 1, nil, nil, true)).toBe(false)
			SwingAuthorization.QueueReport(attacks, equipped, report)
			expect(SwingAuthorization.Advance(attacks, slam.replicationGraceSeconds + 0.01)).toBeNil()
			expect(attack(1, 1, nil, nil, true)).toBe(false)
			expect(#assert(attacks.pending, "Expected waiting slam").reports).toBe(0)
			SwingAuthorization.QueueReport(attacks, equipped, report)
			SwingAuthorization.InterruptSlam(attacks)
			expect(attacks.pending).toBeNil()
			expect(attacks.current).toBeNil()
			expect(state.nextAttackAt).toBe(0)
		end)

		it("waits out network jitter once and never borrows future recovery", function()
			expect(attack(0, 1)).toBe(true)
			local early = ready - grace * 0.5
			expect(attack(early, 2, 1)).toBe(false)
			expect(attack(early, 3, 1)).toBe(false)
			expect(SwingAuthorization.Advance(attacks, early)).toBeNil()
			expect(state.strength).toBe(3)
			local pending =
				assert(SwingAuthorization.Advance(attacks, ready), "Expected the early cut")
			expect(pending.request.sequence).toBe(2)
			expect(SwingAuthorization.Advance(attacks, ready)).toBeNil()
			expect(attack(ready, pending.request.sequence, pending.request.previousSequence)).toBe(
				true
			)
			expect(attack(ready + 1 - grace * 0.5, 4)).toBe(false)
			expect(SwingAuthorization.Advance(attacks, ready + 1)).never.toBeNil()
			expect(attack(ready + 1, 4)).toBe(true)
		end)

		it("discards stalled requests and clears links without cancelling action locks", function()
			expect(attack(0, 1)).toBe(true)
			expect(attack(ready - 0.01, 2, 1)).toBe(false)
			expect(SwingAuthorization.Advance(attacks, ready + grace + 0.01)).toBeNil()
			expect(attacks.pending).toBeNil()
			expect(attack(0.99, 3)).toBe(false)
			expect(attacks.pending).never.toBeNil()
			SwingAuthorization.Clear(attacks)
			expect(attacks.pending).toBeNil()
			expect(attacks.current).toBeNil()
			expect(state.nextAttackAt).toBe(1)
			expect(attack(1, 1)).toBe(false)
			expect(attack(1, 4, 1)).toBe(false)
		end)

		it(
			"permits a full chain with a broken shield and keeps guard mutually exclusive",
			function()
				state.strength = 0
				expect(attack(0, 1)).toBe(true)
				expect(attack(ready, 2, 1)).toBe(true)
				expect(state.strength).toBeCloseTo(ready / 3)
				state.strength = 3
				local shield = {
					raiseSeconds = 0.12,
					raiseTimeoutSeconds = 0.8,
					lowerSeconds = 0.15,
					lowerTimeoutSeconds = 0.8,
				}
				expect(CombatState.BeginGuard(state, ready, 1, shield)).toBe(false)
				expect(CombatState.BeginGuard(state, ready + tuning.durationSeconds, 2, shield)).toBe(
					true
				)
				expect(attack(ready + 1.1, 3)).toBe(false)
				expect(state.strength).toBe(3)
			end
		)
	end)

	it("recognizes a rising jump when the server sees height before velocity", function()
		local air: SwordSlam.State = {}
		local falling = Enum.HumanoidStateType.Freefall
		expect(SwordSlam.IsRising(air, 0, falling, 2, 0)).toBe(false)
		expect(SwordSlam.IsRising(air, 0.02, falling, 2.4, 0)).toBe(true)
		expect(SwordSlam.IsRising(air, 0.04, falling, 2.4, 0)).toBe(false)
		expect(SwordSlam.IsRising(air, 0.06, falling, 2.3, 0)).toBe(false)
		expect(SwordSlam.IsRising(air, 0.08, falling, 2.35, 0)).toBe(false)
	end)

	it("never infers takeoff across gaps, ground contact or a launch", function()
		local air: SwordSlam.State = {}
		local falling = Enum.HumanoidStateType.Freefall
		expect(SwordSlam.IsRising(air, 0, falling, 1, slam.minRiseSpeed)).toBe(true)
		expect(SwordSlam.IsRising(air, 1, falling, 12, 0)).toBe(false)
		expect(SwordSlam.IsRising(air, 1.02, Enum.HumanoidStateType.Running, 12, 0)).toBe(false)
		expect(SwordSlam.IsRising(air, 1.04, falling, 13, 0)).toBe(false)
		SwordSlam.Launched(air, 3.5)
		expect(SwordSlam.IsRising(air, 1.06, falling, 14, 0)).toBe(false)
		expect(SwordSlam.IsRising(air, 1.08, falling, 15, 0)).toBe(false)
	end)

	it("does not treat walking off a ledge or a delayed launch as a jump", function()
		local air: SwordSlam.State = {}
		SwordSlam.Observe(air, 0, false, false, Vector3.zero)
		expect(air.jump).toBeNil()
		SwordSlam.Launched(air, 3.5)
		SwordSlam.Observe(air, 0.1, false, true, Vector3.zero)
		SwordSlam.Observe(air, 0.2, true, false, Vector3.yAxis)
		SwordSlam.Observe(air, 0.5, false, true, Vector3.zero)
		expect(air.jump).toBeNil()
		SwordSlam.Observe(air, 0.7, true, false, Vector3.yAxis)
		expect(air.jump).never.toBeNil()
	end)

	it("limits landing contacts by planar radius and relative elevation", function()
		local edge = Vector3.new(slam.radiusStuds, slam.heightToleranceStuds, 0)
		expect(SwordSlam.InRange(Vector3.zero, edge)).toBe(true)
		expect(SwordSlam.InRange(Vector3.zero, edge + Vector3.zAxis)).toBe(false)
		expect(SwordSlam.InRange(Vector3.zero, edge + Vector3.yAxis)).toBe(false)
		expect(SwordSlam.InRange(Vector3.zero, -edge - Vector3.yAxis)).toBe(false)
	end)

	it("admits seven different opponents once each even with interleaved duplicates", function()
		local swing = SwingAuthorization.new(1, equipped, 1)
		for _, id in { -2, -3, 4, 5, 6, 7, 8 } do
			expect(claim(swing, 1, equipped, id, 0.3)).toBe(true)
			expect(claim(swing, 1, equipped, id, 0.3)).toBe(false)
		end
		expect(claim(swing, 1, equipped, -2, 0.99)).toBe(false)
	end)

	it("resets targets on a new swing and rejects old or premature sequences", function()
		local first = SwingAuthorization.new(1, equipped, 1)
		expect(claim(first, 1, equipped, 42, 0.3)).toBe(true)
		local second = SwingAuthorization.new(2, equipped, 2)
		expect(claim(second, 1, equipped, 42, 1.3)).toBe(false)
		expect(claim(second, 3, equipped, 42, 1.3)).toBe(false)
		expect(claim(second, 2, equipped, 42, 1.3)).toBe(true)
	end)

	it("keeps the original weapon and deadline for every target", function()
		local swing = SwingAuthorization.new(1, equipped, 1)
		local otherCopy = { instanceId = "other", item = sword }
		expect(claim(swing, 1, equipped, 41, 0.3)).toBe(true)
		expect(claim(swing, 1, otherCopy, 42, 0.32)).toBe(false)
		expect(claim(swing, 1, equipped, 42, 1)).toBe(true)
		expect(claim(swing, 1, equipped, 43, 1.01)).toBe(false)
	end)
end)
