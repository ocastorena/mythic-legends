--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/GuardBuffer
-- A held press can wait for recovery. It never authorizes protection.

local guard =
	require(game:GetService("ReplicatedStorage").Shared.Configurations.CombatRuntime).guard
local EquipmentSelection = require(script.Parent.EquipmentSelection)

local GuardBuffer = {}

-- The server's raise deadline starts on receipt. Allow one bounded round trip
-- for its reply before abandoning a locally completed raise.
function GuardBuffer.ConfirmationTimeout(raiseTimeout: number, ping: number): number
	return raiseTimeout + math.clamp(ping, 0, raiseTimeout)
end

export type Pending = {
	selection: EquipmentSelection.Selection,
	expiresAt: number?,
}

function GuardBuffer.InWindow(now: number, attackLockedUntil: number, reacting: boolean?): boolean
	return reacting == true or now >= attackLockedUntil - guard.bufferSeconds
end

function GuardBuffer.Queue(selection: EquipmentSelection.Selection, now: number): Pending
	return { selection = selection, expiresAt = now + guard.bufferTimeoutSeconds }
end

function GuardBuffer.CanWait(
	pending: Pending,
	now: number,
	current: EquipmentSelection.Selection?,
	reacting: boolean?
): boolean
	if not current or not EquipmentSelection.Same(pending.selection, current) then
		return false
	end
	-- Flight has its own safety timeout. Start the ordinary lock/replication
	-- deadline only when control returns, even after a second launch.
	if reacting then
		pending.expiresAt = nil
		return true
	end
	local deadline = pending.expiresAt or now + guard.bufferTimeoutSeconds
	pending.expiresAt = deadline
	return now < deadline
end

-- Use the matching accepted swing's server deadline when available. The replicated
-- lock bit can stay true until the next periodic combat update.
function GuardBuffer.Recovered(
	localRemaining: number,
	playing: boolean,
	replicatedLock: boolean,
	serverRemaining: number?
): boolean
	if playing or localRemaining > 0 then
		return false
	end
	return if serverRemaining ~= nil then serverRemaining <= 0 else not replicatedLock
end

return table.freeze(GuardBuffer)
