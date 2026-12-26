--!strict
-- ServerStorage/Tests/__tests__/SwingAuthorization.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local EquipmentCatalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local Types = require(ReplicatedStorage.Shared.Types)
local CombatState = require(ServerScriptService.Services.CombatService.CombatState)
local KnockbackImmunity = require(ServerScriptService.Services.CombatService.KnockbackImmunity)
local SwingAuthorization = require(ServerScriptService.Services.CombatService.SwingAuthorization)
local chain = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).swordChain
local immunity =
	require(ReplicatedStorage.Shared.Configurations.Equipment).combat.knockbackImmunitySeconds
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("SwingAuthorization", function()
	local sword = assert(
		EquipmentCatalog.Resolve("wooden_sword"),
		"[SwingAuthorization.spec] Missing wooden sword"
	)
	local equipped = { instanceId = "starter", item = sword }
	local claim = SwingAuthorization.ClaimTarget

	describe("sword chain", function()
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
			copy: string?
		): boolean
			local selection = { instanceId = copy or equipped.instanceId, item = sword }
			local request: Types.CombatAttackRequest = {
				sequence = sequence,
				character = character,
				previousSequence = previous,
			}
			CombatState.Advance(state, time)
			return SwingAuthorization.TryStart(
				attacks,
				state,
				time,
				request,
				selection,
				tuning,
				0.97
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

		describe("same-target follow-ups", function()
			local target: Model
			local canHit = KnockbackImmunity.CanHit
			local function grant(now: number, blocked: boolean): KnockbackImmunity.Window
				return KnockbackImmunity.Grant(
					target,
					character,
					17,
					currentSwing(),
					blocked,
					now,
					immunity
				)
			end
			local function expectNoFollowUp()
				expect(target:GetAttribute("KnockbackFollowUpUserId")).toBeNil()
				expect(target:GetAttribute("KnockbackFollowUpSequence")).toBeNil()
				expect(target:GetAttribute("KnockbackFollowUpAt")).toBeNil()
			end

			JestGlobals.beforeEach(function()
				target = Instance.new("Model")
				target.Parent = character
			end)

			it("admits three distinct contacts and protects the full launch", function()
				local window: KnockbackImmunity.Window? = nil
				local prior: number? = nil
				for index, sequence in { 3, 7, 11 } do
					local now = (index - 1) * ready
					expect(attack(now, sequence, prior)).toBe(true)
					local swing = currentSwing()
					expect(claim(swing, sequence, equipped, 42, now)).toBe(true)
					expect(canHit(window, now, character, swing.previousSequence)).toBe(true)
					window = grant(now, false)
					expect(claim(swing, sequence, equipped, 42, now)).toBe(false)
					expect(canHit(window, now + ready, character, sequence)).toBe(index < 3)
					prior = sequence
				end
				expectNoFollowUp()
				expect(canHit(window, ready * 2 + immunity, character, nil)).toBe(true)
			end)

			it(
				"protects against compressed contacts, new swings and different characters",
				function()
					local other = Instance.new("Model")
					other.Parent = character
					expect(attack(0, 1)).toBe(true)
					local window = grant(0, false)
					expect(target:GetAttribute("KnockbackFollowUpUserId")).toBe(17)
					expect(target:GetAttribute("KnockbackFollowUpSequence")).toBe(1)
					local readyAt = target:GetAttribute("KnockbackFollowUpAt")
					local expiresAt = target:GetAttribute("KnockbackImmuneUntil")
					assert(
						type(readyAt) == "number" and type(expiresAt) == "number",
						"Expected both follow-up and immunity deadlines"
					)
					expect(expiresAt - readyAt).toBeCloseTo(immunity - chain.rehitSeconds, 5)
					expect(canHit(window, chain.rehitSeconds - 0.001, character, 1)).toBe(false)
					expect(canHit(window, chain.rehitSeconds, character, 1)).toBe(true)
					expect(canHit(window, ready, character, nil)).toBe(false)
					expect(canHit(window, ready, character, 2)).toBe(false)
					expect(canHit(window, immunity - 0.001, other, 1)).toBe(false)
					expect(canHit(window, immunity, other, nil)).toBe(true)
					KnockbackImmunity.Clear(target)
					expectNoFollowUp()
					expect(target:GetAttribute("KnockbackImmuneUntil")).toBeNil()
				end
			)

			it("checks a queued cut again on activation and closes the link on block", function()
				expect(attack(0, 1)).toBe(true)
				local first = grant(0, false)
				local early = ready - 0.05
				expect(attack(early, 2, 1)).toBe(false)
				local queued = assert(attacks.pending, "Expected a queued follow-up").request
				expect(canHit(first, early, character, queued.previousSequence)).toBe(true)
				SwingAuthorization.Advance(attacks, ready)
				expect(attack(ready, queued.sequence, queued.previousSequence)).toBe(true)
				expect(canHit(first, ready, character, currentSwing().previousSequence)).toBe(true)
				local blocked = grant(ready, true)
				expectNoFollowUp()
				expect(canHit(blocked, ready * 2, character, 1)).toBe(false)
				expect(canHit(blocked, ready * 2, character, 2)).toBe(false)
				expect(canHit(blocked, ready + immunity, character, nil)).toBe(true)
			end)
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
			local original = report(2, 7, first)
			local limb = Instance.new("Part")
			limb.Parent = first
			original.contact = { part = limb, offset = Vector3.yAxis }
			SwingAuthorization.QueueReport(attacks, equipped, original)
			SwingAuthorization.QueueReport(attacks, equipped, report(2, 7, second))
			SwingAuthorization.QueueReport(attacks, equipped, report(2, 8, second))
			expect(SwingAuthorization.Advance(attacks, ready - 0.01)).toBeNil()
			expect(currentSwing().reported[7]).toBeNil()
			local pending =
				assert(SwingAuthorization.Advance(attacks, ready), "Expected queued reports")
			expect(#pending.reports).toBe(2)
			expect(pending.reports[1].targetCharacter).toBe(first)
			expect(assert(pending.reports[1].contact).part).toBe(limb)
			expect(pending.reports[2].contact).toBeNil()
			expect(pending.reports[2].targetCharacter).toBe(second)
			expect(attack(ready, 2, 1)).toBe(true)
			for _, hit in pending.reports do
				expect(claim(currentSwing(), hit.sequence, equipped, hit.targetUserId, ready)).toBe(
					true
				)
			end
			expect(claim(currentSwing(), 2, equipped, 7, ready)).toBe(false)
		end)

		it("keeps a delayed follow-up's contacts out of a later cut", function()
			local target = Instance.new("Model")
			target.Parent = character
			local report: Types.CombatHitReport =
				{ sequence = 2, character = character, targetUserId = 7, targetCharacter = target }
			expect(attack(0, 1)).toBe(true)
			expect(attack(ready - 0.05, 2, 1)).toBe(false)
			SwingAuthorization.QueueReport(attacks, equipped, report)
			expect(#assert(attacks.pending, "Expected a pending cut").reports).toBe(1)
			local retry = ready + grace + 0.01
			expect(SwingAuthorization.Advance(attacks, retry)).toBeNil()
			expect(attacks.pending).toBeNil()
			expect(currentSwing().reported[7]).toBeNil()
			expect(attack(retry, 3, 1)).toBe(true)
			expect(currentSwing().move).toBe("Sweep")
			expect(claim(currentSwing(), 2, equipped, 7, retry)).toBe(false)
			expect(claim(currentSwing(), 3, equipped, 7, retry)).toBe(true)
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
