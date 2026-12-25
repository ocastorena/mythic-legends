--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/Input

local Input = {}
local stopImpl: (() -> ())?
local Types = require(script.Parent.Parent.Parent.Types)
local SharedTypes = require(game:GetService("ReplicatedStorage").Shared.Types)
local runtime = require(game:GetService("ReplicatedStorage").Shared.Configurations.CombatRuntime)
local guard = runtime.guard
local chain = runtime.swordChain
local swordSpeed = runtime.swordPlaybackSpeed
local AttackTap = require(script.Parent.AttackTap)
local AttackRecovery = require(script.Parent.AttackRecovery)
local GuardBuffer = require(script.Parent.GuardBuffer)
local Gamepad = require(script.Parent.Gamepad)
local SwordAim = require(script.Parent.SwordAim)
local SwordSweep = require(script.Parent.SwordSweep)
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
	local GuiService = game:GetService("GuiService")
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
	local LaunchMotion = require(script.Parent.LaunchMotion)
	local MeleeHitbox = require(script.Parent.MeleeHitbox)
	local HitStop = require(script.Parent.HitStop)
	local HitFreeze = require(script.Parent.HitFreeze)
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

	-- Maintain contact density when the blade covers more arc in a frame.
	local BLADE_SWEEP_SAMPLES = math.ceil(6 * swordSpeed)
	local HITBOX_PADDING = Vector3.new(0.1, 0.1, 0.1)

	local TRANSITION_ANIMATIONS = table.freeze({ sheath = "", unsheath = "" })

	local animationCache: { [string]: Animation } = {}
	local nextAttackAt = 0
	local attackLockedUntil = 0
	local serverUnlockAt: number? = nil
	local nextSwingSequence = 0
	local activeTransitionTrack: AnimationTrack? = nil
	local activeAttackTrack: AnimationTrack? = nil
	local activeAttackSelection: EquipmentSelection.Selection? = nil
	local attackToken = 0
	type Jump = { humanoid: Humanoid, used: boolean }
	local jump: Jump? = nil
	local slamming = false
	local queuedOpener: {
		selection: EquipmentSelection.Selection,
		expiresAt: number,
		move: "Slam" | "Opener",
	}? =
		nil
	local releasedGuardAt: number? = nil
	local link: {
		sequence: number,
		selection: EquipmentSelection.Selection,
		startedAt: number,
		accepted: boolean,
		canBlendOut: boolean,
		move: "Opener" | "Sweep",
		buffered: SharedTypes.SwordMove?,
	}? =
		nil
	local isGuardRequested = false
	local guardPhase = "Lowered"
	local nextGuardSequence = 0
	local activeGuardSequence: number? = nil
	local waitForLowerUntil = 0
	local hasGuardAcknowledgement = false
	type GuardHold = InputObject | "Gamepad"
	type GuardSource = Enum.UserInputType | "Gamepad"
	local guardHolds: { [GuardSource]: GuardHold } = {}
	local pendingGuard: GuardBuffer.Pending? = nil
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
		guardSpeed: number?,
		move: SharedTypes.SwordMove?,
		aimYaw: number?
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
		if aimYaw then
			track:SetAttribute("SwordAimYaw", aimYaw)
		end
		if move then
			local blend = if move == "Opener" then 0.08 else 0.04
			track:Play(blend / swordSpeed, SwordSweep.Weight(move), swordSpeed)
		elseif guardSpeed then
			-- Keep the authored markers and Animator replication. GuardAnimation owns
			-- the full R15 pose, so the timing track contributes negligible weight.
			track:Play(guard.raiseBlendSeconds, 0.001, guardSpeed)
		else
			track:Play(0.08)
		end
		return track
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
		slamming = false
		link = nil
		queuedOpener = nil
		releasedGuardAt = nil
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

	local function isFullyLowered(character: Model): boolean
		local serverPhase = character:GetAttribute("GuardPhase")
		return guardPhase == "Lowered"
			and (serverPhase == nil or serverPhase == "Lowered")
			and character:GetAttribute("ShieldGuarding") ~= true
	end

	local function canInfluence(character: Model): boolean
		return isFullyLowered(character)
			and not GuiService.MenuIsOpen
			and not UserInputService:GetFocusedTextBox()
			and not ModalState.AnyOpen()
			and not (
				character:GetAttribute("CombatEffectKind") == "Root"
				and character:GetAttribute("CombatEffectPhase") == "Active"
			)
	end

	local function shieldStrength(): number
		local strength = localPlayer:GetAttribute("ShieldStrength")
		return if type(strength) == "number" then strength else 0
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

	local function clearGuardIntent()
		pendingGuard = nil
		table.clear(guardHolds)
	end

	local function discardBufferedInput()
		-- A new hit or lost landing invalidates intent, not an already accepted
		-- attack, its contacts or the normal cooldown.
		link = nil
		queuedOpener = nil
		releasedGuardAt = nil
		if pendingGuard then
			clearGuardIntent()
		end
	end

	local function endGuard(character: Model?, shouldPlayLower: boolean)
		clearGuardIntent()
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
		waitForLowerUntil = lowerStartedAt + lowerTimeout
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

	local function guardSource(input: GuardHold): GuardSource
		return if input == "Gamepad" then "Gamepad" else input.UserInputType
	end

	local function releaseGuard(input: GuardHold, cancelled: boolean?)
		local source = guardSource(input)
		if guardHolds[source] ~= input then
			return
		end
		guardHolds[source] = nil
		if not next(guardHolds) then
			if
				isGuardRequested
				and not cancelled
				and (input == "Gamepad" or input.UserInputState == Enum.UserInputState.End)
			then
				releasedGuardAt = os.clock()
			end
			endGuard(getCharacter(), true)
		end
	end

	local function readyShield(character: Model): EquipmentSelection.Selection?
		if
			character:GetAttribute("CombatReady") ~= true
			or HitFreeze.Receiving(character)
			or Knockback.Phase(character) == "Flight"
			or GuiService.MenuIsOpen
			or UserInputService:GetFocusedTextBox()
			or ModalState.AnyOpen()
			or not GuardBuffer.InWindow(os.clock(), attackLockedUntil)
		then
			return nil
		end
		local selection = EquipmentSelection.Resolve(character, "Left")
		if not selection or shieldStrength() < 1 then
			return nil
		end
		return selection
	end

	local function hasRecovered(character: Model): boolean
		if HitFreeze.Active(character) or Knockback.Phase(character) then
			return false
		end
		local deadline = serverUnlockAt
		-- A quick release can finish locally before the first server phase arrives.
		if
			activeGuardSequence
			and os.clock() < waitForLowerUntil
			and character:GetAttribute("GuardSequence") ~= activeGuardSequence
			and character:GetAttribute("GuardRejectedSequence") ~= activeGuardSequence
		then
			return false
		end
		return isFullyLowered(character)
			and GuardBuffer.Recovered(
				attackLockedUntil - os.clock(),
				activeAttackTrack ~= nil and activeAttackTrack.IsPlaying,
				character:GetAttribute("SwingLocked") == true,
				if deadline then deadline - workspace:GetServerTimeNow() else nil
			)
	end

	local function beginGuard(character: Model, selection: EquipmentSelection.Selection)
		pendingGuard = nil
		local profile = selection.item.profile

		stopGuardTracks(0.04)
		clearActiveAttack()
		activeGuardSelection = selection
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
		local function abandonRaise()
			if guardToken == expectedToken and guardPhase == "Raising" then
				endGuard(character, true)
			end
		end
		local confirmationTimeout =
			GuardBuffer.ConfirmationTimeout(raiseTimeout, localPlayer:GetNetworkPing())
		delayGuard(raiseTimeout, function()
			if guardToken ~= expectedToken or guardPhase ~= "Raising" then
				return
			end
			if hasTransitioned and confirmationTimeout > raiseTimeout then
				delayGuard(confirmationTimeout - raiseTimeout, abandonRaise)
			else
				abandonRaise()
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

	local function pressGuard(character: Model, input: GuardHold)
		local source = guardSource(input)
		if guardHolds[source] then
			return
		end
		if isGuardRequested or pendingGuard then
			guardHolds[source] = input
			return
		end
		local selection = readyShield(character)
		if not selection then
			return
		end
		-- Drop only an unsent follow-up. Keep the accepted swing, contacts and recovery intact.
		link = nil
		queuedOpener = nil
		releasedGuardAt = nil
		guardHolds[source] = input
		if hasRecovered(character) then
			beginGuard(character, selection)
		else
			pendingGuard = GuardBuffer.Queue(selection, os.clock())
		end
	end

	local function updateGuardInput(character: Model)
		-- Cancellation and off-button releases must beat a queued raise on this frame.
		for _, input in guardHolds do
			if input == "Gamepad" then
				continue
			end
			if
				input.UserInputState == Enum.UserInputState.End
				or input.UserInputState == Enum.UserInputState.Cancel
			then
				releaseGuard(input)
			end
		end
		local pending = pendingGuard
		if not pending then
			return
		end
		if not GuardBuffer.CanWait(pending, os.clock(), readyShield(character)) then
			clearGuardIntent()
		elseif hasRecovered(character) then
			beginGuard(character, pending.selection)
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

	-- The reply only unlocks this exact link. A late reply cannot start a new attack.
	lifecycleTrove:Connect(
		startAttack.OnClientEvent,
		function(character, sequence, _followUp, unlockAt, move)
			if
				character == getCharacter()
				and sequence == nextSwingSequence
				and type(unlockAt) == "number"
			then
				serverUnlockAt = unlockAt
			end
			local prior = link
			if
				prior
				and move == prior.move
				and sequence == prior.sequence
				and prior.selection.character == character
			then
				prior.accepted = true
			end
		end
	)

	local function readyWeapon(character: Model): EquipmentSelection.Selection?
		if
			pendingGuard
			or isGuardRequested
			or HitFreeze.Receiving(character)
			or Knockback.Phase(character) == "Flight"
			or character:GetAttribute("CombatReady") ~= true
			or GuiService.MenuIsOpen
			or UserInputService:GetFocusedTextBox()
			or ModalState.AnyOpen()
		then
			return nil
		end
		return EquipmentSelection.Resolve(character, "Right")
	end

	local function getReadyWeapon(
		character: Model,
		buffered: boolean
	): (EquipmentSelection.Selection?, ("Start" | "Queue" | "Follow")?)
		if queuedOpener then
			return nil, nil
		end
		local selection = readyWeapon(character)
		if not selection then
			return nil, nil
		end
		local now = os.clock()
		local prior = link
		if prior and now > prior.startedAt + chain.expiresSeconds then
			link = nil
			prior = nil
		end
		if prior then
			if (prior.buffered ~= nil) ~= buffered or not isFullyLowered(character) then
				return nil, nil
			end
			if not EquipmentSelection.Same(prior.selection, selection) then
				link = nil
				return nil, nil
			end
			return selection, "Follow"
		end
		-- An expired follow-up can never become a fresh attack.
		if buffered then
			return nil, nil
		end
		local decision = AttackRecovery.Decide(
			now,
			nextAttackAt,
			hasRecovered(character),
			releasedGuardAt,
			Knockback.Phase(character) == "Landing" and isFullyLowered(character)
		)
		return if decision then selection else nil, decision
	end

	local function attack(character: Model, buffered: boolean, queuedMove: ("Slam" | "Opener")?)
		local selection, action = getReadyWeapon(character, buffered)
		if not selection then
			-- A queued cut cannot wait for guard to end.
			if buffered then
				link = nil
			end
			return
		end
		local fresh: "Slam" | "Opener" = queuedMove
			or (if jump and not jump.used then "Slam" else "Opener")
		if action == "Queue" then
			local lowering = releasedGuardAt ~= nil and not isFullyLowered(character)
			queuedOpener = {
				move = fresh,
				selection = selection,
				expiresAt = AttackRecovery.QueueDeadline(
					os.clock(),
					if lowering then waitForLowerUntil else nil
				),
			}
			return
		end
		local prior = link
		-- Choose on the press. A buffered ground cut must not turn into a plunge on takeoff.
		local move: SharedTypes.SwordMove = if prior and prior.buffered
			then prior.buffered
			elseif not prior or fresh == "Slam" then fresh
			elseif prior.move == "Opener" then "Sweep"
			else "Finisher"
		if
			prior
			and (
				not prior.accepted
				or os.clock() < prior.startedAt + chain.followUpSeconds
				or HitFreeze.Active(character)
				or (not prior.canBlendOut and activeAttackTrack and activeAttackTrack.IsPlaying)
			)
		then
			-- Keep one press per link while the previous swing finishes.
			prior.buffered = move
			return
		end
		local profile, weapon, hitbox = selection.item.profile, selection.model, selection.hitbox
		local now = os.clock()
		nextAttackAt = now
			+ (profile.cooldownSeconds or Equipment.presentationDefaults.cooldownSeconds)
		attackLockedUntil = now
			+ (profile.swingDurationSeconds or Equipment.presentationDefaults.swingDurationSeconds)
		serverUnlockAt = nil
		clearActiveAttack()
		activeAttackSelection = selection
		local currentToken = attackToken
		nextSwingSequence += 1
		local sequence = nextSwingSequence
		local plunge = if move == "Slam" then jump else nil
		if plunge then
			slamming = true
			plunge.used = true
		elseif move == "Opener" or move == "Sweep" then
			link = {
				move = move,
				sequence = sequence,
				selection = selection,
				startedAt = now,
				accepted = false,
				canBlendOut = false,
				buffered = nil,
			}
		end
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

		local reported: { [number]: Model } = {}
		local glanced: { [Model]: boolean } = {}
		local pending: { [Model]: MeleeHitbox.TargetContact } = {}
		-- A simultaneous hit may win on the server before immunity replicates.
		-- Match the response to the original blade point on this swing only.
		activeAttackTrove:Connect(reportHit.OnClientEvent, function(source, swing, target)
			local hit = pending[target]
			if
				source ~= character
				or swing ~= sequence
				or not hit
				or not isCurrentAttack()
				or os.clock() >= attackLockedUntil
				or not Players:GetPlayerFromCharacter(hit.character)
			then
				return
			end
			pending[target] = nil
			PresentationBus.Fire("ImmuneContact", target, sequence, hit.userId, hit.point)
		end)
		local function reportContact(hit: MeleeHitbox.TargetContact)
			if hit.immune then
				-- A glance consumes neither the report nor an eligible hit later in this window.
				glanced[hit.character] = true
				PresentationBus.Fire("ImmuneContact", hit.character, nil, hit.userId, hit.point)
				return
			end
			-- A single quiet tap and glint keep a crowded swing from sounding
			-- like multiple confirmed hits before the server replies.
			if next(reported) == nil then
				PresentationBus.Fire(
					"LocalContact",
					hit.character,
					profile.impactSoundId,
					hit.point
				)
			end
			reported[hit.userId] = hit.character
			pending[hit.character] = hit
			local hitReport: SharedTypes.CombatHitReport = {
				sequence = sequence,
				character = character,
				targetUserId = hit.userId,
				targetCharacter = hit.character,
			}
			reportHit:FireServer(hitReport)
		end

		-- Activation is charged by the server immediately, including a swing that misses.
		local aimYaw = if move ~= "Opener"
			then nil
			else SwordAim.Choose(character, profile.reachStuds or 0)
		local attackRequest: SharedTypes.CombatAttackRequest = {
			previousSequence = if prior then prior.sequence else nil,
			slam = if move == "Slam" then true else nil,
			sequence = sequence,
			character = character,
			aimYaw = aimYaw,
		}
		startAttack:FireServer(attackRequest)
		local track = playAnimation(
			character,
			profile.animationId,
			Enum.AnimationPriority.Action,
			nil,
			move,
			aimYaw
		)
		if not isCurrentAttack() then
			if track then
				track:Stop(0)
			end
			return
		end
		activeAttackTrack = track
		if not track then
			-- No visible swing to sample. The confirmed cooldown still applies.
			clearActiveAttack()
			return
		end
		track.Looped = false
		BladeTrail.Watch(activeAttackTrove, character, track, selection, move)
		local contact = activeAttackTrove:Extend()
		local markers = if move == "Opener" then profile.hitMarkers else nil
		local startTime: number
		local endTime: number
		if move ~= "Opener" then
			startTime, endTime = SwordSweep.Window(move)
		else
			startTime = if markers
				then markers.startSeconds
				else profile.hitStartFallbackSeconds
					or Equipment.presentationDefaults.hitStartFallbackSeconds
			endTime = if markers
				then markers.endSeconds
				else startTime
					+ (
						profile.contactWindowSeconds
						or Equipment.presentationDefaults.contactWindowSeconds
					)
		end
		HitStop.Bind(
			activeAttackTrove,
			track,
			sequence,
			reported,
			character,
			endTime,
			attackLockedUntil
		)
		local drawing = markers ~= nil
		if drawing then
			track:AdjustSpeed(swordSpeed * runtime.swordOpener.drawSpeed)
		end
		local started = false
		local ended = false
		local previousTime = 0
		local previousGrip = selection.primaryPart.CFrame
		local gripToHitbox = previousGrip:ToObjectSpace(hitbox.CFrame)
		local previousPoses = MeleeHitbox.NewPoses()
		local currentPoses = MeleeHitbox.NewPoses()
		MeleeHitbox.Capture(previousPoses, character, reported, glanced)

		local function closeContactWindow()
			contact:Clean()
		end

		contact:Connect(track.Stopped, closeContactWindow)
		if markers then
			contact:Connect(track:GetMarkerReachedSignal("SwingSound"), playSwingSound)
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
			if
				drawing
				and currentTime >= runtime.swordOpener.drawEndSeconds
				and not HitFreeze.Active(character)
			then
				drawing = false
				track:AdjustSpeed(swordSpeed)
			end
			local currentGrip = selection.primaryPart.CFrame
			MeleeHitbox.Capture(currentPoses, character, reported, glanced)
			if not markers and currentTime >= startTime and not started then
				started = true
				if plunge and jump == plunge and not Knockback.Phase(character) then
					local root = plunge.humanoid.RootPart
					if root and not root.Anchored then
						-- Change only the attacker's descent. Never brake a faster fall.
						local delta = -runtime.swordSlam.descentSpeed
							- root.AssemblyLinearVelocity.Y
						if delta < 0 then
							root:ApplyImpulse(Vector3.yAxis * delta * root.AssemblyMass)
						end
					end
				end
				playSwingSound()
			end
			if started then
				local startGrip, endGrip, firstAlpha, lastAlpha = MeleeHitbox.ClipSweep(
					previousGrip,
					currentGrip,
					previousTime,
					currentTime,
					startTime,
					endTime
				)
				if startGrip and endGrip then
					local hits = MeleeHitbox.FindContacts({
						attacker = localPlayer,
						character = character,
						hitbox = hitbox,
						startGrip = startGrip,
						endGrip = endGrip,
						gripToHitbox = gripToHitbox,
						samples = BLADE_SWEEP_SAMPLES,
						padding = HITBOX_PADDING,
						previous = previousPoses,
						current = currentPoses,
						firstAlpha = firstAlpha,
						lastAlpha = lastAlpha,
						requireLineOfSight = profile.requireLineOfSight == true,
					})
					for _, hit in hits do
						reportContact(hit)
					end
				end
			end
			if ended or currentTime >= endTime then
				-- Blend out a miss only after sampling the entire blade arc.
				-- Reported contacts keep the track for confirmation and hit-stop.
				if link and link.sequence == sequence and not next(reported) then
					link.canBlendOut = true
				end
				closeContactWindow()
				return
			end
			previousGrip = currentGrip
			previousTime = currentTime
			previousPoses, currentPoses = currentPoses, previousPoses
		end)
	end

	local function numberOr(value: unknown, fallback: number): number
		return if type(value) == "number" or type(value) == "string"
			then tonumber(value) or fallback
			else fallback
	end

	-- Launches and slides share one increasing server hit ID. Check it before
	-- either handler can cancel a newer reaction of the other kind.
	local lastReactionId = 0
	local function applyLaunch(rawPayload: unknown)
		if type(rawPayload) ~= "table" then
			return
		end
		local payload = rawPayload :: { [string]: unknown }
		if
			type(payload.hitId) ~= "number"
			or payload.hitId % 1 ~= 0
			or payload.hitId <= lastReactionId
			or typeof(payload.launchVelocity) ~= "Vector3"
			or (payload.reactionType ~= "ShieldSlide" and payload.reactionType ~= "Launch")
		then
			return
		end
		local character = getCharacter()
		if not character or payload.character ~= character then
			return
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		local facing = LaunchMotion.Facing(root.CFrame)
		lastReactionId = payload.hitId
		local launchVelocity = payload.launchVelocity
		local blocked = payload.reactionType == "ShieldSlide"
		Knockback.Clear(character)
		ShieldSlide.Clear(character)
		if not blocked then
			jump = nil
			if slamming then
				clearActiveAttack()
			end
			discardBufferedInput()
		end
		local function react()
			if payload.hitId ~= lastReactionId or getCharacter() ~= character then
				return
			end
			if blocked then
				ShieldSlide.Apply(
					character,
					launchVelocity,
					numberOr(
						payload.slideDurationSeconds,
						Equipment.presentationDefaults.slideDurationSeconds
					)
				)
				return
			end
			Knockback.Apply(
				character,
				launchVelocity,
				facing,
				numberOr(
					payload.controlSeconds,
					Equipment.presentationDefaults.launchControlSeconds
				),
				numberOr(
					payload.maximumReactionSeconds,
					Equipment.presentationDefaults.maximumReactionSeconds
				),
				numberOr(
					payload.landingRecoverySeconds,
					Equipment.presentationDefaults.landingRecoverySeconds
				),
				canInfluence,
				discardBufferedInput,
				function(hard: boolean)
					PresentationBus.Fire("Landed", character, nil, payload.hitId, hard)
				end
			)
		end
		-- The owner begins the full reaction only after the paired hold ends.
		if not HitFreeze.Hold(characterTrove, character, react) then
			react()
		end
	end

	lifecycleTrove:Connect(combatReaction.OnClientEvent, function(payload: unknown)
		applyLaunch(payload)
	end)

	local buttonsTrove = lifecycleTrove:Extend()
	local touchActive = false
	local function setTouchEnabled(enabled: boolean)
		if enabled == touchActive then
			return
		end
		local view = combatView
		assert(view, "[CombatController.Input] Combat action view must be bound before Start")
		touchActive = enabled
		buttonsTrove:Clean()
		view.setTouchEnabled(enabled)
		if not enabled then
			local touch = guardHolds[Enum.UserInputType.Touch]
			if touch then
				releaseGuard(touch)
			end
			return
		end
		local root = view.root :: Frame
		local shieldButton = view.shieldButton :: ImageButton
		buttonsTrove:Connect(shieldButton.InputBegan, function(input: InputObject)
			local character = getCharacter()
			if
				character
				and (
					input.UserInputType == Enum.UserInputType.Touch
					or input.UserInputType == Enum.UserInputType.MouseButton1
				)
			then
				pressGuard(character, input)
			end
		end)

		-- Observe holds each frame. Mount lookup and jump-button layout can run less often.
		local elapsed = runtime.stateStepSeconds
		local shield: EquipmentSelection.Selection? = nil
		buttonsTrove:Connect(RunService.Heartbeat, function(deltaTime: number)
			local character = getCharacter()
			elapsed += deltaTime
			if
				not character
				or character:GetAttribute("CombatReady") ~= true
				or ModalState.AnyOpen()
			then
				root.Visible = false
				shield = nil
				return
			end
			if elapsed >= runtime.stateStepSeconds or not root.Visible then
				elapsed = 0
				shield = EquipmentSelection.Resolve(character, "Left")
				view.relayout()
			end
			root.Visible = true
			local state: Types.GuardButtonState = "Unavailable"
			local mounted = shield
			local strength = shieldStrength()
			local capacity = if mounted then mounted.item.profile.shieldCapacity or 0 else 0
			if
				isGuardRequested
				and guardPhase == "Guarding"
				and character:GetAttribute("GuardSequence") == activeGuardSequence
				and character:GetAttribute("ShieldGuarding") == true
			then
				state = "Guarding"
			elseif pendingGuard or isGuardRequested then
				state = "Pending"
			elseif
				mounted
				and mounted.character == character
				and Knockback.Phase(character) ~= "Flight"
				and strength >= 1
				and GuardBuffer.InWindow(os.clock(), attackLockedUntil)
			then
				state = "Ready"
			end
			shieldButton.Interactable = state ~= "Unavailable"
			view.setActionState(state, strength, capacity)
		end)
		view.relayout()
	end

	AttackTap.Bind(lifecycleTrove, function()
		local character = getCharacter()
		return character ~= nil and getReadyWeapon(character, false) ~= nil
	end, function()
		local character = getCharacter()
		if character then
			attack(character, false)
		end
	end)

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
				attack(character, false)
			elseif isDesktopGuard(input) then
				pressGuard(character, input)
			end
		end
	)

	lifecycleTrove:Connect(UserInputService.InputEnded, function(input: InputObject)
		releaseGuard(input)
	end)
	Gamepad.Bind(lifecycleTrove, function()
		local character = getCharacter()
		if character then
			attack(character, false)
		end
	end, function()
		local character = getCharacter()
		if character then
			pressGuard(character, "Gamepad")
		end
	end, function(cancelled)
		releaseGuard("Gamepad", cancelled)
	end)
	local function cancelActions()
		discardBufferedInput()
		endGuard(getCharacter(), true)
	end
	lifecycleTrove:Connect(UserInputService.WindowFocusReleased, cancelActions)
	lifecycleTrove:Connect(UserInputService.TextBoxFocused, cancelActions)
	lifecycleTrove:Connect(GuiService.MenuOpened, cancelActions)
	local disconnectGuardModal = ModalState.OnChanged(function(isOpen: boolean)
		if isOpen then
			cancelActions()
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
		jump = nil
		local function observeHumanoid(child: Instance)
			if not child:IsA("Humanoid") then
				return
			end
			characterTrove:Connect(child.StateChanged, function(_, state)
				if
					state == Enum.HumanoidStateType.Jumping
					and not HitFreeze.Receiving(character)
					and not Knockback.Phase(character)
				then
					jump = { humanoid = child, used = false }
				elseif state ~= Enum.HumanoidStateType.Freefall and jump then
					jump = nil
					if link and link.buffered == "Slam" then
						link.buffered = nil
					end
					if queuedOpener and queuedOpener.move == "Slam" then
						queuedOpener = nil
					end
				end
			end)
		end
		characterTrove:Connect(character.ChildAdded, observeHumanoid)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			observeHumanoid(humanoid)
		end
		isGuardRequested = false
		guardPhase = "Lowered"
		activeGuardSequence = nil
		activeGuardSelection = nil
		hasGuardAcknowledgement = false
		clearGuardIntent()
		guardToken += 1
		stopGuardTracks(0)
		clearActiveAttack()
		if activeTransitionTrack then
			activeTransitionTrack:Stop(0)
		end
		activeTransitionTrack = nil
		nextAttackAt = 0
		attackLockedUntil = 0
		serverUnlockAt = nil
		local wasCombatReady = character:GetAttribute("CombatReady") == true
		characterTrove:Connect(character:GetAttributeChangedSignal("CombatReady"), function()
			local isCombatReady = character:GetAttribute("CombatReady") == true
			if isCombatReady ~= wasCombatReady then
				wasCombatReady = isCombatReady
				playCombatTransition(character, isCombatReady)
			end
		end)
		local function synchronizeGuard()
			local sequence = activeGuardSequence
			if not sequence or localPlayer.Character ~= character then
				return
			end
			if character:GetAttribute("GuardRejectedSequence") == sequence then
				queuedOpener = nil
				releasedGuardAt = nil
				if isGuardRequested then
					endGuard(character, true)
				end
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
				if isGuardRequested then
					endGuard(character, true)
				end
			elseif serverPhase == "Lowered" and hasGuardAcknowledgement then
				-- Finishing an older guard must not discard a fresh press during lowering.
				if isGuardRequested then
					clearGuardIntent()
				end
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
			updateGuardInput(character)
			local queued = queuedOpener
			if queued then
				local now = os.clock()
				local weapon = readyWeapon(character)
				if
					now >= queued.expiresAt
					or not weapon
					or not EquipmentSelection.Same(queued.selection, weapon)
				then
					queuedOpener = nil
				elseif now >= nextAttackAt and hasRecovered(character) then
					queuedOpener = nil
					attack(character, false, queued.move)
				end
			end
			local prior = link
			if prior then
				local now = os.clock()
				if now > prior.startedAt + chain.expiresSeconds then
					link = nil
				elseif prior.buffered and now >= prior.startedAt + chain.followUpSeconds then
					attack(character, true)
				end
			end
			local attackSelection = activeAttackSelection or (link and link.selection)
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
		Knockback.Clear(character)
		ShieldSlide.Clear(character)
		clearActiveAttack()
		endGuard(character, false)
		stopGuardTracks(0)
		activeGuardSelection = nil
	end)
	lifecycleTrove:Connect(localPlayer.CharacterAdded, bindCharacter)
	if localPlayer.Character then
		lifecycleTrove:Add(task.defer(bindCharacter, localPlayer.Character))
	end
	-- Some devices deliver the first touch without a TouchEnabled change signal.
	local function syncTouch()
		setTouchEnabled(UserInputService.TouchEnabled)
	end
	lifecycleTrove:Connect(UserInputService:GetPropertyChangedSignal("TouchEnabled"), syncTouch)
	lifecycleTrove:Connect(UserInputService.TouchStarted, function()
		setTouchEnabled(true)
	end)
	lifecycleTrove:Add(task.defer(syncTouch))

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
