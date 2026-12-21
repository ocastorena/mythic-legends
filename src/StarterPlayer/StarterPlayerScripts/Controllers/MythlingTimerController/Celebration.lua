--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/MythlingTimerController/Celebration
-- Only server events play cues. Streaming a model back in cannot replay them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Motion = require(script.Parent.Parent.Parent.UI.Motion)

local Celebration = {}
local CHIME = "rbxassetid://9116394545" -- Pro Sound Effects, Magic Glows 1
local GOLD = ColorSequence.new(Color3.fromHex("fff5ad"), Color3.fromHex("ffa21a"))
local MINT = ColorSequence.new(Color3.fromHex("efffff"), Color3.fromHex("42ffbc"))
local CUE_SECONDS = 2
local CAPTURE_STUDS = 120
local ARRIVAL_STUDS = 300 -- Visible across the Arena.

local function particles(
	origin: Attachment,
	name: string,
	texture: string,
	color: ColorSequence
): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.Texture = texture
	emitter.Color = color
	emitter.LightInfluence = 0
	emitter.LightEmission = 0.35
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.05),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = origin
	return emitter
end

local function burst(origin: Attachment, scope: Trove.Trove, arrival: boolean)
	local color = if arrival then MINT else GOLD
	local stars =
		particles(origin, "RisingStars", "rbxasset://textures/particles/sparkles_main.dds", color)
	stars.Size = NumberSequence.new(1.6, 0.65)
	stars.Lifetime = NumberRange.new(0.75, 1.05)
	if Motion.IsReduced() then
		origin.Position += Vector3.new(0, 2, 0)
		stars.Speed = NumberRange.new(0)
		stars:Emit(1)
		return
	end

	local rays = particles(
		origin,
		if arrival then "SpawnBurst" else "GoldBurst",
		"rbxasset://textures/particles/SquareParticle.png",
		color
	)
	rays.Orientation = Enum.ParticleOrientation.VelocityParallel
	rays.Squash = NumberSequence.new(-0.75)
	rays.Size = NumberSequence.new(0.55, 0.12)
	rays.Speed = NumberRange.new(18, 26)
	rays.Drag = 4
	rays.SpreadAngle = if arrival then Vector2.new(58, 58) else Vector2.new(82, 82)
	rays.Lifetime = NumberRange.new(0.42, 0.55)
	rays:Emit(if arrival then 16 else 22)

	-- Lift the stars through the second hop of Happy, then settle before Walking.
	stars.Speed = if arrival then NumberRange.new(7, 11) else NumberRange.new(5, 8)
	stars.SpreadAngle = Vector2.new(55, 55)
	stars.RotSpeed = NumberRange.new(-60, 60)
	scope:Add(task.delay(0.35, function()
		scope:Pop(coroutine.running())
		stars:Emit(if arrival then 10 else 14)
	end))
end

function Celebration.Bind(lifetime: Trove.Trove, spawned: RemoteEvent)
	local sound = lifetime:Add(Instance.new("AudioPlayer"))
	sound.Name = "CaptureChime"
	sound.Volume = 0.45
	sound.Asset = CHIME
	sound.AutoLoad = true
	sound.Parent = SoundService

	lifetime:Connect(spawned.OnClientEvent, function(verb: string, payload: unknown)
		local arrival = verb == "Spawned"
		if (not arrival and verb ~= "Claimed") or type(payload) ~= "table" then
			return
		end
		local position = (payload :: { position: unknown }).position
		local camera = workspace.CurrentCamera
		if
			not camera
			or typeof(position) ~= "Vector3"
			or (camera.CFrame.Position - position).Magnitude
				> (if arrival then ARRIVAL_STUDS else CAPTURE_STUDS)
		then
			return
		end

		-- The original timer, zone and model can all disappear before the event arrives.
		local scope = lifetime:Extend()
		scope:Add(task.delay(CUE_SECONDS, function()
			scope:Pop(coroutine.running())
			lifetime:Remove(scope)
		end))
		local origin = scope:Add(Instance.new("Attachment"))
		origin.Name = if arrival then "MythlingArrival" else "CaptureCelebration"
		origin.Position = position + Vector3.new(0, 1.5, 0)
		origin.Parent = workspace.Terrain
		burst(origin, scope, arrival)
		if arrival then
			return
		end

		local emitter = Instance.new("AudioEmitter")
		emitter:SetDistanceAttenuation({ [0] = 1, [26] = 1, [65] = 0 })
		emitter.Parent = origin
		local chime = sound:Clone()
		chime.Parent = origin
		local wire = Instance.new("Wire")
		wire.SourceInstance = chime
		wire.TargetInstance = emitter
		wire.Parent = origin
		chime:Play()
	end)
end

return table.freeze(Celebration)
