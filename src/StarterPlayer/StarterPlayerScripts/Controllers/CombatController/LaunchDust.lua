--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/LaunchDust
-- Emit along the observed path. No parts, forces or attachments on the live rig.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local smoke = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).launchSmoke
local LaunchDust = {}
local CORAL = Color3.fromRGB(255, 119, 149)
local BLUSH = Color3.fromRGB(255, 220, 228)
local WHITE = Color3.fromRGB(255, 255, 255)
local ICE = Color3.fromRGB(180, 223, 255)
local SKY = Color3.fromRGB(115, 184, 255)
local CIRCLE = "rbxasset://textures/smallWhiteCircle.png"
local MIST = "rbxasset://textures/particles/smoke_main.dds"
local MAX_STEP_STUDS = 10
local SMOKE_SECONDS = smoke.lifetimeSeconds
local DUST_SECONDS = 0.38
local TAPER = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.16),
	NumberSequenceKeypoint.new(0.23, 1),
	NumberSequenceKeypoint.new(1, 0),
})
local FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.9),
	NumberSequenceKeypoint.new(0.28, 0.24),
	NumberSequenceKeypoint.new(1, 1),
})
local STREAK_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.47),
	NumberSequenceKeypoint.new(0.21, 0.04),
	NumberSequenceKeypoint.new(0.67, 0.31),
	NumberSequenceKeypoint.new(1, 1),
})
local PLUME_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.68),
	NumberSequenceKeypoint.new(0.14, 0.19),
	NumberSequenceKeypoint.new(0.46, 0.4),
	NumberSequenceKeypoint.new(0.82, 0.91),
	NumberSequenceKeypoint.new(1, 1),
})
local CLOUD_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.6),
	NumberSequenceKeypoint.new(0.09, 0.06),
	NumberSequenceKeypoint.new(0.45, 0.24),
	NumberSequenceKeypoint.new(0.8, 0.78),
	NumberSequenceKeypoint.new(1, 1),
})
local DUST_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.11, 0.85),
	NumberSequenceKeypoint.new(0.27, 0.13),
	NumberSequenceKeypoint.new(0.6, 0.33),
	NumberSequenceKeypoint.new(1, 1),
})
local SOFT_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.78),
	NumberSequenceKeypoint.new(0.18, 0.4),
	NumberSequenceKeypoint.new(1, 1),
})

local function visible(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < 140
end

local function anchor(parent: Instance, name: string, position: Vector3): Attachment
	local node = Instance.new("Attachment")
	node.Name = name
	node.Position = position
	node.Parent = parent
	return node
end

local function retire(owner: Trove.Trove, scope: Trove.Trove, seconds: number)
	scope:Add(task.delay(seconds, function()
		scope:Pop(coroutine.running())
		owner:Remove(scope)
	end))
end

-- Burst emitters are reused throughout a flight. The early bloom joins
-- neighboring lobes, then their edges separate as the smoke burns away.
local function cloud(
	parent: Attachment,
	name: string,
	size: number,
	seconds: number,
	color: ColorSequence,
	soft: boolean
): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Texture = if soft then MIST else CIRCLE
	emitter.LightInfluence = 0
	emitter.LightEmission = 0.08
	emitter.Color = color
	emitter.Lifetime = NumberRange.new(seconds * 0.8, seconds)
	emitter.Transparency = if soft then SOFT_FADE else CLOUD_FADE
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.5),
		NumberSequenceKeypoint.new(0.21, size, size * 0.15),
		NumberSequenceKeypoint.new(0.55, size * 0.74, size * 0.2),
		NumberSequenceKeypoint.new(1, size * (if soft then 1.4 else 0.14)),
	})
	emitter.Squash = NumberSequence.new(-0.14, 0)
	emitter.Rotation = NumberRange.new(-32, 32)
	emitter.RotSpeed = NumberRange.new(-80, 80)
	emitter.Speed = NumberRange.new(0.6, 2.6)
	emitter.SpreadAngle = Vector2.new(70, 70)
	emitter.Parent = parent
	return emitter
end

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

local function thinning(distance: number): number
	return smooth((distance - smoke.denseStuds) / (smoke.thinStuds - smoke.denseStuds))
end

-- Stamp world-space trails along the same curve as the smoke. Moving both
-- ends together keeps each stroke narrow through a turn or a change of slope.
type Ribbon = { trail: Trail, a: Attachment, b: Attachment, offset: number, width: number }

local function ribbon(root: Attachment, involved: boolean, offset: number, color: Color3): Ribbon
	local streak = offset ~= 0
	local a = anchor(root, "Left", Vector3.zero)
	local b = anchor(root, "Right", Vector3.zero)
	local trail = Instance.new("Trail")
	trail.Name = if streak then "LaunchStreak" else "LaunchRibbon"
	trail.Attachment0 = a
	trail.Attachment1 = b
	trail.Enabled = false
	trail.FaceCamera = true
	trail.MinLength = 0.08
	trail.Lifetime = if streak
		then (if offset > 0 then 0.125 else 0.096)
		elseif involved then 0.16
		else 0.085
	trail.WidthScale = TAPER
	trail.Color = ColorSequence.new(WHITE, color)
	trail.Transparency = if streak then STREAK_FADE else FADE
	trail.LightEmission = if streak then 0.45 else 0.16
	trail.LightInfluence = 0
	trail.Parent = root
	local width = if streak then 0.15 elseif involved then 0.55 else 0.25
	return { trail = trail, a = a, b = b, offset = offset, width = width }
end

local function drawRibbon(
	band: Ribbon,
	side: Vector3,
	flight: Vector3,
	distance: number,
	fade: number
)
	local offset = band.offset
	local streak = offset ~= 0
	local normal = side:Cross(flight)
	local strength = if streak
		then 1 - smooth((distance / smoke.streakStuds - 0.45) / 0.55)
		else 1 - 0.89 * thinning(distance)
	local lag = if offset < 0 then 2.5 else 1.78
	local center = normal * offset - flight * math.min(distance, lag)
	local span = side * (band.width * strength)
	band.a.Position = center + span
	band.b.Position = center - span
	-- Dissolve the center line with the last wisps before boot contact.
	band.trail.LocalTransparencyModifier = 1 - (1 - fade) * strength
	band.trail.Enabled = strength > 0 and (not streak or distance >= lag)
end

-- Keep the plume legible from the side and the fighter legible down the
-- flight path. Use the actual eye ray so this works off-center and in reverse.
function LaunchDust.ViewFade(toEye: Vector3, flight: Vector3, heading: Vector3): number
	if toEye.Magnitude < 0.001 then
		return 1
	end
	local ray = toEye.Unit
	local alignment = math.max(math.abs(ray:Dot(flight)), math.abs(ray:Dot(heading)))
	return 0.94 * smooth((alignment - 0.52) / 0.44)
end

-- Interleave tight pairs and gaps, then separate the puffs as the initial
-- burst dissipates. This sequence advances by path length, never frame count.
function LaunchDust.Spacing(distance: number, index: number, involved: boolean): number
	local gap = smoke.startSpacingStuds
		+ (smoke.endSpacingStuds - smoke.startSpacingStuds) * thinning(distance)
	local variation = 1 + 0.19 * math.sin(index * 2.4)
	return gap * variation * (if involved then 1 else 1.65)
end

-- Place puffs by distance, even when a low frame rate skips several intervals.
-- Never bridge a teleport or carry its unused distance into the next segment.
function LaunchDust.Sample(
	from: Vector3,
	to: Vector3,
	spacing: number | (() -> number),
	remainder: number,
	emit: (Vector3, Vector3) -> ()
): number
	local delta = to - from
	local distance = delta.Magnitude
	if distance > MAX_STEP_STUDS then
		return 0
	elseif distance <= 0.001 then
		return remainder
	end
	local flight = delta.Unit
	local offset = -remainder
	while true do
		local nextGap = if type(spacing) == "number" then spacing else spacing()
		if not (nextGap > 0) or offset + nextGap > distance then
			return distance - offset
		end
		offset += nextGap
		emit(from + flight * offset, flight)
	end
end

function LaunchDust.Start(
	owner: Trove.Trove,
	origin: Vector3,
	direction: Vector3,
	involved: boolean,
	reduced: boolean
): ((Vector3, Vector3) -> (), () -> ())
	if reduced then
		return function(_position: Vector3, _heading: Vector3) end, function() end
	end
	local scope = owner:Extend()
	local root = scope:Add(anchor(workspace.Terrain, "LaunchSmoke", origin))
	local ribbons = { ribbon(root, involved, 0, ICE) }
	if involved then
		table.insert(ribbons, ribbon(root, true, 1.92, CORAL))
		table.insert(ribbons, ribbon(root, true, -1.76, SKY))
	end
	local scale = if involved then 1 else 0.72
	local center = anchor(root, "Cloud", Vector3.zero)
	local crest = anchor(root, "Crest", Vector3.zero)
	local body =
		cloud(center, "Billow", 2.62 * scale, SMOKE_SECONDS, ColorSequence.new(BLUSH, CORAL), true)
	local cap = cloud(
		crest,
		"Foam",
		1.95 * scale,
		SMOKE_SECONDS * 0.87,
		ColorSequence.new(WHITE, BLUSH),
		true
	)
	local roll = if involved
		then cloud(
			center,
			"Roll",
			0.77,
			SMOKE_SECONDS * 0.74,
			ColorSequence.new(WHITE, BLUSH),
			false
		)
		else nil
	local spray = if involved
		then cloud(crest, "Wisp", 0.42, SMOKE_SECONDS * 0.86, ColorSequence.new(WHITE, ICE), false)
		else nil
	body.ZOffset = -0.3
	body.EmissionDirection = Enum.NormalId.Bottom
	body.Speed = NumberRange.new(0.28, 1.3)
	body.Transparency = PLUME_FADE
	cap.ZOffset = -0.12
	cap.LightEmission = 0.3
	cap.Transparency = CLOUD_FADE
	if roll then
		roll.Squash = NumberSequence.new(-0.35, 0.16)
		roll.Rotation = NumberRange.new(-90, 90)
	end
	cap.Speed = NumberRange.new(0.5, 1.85)
	if spray then
		spray.Speed = NumberRange.new(1.5, 5.6)
		spray.SpreadAngle = Vector2.new(105, 105)
	end

	local previous = origin
	local side = direction:Cross(Vector3.yAxis)
	local remainder, distance, index = 0, 0, 0
	local stopped = false
	local gap = LaunchDust.Spacing(distance, index, involved)
	local function spacing(): number
		return gap
	end
	local function emit(position: Vector3, flight: Vector3)
		distance += gap
		index += 1
		gap = LaunchDust.Spacing(distance, index, involved)
		local thin = thinning(distance)
		local curl = math.sin(index * 2.4)
		local across = side:Cross(flight)
		local p = position - flight * math.min(distance, 1.8)
		local drift = across * (0.24 * curl) + side * (0.24 * math.cos(index * 1.7))
		center.WorldPosition = p + drift - Vector3.yAxis * 0.19
		crest.WorldPosition = p - drift + Vector3.yAxis * 0.19 - flight * 0.25
		-- A shaded base and a smaller white roll overlap at takeoff. Separate
		-- them at the apex and leave only loose wisps before the landing dust.
		if thin < 0.95 or index % 2 == 0 then
			body:Emit(1)
		end
		if thin < 0.89 then
			cap:Emit(1)
		end
		if roll and spray then
			if thin < 0.72 or (thin < 0.96 and index % 2 == 1) then
				center.WorldPosition = p + drift + across * (curl * 0.26) - flight * 0.72
				roll:Emit(1)
			end
			crest.WorldPosition = p + across * (1.02 * curl) - flight * 0.64
			spray:Emit(if thin < 0.5 and index % 3 == 1 then 3 else 1)
		end
	end

	local function sample(position: Vector3, heading: Vector3)
		if stopped then
			return
		end
		local delta = position - previous
		root.WorldPosition = position
		if delta.Magnitude > MAX_STEP_STUDS or not visible(position) then
			for _, band in ribbons do
				band.trail.Enabled = false
				band.trail:Clear()
			end
			remainder = 0
		elseif delta.Magnitude > 0.001 then
			local camera = workspace.CurrentCamera
			local flight = delta.Unit
			local fade = if camera
				then LaunchDust.ViewFade(camera.CFrame.Position - position, flight, heading)
				else 0
			body.LocalTransparencyModifier = fade
			cap.LocalTransparencyModifier = fade
			if roll and spray then
				roll.LocalTransparencyModifier = fade
				spray.LocalTransparencyModifier = fade
			end
			if heading.Magnitude > 0.001 then
				side = heading:Cross(Vector3.yAxis)
			end
			remainder = LaunchDust.Sample(previous, position, spacing, remainder, emit)
			for _, band in ribbons do
				drawRibbon(band, side, flight, distance + remainder, fade)
			end
		end
		previous = position
	end
	local function stop()
		if not stopped then
			stopped = true
			for _, band in ribbons do
				band.trail.Enabled = false
			end
			retire(owner, scope, SMOKE_SECONDS)
		end
	end
	return sample, stop
end

local SPLASH_SECONDS = 0.22
local SURF = ColorSequence.new({
	ColorSequenceKeypoint.new(0, WHITE),
	ColorSequenceKeypoint.new(0.38, Color3.fromRGB(121, 255, 248)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(23, 146, 255)),
})
local FLASH = ColorSequence.new(WHITE, Color3.fromRGB(255, 222, 74))

-- A low, curved splash leads the slower dust. Leave its center open so
-- the stance and the start of the skid stay readable from behind.
local function splash(
	scope: Trove.Trove,
	root: Attachment,
	normal: Vector3,
	forward: Vector3,
	side: Vector3,
	involved: boolean
)
	local scale = if involved then 1 else 0.68
	local arcs: { (number) -> () } = {}
	local function spike(dir: Vector3, length: number, rise: number, width: number, flash: boolean)
		local a = anchor(root, "Base", dir * 0.45)
		local b = anchor(root, "Tip", Vector3.zero)
		a.Axis = dir
		b.Axis = (dir * 0.45 + normal).Unit
		local beam = Instance.new("Beam")
		beam.Name = if flash then "Contact" else "Crest"
		beam.Attachment0 = a
		beam.Attachment1 = b
		beam.FaceCamera = true
		beam.LightInfluence = 0
		beam.LightEmission = 0.14
		beam.ZOffset = 0.32
		beam.Segments = 5
		beam.Color = if flash then FLASH else SURF
		beam.Transparency = NumberSequence.new(0.04)
		beam.Width1 = 0
		beam.Parent = root
		table.insert(arcs, function(age: number)
			local t = math.min(1, age / (if flash then 0.105 else SPLASH_SECONDS))
			local spread = 1 - 0.48 * (1 - t) ^ 4
			local radius = length * scale * spread
			a.Position = dir * (0.45 + (radius - 0.45) * t ^ 2)
			b.Position = dir * radius + normal * (rise * scale * spread)
			beam.Width0 = scale * width * (1 - t * t) ^ 2
			beam.CurveSize0 = radius * 0.36 * (1 - t)
			beam.CurveSize1 = rise * 0.62 * (1 - t)
		end)
	end
	for _, sign in { -1, 1 } do
		local flank = side * sign
		spike((flank + forward * 0.9).Unit, 3.75, 1.46, 1.35, false)
		spike((flank - forward * 0.45).Unit, 4.85, 1.89, 1.75, false)
		if involved then
			spike((flank * 0.35 - forward).Unit, 4.4, 1.45, 1.32, false)
			spike(flank, 2.65, 2.47, 1.04, true)
			spike((flank - forward).Unit, 2.9, 1.09, 0.63, true)
		end
	end
	local age = 0
	local function advance(dt: number)
		if age >= SPLASH_SECONDS then
			return
		end
		age += dt
		for _, draw in arcs do
			draw(age)
		end
	end
	advance(0)
	scope:Connect(RunService.Heartbeat, advance)
end

-- Follow the boots only while the existing landing check still finds a floor.
local function skid(root: Attachment, origin: Vector3, side: Vector3): (Vector3) -> ()
	local node = anchor(root, "Skid", Vector3.zero)
	local puff = cloud(node, "Scuff", 0.77, 0.18, ColorSequence.new(WHITE, ICE), false)
	puff.Speed = NumberRange.new(1, 3)
	puff.Squash = NumberSequence.new(-0.38, 0)
	local previous = origin
	local remainder = 0
	local function emit(position: Vector3, heading: Vector3)
		local center = position + Vector3.yAxis * 0.22 - heading * 0.55
		node.WorldPosition = center + side * 0.48
		puff:Emit(1)
		node.WorldPosition = center - side * 0.48
		puff:Emit(1)
	end
	return function(position: Vector3)
		if root.Parent then
			remainder = LaunchDust.Sample(previous, position, 1.25, remainder, emit)
			previous = position
		end
	end
end

function LaunchDust.Land(
	owner: Trove.Trove,
	floor: RaycastResult,
	direction: Vector3,
	involved: boolean,
	reduced: boolean,
	hard: boolean
): ((Vector3) -> ())?
	if not visible(floor.Position) then
		return nil
	end
	local scope = owner:Extend()
	local normal = floor.Normal
	local origin = floor.Position + normal * 0.19
	local root = scope:Add(anchor(workspace.Terrain, "LandingDust", origin))
	local forward = (direction - normal * direction:Dot(normal)).Unit
	local side = normal:Cross(forward)
	local scale = if involved then 1 else 0.68
	for _, sign in { -1, 1 } do
		local flank = side * sign
		local node = anchor(root, "Foot", flank * 0.74)
		if reduced or not hard then
			local size = if reduced then (if hard then 1 else 0.7) else 1.25 * scale
			local puff =
				cloud(node, "Footfall", size, DUST_SECONDS, ColorSequence.new(WHITE, ICE), false)
			puff.Transparency = SOFT_FADE
			puff.Speed = NumberRange.new(if reduced then 0 else 3)
			puff.RotSpeed = NumberRange.new(0)
			puff.SpreadAngle = Vector2.zero
			puff.EmissionDirection = Enum.NormalId.Front
			node.CFrame = CFrame.lookAlong(node.Position, flank + normal * 0.18)
			puff:Emit(1)
		else
			node.CFrame =
				CFrame.lookAlong(node.Position, flank - forward * 0.48 + normal * 0.24, normal)
			local roll = cloud(
				node,
				"Dust",
				1.18 * scale,
				DUST_SECONDS,
				ColorSequence.new(WHITE, ICE),
				false
			)
			roll.EmissionDirection = Enum.NormalId.Front
			roll.Speed = NumberRange.new(9 * scale, 19 * scale)
			roll.SpreadAngle = Vector2.new(13, 70)
			roll.Drag = 4
			roll.Squash = NumberSequence.new(-0.32, 0)
			roll.Transparency = DUST_FADE
			roll.ZOffset = -0.25
			roll:Emit(if involved then 4 else 2)
			if involved then
				local flecks =
					cloud(node, "Curl", 0.54, DUST_SECONDS, ColorSequence.new(WHITE), false)
				flecks.EmissionDirection = Enum.NormalId.Front
				flecks.Speed = NumberRange.new(11, 23)
				flecks.SpreadAngle = Vector2.new(36, 95)
				flecks.Drag = 3
				flecks.Transparency = DUST_FADE
				flecks:Emit(3)
			end
		end
	end
	if hard and not reduced then
		splash(scope, root, normal, forward, side, involved)
	end
	retire(owner, scope, DUST_SECONDS)
	return if hard and involved and not reduced then skid(root, floor.Position, side) else nil
end

return table.freeze(LaunchDust)
