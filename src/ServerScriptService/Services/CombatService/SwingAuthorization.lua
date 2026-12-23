--!strict
-- ServerScriptService/Services/CombatService/SwingAuthorization
-- A paid swing admits one report per opponent, independently of the hit outcome.

local LoadoutUtil = require(script.Parent.LoadoutUtil)

local SwingAuthorization = {}

export type Swing = {
	sequence: number,
	selection: LoadoutUtil.Selection,
	expiresAt: number,
	reported: { [number]: boolean },
}

function SwingAuthorization.new(
	sequence: number,
	selection: LoadoutUtil.Selection,
	expiresAt: number
): Swing
	return { sequence = sequence, selection = selection, expiresAt = expiresAt, reported = {} }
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
