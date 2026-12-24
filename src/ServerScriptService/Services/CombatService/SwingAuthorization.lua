--!strict
-- ServerScriptService/Services/CombatService/SwingAuthorization
-- An accepted swing admits one report per opponent, independently of the hit outcome.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage.Shared.Types)
local chain = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).swordChain
local CombatState = require(script.Parent.CombatState)
local LoadoutUtil = require(script.Parent.LoadoutUtil)

local SwingAuthorization = {}

export type Swing = {
	sequence: number,
	selection: LoadoutUtil.Selection,
	expiresAt: number,
	reported: { [number]: boolean },
	openedAt: number?,
}

export type Pending = {
	readyAt: number,
	selection: LoadoutUtil.Selection,
	request: Types.CombatAttackRequest,
}

export type Attacks = { lastSequence: number, current: Swing?, pending: Pending? }

function SwingAuthorization.new(
	sequence: number,
	selection: LoadoutUtil.Selection,
	expiresAt: number
): Swing
	return { sequence = sequence, selection = selection, expiresAt = expiresAt, reported = {} }
end

function SwingAuthorization.Clear(attacks: Attacks)
	attacks.current = nil
	attacks.pending = nil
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
function SwingAuthorization.Advance(attacks: Attacks, now: number): Pending?
	local swing = attacks.current
	if swing and now > swing.expiresAt and not followUpStart(swing, now) then
		attacks.current = nil
	end
	local pending = attacks.pending
	if not pending or now < pending.readyAt then
		return nil
	end
	attacks.pending = nil
	return if now <= pending.readyAt + chain.arrivalGraceSeconds then pending else nil
end

function SwingAuthorization.TryStart(
	attacks: Attacks,
	state: CombatState.State,
	now: number,
	request: Types.CombatAttackRequest,
	selection: LoadoutUtil.Selection,
	tuning: CombatState.AttackTuning,
	reportLifetime: number
): boolean
	if request.sequence <= attacks.lastSequence or attacks.pending or state.phase ~= "Lowered" then
		return false
	end
	local followUpAt: number? = nil
	if request.previousSequence ~= nil then
		-- Link to the accepted opener independently of whether it contacted anyone.
		-- Its hit-report deadline is separate from the follow-up window.
		local opener = attacks.current
		if
			not opener
			or request.previousSequence ~= opener.sequence
			or not LoadoutUtil.Same(opener.selection, selection)
		then
			return false
		end
		followUpAt = followUpStart(opener, now)
		if not followUpAt then
			return false
		end
	end
	local readyAt = followUpAt or math.max(state.swingEndsAt, state.nextAttackAt)
	if now < readyAt then
		if now >= readyAt - chain.earlyArrivalSeconds then
			attacks.pending = { readyAt = readyAt, request = request, selection = selection }
		end
		return false
	end
	if not CombatState.TryAttack(state, now, tuning, followUpAt) then
		return false
	end
	local swing = SwingAuthorization.new(request.sequence, selection, now + reportLifetime)
	if not followUpAt then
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
