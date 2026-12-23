--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/VFX

local ActionPose = require(script.Parent.ActionPose)
local CombatRuntime =
	require(game:GetService("ReplicatedStorage").Shared.Configurations.CombatRuntime)
local landing = CombatRuntime.landing
local impactAudio = CombatRuntime.impactAudio
local ImpactCamera = require(script.Parent.ImpactCamera)
local Motion = require(script.Parent.Parent.Parent.UI.Motion)
local ImpactBurst = require(script.Parent.ImpactBurst)
local LaunchAnimation = require(script.Parent.LaunchAnimation)
local LaunchDust = require(script.Parent.LaunchDust)
local ReactionPose = require(script.Parent.ReactionPose)

local VFX = {}
local stopImpl: (() -> ())?
local isRunning = false
local generation = 0

function VFX.Init(_context: unknown) end

function VFX.Start()
	if isRunning then
		return
	end
	isRunning = true
	generation += 1
	local currentGeneration = generation
	-- All effects are cosmetic; combatImpact carries only server-confirmed outcomes.

	local ContentProvider = game:GetService("ContentProvider")
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local SoundService = game:GetService("SoundService")
	local RunService = game:GetService("RunService")

	local Equipment = require(
		ReplicatedStorage:WaitForChild("Shared")
			:WaitForChild("Configurations")
			:WaitForChild("Equipment")
	)
	local PresentationBus = require(script.Parent.PresentationBus)
	local combatImpact = ReplicatedStorage:WaitForChild("Network")
		:WaitForChild("Combat")
		:WaitForChild("Impact") :: RemoteEvent
	local localPlayer = Players.LocalPlayer
	local Trove = require(ReplicatedStorage.Packages.Trove)
	local lifetime = Trove.new()
	if not isRunning or generation ~= currentGeneration then
		return
	end
	local kick = ImpactCamera.Bind(lifetime)
	local function schedule(seconds: number, callback: () -> ()): thread
		local scheduled = task.delay(seconds, function()
			if isRunning and generation == currentGeneration then
				callback()
			end
			lifetime:Pop(coroutine.running())
		end)
		lifetime:Add(scheduled)
		return scheduled
	end
	local function defer(callback: () -> ())
		schedule(0, callback)
	end

	type Reaction = {
		scope: Trove.Trove,
		hitId: number,
		landed: boolean,
	}

	type ImpactCue = {
		volume: number,
		playbackSpeed: number,
		read maxSeconds: number?,
	}

	type PooledSound = {
		sound: Sound,
		isInUse: boolean,
		token: number,
	}

	local SOUND_POOL_SIZE = 3

	local reactions: { [Model]: Reaction } = {}
	local lastHits: { [Model]: number } = setmetatable({}, { __mode = "k" })
	local soundPools: { [string]: { PooledSound } } = {}

	local function destroyAfter(instance: Instance, seconds: number)
		lifetime:Add(instance)
		schedule(seconds, function()
			lifetime:Remove(instance)
		end)
	end

	local function getEffectPart(character: Model): BasePart?
		for _, name in { "UpperTorso", "Torso", "HumanoidRootPart" } do
			local part = character:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				return part
			end
		end
		return nil
	end

	local function getShieldModel(character: Model): Model?
		local folder = character:FindFirstChild("EquippedEquipment")
		local shield = folder and folder:FindFirstChild("LeftEquipment")
		return if shield and shield:IsA("Model") then shield else nil
	end

	local function preloadImpactSounds()
		local sounds = {}
		for _, profile in Equipment.profiles do
			local soundId = profile.impactSoundId
			if type(soundId) == "string" and soundId ~= "" and not soundPools[soundId] then
				local pool = {}
				soundPools[soundId] = pool
				for _ = 1, SOUND_POOL_SIZE do
					local sound = Instance.new("Sound")
					sound.Name = "CombatImpactSoundPool"
					sound.SoundId = soundId
					sound.Parent = SoundService
					table.insert(pool, { sound = sound, isInUse = false, token = 0 })
					table.insert(sounds, sound)
				end
			end
		end
		if #sounds > 0 then
			pcall(function()
				ContentProvider:PreloadAsync(sounds)
			end)
		end
	end

	defer(preloadImpactSounds)
	ActionPose.Observe(lifetime)

	local function showImpact(
		character: Model,
		attacker: Model?,
		planar: Vector3,
		blocked: boolean,
		involved: boolean
	)
		local part = getEffectPart(character)
		local bubble = character:FindFirstChild("ShieldBubble")
		if blocked then
			local shell = bubble and bubble:FindFirstChild("GuardShell")
			local shield = getShieldModel(character)
			local face = shield and shield:FindFirstChild("ShieldFace", true)
			if shell and shell:IsA("BasePart") then
				part = shell
			elseif face and face:IsA("BasePart") then
				part = face
			end
		end
		if not part then
			return
		end

		ImpactBurst.Play(lifetime, part, attacker, blocked, nil, involved, planar)
		if not involved or Motion.IsReduced() then
			return
		end
		local flash = Instance.new("Highlight")
		flash.Name = if blocked then "ShieldImpactFlash" else "CombatHitFlash"
		flash.Adornee = if blocked then part else character
		flash.DepthMode = Enum.HighlightDepthMode.Occluded
		flash.FillColor = if blocked
			then Color3.fromRGB(85, 222, 255)
			else Color3.fromRGB(255, 169, 49)
		flash.FillTransparency = if blocked then 0.78 else 0.47
		flash.OutlineColor = Color3.fromRGB(255, 251, 228)
		flash.OutlineTransparency = 0.1
		flash.Parent = character
		destroyAfter(flash, 0.105)
	end

	local function playImpactSound(
		position: Vector3,
		soundId: unknown,
		cue: ImpactCue,
		involved: boolean
	)
		if type(soundId) ~= "string" or soundId == "" then
			return
		end
		local entry: PooledSound? = nil
		for _, candidate in ipairs(soundPools[soundId] or {}) do
			if not candidate.isInUse then
				entry = candidate
				break
			end
		end
		local sound = if entry then entry.sound else Instance.new("Sound")
		local soundLifetime = lifetime:Extend()
		if entry then
			entry.isInUse = true
			entry.token += 1
		else
			soundLifetime:Add(sound)
			sound.SoundId = soundId
		end
		local token = entry and entry.token or 0
		sound.Volume = cue.volume
			* (if involved then 1 else CombatRuntime.observerImpact.volumeScale)
		sound.PlaybackSpeed = cue.playbackSpeed
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 7
		sound.RollOffMaxDistance = 60
		-- Keep the sound at contact even if the target flies away or resets.
		local origin = soundLifetime:Add(Instance.new("Attachment"))
		origin.Name = "CombatImpactAudio"
		origin.Parent = workspace.Terrain
		origin.WorldPosition = position
		sound.Parent = origin
		sound.TimePosition = 0.06
		sound:Play()
		local isCleaned = false
		local function cleanup()
			if isCleaned then
				return
			end
			isCleaned = true
			if isRunning and entry and entry.token == token then
				entry.isInUse = false
				sound:Stop()
				sound.TimePosition = 0
				sound.Parent = SoundService
			end
			soundLifetime:Pop(coroutine.running())
			lifetime:Remove(soundLifetime)
		end
		soundLifetime:Connect(sound.Ended, cleanup)
		soundLifetime:Add(task.delay(cue.maxSeconds or 4, cleanup))
	end

	local function startReaction(
		character: Model,
		hitId: number,
		blocked: boolean,
		duration: number,
		exhausted: boolean,
		planar: Vector3,
		involved: boolean
	)
		local root = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not humanoid or duration <= 0 then
			return
		end
		local old = reactions[character]
		if old then
			if hitId <= old.hitId then
				return
			end
			lifetime:Remove(old.scope)
		end
		local scope = lifetime:Extend()
		local state: Reaction = { scope = scope, hitId = hitId, landed = false }
		reactions[character] = state
		local function finish()
			if reactions[character] == state then
				reactions[character] = nil
				lifetime:Remove(scope)
			end
		end
		scope:Connect(character.Destroying, finish)
		scope:Connect(humanoid.Died, finish)
		if blocked then
			ReactionPose.Bind(scope, character, humanoid, root, duration, exhausted, nil)
			schedule(duration, finish)
			return
		end
		local flight = LaunchAnimation.new(planar, Motion.IsReduced())
		ReactionPose.Bind(scope, character, humanoid, root, nil, false, flight)
		local elapsed, fastestDescent = 0, 0
		local previous = root.Position
		local localTarget = character == localPlayer.Character
		local landedAt: number? = nil
		local trail: ((Vector3) -> ())? = nil
		local stopTrail: (() -> ())? = nil
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		params.RespectCanCollide = true
		params.CollisionGroup = root.CollisionGroup
		params.IgnoreWater = true
		local timing = CombatRuntime.launchAnimation

		-- Observe this client's flight once for both the performance and the trail.
		-- A projected floor can guide the turn, but only real support raises dust.
		scope:Connect(RunService.Heartbeat, function(dt: number)
			elapsed += dt
			if not root:IsDescendantOf(workspace) or humanoid.Health <= 0 then
				finish()
				return
			end
			if landedAt then
				if elapsed - landedAt >= 1 then
					finish()
					return
				end
			elseif elapsed >= duration then
				finish()
				return
			end

			local velocity = root.AssemblyLinearVelocity
			local step = dt
			if not localTarget then
				step, velocity =
					LaunchAnimation.ObserveStep(flight, dt, root.Position - previous, velocity)
				previous = root.Position
			end
			if not trail and not state.landed then
				local lifting = localTarget and humanoid.PlatformStand and velocity.Y > 2
				if
					not lifting
					and not LaunchAnimation.HasLift(
						flight,
						velocity,
						root.AssemblyAngularVelocity,
						root.CFrame.UpVector.Y
					)
				then
					if elapsed > timing.takeoffTimeoutSeconds then
						finish()
					end
					return
				end
				trail, stopTrail =
					LaunchDust.Start(scope, root.Position, planar.Unit, involved, flight.reduced)
			end
			local height = humanoid.HipHeight + root.Size.Y * 0.5
			local floor: RaycastResult? = nil
			if velocity.Y < 0 or fastestDescent > 2 or state.landed or landedAt then
				local reach = height
					+ (if landedAt then landing.supportAllowanceStuds else timing.lookAheadStuds)
				local hit = workspace:Raycast(root.Position, -Vector3.yAxis * reach, params)
				if
					hit
					and hit.Instance.Anchored
					and hit.Normal.Y > landing.minimumGroundNormalY
				then
					floor = hit
				end
			end
			local supported = floor and floor.Distance <= height + landing.supportAllowanceStuds
			if landedAt then
				-- A skid can leave a ledge during recovery.
				flight.floorY = if floor and supported then floor.Position.Y else nil
				return
			end
			fastestDescent = math.max(fastestDescent, -velocity.Y)
			LaunchAnimation.Advance(
				flight,
				step,
				velocity.Y,
				if floor then floor.Distance - height else nil,
				workspace.Gravity
			)
			if
				floor
				and supported
				and ((fastestDescent > 2 and velocity.Y <= 2) or state.landed)
			then
				landedAt = elapsed
				flight.landed = true
				flight.floorY = floor.Position.Y
				if stopTrail then
					stopTrail()
				end
				LaunchDust.Land(scope, floor, planar.Unit, involved, flight.reduced)
				if
					character == localPlayer.Character
					and fastestDescent >= landing.hardDescentSpeed
				then
					kick(0.09, 0.16)
				end
			elseif trail and not state.landed then
				trail(root.Position)
			end
		end)
	end

	lifetime:Connect(
		PresentationBus.GetEvent(),
		function(action: string, character: Model, soundId: unknown, value: unknown)
			if action == "Landed" then
				local state = reactions[character]
				if state and state.hitId == value then
					state.landed = true
				end
			elseif action == "LocalContact" and typeof(value) == "Vector3" then
				local part = getEffectPart(character)
				if part then
					ImpactBurst.Play(lifetime, part, localPlayer.Character, false, value, true, nil)
					playImpactSound(value, soundId, impactAudio.contact, true)
				end
			end
		end
	)

	lifetime:Add(combatImpact.OnClientEvent:Connect(function(rawPayload: unknown)
		if type(rawPayload) ~= "table" then
			return
		end
		local payload = rawPayload :: { [string]: unknown }
		local target = type(payload.targetUserId) == "number"
			and Players:GetPlayerByUserId(payload.targetUserId)
		local character = target and target.Character
		local hitId = payload.hitId
		local launch = payload.launchVelocity
		if
			not character
			or type(hitId) ~= "number"
			or hitId <= (lastHits[character] or 0)
			or payload.targetCharacter ~= character
			or typeof(launch) ~= "Vector3"
		then
			return
		end
		local planar = Vector3.new(launch.X, 0, launch.Z)
		if planar.Magnitude <= 0.001 then
			return
		end
		lastHits[character] = hitId
		-- One complete cue per accepted hit ID, even if guard changed in transit.
		local attacker = if type(payload.attackerUserId) == "number"
			then Players:GetPlayerByUserId(payload.attackerUserId)
			else nil
		local blocked = payload.blocked == true
		local involved = target == localPlayer or attacker == localPlayer
		if attacker == localPlayer then
			PresentationBus.Fire(
				"SwingImpact",
				character,
				payload.sequence,
				payload.targetUserId,
				blocked
			)
		end
		local diameter = payload.exhaustedBubbleSize
		local exhausted = blocked and type(diameter) == "number" and diameter > 0
		local root = character:FindFirstChild("HumanoidRootPart")
		if exhausted and root and root:IsA("BasePart") and type(diameter) == "number" then
			ImpactBurst.Exhaust(lifetime, root.Position, diameter, involved)
		else
			showImpact(
				character,
				if attacker then attacker.Character else nil,
				planar,
				blocked,
				involved
			)
		end
		if involved then
			kick(
				if exhausted then 0.14 elseif blocked then 0.065 else 0.11,
				if exhausted then 0.2 else 0.14
			)
		end
		local cue = if exhausted
			then impactAudio.exhausted
			elseif blocked then impactAudio.block
			else impactAudio.hit
		local part = getEffectPart(character)
		if part then
			playImpactSound(part.Position, payload.impactSoundId, cue, involved)
		end
		if blocked then
			startReaction(
				character,
				hitId,
				true,
				Equipment.presentationDefaults.slideDurationSeconds,
				exhausted,
				planar,
				involved
			)
		elseif type(payload.airTrailSeconds) == "number" then
			startReaction(character, hitId, false, payload.airTrailSeconds, false, planar, involved)
		end
	end))

	stopImpl = function()
		lifetime:Destroy()
		table.clear(reactions)
		for _, pool in soundPools do
			for _, entry in pool do
				entry.token += 1
				entry.sound:Destroy()
			end
		end
		table.clear(soundPools)
	end
end

function VFX.Stop()
	isRunning = false
	generation += 1
	if stopImpl then
		stopImpl()
		stopImpl = nil
	end
end

return VFX
