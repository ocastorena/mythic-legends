--!strict
-- ReplicatedStorage/Shared/Configurations/CombatRuntime
-- Server observation and combat presentation. Effect strengths live in ElementalSwordEffects.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

return FreezeUtil.DeepFreeze({
	stateStepSeconds = 0.1,
	-- Do not sweep an avatar across a teleport or large replication correction.
	maxContactStepStuds = 4,
	-- Keep nearby fights readable without masking the local player's swing.
	observerImpact = { volumeScale = 0.35, burstScale = 0.6 },
	-- The pose follows replicated flight. These times never delay the actual hit.
	launchAnimation = {
		takeoffTimeoutSeconds = 2,
		turnSeconds = 0.54,
		lookAheadStuds = 18,
		compressSeconds = 0.075,
		riseSeconds = 0.18,
	},
	-- The first hit uses the weapon's hitStopSeconds. Additional impacts
	-- punctuate the follow-through without adding a full pause per player.
	hitStop = {
		repeatSeconds = 0.03,
		maxPauses = 3,
		followThroughSpeed = 0.4,
		maxWaitSeconds = 0.22,
		recoverySpeed = 1.25,
	},
	-- Use a short, soft attack transient locally. Full cues require a confirmed impact.
	impactAudio = {
		contact = { volume = 0.12, playbackSpeed = 1.7, maxSeconds = 0.045 },
		hit = { volume = 0.65, playbackSpeed = 1 },
		block = { volume = 0.5, playbackSpeed = 1.32 },
		exhausted = { volume = 0.75, playbackSpeed = 0.74 },
	},
	guard = {
		diameterStuds = 9,
		contactExpansionSeconds = 0.18,
		shellExpansionSeconds = 0.05,
		shellStartFraction = 0.85,
		raiseBlendSeconds = 0.02,
		settleSeconds = 0.06,
		-- Source times of GuardRaised and GuardLowered on the wooden pair's tracks.
		raiseMarkerSeconds = 0.20,
		lowerMarkerSeconds = 0.10,
	},
	landing = {
		supportAllowanceStuds = 0.25,
		minimumGroundNormalY = 0.45,
		hardDescentSpeed = 26,
		contactDescentSpeed = 4,
		maximumGroundSpin = 12,
		settleSeconds = 0.12,
	},
	earthLanding = {
		supportAllowanceStuds = 0.3,
		minimumGroundNormalY = 0.5,
		takeoffVelocityStudsPerSecond = 1,
	},
})
