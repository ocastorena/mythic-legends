--!strict
-- ReplicatedStorage/Shared/Configurations/CombatRuntime
-- Server observation and combat presentation. Effect strengths live in ElementalSwordEffects.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)
local SharedTypes = require(script.Parent.Parent.Types)
local SWORD_PLAYBACK_SPEED = 1.5
local BLOCK_PAUSE_SECONDS = 0.05

-- Scale the equipped sword's launch. The two short lifts keep real floor
-- contact, while the last cut uses the weapon's full displacement.
type SwordReaction = {
	read planarScale: number,
	-- Share of horizontal launch speed applied immediately after hit-stop.
	read takeoffFraction: number,
	read liftScale: number,
	read controlScale: number,
	read recoveryScale: number,
	read pauseSeconds: number,
}
local swordReaction: { [SharedTypes.SwordMove]: SwordReaction } = {
	Opener = {
		planarScale = 0.07,
		takeoffFraction = 0.12,
		liftScale = 0.15,
		controlScale = 0.8,
		recoveryScale = 0.15,
		pauseSeconds = 2 / 60,
	},
	Sweep = {
		planarScale = 0.10,
		takeoffFraction = 0.24,
		liftScale = 0.19,
		controlScale = 0.8,
		recoveryScale = 0.2,
		pauseSeconds = 3 / 60,
	},
	Finisher = {
		planarScale = 1,
		takeoffFraction = 1,
		liftScale = 1,
		controlScale = 1,
		recoveryScale = 1,
		pauseSeconds = 4 / 60,
	},
}

-- Width is a fraction of the mounted blade. Core is the white share of
-- that width. Crest and point are fractions of the travelled arc.
type TrailShape = {
	read width: number,
	read core: number,
	read crest: number,
	read point: number,
	read edgeStuds: number,
}
local trailShapes: { [SharedTypes.SwordMove]: TrailShape } = {
	Opener = { width = 0.39, core = 0.64, crest = 0.46, point = 0.30, edgeStuds = 0.17 },
	Sweep = { width = 0.33, core = 0.58, crest = 0.34, point = 0.22, edgeStuds = 0.20 },
	Finisher = { width = 0.49, core = 0.69, crest = 0.56, point = 0.36, edgeStuds = 0.23 },
}

export type ContactCue = "hit" | "sweepHit" | "finisherHit" | "block" | "exhausted"
export type CameraKick = ContactCue | "land"
export type ImpactCue = CameraKick | "launch" | "softLand"
type KickProfile = { read durationSeconds: number, read kickStuds: number }
export type AudioLayer = {
	read asset: string?,
	read startSeconds: number,
	read endSeconds: number,
	read volume: number,
	read playbackSpeed: number,
	read delaySeconds: number?,
}

-- Trimmed one-shots from Pro Sound Effects in the Creator Store. Reuse the
-- same recordings across moves so the entire chain can be preloaded together.
local SWISH = "rbxassetid://9126013382" -- Swish Med High End Sharp Swords
local RING = "rbxassetid://9119749145" -- Sword Swish 102
local RUSH = "rbxassetid://9126229255" -- Whoosh By Fast Airy
local PUNCH = "rbxassetid://9117970193" -- Punch Kit Beefy Hit 7
local THUMP = "rbxassetid://9117969878" -- Punch Kit Beefy Hit 4
local CLANG = "rbxassetid://9119072674" -- Shield Clang 2
local PING = "rbxassetid://9116224192" -- Large Metal Triangle 8
local SHATTER = "rbxassetid://9114614830" -- Glass Smashes 3

-- Region endpoints are source seconds. The delay is in real seconds,
-- independent of pitch. A nil asset uses the sword's configured impactSoundId.
local function layer(
	asset: string?,
	startSeconds: number,
	endSeconds: number,
	volume: number,
	speed: number,
	delaySeconds: number?
): AudioLayer
	return {
		asset = asset,
		startSeconds = startSeconds,
		endSeconds = endSeconds,
		volume = volume,
		playbackSpeed = speed,
		delaySeconds = delaySeconds,
	}
end

local swingAudio: { [SharedTypes.SwordMove]: { AudioLayer } } = {
	Opener = {
		layer(SWISH, 0.044, 0.272, 0.45, 1.17),
		layer(RING, 0.009, 0.283, 0.23, 1.16),
	},
	Sweep = {
		layer(RUSH, 0.087, 0.394, 0.33, 1.34),
		layer(SWISH, 0.04, 0.275, 0.35, 0.98),
	},
	Finisher = {
		layer(RUSH, 0.089, 0.383, 0.37, 1.18),
		layer(RING, 0.004, 0.39, 0.36, 1.39, 0.032),
	},
}

local impactAudio: { [ImpactCue]: { AudioLayer } } = {
	hit = {
		layer(nil, 0.221, 0.5, 0.34, 1.41),
		layer(PUNCH, 0.019, 0.314, 0.38, 1.16),
	},
	sweepHit = {
		layer(nil, 0.22, 0.515, 0.37, 1.17),
		layer(THUMP, 0.012, 0.347, 0.49, 1.03),
	},
	finisherHit = {
		layer(nil, 0.218, 0.57, 0.41, 0.98),
		layer(PUNCH, 0.016, 0.36, 0.47, 0.85),
		layer(RING, 0.029, 0.47, 0.26, 1.72, swordReaction.Finisher.pauseSeconds),
	},
	block = {
		layer(CLANG, 0, 0.36, 0.25, 1.55),
		layer(THUMP, 0.013, 0.205, 0.32, 1.44),
		layer(PING, 0, 0.445, 0.32, 1.9, 0.012),
	},
	exhausted = {
		layer(CLANG, 0, 0.41, 0.30, 0.9),
		layer(SHATTER, 0.167, 0.744, 0.61, 1.35, BLOCK_PAUSE_SECONDS),
		layer(PUNCH, 0.016, 0.277, 0.34, 0.82),
	},
	-- Magic Zoom Up and Body Fall Thud 1
	launch = { layer("rbxassetid://9125648149", 0.109, 0.61, 0.32, 1.06) },
	land = { layer("rbxassetid://9113480917", 0.115, 0.36, 0.87, 0.87) },
	softLand = { layer("rbxassetid://9113480917", 0.115, 0.31, 0.46, 1.1) },
}

return FreezeUtil.DeepFreeze({
	stateStepSeconds = 0.1,
	-- Do not sweep an avatar across a teleport or large replication correction.
	maxContactStepStuds = 4,
	attackTap = { maxSeconds = 0.25, maxTravelPixels = 12 },
	-- Separate trigger thresholds so a partial pull cannot chatter into a chain.
	gamepad = {
		attack = Enum.KeyCode.ButtonR2,
		guard = Enum.KeyCode.ButtonL2,
		pressed = 0.35,
		released = 0.15,
	},
	-- Reserve one fresh opener across the end of cooldown or a voluntary Shield release.
	attackRecovery = { bufferSeconds = 0.15, maxWaitSeconds = 0.45 },
	-- Sword poses, trails and contact markers share one clip clock. Chain,
	-- guard, landing and hit-stop deadlines remain in real seconds.
	swordPlaybackSpeed = SWORD_PLAYBACK_SPEED,
	swordOpener = {
		-- Additional multiplier for the first five frames only.
		drawSpeed = 1.9,
		drawEndSeconds = 5 / 30,
		coneHalfDegrees = 32,
		maxYawDegrees = 25,
		deadZoneDegrees = 1,
		maxHeightStuds = 3.25,
		leadSeconds = 0.20 / SWORD_PLAYBACK_SPEED,
		maxLeadStuds = 4,
		observerMaxAgeSeconds = 0.5,
	},
	-- Each follow-up requires a distinct press. Early taps never shorten the interval.
	swordChain = {
		followUpSeconds = 0.33,
		-- Prevent a delayed report and the next cut from landing together.
		rehitSeconds = 0.12,
		expiresSeconds = 1.2,
		-- Early requests still wait for the full interval before acceptance.
		earlyArrivalSeconds = 0.15,
		arrivalGraceSeconds = 0.085,
		-- The procedural cuts share the authored swing track as their clock.
		sweepStartSeconds = 5 / 30,
		sweepEndSeconds = 11 / 30,
		sweepDegrees = 140,
		finisherStartSeconds = 5 / 30,
		finisherEndSeconds = 11 / 30,
	},
	-- Keep nearby fights readable without masking the local player's swing.
	observerImpact = { volumeScale = 0.35, burstScale = 0.6 },
	swordReaction = swordReaction,
	-- The strike opens during the move's pause. These are visual lifetimes only.
	swordImpact = {
		Opener = {
			reachStuds = 3.6,
			tailStuds = 2.35,
			widthStuds = 0.72,
			durationSeconds = 0.17,
			flashSeconds = 0.07,
			fillTransparency = 0.79,
		},
		Sweep = {
			reachStuds = 4.95,
			tailStuds = 3.6,
			widthStuds = 0.82,
			durationSeconds = 0.21,
			flashSeconds = 0.085,
			fillTransparency = 0.73,
		},
		Finisher = {
			reachStuds = 5.75,
			tailStuds = 2.9,
			widthStuds = 1.05,
			durationSeconds = 0.27,
			flashSeconds = 0.11,
			fillTransparency = 0.63,
		},
		overlapStuds = 5,
		overlapSeconds = 0.12,
		overlapScale = 0.7,
	},
	-- Presentation only. Equipment.combat owns the immunity interval.
	immunityFeedback = { pulseSeconds = 0.32, fadeSeconds = 0.15, glanceSeconds = 0.19 },
	-- TrailStart on the wooden clip. The final sample uses its HitEnd time.
	bladeTrail = {
		startSeconds = 6 / 30,
		segments = 7,
		shapes = trailShapes,
		fadeSeconds = 0.17,
		reducedFadeSeconds = 0.085,
	},
	-- Measure the wake along the observed flight, independent of the launch force.
	launchSmoke = {
		denseStuds = 6,
		thinStuds = 23,
		startSpacingStuds = 0.92,
		endSpacingStuds = 1.96,
		streakStuds = 16,
		lifetimeSeconds = 0.46,
	},
	-- The pose follows replicated flight. These times never delay the actual hit.
	launchAnimation = {
		takeoffTimeoutSeconds = 2,
		turnSeconds = 0.54,
		reachSeconds = 0.25,
		plantLeadSeconds = 0.03,
		recoilSeconds = 0.15,
		lookAheadStuds = 18,
		compressSeconds = 0.075,
		riseSeconds = 0.075,
	},
	-- Both owners pause equally on hits and blocks. Further targets still
	-- receive their own pause after the attacker's stutter budget is spent.
	hitStop = {
		blockSeconds = BLOCK_PAUSE_SECONDS,
		maxPauses = 2,
		-- Animation only. Keep the edge moving a little while awaiting the result.
		pendingSpeed = 0.12,
		-- Allow for network dispatch and animation frames beyond measured ping.
		replyAllowanceSeconds = 0.09,
		maxWaitSeconds = 0.30,
		maxRecoverySpeed = 1.9,
	},
	-- Keep contact short and leave most of the camera travel to the fighters' separation.
	impactCamera = {
		kicks = {
			hit = { durationSeconds = 0.13, kickStuds = 0.19 },
			sweepHit = { durationSeconds = 0.15, kickStuds = 0.21 },
			finisherHit = { durationSeconds = 0.18, kickStuds = 0.25 },
			block = { durationSeconds = 0.11, kickStuds = 0.09 },
			exhausted = { durationSeconds = 0.16, kickStuds = 0.18 },
			land = { durationSeconds = 0.16, kickStuds = 0.15 },
		} :: { [CameraKick]: KickProfile },
		launch = {
			riseSeconds = 0.2,
			durationSeconds = 0.58,
			leadStuds = 0.4,
			liftStuds = 0.2,
			defenderScale = 0.7,
		},
		framing = {
			hitHoldSeconds = 1.05,
			contactGroupSeconds = 0.05,
			blockHoldSeconds = 0.42,
			returnSeconds = 0.48,
			responseSeconds = 0.075,
			leadSeconds = 0.055,
			maxLeadStuds = 2.5,
			opponentWeight = 0.4,
			shoulderStuds = 3.25,
			safeWidth = 0.82,
			safeHeight = 0.74,
			maxSideStuds = 12,
			maxLiftStuds = 4.5,
			clearanceStuds = 0.45,
			obstructionRecoverySeconds = 0.2,
			maxSeparationStuds = 48,
		},
	},
	combatMix = {
		fullVolumeStuds = 14,
		maxDistanceStuds = 65,
		maxLoadWaitSeconds = 0.075,
		pitchSteps = { 1, 1.055, 0.96, 1.025 },
	},
	swingAudio = swingAudio,
	impactAudio = impactAudio,
	guard = {
		wornColor = Color3.fromRGB(255, 179, 79),
		criticalColor = Color3.fromRGB(255, 88, 141),
		-- A fresh hold can take priority over an unsent cut in late recovery.
		bufferSeconds = 0.4,
		-- Bound the wait for replicated unlocks and a previous guard's lowering.
		bufferTimeoutSeconds = 1,
		diameterStuds = 9,
		confirmationTimeoutSeconds = 0.8,
		blockRecoilSeconds = 0.22,
		rippleOpenSeconds = 0.095,
		fractureSeconds = 0.105,
		shatterSeconds = 0.34,
		raiseBlendSeconds = 0.02,
		settleSeconds = 0.06,
		-- Source times of GuardRaised and GuardLowered on the wooden pair's tracks.
		raiseMarkerSeconds = 0.20,
		lowerMarkerSeconds = 0.10,
	},
	-- Turn the existing horizontal flight only after the launch pulse.
	directionalInfluence = { durationSeconds = 0.36, maxDegrees = 16, deadZone = 0.14 },
	landing = {
		-- Predict only when to accept an input. Actual support starts the recovery clock.
		bufferSeconds = 0.16,
		lightRecoverySeconds = 0.10,
		supportAllowanceStuds = 0.25,
		minimumGroundNormalY = 0.45,
		hardDescentSpeed = 26,
		contactDescentSpeed = 4,
		settleSeconds = 0.12,
		skidBrakeSeconds = 0.06,
	},
	earthLanding = {
		supportAllowanceStuds = 0.3,
		minimumGroundNormalY = 0.5,
		takeoffVelocityStudsPerSecond = 1,
	},
})
