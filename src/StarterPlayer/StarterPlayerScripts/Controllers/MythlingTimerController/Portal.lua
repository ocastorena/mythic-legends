--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/MythlingTimerController/Portal
-- A cosmetic, two-sided gate. The owner of the escort also owns every local effect.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Timing = require(ReplicatedStorage.Shared.Configurations.MythlingJourney)

local Portal = {}
local GOLD = Color3.fromHex("ffb327")
local LIGHT = Color3.fromHex("fff4ab")
local CLOSE_AT = Timing.openSeconds + Timing.crossSeconds
local FINISH = CLOSE_AT + Timing.closeSeconds
local QUARTER = math.pi / 2

local function glints(parent: Attachment)
	local stars = Instance.new("ParticleEmitter")
	stars.Name = "Stardust"
	stars.Enabled = false
	stars.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	stars.Color = ColorSequence.new(LIGHT, GOLD)
	stars.Size = NumberSequence.new(0.85, 0)
	stars.LightInfluence = 0
	stars.LightEmission = 0.6
	stars.Speed = NumberRange.new(0.5, 2)
	stars.Lifetime = NumberRange.new(0.2, 0.4)
	stars.SpreadAngle = Vector2.new(180, 180)
	stars.Parent = parent
	return stars
end

-- Four cubic quarter circles form the bright continuous edge. Two tapered arcs
-- spiral around it, carrying small sparks around the circumference.
local function arc(center: Attachment, spiral: boolean, phase: number)
	local a = Instance.new("Attachment")
	local b = Instance.new("Attachment")
	a.Parent = center
	b.Parent = center
	local beam = Instance.new("Beam")
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.FaceCamera = true
	beam.Segments = 10
	beam.LightInfluence = 0
	beam.LightEmission = 0.45
	beam.Color = if spiral then ColorSequence.new(GOLD, LIGHT) else ColorSequence.new(LIGHT)
	beam.Transparency = NumberSequence.new(0)
	beam.Parent = center
	local stars = if spiral then glints(b) else nil
	if stars then
		stars.Rate = 26
		stars.Enabled = true
	end
	return function(radius: number, elapsed: number, opacity: number)
		local angle = phase + (if spiral then elapsed * 5 else 0)
		local startRadius = if spiral then radius * 0.45 else radius
		local endRadius = if spiral then radius * 1.1 else radius
		a.CFrame = CFrame.Angles(0, 0, angle) * CFrame.new(0, -startRadius, 0)
		b.CFrame = CFrame.Angles(0, 0, angle + QUARTER) * CFrame.new(0, -endRadius, 0)
		beam.CurveSize0 = 0.552285 * startRadius
		beam.CurveSize1 = 0.552285 * endRadius
		beam.Width0 = if spiral then 0 else 0.14 * opacity
		beam.Width1 = (if spiral then 0.11 else 0.14) * opacity
		if stars then
			stars.Enabled = elapsed < CLOSE_AT
		end
	end
end

local function playSound(center: Attachment, template: AudioPlayer)
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [14] = 1, [54] = 0 })
	emitter.Parent = center
	local player = template:Clone()
	player.Parent = center
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = emitter
	wire.Parent = center
	player:Play()
end

function Portal.Open(
	scope: Trove.Trove,
	frame: CFrame,
	reduced: boolean,
	sound: AudioPlayer,
	elapsed: number
)
	local center = scope:Add(Instance.new("Attachment"))
	center.Name = "GoldenPortal"
	center.Parent = workspace.Terrain
	center.WorldCFrame = frame + Vector3.yAxis * 2.45
	local disc = Instance.new("Part")
	disc.Name = "PortalVeil"
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.CastShadow = false
	disc.Shape = Enum.PartType.Cylinder
	disc.Material = Enum.Material.Neon
	disc.Color = Color3.fromHex("ff860d")
	disc.CFrame = center.WorldCFrame * CFrame.Angles(0, QUARTER, 0)
	disc.Parent = center
	local arcs = {}
	for i = 0, 3 do
		table.insert(arcs, arc(center, false, i * QUARTER))
	end
	if not reduced then
		table.insert(arcs, arc(center, true, 0))
		table.insert(arcs, arc(center, true, math.pi))
	end
	local spark = glints(center)
	if elapsed < Timing.openSeconds then
		playSound(center, sound)
	end
	local closed = false
	return function(t: number)
		if closed then
			return
		end
		local open = math.clamp(t / Timing.openSeconds, 0, 1)
		local close = math.clamp((t - CLOSE_AT) / Timing.closeSeconds, 0, 1)
		local amount = (1 - (1 - open) ^ 3) * (1 - close * close)
		local radius = 2.5 * (if reduced then 1 else amount)
		disc.Size = Vector3.new(0.05, math.max(0.05, radius * 2), math.max(0.05, radius * 2))
		disc.Transparency = 1 - 0.12 * amount
		for _, draw in arcs do
			draw(radius, t, amount)
		end
		if t >= FINISH then
			closed = true
			if not reduced then
				spark:Emit(10)
			end
		end
	end
end

return table.freeze(Portal)
