--!strict
-- ServerScriptService/Services/CombatService/CombatState
-- Pure, mutable combat accounting. Callers own character eligibility and hit authorization.

local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local ShieldPressure = require(game:GetService("ReplicatedStorage").Shared.ShieldPressure)

export type Phase = "Lowered" | "Raising" | "Guarding" | "Lowering"
export type Marker = "Raised" | "Lowered"
export type Tuning = { capacity: number?, rechargeSeconds: number }
export type AttackTuning = { cooldownSeconds: number, durationSeconds: number }
export type ShieldTuning = {
	raiseSeconds: number,
	raiseTimeoutSeconds: number,
	lowerSeconds: number,
	lowerTimeoutSeconds: number,
}
export type NegativeEffect = {
	effectId: string,
	kind: "Burn" | "Slow" | "Root" | "Weaken",
	phase: "Pending" | "Active",
	token: number,
	startedAt: number,
	expiresAt: number,
	shieldDrainPerSecond: number?,
	walkSpeedMultiplier: number?,
	horizontalMultiplier: number?,
	rootSeconds: number?,
	recoverySeconds: number?,
	hasObservedAirborne: boolean?,
	airborneObservedAt: number?,
}
export type Movement = {
	walkSpeedMultiplier: number,
	blockJump: boolean,
	blockRotation: boolean,
}
export type State = {
	strength: number,
	capacity: number,
	rechargeSeconds: number,
	phase: Phase,
	protecting: boolean,
	swingEndsAt: number,
	nextAttackAt: number,
	guardSequence: number,
	lastGuardSequence: number,
	lastUpdatedAt: number,
	phaseStartedAt: number,
	shield: ShieldTuning?,
	queuedMarker: boolean,
	negativeEffect: NegativeEffect?,
	earthProtectedUntil: number,
	effectSequence: number,
}

local CombatState = {}
local ROUNDING_EPSILON = 2 ^ -52

-- Fractional charges can move a mathematical tie by a few floating-point steps.
local function sameInstant(a: number, b: number): boolean
	return math.abs(a - b) <= 64 * ROUNDING_EPSILON * math.max(1, math.abs(a), math.abs(b))
end

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function validShield(tuning: ShieldTuning): boolean
	return isFinite(tuning.raiseSeconds)
		and isFinite(tuning.raiseTimeoutSeconds)
		and tuning.raiseSeconds >= 0
		and tuning.raiseTimeoutSeconds >= tuning.raiseSeconds
		and isFinite(tuning.lowerSeconds)
		and isFinite(tuning.lowerTimeoutSeconds)
		and tuning.lowerSeconds >= 0
		and tuning.lowerTimeoutSeconds >= tuning.lowerSeconds
end

local function startLowering(state: State, at: number, forced: boolean)
	if forced then
		state.protecting = false
	end
	if state.phase == "Lowered" or state.phase == "Lowering" then
		return
	end
	state.phase = "Lowering"
	state.phaseStartedAt = at
	state.queuedMarker = false
end

local function finishLowering(state: State, at: number)
	state.phase = "Lowered"
	state.phaseStartedAt = at
	state.protecting = false
	state.queuedMarker = false
	state.shield = nil
end

function CombatState.New(now: number, tuning: Tuning): State
	assert(isFinite(now), "[CombatState] Invalid initial timestamp")
	local capacity = tuning.capacity or 0
	assert(
		isFinite(capacity)
			and capacity >= 0
			and capacity % 1 == 0
			and isFinite(tuning.rechargeSeconds)
			and tuning.rechargeSeconds > 0,
		"[CombatState] Invalid shield tuning"
	)
	return {
		strength = capacity,
		capacity = capacity,
		rechargeSeconds = tuning.rechargeSeconds,
		phase = "Lowered",
		protecting = false,
		swingEndsAt = now,
		nextAttackAt = now,
		guardSequence = 0,
		lastGuardSequence = 0,
		lastUpdatedAt = now,
		phaseStartedAt = now,
		shield = nil,
		queuedMarker = false,
		negativeEffect = nil,
		earthProtectedUntil = 0,
		effectSequence = 0,
	}
end

function CombatState.Advance(state: State, now: number)
	if not isFinite(now) then
		return
	end
	local target = math.max(now, state.lastUpdatedAt)
	-- Strength is measured in blocks. Split at effect/guard deadlines and the first
	-- burn-driven minimum crossing, so lazy updates cannot credit guard time as recovery or
	-- subtract a burn only after regeneration has already been capped at capacity.
	while true do
		local at = state.lastUpdatedAt
		local effect = state.negativeEffect
		if effect and effect.expiresAt <= at then
			if effect.kind == "Root" and effect.phase == "Active" then
				state.earthProtectedUntil = effect.expiresAt + (effect.recoverySeconds or 0)
			end
			state.negativeEffect = nil
			effect = nil
		end

		local shield = state.shield
		local transitionAt: number? = nil
		if shield and (state.phase == "Raising" or state.phase == "Lowering") then
			local isRaising = state.phase == "Raising"
			local minimum = if isRaising then shield.raiseSeconds else shield.lowerSeconds
			local timeout = if isRaising
				then shield.raiseTimeoutSeconds
				else shield.lowerTimeoutSeconds
			transitionAt = math.max(
				at,
				state.phaseStartedAt + (if state.queuedMarker then minimum else timeout)
			)
			if transitionAt <= at or sameInstant(transitionAt, at) then
				if isRaising then
					if state.queuedMarker and state.strength >= 1 then
						state.phase = "Guarding"
						state.phaseStartedAt = at
						state.protecting = true
						state.queuedMarker = false
					else
						startLowering(state, at, true)
					end
				else
					finishLowering(state, at)
				end
				continue
			end
		end
		if at >= target then
			break
		end

		local nextAt = target
		if transitionAt then
			nextAt = math.min(nextAt, transitionAt)
		end
		if effect then
			nextAt = math.min(nextAt, effect.expiresAt)
		end
		local burnRate = if effect and effect.kind == "Burn"
			then effect.shieldDrainPerSecond or 0
			else 0
		local reachesMinimum = false
		if
			burnRate > 0
			and shield
			and state.phase ~= "Lowered"
			and (state.phase ~= "Lowering" or state.protecting)
		then
			local crossingAt = at + math.max(0, state.strength - 1) / burnRate
			-- Repeated integrations can place the same mathematical boundary a few machine
			-- steps apart. Normalize that arithmetic tie, not a gameplay grace interval.
			if crossingAt > at and sameInstant(crossingAt, nextAt) then
				crossingAt = nextAt
			end
			if crossingAt <= at then
				-- At the exact minimum, retain guard if no further burning time is requested.
				-- Otherwise the next positive interval crosses below it immediately. Releasing
				-- an already-lowering guard removes protection without restarting that deadline.
				startLowering(state, at, true)
				continue
			elseif crossingAt <= nextAt then
				nextAt = crossingAt
				reachesMinimum = true
			end
		end
		local recovery = if state.phase == "Lowered" then 1 / state.rechargeSeconds else 0
		state.strength =
			math.clamp(state.strength + (nextAt - at) * (recovery - burnRate), 0, state.capacity)
		-- Split Heartbeats can leave an exact recharge a few ulps short.
		local nearest = math.round(state.strength)
		if math.abs(state.strength - nearest) < 1e-10 then
			state.strength = nearest
		end
		if reachesMinimum and shield then
			-- Avoid a rounding-only sub-threshold value when Fire ends exactly at the minimum.
			state.strength = 1
		end
		state.lastUpdatedAt = nextAt
	end
end

-- Unequipping leaves the meter intact. A different capacity carries the same
-- fraction of strength, including a partially recharged or broken shield.
function CombatState.SetCapacity(state: State, now: number, capacity: number)
	assert(
		isFinite(capacity) and capacity > 0 and capacity % 1 == 0,
		"[CombatState] Invalid shield capacity"
	)
	CombatState.Advance(state, now)
	if state.capacity == capacity then
		return
	end
	state.strength = if state.capacity > 0
		then state.strength * capacity / state.capacity
		else capacity
	state.capacity = capacity
end

local function positive(value: unknown): boolean
	return isFinite(value) and (value :: number) > 0
end

local function multiplier(value: unknown): boolean
	return positive(value) and (value :: number) <= 1
end

local function deadline(at: number, duration: number): number?
	local result = at + duration
	return if isFinite(result) and result > at then result else nil
end

function CombatState.ApplyNegative(
	state: State,
	now: number,
	effectId: string,
	tuning: Types.ElementalSwordEffect
): boolean
	CombatState.Advance(state, now)
	if
		not isFinite(now)
		or state.negativeEffect ~= nil
		or type(effectId) ~= "string"
		or #effectId == 0
		or #effectId > 128
		or type(tuning) ~= "table"
		or getmetatable(tuning) ~= nil
		or not isFinite(state.effectSequence)
		or state.effectSequence < 0
		or state.effectSequence % 1 ~= 0
		or state.effectSequence >= 2 ^ 53 - 1
	then
		return false
	end
	local at = state.lastUpdatedAt
	local effect: NegativeEffect
	if tuning.kind == "Burn" then
		if not positive(tuning.shieldDrainPerSecond) or not positive(tuning.durationSeconds) then
			return false
		end
		local expiresAt = deadline(at, tuning.durationSeconds)
		if not expiresAt then
			return false
		end
		effect = {
			effectId = effectId,
			kind = "Burn",
			phase = "Active",
			token = state.effectSequence + 1,
			startedAt = at,
			expiresAt = expiresAt,
			shieldDrainPerSecond = tuning.shieldDrainPerSecond,
		}
	elseif tuning.kind == "Slow" then
		if not multiplier(tuning.walkSpeedMultiplier) or not positive(tuning.durationSeconds) then
			return false
		end
		local expiresAt = deadline(at, tuning.durationSeconds)
		if not expiresAt then
			return false
		end
		effect = {
			effectId = effectId,
			kind = "Slow",
			phase = "Active",
			token = state.effectSequence + 1,
			startedAt = at,
			expiresAt = expiresAt,
			walkSpeedMultiplier = tuning.walkSpeedMultiplier,
		}
	elseif tuning.kind == "Weaken" then
		if not multiplier(tuning.horizontalMultiplier) or not positive(tuning.durationSeconds) then
			return false
		end
		local expiresAt = deadline(at, tuning.durationSeconds)
		if not expiresAt then
			return false
		end
		effect = {
			effectId = effectId,
			kind = "Weaken",
			phase = "Active",
			token = state.effectSequence + 1,
			startedAt = at,
			expiresAt = expiresAt,
			horizontalMultiplier = tuning.horizontalMultiplier,
		}
	elseif tuning.kind == "Root" then
		if
			at < state.earthProtectedUntil
			or not positive(tuning.rootSeconds)
			or not positive(tuning.landingTimeoutSeconds)
			or not isFinite(tuning.recoverySeconds)
			or tuning.recoverySeconds < 0
		then
			return false
		end
		local expiresAt = deadline(at, tuning.landingTimeoutSeconds)
		local latestRootEnd = if expiresAt then deadline(expiresAt, tuning.rootSeconds) else nil
		if
			not expiresAt
			or not latestRootEnd
			or not isFinite(latestRootEnd + tuning.recoverySeconds)
		then
			return false
		end
		effect = {
			effectId = effectId,
			kind = "Root",
			phase = "Pending",
			token = state.effectSequence + 1,
			startedAt = at,
			expiresAt = expiresAt,
			rootSeconds = tuning.rootSeconds,
			recoverySeconds = tuning.recoverySeconds,
			hasObservedAirborne = false,
		}
	else
		return false
	end
	state.effectSequence = effect.token
	state.negativeEffect = table.freeze(effect)
	return true
end

function CombatState.ObserveEarth(
	state: State,
	now: number,
	token: number,
	airborne: boolean,
	supported: boolean
): boolean
	if not isFinite(now) or now < state.lastUpdatedAt then
		return false
	end
	CombatState.Advance(state, now)
	local effect = state.negativeEffect
	if
		not effect
		or effect.kind ~= "Root"
		or effect.phase ~= "Pending"
		or token ~= effect.token
		or now <= effect.startedAt
		or type(airborne) ~= "boolean"
		or type(supported) ~= "boolean"
	then
		return false
	end
	if airborne then
		if not effect.hasObservedAirborne then
			local observed: NegativeEffect = table.clone(effect)
			observed.hasObservedAirborne = true
			observed.airborneObservedAt = now
			-- Install before freezing to retain the writable field type; neither operation yields.
			state.negativeEffect = observed
			table.freeze(observed)
		end
		return false
	end
	local observedAt = effect.airborneObservedAt
	if not supported or not observedAt or now <= observedAt then
		return false
	end
	local expiresAt = deadline(now, effect.rootSeconds or 0)
	if not expiresAt then
		return false
	end
	local rooted: NegativeEffect = table.clone(effect)
	rooted.phase = "Active"
	rooted.expiresAt = expiresAt
	state.negativeEffect = rooted
	table.freeze(rooted)
	return true
end

function CombatState.RestoreShield(state: State, now: number, amount: number)
	CombatState.Advance(state, now)
	if not isFinite(now) or not isFinite(amount) or amount < 0 then
		return
	end
	state.strength += math.min(amount, state.capacity - state.strength)
end

function CombatState.GetHorizontalMultiplier(state: State, now: number): number
	CombatState.Advance(state, now)
	local effect = state.negativeEffect
	return if effect and effect.kind == "Weaken" then effect.horizontalMultiplier or 1 else 1
end

function CombatState.GetMovement(state: State, now: number): Movement
	CombatState.Advance(state, now)
	local guard = state.phase ~= "Lowered"
	local effect = state.negativeEffect
	local root = effect ~= nil and effect.kind == "Root" and effect.phase == "Active"
	local slow = if effect and effect.kind == "Slow" then effect.walkSpeedMultiplier or 1 else 1
	return {
		walkSpeedMultiplier = if guard or root then 0 else slow,
		blockJump = guard or root,
		blockRotation = guard,
	}
end

function CombatState.ClearEffects(state: State, now: number)
	CombatState.Advance(state, now)
	if not isFinite(now) then
		return
	end
	state.negativeEffect = nil
	state.earthProtectedUntil = 0
	-- Do not recycle tokens: a delayed observation cannot arm a later effect after cleanup.
end

function CombatState.GetEffect(state: State, now: number): NegativeEffect?
	CombatState.Advance(state, now)
	local effect = state.negativeEffect
	return if effect then table.clone(effect) else nil
end

function CombatState.TryAttack(
	state: State,
	now: number,
	tuning: AttackTuning,
	followUpAt: number?
): boolean
	CombatState.Advance(state, now)
	local at = state.lastUpdatedAt
	-- Only a validated chain link can cancel the previous cut's recovery. Guard
	-- and ordinary attacks still use their original deadlines.
	local readyAt = followUpAt or math.max(state.swingEndsAt, state.nextAttackAt)
	if
		not isFinite(now)
		or not isFinite(tuning.cooldownSeconds)
		or tuning.cooldownSeconds < 0
		or not isFinite(tuning.durationSeconds)
		or tuning.durationSeconds < 0
		or state.phase ~= "Lowered"
		or not isFinite(readyAt)
		or at < readyAt
	then
		return false
	end
	state.nextAttackAt = at + tuning.cooldownSeconds
	state.swingEndsAt = at + tuning.durationSeconds
	return true
end

function CombatState.BeginGuard(
	state: State,
	now: number,
	sequence: number,
	tuning: ShieldTuning
): boolean
	CombatState.Advance(state, now)
	if not isFinite(sequence) or sequence % 1 ~= 0 or sequence <= state.lastGuardSequence then
		return false
	end
	-- A rejected held input cannot become a fresh guard when a charge or action lock recovers.
	state.lastGuardSequence = sequence
	local at = state.lastUpdatedAt
	if
		not isFinite(now)
		or not validShield(tuning)
		or state.phase ~= "Lowered"
		or at < state.swingEndsAt
		or state.strength < 1
	then
		return false
	end
	state.shield = {
		raiseSeconds = tuning.raiseSeconds,
		raiseTimeoutSeconds = tuning.raiseTimeoutSeconds,
		lowerSeconds = tuning.lowerSeconds,
		lowerTimeoutSeconds = tuning.lowerTimeoutSeconds,
	}
	state.guardSequence = sequence
	state.phase = "Raising"
	state.phaseStartedAt = at
	state.protecting = false
	state.queuedMarker = false
	CombatState.Advance(state, at)
	return true
end

function CombatState.Marker(state: State, now: number, sequence: number, marker: Marker): boolean
	CombatState.Advance(state, now)
	if
		not isFinite(now)
		or sequence ~= state.guardSequence
		or (marker ~= "Raised" and marker ~= "Lowered")
	then
		return false
	end
	if
		(marker == "Raised" and state.phase ~= "Raising")
		or (marker == "Lowered" and state.phase ~= "Lowering")
	then
		return false
	end
	state.queuedMarker = true
	CombatState.Advance(state, state.lastUpdatedAt)
	return true
end

function CombatState.ReleaseGuard(state: State, now: number, sequence: number?, forced: boolean)
	CombatState.Advance(state, now)
	if
		not isFinite(now)
		or (sequence ~= nil and sequence ~= state.guardSequence)
		or (not forced and sequence == nil)
	then
		return
	end
	startLowering(state, state.lastUpdatedAt, forced)
	CombatState.Advance(state, state.lastUpdatedAt)
end

function CombatState.Block(state: State, now: number): (boolean, number)
	CombatState.Advance(state, now)
	local shield = state.shield
	if not isFinite(now) or not shield or not state.protecting then
		return false, 0
	end
	if state.strength < 1 then
		startLowering(state, state.lastUpdatedAt, true)
		CombatState.Advance(state, state.lastUpdatedAt)
		return false, 0
	end
	-- Use pre-impact strength so the last block gets the strongest slide.
	local pressure = ShieldPressure.Level(state.strength, state.capacity)
	state.strength -= 1
	if state.strength < 1 then
		startLowering(state, state.lastUpdatedAt, true)
		CombatState.Advance(state, state.lastUpdatedAt)
	end
	return true, pressure
end

return table.freeze(CombatState)
