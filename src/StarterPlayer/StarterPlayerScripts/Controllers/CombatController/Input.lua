--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/Input

local Input = {}
local stopImpl: (() -> ())?
local Types = require(script.Parent.Parent.Parent.Types)
local SharedTypes = require(game:GetService("ReplicatedStorage").Shared.Types)
local guard =
	require(game:GetService("ReplicatedStorage").Shared.Configurations.CombatRuntime).guard
local BladeTrail = require(script.Parent.BladeTrail)
local EquipmentSelection = require(script.Parent.EquipmentSelection)
local combatView: Types.CombatActionView?
local isRunning = false
local generation = 0

function Input.BindView(newView: Types.CombatActionView): () -> ()
	assert(
		combatView == nil or combatView == newView,
		"[CombatController.Input] A combat action view is already bound"
	)
	combatView = newView
	return function()
		if combatView == newView then
			combatView = nil
		end
	end
end

function Input.Init(_context: unknown) end

function Input.Start()
	if isRunning then
		return
	end
	isRunning = true
	generation += 1
	local currentGeneration = generation
	-- Local R15 input, animation, blade contact, and target-owned launch presentation.

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local UserInputService = game:GetService("UserInputService")

	local Equipment = require(
		ReplicatedStorage:WaitForChild("Shared")
			:WaitForChild("Configurations")
			:WaitForChild("Equipment")
	)
	local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
	local client = script.Parent.Parent.Parent
	local Knockback = require(script.Parent.Knockback)
	local MeleeHitbox = require(script.Parent.MeleeHitbox)
	local ShieldSlide = require(script.Parent.ShieldSlide)
	local PresentationBus = require(script.Parent.PresentationBus)
	local ui = client:WaitForChild("UI")
	local ModalState = require(ui:WaitForChild("State"):WaitForChild("ModalState"))
	local combatNetwork = ReplicatedStorage:WaitForChild("Network"):WaitForChild("Combat")
	local startAttack = combatNetwork:WaitForChild("StartAttack") :: RemoteEvent
	local reportHit = combatNetwork:WaitForChild("ReportHit") :: RemoteEvent
	local setShieldGuard = combatNetwork:WaitForChild("SetShieldGuard") :: RemoteEvent
	local combatReaction = combatNetwork:WaitForChild("Reaction") :: RemoteEvent
	local localPlayer = Players.LocalPlayer
	local lifecycleTrove = Trove.new()
	if not isRunning or generation ~= currentGeneration then
		return
	end
	local characterTrove = lifecycleTrove:Extend()
	local activeAttackTrove = lifecycleTrove:Extend()
	local activeGuardTrove = lifecycleTrove:Extend()

	local BLADE_SWEEP_SAMPLES = 6
	local MAX_OVERLAP_PARTS = 100
	local HITBOX_PADDING = Vector3.new(0.1, 0.1, 0.1)

	local TRANSITION_ANIMATIONS = table.freeze({ sheath = "", unsheath = "" })

	local animationCache: { [string]: Animation } = {}
	local lastAttackAt = -math.huge
	local attackLockedUntil = 0
	local nextSwingSequence = 0
	local activeTransitionTrack: AnimationTrack? = nil
	local activeAttackTrack: AnimationTrack? = nil
	local activeAttackSelection: EquipmentSelection.Selection? = nil
	local attackToken = 0
	local isGuardRequested = false
	local guardPhase = "Lowered"
	local nextGuardSequence = 0
	local activeGuardSequence: number? = nil
	local hasGuardAcknowledgement = false
	local guardHolds: { [Enum.UserInputType]: boolean } = {}
	local guardToken = 0
	local activeGuardRaiseTrack: AnimationTrack? = nil
	local activeGuardHoldTrack: AnimationTrack? = nil
	local activeGuardLowerTrack: AnimationTrack? = nil
	local activeGuardSelection: EquipmentSelection.Selection? = nil

	local function getCharacter(): Model?
		return localPlayer.Character
	end

	local function getAnimator(character: Model): Animator?
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
			return nil
		end
		local animator = humanoid:FindFirstChildOfClass("Animator")
			or humanoid:WaitForChild("Animator", 2)
		return if animator and animator:IsA("Animator") then animator else nil
	end

	local function getAnimation(animationId: string): Animation
		local animation = animationCache[animationId]
		if not animation then
			local created = Instance.new("Animation")
			created.AnimationId = animationId
			animationCache[animationId] = created
			animation = created
			lifecycleTrove:Add(created)
		end
		return animation
	end

	-- Warm the marker-bearing clips in the background. A slow download must
	-- never block input, change guard deadlines or postpone a hit report.
	local function warmAnimations()
		local sword = Equipment.profiles.wooden_sword
		local shield = Equipment.profiles.wooden_shield
		local assets: { Instance } = {}
		local ids: { string? } = {
			sword.animationId,
			shield.raiseAnimationId,
			shield.holdAnimationId,
			shield.lowerAnimationId,
		}
		for _, id in ids do
			if id and id ~= "" then
				table.insert(assets, getAnimation(id))
			end
		end
		local provider = game:GetService("ContentProvider")
		local ok, reason = pcall(provider.PreloadAsync, provider, assets)
		if not ok and isRunning and generation == currentGeneration then
			warn(`[CombatController.Input] Could not preload starter animations: {reason}`)
		end
		lifecycleTrove:Pop(coroutine.running())
	end
	lifecycleTrove:Add(task.defer(warmAnimations))

	local function playAnimation(
		character: Model,
		animationId: string?,
		priority: Enum.AnimationPriority?,
		guardSpeed: number?
	): AnimationTrack?
		if type(animationId) ~= "string" or animationId == "" then
			return nil
		end
		local animator = getAnimator(character)
		if
			not animator
			or not isRunning
			or generation ~= currentGeneration
			or localPlayer.Character ~= character
		then
			return nil
		end
		local animation = getAnimation(animationId)
		local success, track = pcall(animator.LoadAnimation, animator, animation)
		if not success then
			warn(`[CombatController.Input] Could not load animation {animationId}: {track}`)
			return nil
		end
		track.Priority = priority or Enum.AnimationPriority.Action
		local trackLifetime = lifecycleTrove:Extend()
		trackLifetime:Add(track)
		trackLifetime:Connect(track.Ended, function()
			if activeTransitionTrack == track then
				activeTransitionTrack = nil
			end
			if activeAttackTrack == track then
				activeAttackTrack = nil
				activeAttackSelection = nil
			end
			if activeGuardRaiseTrack == track then
				activeGuardRaiseTrack = nil
			end
			if activeGuardHoldTrack == track then
				activeGuardHoldTrack = nil
			end
			if activeGuardLowerTrack == track then
				activeGuardLowerTrack = nil
			end
			lifecycleTrove:Remove(trackLifetime)
		end)
		if guardSpeed then
			-- Keep the authored markers and Animator replication. GuardAnimation owns
			-- the full R15 pose, so the timing track contributes negligible weight.
			track:Play(guard.raiseBlendSeconds, 0.001, guardSpeed)
		else
			track:Play(0.08)
		end
		return track
	end

	local function getProfile(
		character: Model,
		hand: EquipmentSelection.Hand
	): SharedTypes.EquipmentProfile?
		local selection = EquipmentSelection.Resolve(character, hand)
		return if selection then selection.item.profile else nil
	end

	local function getEquipmentModel(character: Model, hand: EquipmentSelection.Hand): Model?
		local selection = EquipmentSelection.Resolve(character, hand)
		return if selection then selection.model else nil
	end

	local function playWeaponSound(weapon: Model?)
		local sound = weapon and weapon:FindFirstChild("SwordSlash", true)
		if sound and sound:IsA("Sound") then
			sound:Stop()
			sound.TimePosition = 0
			sound:Play()
		end
	end

	local function clearActiveAttack()
		attackToken += 1
		activeAttackSelection = nil
		activeAttackTrove:Clean()
		if activeAttackTrack then
			activeAttackTrack:Stop(0.05)
			activeAttackTrack = nil
		end
	end

	local function disconnectGuardConnections()
		activeGuardTrove:Clean()
	end

	local function stopGuardTracks(fadeTime: number)
		disconnectGuardConnections()
		for _, track in { activeGuardRaiseTrack, activeGuardHoldTrack, activeGuardLowerTrack } do
			if track then
				track:Stop(fadeTime)
			end
		end
		activeGuardRaiseTrack = nil
		activeGuardHoldTrack = nil
		activeGuardLowerTrack = nil
	end

	local function isSwingLocked(character: Model): boolean
		return os.clock() < attackLockedUntil
			or (activeAttackTrack ~= nil and activeAttackTrack.IsPlaying)
			or character:GetAttribute("SwingLocked") == true
	end

	local function isFullyLowered(character: Model): boolean
		local serverPhase = character:GetAttribute("GuardPhase")
		return guardPhase == "Lowered"
			and (serverPhase == nil or serverPhase == "Lowered")
			and character:GetAttribute("ShieldGuarding") ~= true
	end

	local function hasGuardStamina(profile: SharedTypes.EquipmentProfile): boolean
		local stamina = localPlayer:GetAttribute("CombatStamina")
		local minimum = profile.minimumGuardStamina or profile.impactStaminaCost
		return type(stamina) == "number"
			and type(minimum) == "number"
			and minimum > 0
			and stamina >= minimum
	end

	local function delayGuard(seconds: number, callback: () -> ())
		local pending = task.delay(seconds, callback)
		-- A transition may clean its own phase from inside this callback.
		activeGuardTrove:Add(function()
			if coroutine.status(pending) == "suspended" then
				task.cancel(pending)
			end
		end)
	end

	local function endGuard(character: Model?, shouldPlayLower: boolean)
		table.clear(guardHolds)
		if guardPhase == "Lowered" or guardPhase == "Lowering" then
			return
		end
		local sequence = activeGuardSequence
		isGuardRequested = false
		guardPhase = "Lowering"
		guardToken += 1
		local expectedToken = guardToken
		stopGuardTracks(0.08)
		if sequence and character then
			-- Release ends held intent immediately, independently of the later visual marker.
			local request: SharedTypes.CombatGuardRequest = {
				action = "Release",
				sequence = sequence,
				character = character,
			}
			setShieldGuard:FireServer(request)
		end

		if not shouldPlayLower or not character or localPlayer.Character ~= character then
			guardPhase = "Lowered"
			activeGuardSelection = nil
			return
		end
		-- Cleanup belongs to the original guard, even after its item/model stops being current.
		local selection = activeGuardSelection
		local profile = if selection then selection.item.profile else nil
		local minimumSeconds = if profile then profile.lowerSeconds else nil
		local timeoutSeconds = if profile then profile.lowerTimeoutSeconds else nil
		local lowerSeconds = minimumSeconds or Equipment.presentationDefaults.lowerSeconds
		local lowerTimeout = timeoutSeconds or Equipment.presentationDefaults.lowerTimeoutSeconds
		local lowerStartedAt = os.clock()
		local hasLowered = false
		local isFinishScheduled = false
		local function finishLower()
			if
				hasLowered
				or guardToken ~= expectedToken
				or localPlayer.Character ~= character
				or not isRunning
			then
				return
			end
			local remaining = lowerSeconds - (os.clock() - lowerStartedAt)
			if remaining > 0 then
				if not isFinishScheduled then
					isFinishScheduled = true
					delayGuard(remaining, function()
						isFinishScheduled = false
						finishLower()
					end)
				end
				return
			end
			hasLowered = true
			if sequence then
				local request: SharedTypes.CombatGuardRequest = {
					action = "Lowered",
					sequence = sequence,
					character = character,
				}
				setShieldGuard:FireServer(request)
			end
			guardPhase = "Lowered"
			activeGuardSelection = nil
			stopGuardTracks(0.05)
		end
		delayGuard(lowerTimeout, finishLower)
		local track = profile
			and playAnimation(
				character,
				profile.lowerAnimationId,
				Enum.AnimationPriority.Action4,
				guard.lowerMarkerSeconds / lowerSeconds
			)
		if
			guardToken ~= expectedToken
			or hasLowered
			or localPlayer.Character ~= character
			or not isRunning
		then
			if track then
				track:Stop(0)
			end
			return
		end
		activeGuardLowerTrack = track
		if track then
			track.Looped = false
			activeGuardTrove:Connect(track:GetMarkerReachedSignal("GuardLowered"), finishLower)
			activeGuardTrove:Connect(track.Stopped, finishLower)
		else
			delayGuard(math.max(lowerSeconds - (os.clock() - lowerStartedAt), 0), finishLower)
		end
	end

	local function isCurrentGuard(
		character: Model,
		expectedToken: number,
		selection: EquipmentSelection.Selection
	): boolean
		if not isGuardRequested or guardToken ~= expectedToken then
			return false
		end
		if
			not isRunning
			or generation ~= currentGeneration
			or localPlayer.Character ~= character
			or character:GetAttribute("CombatReady") ~= true
			or not EquipmentSelection.IsCurrent(character, selection)
		then
			endGuard(character, true)
			return false
		end
		return true
	end

	local function startGuardHold(
		character: Model,
		expectedToken: number,
		selection: EquipmentSelection.Selection
	)
		if not isCurrentGuard(character, expectedToken, selection) then
			return
		end
		if activeGuardRaiseTrack then
			activeGuardRaiseTrack:Stop(0.06)
			activeGuardRaiseTrack = nil
		end
		local profile = selection.item.profile
		local track =
			playAnimation(character, profile.holdAnimationId, Enum.AnimationPriority.Action4, 1)
		if track then
			if not isCurrentGuard(character, expectedToken, selection) then
				track:Stop(0)
				return
			end
			track.Looped = true
			activeGuardHoldTrack = track
		end
	end

	local function releaseGuard(source: Enum.UserInputType)
		if not guardHolds[source] then
			return
		end
		guardHolds[source] = nil
		if not next(guardHolds) then
			endGuard(getCharacter(), true)
		end
	end

	local function beginGuard(character: Model, source: Enum.UserInputType)
		-- Overlapping holds share one guard. A rejected press cannot keep a later guard up.
		if isGuardRequested then
			guardHolds[source] = true
			return
		end
		if
			character:GetAttribute("CombatReady") ~= true
			or not isFullyLowered(character)
			or isSwingLocked(character)
		then
			return
		end
		local selection = EquipmentSelection.Resolve(character, "Left")
		if not selection or not hasGuardStamina(selection.item.profile) then
			return
		end
		local profile = selection.item.profile

		stopGuardTracks(0.04)
		activeGuardSelection = selection
		guardHolds[source] = true
		isGuardRequested = true
		guardPhase = "Raising"
		hasGuardAcknowledgement = false
		guardToken += 1
		local expectedToken = guardToken
		local latestRequest = character:GetAttribute("GuardRequestSequence")
		if type(latestRequest) == "number" then
			nextGuardSequence = math.max(nextGuardSequence, latestRequest)
		end
		nextGuardSequence += 1
		local sequence = nextGuardSequence
		activeGuardSequence = sequence
		-- Raising stops server recovery immediately, before animation loading can yield.
		local request: SharedTypes.CombatGuardRequest = {
			action = "Begin",
			sequence = sequence,
			character = character,
		}
		setShieldGuard:FireServer(request)

		local hasTransitioned = false
		local function transitionToHold()
			if hasTransitioned or not isCurrentGuard(character, expectedToken, selection) then
				return
			end
			hasTransitioned = true
			local raisedRequest: SharedTypes.CombatGuardRequest = {
				action = "Raised",
				sequence = sequence,
				character = character,
			}
			setShieldGuard:FireServer(raisedRequest)
			startGuardHold(character, expectedToken, selection)
		end
		local raiseSeconds = profile.raiseSeconds or Equipment.presentationDefaults.raiseSeconds
		local raiseTimeout = profile.raiseTimeoutSeconds
			or Equipment.presentationDefaults.raiseTimeoutSeconds
		delayGuard(raiseTimeout, function()
			if guardToken == expectedToken and guardPhase == "Raising" then
				endGuard(character, true)
			end
		end)
		local track = playAnimation(
			character,
			profile.raiseAnimationId,
			Enum.AnimationPriority.Action4,
			guard.raiseMarkerSeconds / raiseSeconds
		)
		if not isCurrentGuard(character, expectedToken, selection) then
			if track then
				track:Stop(0)
			end
			return
		end
		activeGuardRaiseTrack = track
		if track then
			track.Looped = false
			activeGuardTrove:Connect(track:GetMarkerReachedSignal("GuardRaised"), transitionToHold)
			activeGuardTrove:Connect(track.Stopped, transitionToHold)
		else
			delayGuard(raiseSeconds, transitionToHold)
		end
	end

	local function playCombatTransition(character: Model, isBecomingReady: boolean)
		if not isBecomingReady then
			endGuard(character, true)
		end
		clearActiveAttack()
		if activeTransitionTrack then
			activeTransitionTrack:Stop(0.05)
			activeTransitionTrack = nil
		end
		local track = playAnimation(
			character,
			if isBecomingReady then TRANSITION_ANIMATIONS.unsheath else TRANSITION_ANIMATIONS.sheath
		)
		if track then
			track.Looped = false
			activeTransitionTrack = track
			lifecycleTrove:Add(task.delay(1, function()
				if activeTransitionTrack == track then
					track:Stop(0.1)
					activeTransitionTrack = nil
				end
			end))
		end
	end

	local function getPredictedBlockingShield(target: Player): Model?
		local targetCharacter = target.Character
		if not targetCharacter or targetCharacter:GetAttribute("ShieldGuarding") ~= true then
			return nil
		end
		local shield = getEquipmentModel(targetCharacter, "Left")
		local bubble = targetCharacter:FindFirstChild("ShieldBubble")
		return if shield and bubble and bubble:IsA("BasePart") then shield else nil
	end

	local function attack(character: Model)
		if
			character:GetAttribute("CombatReady") ~= true
			or not isFullyLowered(character)
			or isSwingLocked(character)
		then
			return
		end
		local selection = EquipmentSelection.Resolve(character, "Right")
		if not selection then
			return
		end
		local profile, weapon, hitbox = selection.item.profile, selection.model, selection.hitbox
		local stamina = localPlayer:GetAttribute("CombatStamina")
		if type(stamina) == "number" and stamina + 0.001 < (profile.staminaCost or 0) then
			return
		end
		local now = os.clock()
		if
			now - lastAttackAt
			< (profile.cooldownSeconds or Equipment.presentationDefaults.cooldownSeconds)
		then
			return
		end
		lastAttackAt = now
		attackLockedUntil = now
			+ (profile.swingDurationSeconds or Equipment.presentationDefaults.swingDurationSeconds)
		clearActiveAttack()
		activeAttackSelection = selection
		local setWeaponTrail = BladeTrail.Bind(activeAttackTrove, weapon)
		local currentToken = attackToken
		nextSwingSequence += 1
		local sequence = nextSwingSequence
		local hasPlayedSound = false

		local function isCurrentAttack(): boolean
			return isRunning
				and generation == currentGeneration
				and attackToken == currentToken
				and localPlayer.Character == character
				and character:GetAttribute("CombatReady") == true
				and EquipmentSelection.IsCurrent(character, selection)
		end

		local function playSwingSound()
			if not hasPlayedSound and isCurrentAttack() then
				hasPlayedSound = true
				playWeaponSound(weapon)
			end
		end

		local function reportContact(target: Player, targetCharacter: Model)
			local blockingShield = getPredictedBlockingShield(target)
			if blockingShield then
				PresentationBus.Fire("LocalShieldImpact", targetCharacter, blockingShield, sequence)
			else
				PresentationBus.Fire(
					"LocalImpact",
					targetCharacter,
					profile.impactSoundId,
					sequence
				)
			end
			local track = activeAttackTrack
			if track and (profile.hitStopSeconds or 0) > 0 then
				track:AdjustSpeed(0)
				activeAttackTrove:Add(
					task.delay(math.clamp(profile.hitStopSeconds or 0, 0, 0.08), function()
						if isCurrentAttack() and activeAttackTrack == track and track.IsPlaying then
							track:AdjustSpeed(1)
						end
					end)
				)
			end
			local hitReport: SharedTypes.CombatHitReport = {
				sequence = sequence,
				character = character,
				targetUserId = target.UserId,
				targetCharacter = targetCharacter,
			}
			reportHit:FireServer(hitReport)
		end

		-- Activation is charged by the server immediately, including a swing that misses.
		local attackRequest: SharedTypes.CombatAttackRequest = {
			sequence = sequence,
			character = character,
		}
		startAttack:FireServer(attackRequest)
		local track = playAnimation(character, profile.animationId, Enum.AnimationPriority.Action)
		if not isCurrentAttack() then
			if track then
				track:Stop(0)
			end
			return
		end
		activeAttackTrack = track
		if not track then
			-- No visible swing to sample. The server still owns the accepted swing cost.
			activeAttackSelection = nil
			return
		end
		track.Looped = false
		local contact = activeAttackTrove:Extend()
		local markers = profile.hitMarkers
		local startTime = if markers
			then markers.startSeconds
			else profile.hitStartFallbackSeconds
				or Equipment.presentationDefaults.hitStartFallbackSeconds
		local endTime = if markers
			then markers.endSeconds
			else startTime
				+ (
					profile.contactWindowSeconds
					or Equipment.presentationDefaults.contactWindowSeconds
				)
		local started = false
		local ended = false
		local previousTime = 0
		local previousGrip = selection.primaryPart.CFrame
		local gripToHitbox = previousGrip:ToObjectSpace(hitbox.CFrame)

		local function closeContactWindow()
			contact:Clean()
			setWeaponTrail(false)
		end

		contact:Connect(track.Stopped, closeContactWindow)
		contact:Connect(track:GetMarkerReachedSignal("SwingSound"), playSwingSound)
		contact:Connect(track:GetMarkerReachedSignal("TrailStart"), function()
			if isCurrentAttack() then
				setWeaponTrail(true)
			end
		end)
		contact:Connect(track:GetMarkerReachedSignal("TrailEnd"), function()
			setWeaponTrail(false)
		end)
		if markers then
			contact:Connect(track:GetMarkerReachedSignal("HitStart"), function()
				started = true
			end)
			contact:Connect(track:GetMarkerReachedSignal("HitEnd"), function()
				-- The welds reach this pose after the marker callback.
				ended = true
			end)
		end

		contact:Connect(RunService.PostSimulation, function()
			if not isCurrentAttack() or not track.IsPlaying or os.clock() >= attackLockedUntil then
				closeContactWindow()
				return
			end
			local currentTime = track.TimePosition
			local currentGrip = selection.primaryPart.CFrame
			if not markers and currentTime >= startTime and not started then
				started = true
				playSwingSound()
				setWeaponTrail(true)
			end
			if started then
				local startGrip, endGrip = MeleeHitbox.ClipSweep(
					previousGrip,
					currentGrip,
					previousTime,
					currentTime,
					startTime,
					endTime
				)
				if startGrip and endGrip then
					local target = MeleeHitbox.FindClosestTarget({
						attacker = localPlayer,
						character = character,
						hitbox = hitbox,
						startGrip = startGrip,
						endGrip = endGrip,
						gripToHitbox = gripToHitbox,
						samples = BLADE_SWEEP_SAMPLES,
						padding = HITBOX_PADDING,
						maxParts = MAX_OVERLAP_PARTS,
						requireLineOfSight = profile.requireLineOfSight == true,
					})
					local targetCharacter = target and target.Character
					if target and targetCharacter then
						closeContactWindow()
						reportContact(target, targetCharacter)
						return
					end
				end
			end
			if ended or currentTime >= endTime then
				closeContactWindow()
				return
			end
			previousGrip = currentGrip
			previousTime = currentTime
		end)
	end

	local function numberOr(value: unknown, fallback: number): number
		return if type(value) == "number" or type(value) == "string"
			then tonumber(value) or fallback
			else fallback
	end

	local function applyLaunch(rawPayload: unknown)
		if type(rawPayload) ~= "table" then
			return
		end
		local payload = rawPayload :: { [string]: unknown }
		if type(payload.hitId) ~= "number" or typeof(payload.launchVelocity) ~= "Vector3" then
			return
		end
		local character = getCharacter()
		if not character or payload.character ~= character then
			return
		end
		if payload.reactionType == "ShieldSlide" then
			Knockback.Clear(character)
			ShieldSlide.Apply(
				character,
				payload.hitId,
				payload.launchVelocity,
				numberOr(
					payload.slideDurationSeconds,
					Equipment.presentationDefaults.slideDurationSeconds
				)
			)
			return
		end
		if payload.reactionType ~= "Launch" then
			return
		end
		ShieldSlide.Clear(character)
		Knockback.Apply(
			character,
			payload.hitId,
			payload.launchVelocity,
			if typeof(payload.angularVelocity) == "Vector3"
				then payload.angularVelocity
				else Vector3.zero,
			numberOr(payload.controlSeconds, Equipment.presentationDefaults.launchControlSeconds),
			numberOr(
				payload.maximumReactionSeconds,
				Equipment.presentationDefaults.maximumReactionSeconds
			),
			numberOr(
				payload.landingRecoverySeconds,
				Equipment.presentationDefaults.landingRecoverySeconds
			),
			function()
				PresentationBus.Fire("Landed", character, nil, payload.hitId)
			end
		)
	end

	lifecycleTrove:Connect(combatReaction.OnClientEvent, function(payload: unknown)
		applyLaunch(payload)
	end)

	local function createCombatButtons()
		if not UserInputService.TouchEnabled then
			return
		end
		local view = combatView
		assert(view, "[CombatController.Input] Combat action view must be bound before Start")
		local root = view.root :: Frame
		local attackButton = view.attackButton :: ImageButton
		local shieldButton = view.shieldButton :: ImageButton
		local isShieldButtonHeld = false
		local shieldPress: InputObject? = nil
		local function getButtonAvailability(): (boolean, boolean, boolean)
			local character = getCharacter()
			local isReady = character ~= nil and character:GetAttribute("CombatReady") == true
			local rightProfile = character and getProfile(character, "Right")
			local leftProfile = character and getProfile(character, "Left")
			local canAttack = isReady
				and rightProfile
				and rightProfile.kind == "PrimaryWeapon"
				and getEquipmentModel(character :: Model, "Right") ~= nil
				and isFullyLowered(character :: Model)
				and not isSwingLocked(character :: Model)
				and os.clock() - lastAttackAt
					>= (rightProfile.cooldownSeconds or Equipment.presentationDefaults.cooldownSeconds)
			local stamina = localPlayer:GetAttribute("CombatStamina")
			if canAttack and rightProfile then
				canAttack = type(stamina) == "number" and stamina >= (rightProfile.staminaCost or 0)
			end
			local canGuard = isReady
				and leftProfile
				and leftProfile.kind == "Shield"
				and getEquipmentModel(character :: Model, "Left") ~= nil
				and isFullyLowered(character :: Model)
				and not isSwingLocked(character :: Model)
				and hasGuardStamina(leftProfile)
				and not isShieldButtonHeld
			return isReady, canAttack == true, canGuard == true
		end

		lifecycleTrove:Connect(attackButton.Activated, function()
			if not ModalState.AnyOpen() then
				local character = getCharacter()
				local _, canAttack = getButtonAvailability()
				if character and canAttack then
					attack(character)
				end
			end
		end)
		local function lowerShieldButton()
			local press = shieldPress
			if not press then
				return
			end
			isShieldButtonHeld = false
			shieldPress = nil
			releaseGuard(press.UserInputType)
		end
		lifecycleTrove:Connect(shieldButton.InputBegan, function(input: InputObject)
			if
				input.UserInputType ~= Enum.UserInputType.Touch
				and input.UserInputType ~= Enum.UserInputType.MouseButton1
			then
				return
			end
			if isShieldButtonHeld or ModalState.AnyOpen() then
				return
			end
			local character = getCharacter()
			local _, _, canGuard = getButtonAvailability()
			if character and canGuard then
				isShieldButtonHeld = true
				shieldPress = input
				beginGuard(character, input.UserInputType)
			end
		end)
		lifecycleTrove:Connect(UserInputService.InputEnded, function(input: InputObject)
			if input == shieldPress then
				lowerShieldButton()
			end
		end)
		lifecycleTrove:Connect(UserInputService.WindowFocusReleased, lowerShieldButton)
		local isModalOpen = ModalState.AnyOpen()
		local disconnectModal = ModalState.OnChanged(function(isOpen: boolean)
			isModalOpen = isOpen
			if isOpen then
				lowerShieldButton()
			end
		end)
		lifecycleTrove:Add(function()
			disconnectModal()
		end)
		local elapsed = 0
		lifecycleTrove:Connect(RunService.Heartbeat, function(deltaTime: number)
			elapsed += deltaTime
			if elapsed < 0.1 then
				return
			end
			elapsed = 0
			local isReady, canAttack, canGuard = getButtonAvailability()
			root.Visible = isReady and not isModalOpen
			attackButton.Interactable = canAttack and not isModalOpen
			shieldButton.Interactable = (canGuard or isShieldButtonHeld) and not isModalOpen
			view.setActionState(canAttack, canGuard, isGuardRequested)
			view.relayout()
		end)
		view.relayout()
	end

	-- Observe right-click without consuming Roblox's camera drag.
	local function isDesktopGuard(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton2
			or input.KeyCode == Enum.KeyCode.F
	end

	lifecycleTrove:Connect(
		UserInputService.InputBegan,
		function(input: InputObject, wasGameProcessed: boolean)
			if wasGameProcessed or UserInputService:GetFocusedTextBox() or ModalState.AnyOpen() then
				return
			end
			local character = getCharacter()
			if not character then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				attack(character)
			elseif isDesktopGuard(input) then
				beginGuard(character, input.UserInputType)
			end
		end
	)

	lifecycleTrove:Connect(UserInputService.InputEnded, function(input: InputObject)
		if isDesktopGuard(input) then
			releaseGuard(input.UserInputType)
		end
	end)
	lifecycleTrove:Connect(UserInputService.WindowFocusReleased, function()
		endGuard(getCharacter(), true)
	end)
	local disconnectGuardModal = ModalState.OnChanged(function(isOpen: boolean)
		if isOpen then
			endGuard(getCharacter(), true)
		end
	end)
	lifecycleTrove:Add(function()
		disconnectGuardModal()
	end)

	local function bindCharacter(character: Model)
		if
			not isRunning
			or generation ~= currentGeneration
			or localPlayer.Character ~= character
		then
			return
		end
		characterTrove:Clean()
		isGuardRequested = false
		guardPhase = "Lowered"
		activeGuardSequence = nil
		activeGuardSelection = nil
		hasGuardAcknowledgement = false
		table.clear(guardHolds)
		guardToken += 1
		stopGuardTracks(0)
		clearActiveAttack()
		if activeTransitionTrack then
			activeTransitionTrack:Stop(0)
		end
		activeTransitionTrack = nil
		lastAttackAt = -math.huge
		attackLockedUntil = 0
		local wasCombatReady = character:GetAttribute("CombatReady") == true
		characterTrove:Connect(character:GetAttributeChangedSignal("CombatReady"), function()
			local isCombatReady = character:GetAttribute("CombatReady") == true
			if isCombatReady ~= wasCombatReady then
				wasCombatReady = isCombatReady
				playCombatTransition(character, isCombatReady)
			end
		end)
		local wasShieldGuarding = character:GetAttribute("ShieldGuarding") == true
		characterTrove:Connect(character:GetAttributeChangedSignal("ShieldGuarding"), function()
			local isShieldGuarding = character:GetAttribute("ShieldGuarding") == true
			if wasShieldGuarding and not isShieldGuarding and isGuardRequested then
				endGuard(character, true)
			end
			wasShieldGuarding = isShieldGuarding
		end)
		local function synchronizeGuard()
			local sequence = activeGuardSequence
			if not sequence or localPlayer.Character ~= character then
				return
			end
			if character:GetAttribute("GuardRejectedSequence") == sequence then
				endGuard(character, true)
				return
			end
			if character:GetAttribute("GuardSequence") ~= sequence then
				return
			end
			local serverPhase = character:GetAttribute("GuardPhase")
			if serverPhase == "Raising" or serverPhase == "Guarding" then
				hasGuardAcknowledgement = true
				if serverPhase == "Guarding" and isGuardRequested then
					guardPhase = "Guarding"
				end
			elseif serverPhase == "Lowering" then
				hasGuardAcknowledgement = true
				endGuard(character, true)
			elseif serverPhase == "Lowered" and hasGuardAcknowledgement then
				table.clear(guardHolds)
				isGuardRequested = false
				guardPhase = "Lowered"
				activeGuardSelection = nil
				guardToken += 1
				stopGuardTracks(0.05)
				hasGuardAcknowledgement = false
			end
		end
		for _, attribute in { "GuardPhase", "GuardSequence", "GuardRejectedSequence" } do
			characterTrove:Connect(character:GetAttributeChangedSignal(attribute), synchronizeGuard)
		end
		for _, attribute in
			{
				"LeftEquipped",
				"LeftEquipmentInstanceId",
				"LeftEquipmentFinishId",
				"RightEquipped",
				"RightEquipmentInstanceId",
				"RightEquipmentFinishId",
			}
		do
			characterTrove:Connect(character:GetAttributeChangedSignal(attribute), function()
				clearActiveAttack()
				endGuard(character, true)
			end)
		end
		-- Mounts can be replaced/removed before their identity attributes replicate. Prediction
		-- must not keep using the old objects; cleanup never resets action deadlines or sequences.
		characterTrove:Connect(RunService.Heartbeat, function()
			local attackSelection = activeAttackSelection
			if
				attackSelection
				and (
					localPlayer.Character ~= character
					or not EquipmentSelection.IsCurrent(character, attackSelection)
				)
			then
				clearActiveAttack()
			end
			local guardSelection = activeGuardSelection
			if isGuardRequested and guardSelection then
				isCurrentGuard(character, guardToken, guardSelection)
			end
		end)
	end

	lifecycleTrove:Connect(localPlayer.CharacterRemoving, function(character: Model)
		characterTrove:Clean()
		clearActiveAttack()
		endGuard(character, false)
		stopGuardTracks(0)
		activeGuardSelection = nil
	end)
	lifecycleTrove:Connect(localPlayer.CharacterAdded, bindCharacter)
	if localPlayer.Character then
		lifecycleTrove:Add(task.defer(bindCharacter, localPlayer.Character))
	end
	lifecycleTrove:Add(task.defer(createCombatButtons))

	stopImpl = function()
		endGuard(getCharacter(), false)
		isGuardRequested = false
		guardToken += 1
		Knockback.ClearAll()
		ShieldSlide.ClearAll()
		if activeTransitionTrack then
			activeTransitionTrack:Stop(0)
			activeTransitionTrack:Destroy()
			activeTransitionTrack = nil
		end
		clearActiveAttack()
		stopGuardTracks(0)
		activeGuardSelection = nil
		lifecycleTrove:Destroy()
	end
end

function Input.Stop()
	isRunning = false
	generation += 1
	if stopImpl then
		stopImpl()
		stopImpl = nil
	end
end

return Input
