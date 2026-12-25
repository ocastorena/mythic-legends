--!strict
-- ReplicatedStorage/Shared/Configurations/CombatRuntime
-- Server observation and combat presentation. Effect strengths live in ElementalSwordEffects.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)
local SWORD_PLAYBACK_SPEED = 1.5

export type ImpactCue = "contact" | "hit" | "block" | "exhausted" | "launch" | "land" | "softLand"
export type CameraKick = "hit" | "block" | "exhausted" | "land"
type KickProfile =
	{ read durationSeconds: number, read kickStuds: number, read zoomDegrees: number }
type Layer = {
	read asset: string?,
	read startSeconds: number,
	read endSeconds: number,
	read volume: number,
	read playbackSpeed: number,
}

-- Trim silence in the source clips. Layers without an asset use the sword's
-- impactSoundId. Additional recordings are Pro Sound Effects, Creator Store.
local impactAudio: { [ImpactCue]: { Layer } } = {
	contact = {
		{ startSeconds = 0.22, endSeconds = 0.29, volume = 0.09, playbackSpeed = 1.65 },
	},
	hit = {
		{ startSeconds = 0.22, endSeconds = 0.55, volume = 0.34, playbackSpeed = 1.13 },
		-- Punch Kit Beefy Hit 4
		{
			asset = "rbxassetid://9117969878",
			startSeconds = 0.013,
			endSeconds = 0.38,
			volume = 0.44,
			playbackSpeed = 0.93,
		},
	},
	-- Shield Clang 2. The last paid block adds Glass Breaks 4.
	block = {
		{
			asset = "rbxassetid://9119072674",
			startSeconds = 0.004,
			endSeconds = 0.62,
			volume = 0.56,
			playbackSpeed = 1.25,
		},
	},
	exhausted = {
		{
			asset = "rbxassetid://9119072674",
			startSeconds = 0.004,
			endSeconds = 0.45,
			volume = 0.48,
			playbackSpeed = 0.86,
		},
		{
			asset = "rbxassetid://9114592252",
			startSeconds = 0.617,
			endSeconds = 1.29,
			volume = 0.88,
			playbackSpeed = 1.12,
		},
	},
	-- Magic Zoom Up and Body Fall Thud 1
	launch = {
		{
			asset = "rbxassetid://9125648149",
			startSeconds = 0.109,
			endSeconds = 0.61,
			volume = 0.44,
			playbackSpeed = 1.06,
		},
	},
	land = {
		{
			asset = "rbxassetid://9113480917",
			startSeconds = 0.115,
			endSeconds = 0.36,
			volume = 0.87,
			playbackSpeed = 0.87,
		},
	},
	softLand = {
		{
			asset = "rbxassetid://9113480917",
			startSeconds = 0.115,
			endSeconds = 0.31,
			volume = 0.46,
			playbackSpeed = 1.1,
		},
	},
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
	-- Each follow-up requires a new press after the preceding swing starts.
	swordChain = {
		followUpSeconds = 0.33,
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
	swordSlam = {
		startSeconds = 0.10,
		endSeconds = 0.40,
		descentSpeed = 40,
		radiusStuds = 4.75,
		heightToleranceStuds = 3,
		minRiseSpeed = 8,
		replicationGraceSeconds = 0.12,
	},
	-- Keep nearby fights readable without masking the local player's swing.
	observerImpact = { volumeScale = 0.35, burstScale = 0.6 },
	-- Presentation only. Equipment.combat owns the immunity interval.
	immunityFeedback = { pulseSeconds = 0.32, fadeSeconds = 0.15, glanceSeconds = 0.19 },
	-- TrailStart on the wooden clip. The final sample uses its HitEnd time.
	bladeTrail = {
		startSeconds = 6 / 30,
		segments = 7,
		fadeSeconds = 0.17,
		reducedFadeSeconds = 0.085,
	},
	-- The pose follows replicated flight. These times never delay the actual hit.
	launchAnimation = {
		takeoffTimeoutSeconds = 2,
		turnSeconds = 0.54,
		lookAheadStuds = 18,
		compressSeconds = 0.075,
		riseSeconds = 0.18,
	},
	-- Both owners pause equally on hits and blocks. Further targets still
	-- receive their own pause after the attacker's stutter budget is spent.
	hitStop = {
		durationSeconds = 0.05,
		maxPauses = 2,
		followThroughSpeed = 0.4,
		maxWaitSeconds = 0.22,
		recoverySpeed = 1.25,
	},
	-- A short close-up on contact, then room to read the actual launch.
	impactCamera = {
		kicks = {
			hit = { durationSeconds = 0.18, kickStuds = 0.23, zoomDegrees = 4 },
			block = { durationSeconds = 0.11, kickStuds = 0.09, zoomDegrees = 0.8 },
			exhausted = { durationSeconds = 0.16, kickStuds = 0.18, zoomDegrees = 2.2 },
			land = { durationSeconds = 0.16, kickStuds = 0.15, zoomDegrees = 0 },
		} :: { [CameraKick]: KickProfile },
		launch = {
			riseSeconds = 0.2,
			durationSeconds = 0.58,
			widenDegrees = 6.5,
			leadStuds = 0.65,
			liftStuds = 0.35,
			defenderScale = 0.7,
		},
	},
	combatMix = {
		fullVolumeStuds = 14,
		maxDistanceStuds = 65,
		maxLoadWaitSeconds = 0.075,
		pitchSteps = { 1, 1.055, 0.96, 1.025 },
	},
	impactAudio = impactAudio,
	guard = {
		-- A full-strength guard gives up less ground. The last paid block
		-- keeps the Shield profile's full slide without becoming a launch.
		freshSlideFraction = 0.8,
		wornColor = Color3.fromRGB(255, 179, 79),
		criticalColor = Color3.fromRGB(255, 88, 141),
		-- A fresh hold can take priority over an unsent cut in late recovery.
		bufferSeconds = 0.4,
		-- Bound the wait for replicated unlocks and a previous guard's lowering.
		bufferTimeoutSeconds = 1,
		diameterStuds = 9,
		contactExpansionSeconds = 0.18,
		shellExpansionSeconds = 0.05,
		shellStartFraction = 0.85,
		slideWaitSeconds = 0.55,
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
		maximumGroundSpin = 12,
		settleSeconds = 0.12,
	},
	earthLanding = {
		supportAllowanceStuds = 0.3,
		minimumGroundNormalY = 0.5,
		takeoffVelocityStudsPerSecond = 1,
	},
})
