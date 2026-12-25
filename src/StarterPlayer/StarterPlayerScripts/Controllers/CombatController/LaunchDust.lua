--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/LaunchDust
-- Emit along the observed path. No parts, forces or attachments on the live rig.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local defaults = require(ReplicatedStorage.Shared.Configurations.Equipment).presentationDefaults

local LaunchDust = {}
local WHITE = Color3.fromRGB(255, 255, 255)
local ICE = Color3.fromRGB(180, 223, 255)
local SKY = Color3.fromRGB(115, 184, 255)
local CIRCLE = "rbxasset://textures/smallWhiteCircle.png"
local MIST = "rbxasset://textures/particles/smoke_main.dds"
local MAX_STEP_STUDS = 10
local SMOKE_SECONDS = 0.41
local DUST_SECONDS = 0.38
local SCUFF_SECONDS = 0.21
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

local function ribbon(root: Attachment, side: Vector3, involved: boolean): Trail
	local width = if involved then 0.59 else 0.32
	local trail = Instance.new("Trail")
	trail.Name = "LaunchRibbon"
	trail.Attachment0 = anchor(root, "Left", side * width)
	trail.Attachment1 = anchor(root, "Right", -side * width)
	trail.Enabled = visible(root.WorldPosition)
	trail.FaceCamera = true
	trail.MinLength = 0.08
	trail.Lifetime = if involved then 0.13 else 0.085
	trail.WidthScale = TAPER
	trail.Color = ColorSequence.new(WHITE, ICE)
	trail.Transparency = FADE
	trail.LightEmission = 0.28
	trail.LightInfluence = 0
	trail.Parent = root
	return trail
end

-- Place puffs by distance, even when a low frame rate skips several intervals.
-- Never bridge a teleport or carry its unused distance into the next segment.
function LaunchDust.Sample(
	from: Vector3,
	to: Vector3,
	spacing: number,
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
	local total = remainder + distance
	local count = math.floor(total / spacing)
	for i = 1, count do
		emit(from + flight * (i * spacing - remainder), flight)
	end
	return total - count * spacing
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
	local side = direction:Cross(Vector3.yAxis)
	local trail = ribbon(root, side, involved)
	local spacing = if involved then 1.45 else 2.1
	local scale = if involved then 1 else 0.74
	local center = anchor(root, "Cloud", Vector3.zero)
	local crest = anchor(root, "Crest", Vector3.zero)
	local body =
		cloud(center, "Billow", 1.5 * scale, SMOKE_SECONDS, ColorSequence.new(ICE, SKY), false)
	local cap =
		cloud(crest, "Foam", 1.26 * scale, SMOKE_SECONDS, ColorSequence.new(WHITE, ICE), false)
	local haze = if involved
		then cloud(center, "Mist", 2.6, SMOKE_SECONDS, ColorSequence.new(WHITE, ICE), true)
		else nil
	local spray = if involved
		then cloud(crest, "Wisp", 0.53, SMOKE_SECONDS * 0.84, ColorSequence.new(WHITE), false)
		else nil
	body.ZOffset = -0.3
	body.EmissionDirection = Enum.NormalId.Bottom
	body.Speed = NumberRange.new(0.25, 1.45)
	cap.ZOffset = -0.12
	if spray then
		spray.Speed = NumberRange.new(2, 7.8)
		spray.SpreadAngle = Vector2.new(105, 105)
	end

	local previous = origin
	local remainder = 0
	local index = 0
	local stopped = false
	local function emit(position: Vector3, flight: Vector3)
		index += 1
		local curl = math.sin(index * 2.4)
		local across = side:Cross(flight)
		local p = position - flight * 1.55 + across * (0.35 * curl)
		center.WorldPosition = p - Vector3.yAxis * 0.13
		crest.WorldPosition = p + Vector3.yAxis * 0.25 + side * (0.31 * curl) - flight * 0.27
		body:Emit(1)
		cap:Emit(1)
		if haze and spray then
			haze:Emit(1)
			-- Let a few small wisps peel away from either edge of the plume.
			if index % 3 == 0 then
				crest.WorldPosition = p + across * (if index % 2 == 0 then 0.81 else -0.81)
				spray:Emit(3)
			else
				spray:Emit(1)
			end
		end
	end

	local function sample(position: Vector3, heading: Vector3)
		if stopped then
			return
		end
		local delta = position - previous
		root.WorldPosition = position
		if delta.Magnitude > MAX_STEP_STUDS or not visible(position) then
			trail.Enabled = false
			trail:Clear()
			remainder = 0
		elseif delta.Magnitude > 0.001 then
			-- From the attacker's camera, several layers of smoke can overlap
			-- the defender. Fade the entire column when looking along it.
			local camera = workspace.CurrentCamera
			local alignment = if camera then camera.CFrame.LookVector:Dot(heading) else 0
			local fade = math.clamp((alignment - 0.47) / 0.42, 0, 1) * 0.88
			body.LocalTransparencyModifier = fade
			cap.LocalTransparencyModifier = fade
			trail.LocalTransparencyModifier = fade
			if haze and spray then
				haze.LocalTransparencyModifier = fade
				spray.LocalTransparencyModifier = fade
			end
			side = heading:Cross(Vector3.yAxis)
			trail.Enabled = true
			remainder = LaunchDust.Sample(previous, position, spacing, remainder, emit)
		end
		previous = position
	end
	local function stop()
		if not stopped then
			stopped = true
			trail.Enabled = false
			retire(owner, scope, SMOKE_SECONDS)
		end
	end
	return sample, stop
end

-- The block can precede replicated movement. Sample each boot scrape along
-- the observed path, including the ground between batched position updates.
function LaunchDust.StartSlide(
	owner: Trove.Trove,
	root: BasePart,
	humanoid: Humanoid,
	direction: Vector3,
	involved: boolean,
	reduced: boolean
): () -> ()
	local character = humanoid.Parent
	local previous = root.Position
	if reduced or not character or not visible(previous) then
		return function() end
	end
	local scope = owner:Extend()
	local node = scope:Add(anchor(workspace.Terrain, "ShieldSkid", previous))
	local size = if involved then 0.62 else 0.48
	local puff = cloud(node, "Scuff", size, SCUFF_SECONDS, ColorSequence.new(WHITE, ICE), false)
	puff.Squash = NumberSequence.new(-0.55, -0.1)
	puff.EmissionDirection = Enum.NormalId.Front
	puff.Speed = NumberRange.new(2, 4)
	puff.SpreadAngle = Vector2.new(12, 32)
	local fleck = if involved
		then cloud(node, "Fleck", 0.21, 0.14, ColorSequence.new(WHITE, ICE), false)
		else nil
	if fleck then
		fleck.EmissionDirection = Enum.NormalId.Front
		fleck.Speed = NumberRange.new(6, 10)
		fleck.SpreadAngle = Vector2.new(30, 48)
		fleck.Orientation = Enum.ParticleOrientation.VelocityParallel
		fleck.Squash = NumberSequence.new(1.5, 0)
		fleck.Rotation = NumberRange.new(0)
	end
	retire(
		owner,
		scope,
		runtime.guard.slideWaitSeconds + defaults.slideDurationSeconds + SCUFF_SECONDS
	)

	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	params.CollisionGroup = root.CollisionGroup
	params.IgnoreWater = true
	local reach = humanoid.HipHeight + root.Size.Y * 0.5 + runtime.landing.supportAllowanceStuds
	local spacing = if involved then 0.8 else 1.45
	local remainder = 0
	local side = direction:Cross(Vector3.yAxis)
	local function emit(position: Vector3, _heading: Vector3)
		side = -side
		local hit = workspace:Raycast(position + side * 0.54, -Vector3.yAxis * reach, params)
		if
			not hit
			or not hit.Instance.Anchored
			or hit.Normal.Y <= runtime.landing.minimumGroundNormalY
		then
			return
		end
		local peel = -direction + side * 0.38 + hit.Normal * 0.43
		node.WorldCFrame = CFrame.lookAlong(hit.Position + hit.Normal * 0.16, peel, hit.Normal)
		puff:Emit(1)
		if fleck then
			fleck:Emit(1)
		end
	end
	return function()
		local position = root.Position
		if node.Parent and visible(position) and (position - previous):Dot(direction) > 0.001 then
			remainder = LaunchDust.Sample(previous, position, spacing, remainder, emit)
		end
		previous = position
	end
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
