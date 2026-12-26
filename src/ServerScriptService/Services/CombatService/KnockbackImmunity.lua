--!strict
-- ServerScriptService/Services/CombatService/KnockbackImmunity
-- Only the next linked cut from the same character can interrupt a short reaction.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local chain = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).swordChain
local SwingAuthorization = require(script.Parent.SwingAuthorization)

local KnockbackImmunity = {}

export type Window = {
	expiresAt: number,
	followUp: { attackerCharacter: Model, sequence: number, readyAt: number }?,
}

function KnockbackImmunity.Grant(
	character: Model,
	attackerCharacter: Model,
	attackerUserId: number,
	swing: SwingAuthorization.Swing,
	blocked: boolean,
	now: number,
	duration: number
): Window
	local canFollow = not blocked and (swing.move == "Opener" or swing.move == "Sweep")
	-- The blade samples against replicated times. The server validates the
	-- character and both deadlines independently using its monotonic clock.
	local serverNow = workspace:GetServerTimeNow()
	character:SetAttribute("KnockbackFollowUpUserId", if canFollow then attackerUserId else nil)
	character:SetAttribute("KnockbackFollowUpSequence", if canFollow then swing.sequence else nil)
	character:SetAttribute(
		"KnockbackFollowUpAt",
		if canFollow then serverNow + chain.rehitSeconds else nil
	)
	character:SetAttribute("KnockbackImmuneUntil", serverNow + duration)
	return {
		expiresAt = now + duration,
		followUp = if canFollow
			then {
				attackerCharacter = attackerCharacter,
				sequence = swing.sequence,
				readyAt = now + chain.rehitSeconds,
			}
			else nil,
	}
end

function KnockbackImmunity.CanHit(
	window: Window?,
	now: number,
	attackerCharacter: Model,
	previousSequence: number?
): boolean
	if not window or now >= window.expiresAt then
		return true
	end
	local followUp = window.followUp
	return followUp ~= nil
		and followUp.attackerCharacter == attackerCharacter
		and followUp.sequence == previousSequence
		and now >= followUp.readyAt
end

function KnockbackImmunity.Clear(character: Model)
	character:SetAttribute("KnockbackFollowUpUserId", nil)
	character:SetAttribute("KnockbackFollowUpSequence", nil)
	character:SetAttribute("KnockbackFollowUpAt", nil)
	character:SetAttribute("KnockbackImmuneUntil", nil)
end

return table.freeze(KnockbackImmunity)
