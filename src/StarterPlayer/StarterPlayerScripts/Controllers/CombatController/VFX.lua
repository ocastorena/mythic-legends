--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/VFX

local ActionPose = require(script.Parent.ActionPose)
local landing =
	require(game:GetService("ReplicatedStorage").Shared.Configurations.CombatRuntime).landing
local ImpactCamera = require(script.Parent.ImpactCamera)
local Motion = require(script.Parent.Parent.Parent.UI.Motion)
local ImpactBurst = require(script.Parent.ImpactBurst)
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

	type LocalPresentation = {
		character: Model,
		kind: "Impact" | "ShieldImpact",
	}

	type PooledSound = {
		sound: Sound,
		isInUse: boolean,
		token: number,
	}

	local SOUND_POOL_SIZE = 3

	local reactions: { [Model]: Reaction } = {}
	local lastHits: { [Model]: number } = setmetatable({}, { __mode = "k" })
	local localPresentations: { [number]: LocalPresentation } = {}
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

	local function showContact(
		character: Model,
		attacker: Model?,
		blocked: boolean,
		predicted: boolean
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

		ImpactBurst.Play(lifetime, part, attacker, blocked, predicted)
		if predicted or Motion.IsReduced() then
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

	local function playImpactSound(character: Model, soundId: unknown)
		local effectPart = getEffectPart(character)
		if not effectPart or type(soundId) ~= "string" or soundId == "" then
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
		sound.Volume = 0.65
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 7
		sound.RollOffMaxDistance = 60
		sound.Parent = effectPart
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
		soundLifetime:Add(task.delay(4, cleanup))
	end

	local function startReaction(
		character: Model,
		hitId: number,
		blocked: boolean,
		duration: number,
		exhausted: boolean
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
			ReactionPose.Bind(scope, character, humanoid, root, duration, exhausted)
			schedule(duration, finish)
			return
		end
		local touchdown = ReactionPose.Bind(scope, character, humanoid, root, nil, false)
		local fastestDescent = 0
		local elapsed = 0
		local tookOff = false
		local descending = false
		local landedAt: number? = nil
		local trail = LaunchDust.Start(scope, root.Position)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		params.RespectCanCollide = true
		params.IgnoreWater = true

		-- The owner can signal a settled landing. Observers also see the earlier
		-- floor contact and bounce through replicated motion. Neither drives physics.
		scope:Connect(RunService.Heartbeat, function(dt: number)
			elapsed += dt
			if not root:IsDescendantOf(workspace) or humanoid.Health <= 0 then
				finish()
				return
			end
			if landedAt then
				if elapsed - landedAt >= 1 then
					finish()
				end
				return
			end
			if elapsed >= duration then
				finish()
				return
			end
			local velocity = root.AssemblyLinearVelocity.Y
			fastestDescent = math.max(fastestDescent, -velocity)
			if velocity > 2 then
				tookOff = true
			end
			if not tookOff and not state.landed then
				-- A late broadcast after streaming in must not turn a future jump into a launch.
				if elapsed > 0.5 then
					finish()
				end
				return
			end
			if velocity < -2 then
				descending = true
			end
			if descending or state.landed then
				local reach = humanoid.HipHeight + root.Size.Y * 0.5 + landing.supportAllowanceStuds
				local floor = workspace:Raycast(root.Position, -Vector3.yAxis * reach, params)
				if floor and floor.Normal.Y > landing.minimumGroundNormalY then
					landedAt = elapsed
					touchdown(floor.Position.Y)
					LaunchDust.Land(scope, floor)
					if
						character == localPlayer.Character
						and fastestDescent >= landing.hardDescentSpeed
					then
						kick(0.09, 0.16)
					end
					return
				end
			end
			if not state.landed then
				trail(root.Position)
			end
		end)
	end

	lifetime:Add(
		PresentationBus.GetEvent()
			:Connect(
				function(action: string, character: Model, presentation: unknown, sequence: number)
					if
						type(sequence) ~= "number"
						or not character
						or not character:IsA("Model")
					then
						return
					end
					if action == "Landed" then
						local state = reactions[character]
						if state and state.hitId == sequence then
							state.landed = true
						end
						return
					end
					local kind: "Impact" | "ShieldImpact"
					if action == "LocalImpact" then
						kind = "Impact"
						playImpactSound(character, presentation)
					elseif action == "LocalShieldImpact" then
						kind = "ShieldImpact"
					else
						return
					end
					showContact(character, localPlayer.Character, kind == "ShieldImpact", true)
					local entry = { character = character, kind = kind }
					localPresentations[sequence] = entry
					schedule(1, function()
						if localPresentations[sequence] == entry then
							localPresentations[sequence] = nil
						end
					end)
				end
			)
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
		if
			not character
			or type(hitId) ~= "number"
			or hitId <= (lastHits[character] or 0)
			or (payload.targetCharacter ~= nil and payload.targetCharacter ~= character)
		then
			return
		end
		lastHits[character] = hitId
		local kind = if payload.blocked == true then "ShieldImpact" else "Impact"
		local localEntry = payload.attackerUserId == localPlayer.UserId
				and type(payload.sequence) == "number"
				and localPresentations[payload.sequence]
			or nil
		local wasLocal = payload.attackerUserId == localPlayer.UserId
			and localEntry ~= nil
			and localEntry.character == character
			and localEntry.kind == kind
		if
			localEntry
			and localEntry.character == character
			and type(payload.sequence) == "number"
		then
			localPresentations[payload.sequence] = nil
		end
		-- Only the glint and local sound were predicted. Always draw the authoritative
		-- result, even when the guard state changed in transit.
		local attacker = if type(payload.attackerUserId) == "number"
			then Players:GetPlayerByUserId(payload.attackerUserId)
			else nil
		local blocked = kind == "ShieldImpact"
		local diameter = payload.exhaustedBubbleSize
		local exhausted = blocked and type(diameter) == "number" and diameter > 0
		local root = character:FindFirstChild("HumanoidRootPart")
		if exhausted and root and root:IsA("BasePart") and type(diameter) == "number" then
			ImpactBurst.Exhaust(lifetime, root.Position, diameter)
		else
			showContact(character, if attacker then attacker.Character else nil, blocked, false)
		end
		if target == localPlayer or attacker == localPlayer then
			kick(
				if exhausted then 0.14 elseif blocked then 0.065 else 0.11,
				if exhausted then 0.2 else 0.14
			)
		end
		if not wasLocal and kind == "Impact" then
			playImpactSound(character, payload.impactSoundId)
		end
		if blocked then
			startReaction(
				character,
				hitId,
				true,
				Equipment.presentationDefaults.slideDurationSeconds,
				exhausted
			)
		elseif type(payload.airTrailSeconds) == "number" then
			startReaction(character, hitId, false, payload.airTrailSeconds, false)
		end
	end))

	stopImpl = function()
		lifetime:Destroy()
		table.clear(reactions)
		table.clear(localPresentations)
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
