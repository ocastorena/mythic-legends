--!strict
-- ServerScriptService/Services/CombatService/SwingAuthorization
-- An accepted swing admits one report per opponent, independently of the hit outcome.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage.Shared.Types)
local config = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local chain = config.swordChain
local slam = config.swordSlam
local CombatState = require(script.Parent.CombatState)
local LoadoutUtil = require(script.Parent.LoadoutUtil)
local SwordSlam = require(script.Parent.SwordSlam)

local SwingAuthorization = {}

export type Swing = {
	sequence: number,
	move: Types.SwordMove,
	selection: LoadoutUtil.Selection,
	expiresAt: number,
	reported: { [number]: boolean },
	openedAt: number?,
	jump: SwordSlam.Jump?,
	landingDeadline: number?,
	airPauses: number?,
}

export type Pending = {
	readyAt: number,
	selection: LoadoutUtil.Selection,
	request: Types.CombatAttackRequest,
	reports: { Types.CombatHitReport },
	jump: SwordSlam.Jump?,
	waitForJumpUntil: number?,
}

export type Attacks = { lastSequence: number, current: Swing?, pending: Pending? }

function SwingAuthorization.new(
	sequence: number,
	selection: LoadoutUtil.Selection,
	expiresAt: number
): Swing
	return {
		sequence = sequence,
		move = "Opener",
		selection = selection,
		expiresAt = expiresAt,
		reported = {},
	}
end

function SwingAuthorization.Clear(attacks: Attacks)
	attacks.current = nil
	attacks.pending = nil
end

-- A fast blade can reach a player before a queued start is due. Keep only
-- the first contact per opponent, in order, for the lifetime of that request.
function SwingAuthorization.QueueReport(
	attacks: Attacks,
	selection: LoadoutUtil.Selection,
	report: Types.CombatHitReport
)
	local pending = attacks.pending
	if
		not pending
		or report.sequence ~= pending.request.sequence
		or report.character ~= pending.request.character
		or not LoadoutUtil.Same(selection, pending.selection)
	then
		return
	end
	for _, previous in pending.reports do
		if previous.targetUserId == report.targetUserId then
			return
		end
	end
	table.insert(pending.reports, report)
end

function SwingAuthorization.InterruptSlam(attacks: Attacks)
	if attacks.current and attacks.current.move == "Slam" then
		attacks.current = nil
	end
	if attacks.pending and attacks.pending.request.slam then
		attacks.pending = nil
	end
end

function SwingAuthorization.ConfirmImpact(swing: Swing, now: number)
	-- The owner can stop in mid-descent. Account only for real blade hits
	-- before landing, without extending recovery, immunity or blade reports.
	local deadline = swing.landingDeadline
	local pauses = swing.airPauses or 0
	if
		swing.jump
		and not swing.jump.landedAt
		and deadline
		and now <= deadline
		and pauses < config.hitStop.maxPauses
	then
		swing.airPauses = pauses + 1
		swing.landingDeadline = deadline + config.hitStop.durationSeconds
	end
end

function SwingAuthorization.TakeLanding(swing: Swing, now: number): Vector3?
	local jump = swing.jump
	if not jump or not jump.position then
		return nil
	end
	swing.jump = nil
	return if swing.landingDeadline
			and now <= swing.landingDeadline
			and now <= swing.expiresAt
		then jump.position
		else nil
end

local function followUpStart(swing: Swing, now: number): number?
	local openedAt = swing.openedAt
	if not openedAt or now > openedAt + chain.expiresSeconds + chain.arrivalGraceSeconds then
		return nil
	end
	return openedAt + chain.followUpSeconds
end

-- Reliable requests can arrive closer together than the player's two presses.
-- Retain one early arrival, then repeat all live checks at the real deadline.
function SwingAuthorization.Advance(attacks: Attacks, now: number, jump: SwordSlam.Jump?): Pending?
	local swing = attacks.current
	if swing and now > swing.expiresAt and not followUpStart(swing, now) then
		attacks.current = nil
	end
	local pending = attacks.pending
	if not pending then
		return nil
	end
	local waitUntil = pending.waitForJumpUntil
	if waitUntil and not pending.jump then
		if now > waitUntil then
			attacks.pending = nil
			return nil
		end
		if not jump then
			return nil
		end
		pending.jump = jump
	end
	if now < pending.readyAt then
		return nil
	end
	attacks.pending = nil
	if pending.jump and pending.jump ~= jump then
		return nil
	end
	local deadline = math.max(pending.readyAt + chain.arrivalGraceSeconds, waitUntil or 0)
	return if now <= deadline then pending else nil
end

function SwingAuthorization.TryStart(
	attacks: Attacks,
	state: CombatState.State,
	now: number,
	request: Types.CombatAttackRequest,
	selection: LoadoutUtil.Selection,
	tuning: CombatState.AttackTuning,
	reportLifetime: number,
	jump: SwordSlam.Jump?
): boolean
	if request.sequence <= attacks.lastSequence or attacks.pending or state.phase ~= "Lowered" then
		return false
	end
	local move: Types.SwordMove = "Opener"
	local followUpAt: number? = nil
	if request.previousSequence ~= nil then
		-- Link to the last accepted cut independently of whether it contacted anyone.
		-- Its hit-report deadline is separate from the follow-up window.
		local previous = attacks.current
		if
			not previous
			or request.previousSequence ~= previous.sequence
			or not LoadoutUtil.Same(previous.selection, selection)
		then
			return false
		end
		followUpAt = followUpStart(previous, now)
		if not followUpAt then
			return false
		end
		move = if previous.move == "Opener" then "Sweep" else "Finisher"
	end
	local readyAt = followUpAt or math.max(state.swingEndsAt, state.nextAttackAt)
	if now < readyAt - chain.earlyArrivalSeconds then
		return false
	end
	if request.slam and jump and not SwordSlam.CanStart(jump, now) then
		return false
	end
	if now < readyAt or (request.slam and not jump) then
		-- A jump can replicate a few frames after its attack request. Never
		-- spend the cooldown or authorize blade contacts without the jump.
		attacks.pending = {
			readyAt = readyAt,
			request = request,
			reports = {},
			selection = selection,
			jump = if request.slam then jump else nil,
			waitForJumpUntil = if request.slam and not jump
				then now + slam.replicationGraceSeconds
				else nil,
		}
		return false
	end
	if not CombatState.TryAttack(state, now, tuning, followUpAt) then
		return false
	end
	local swing = SwingAuthorization.new(request.sequence, selection, now + reportLifetime)
	if request.slam and jump then
		jump.used = true
		swing.move = "Slam"
		swing.jump = jump
		swing.landingDeadline = now + slam.endSeconds + slam.replicationGraceSeconds
	else
		swing.move = move
	end
	if swing.move == "Opener" or swing.move == "Sweep" then
		swing.openedAt = now
	end
	attacks.lastSequence = request.sequence
	attacks.current = swing
	return true
end

function SwingAuthorization.ClaimTarget(
	swing: Swing,
	sequence: number,
	selection: LoadoutUtil.Selection,
	targetUserId: number,
	now: number
): boolean
	if
		sequence ~= swing.sequence
		or now > swing.expiresAt
		or swing.reported[targetUserId]
		or not LoadoutUtil.Same(swing.selection, selection)
	then
		return false
	end
	-- A respawn or the end of immunity cannot grant a second attempt on this swing.
	swing.reported[targetUserId] = true
	return true
end

return table.freeze(SwingAuthorization)
