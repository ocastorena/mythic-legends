--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/CombatAudio
-- Short spatial cues. The hit stays at contact while the air rush follows the defender.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local CombatRuntime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local Equipment = require(ReplicatedStorage.Shared.Configurations.Equipment)

local CombatAudio = {}
local mix = CombatRuntime.combatMix
local cues = CombatRuntime.impactAudio
type Cue = CombatRuntime.ImpactCue

-- Co-timed impacts keep their individual attacks without stacking at full
-- volume. Vary pitch by server ID so all listeners hear the same variation.
function CombatAudio.Mix(involved: boolean, active: number, hitId: number): (number, number)
	local level = if involved then 1 else CombatRuntime.observerImpact.volumeScale
	local pitches = mix.pitchSteps
	return level / (1 + active), pitches[(hitId - 1) % #pitches + 1]
end

function CombatAudio.Bind(lifetime: Trove.Trove)
	local bank = lifetime:Add(Instance.new("Folder"))
	bank.Name = "CombatAudio"
	bank.Parent = SoundService
	local templates: { [string]: AudioPlayer } = {}
	local function preload(id: string?)
		if id and id ~= "" and not templates[id] then
			local player = Instance.new("AudioPlayer")
			player.AutoLoad = true
			player.Asset = id
			player.Parent = bank
			templates[id] = player
		end
	end
	for _, profile in Equipment.profiles do
		preload(profile.impactSoundId)
	end
	for _, layers in cues do
		for _, layer in layers do
			preload(layer.asset)
		end
	end

	-- Air and landing sounds cannot duck the next attack. A fight in the
	-- background never makes the local player's own confirmations quieter.
	local counts: { [string]: number } = {}
	return function(
		owner: Trove.Trove,
		cue: Cue,
		source: Vector3 | BasePart,
		involved: boolean,
		hitId: number,
		weaponAsset: unknown
	)
		local position = if typeof(source) == "Vector3" then source else source.Position
		local camera = workspace.CurrentCamera
		if not camera or (camera.CFrame.Position - position).Magnitude >= mix.maxDistanceStuds then
			return
		end
		local group = if cue == "block" or cue == "exhausted"
			then "hit"
			elseif cue == "softLand" then "land"
			else cue
		local lane = if involved then group else "observer_" .. group
		local count = counts[lane] or 0
		local level, pitch = CombatAudio.Mix(involved, count, hitId)
		local scope = owner:Extend()
		counts[lane] = count + 1
		scope:Add(function()
			counts[lane] -= 1
		end)

		local origin = scope:Add(Instance.new("Attachment"))
		origin.Name = "CombatImpactAudio"
		origin.Parent = workspace.Terrain
		origin.WorldPosition = position
		if typeof(source) == "Instance" then
			scope:Connect(RunService.Heartbeat, function()
				if source.Parent then
					origin.WorldPosition = source.Position
				end
			end)
		end
		local emitter = Instance.new("AudioEmitter")
		emitter.Name = cue
		emitter:SetDistanceAttenuation({
			[0] = 1,
			[mix.fullVolumeStuds] = 1,
			[mix.maxDistanceStuds] = 0,
		})
		emitter.Parent = origin

		local duration = 0
		for _, layer in cues[cue] do
			local asset = layer.asset or weaponAsset
			local template = if type(asset) == "string" then templates[asset] else nil
			if not template then
				continue
			end
			local player = template:Clone()
			player.Name = cue
			player.Volume = layer.volume * level
			player.PlaybackSpeed = layer.playbackSpeed * pitch
			player.PlaybackRegion = NumberRange.new(layer.startSeconds, layer.endSeconds)
			player.TimePosition = layer.startSeconds
			player.Parent = emitter
			local wire = Instance.new("Wire")
			wire.SourceInstance = player
			wire.TargetInstance = emitter
			wire.Parent = player
			player:Play()
			if not player.IsReady then
				-- A cold asset must not play over a later action or stall the other layers.
				scope:Add(task.delay(mix.maxLoadWaitSeconds, function()
					scope:Pop(coroutine.running())
					if not player.IsReady then
						player:Stop()
					end
				end))
			end
			duration =
				math.max(duration, (layer.endSeconds - layer.startSeconds) / player.PlaybackSpeed)
		end
		scope:Add(task.delay(duration + mix.maxLoadWaitSeconds, function()
			scope:Pop(coroutine.running())
			owner:Remove(scope)
		end))
	end
end

return table.freeze(CombatAudio)
