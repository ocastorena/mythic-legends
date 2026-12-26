--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ImpactBurst
-- Strikes and fractures stay at contact. A surviving GuardShell carries its ripple.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trove = require(ReplicatedStorage.Packages.Trove)
local CombatRuntime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local HitFreeze = require(script.Parent.HitFreeze)
local guard = CombatRuntime.guard

local ImpactBurst = {}
local profiles = CombatRuntime.swordImpact
local WHITE = Color3.fromRGB(255, 255, 247)
local GOLD = Color3.fromRGB(255, 195, 35)
local AMBER = Color3.fromRGB(255, 96, 12)
local CYAN = Color3.fromRGB(45, 231, 255)
local BLUE = Color3.fromRGB(20, 134, 255)
local ROSE = Color3.fromRGB(255, 88, 141)
local SPARK = ColorSequence.new(WHITE, WHITE)
local GLANCE = ColorSequence.new(Color3.fromRGB(174, 154, 255), WHITE)
local STRIKE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, WHITE),
	ColorSequenceKeypoint.new(0.36, GOLD),
	ColorSequenceKeypoint.new(1, AMBER),
})
-- Cool edge around a white slash. The smaller points run yellow to lime,
-- leaving the warm orange for sparks that separate after the freeze.
local CUT = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(252, 255, 174)),
	ColorSequenceKeypoint.new(0.23, Color3.fromRGB(174, 255, 57)),
	ColorSequenceKeypoint.new(0.72, Color3.fromRGB(47, 255, 92)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(25, 255, 155)),
})
local SHARD = ColorSequence.new({
	ColorSequenceKeypoint.new(0, WHITE),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 255, 78)),
	ColorSequenceKeypoint.new(0.74, Color3.fromRGB(239, 255, 39)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(118, 255, 63)),
})
local BLOCK = ColorSequence.new(WHITE, CYAN)
local FRACTURE = ColorSequence.new(WHITE, ROSE)
local EMBER = ColorSequence.new(GOLD, AMBER)
local STRIKE_TRANSPARENCY = NumberSequence.new(0.08)

local function isReduced(): boolean
	return require(script.Parent.Parent.Parent.UI.Motion).IsReduced()
end

function ImpactBurst.Profile(move: unknown): typeof(profiles.Opener)
	if move == "Sweep" then
		return profiles.Sweep
	elseif move == "Finisher" then
		return profiles.Finisher
	end
	return profiles.Opener
end

-- A sample can be buried inside a turning limb. Come forward along the
-- same viewing ray to clear the box without moving the flash on screen.
function ImpactBurst.VisiblePoint(
	pose: CFrame,
	size: Vector3,
	hit: Vector3,
	eye: Vector3,
	defender: Instance?,
	attacker: Model?
): Vector3
	local delta = eye - hit
	if delta.Magnitude < 0.01 then
		return hit
	end
	local ray = pose:VectorToObjectSpace(delta.Unit)
	local p = pose:PointToObjectSpace(hit)
	local function exit(origin: number, slope: number, extent: number): number
		if math.abs(slope) < 0.0001 then
			return math.huge
		end
		return (math.sign(slope) * extent * 0.5 - origin) / slope
	end
	local distance =
		math.min(exit(p.X, ray.X, size.X), exit(p.Y, ray.Y, size.Y), exit(p.Z, ray.Z, size.Z))
	-- A hand can be on the far side of a torso or held Shield. Keep the core
	-- in front of overlapping fighters. Mounted gear is intentionally nonqueryable.
	local function clearBody(model: Instance?)
		local root = model and model:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		local center = root.Position - hit
		local depth = center:Dot(delta.Unit)
		local radius = root.Size.X * 1.1
		if (center - delta.Unit * depth).Magnitude <= radius then
			distance = math.max(distance, depth + radius)
		end
	end
	clearBody(defender)
	clearBody(attacker)
	return hit + delta.Unit * math.clamp(distance + 0.06, 0, delta.Magnitude * 0.45)
end

-- Resolve the nearest visible point along the ray through a blade sample,
-- including a close swing that started inside the sphere.
function ImpactBurst.ShieldPoint(
	center: Vector3,
	radius: number,
	hit: Vector3,
	eye: Vector3
): Vector3?
	local delta = eye - hit
	if delta.Magnitude < 0.01 or (eye - center).Magnitude <= radius then
		return nil
	end
	local direction = delta.Unit
	local offset = hit - center
	local along = offset:Dot(direction)
	local square = radius * radius - offset:Dot(offset) + along * along
	if square < 0 then
		return nil
	end
	return hit + direction * (math.sqrt(square) - along)
end

local function fragment(root: Attachment, shape: Enum.PartType, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = "GuardFragment"
	part.Shape = shape
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = root
	return part
end

local function point(root: Instance): Attachment
	local node = Instance.new("Attachment")
	node.Parent = root
	return node
end

local function beam(root: Attachment, a: Attachment, b: Attachment, color: ColorSequence): Beam
	local line = Instance.new("Beam")
	line.Attachment0 = a
	line.Attachment1 = b
	line.FaceCamera = true
	line.Color = color
	line.LightEmission = 0.3
	line.LightInfluence = 0
	line.Segments = 2
	line.Width1 = 0
	line.Parent = root
	return line
end

-- Mirror the cut for a viewer facing the attacker. A side view foreshortens
-- the blade, so keep enough diagonal to distinguish the two vertical cuts.
function ImpactBurst.CutAngle(move: unknown, forward: Vector3, view: CFrame): number?
	local across = forward:Cross(Vector3.yAxis):Dot(view.RightVector)
	-- Exactly side-on, a few pixels of motion should not flip the entire cut.
	local facing = if math.abs(across) < 0.15 then forward:Dot(view.RightVector) else across
	local right = if facing < 0 then -1 else 1
	if move == "Sweep" then
		return math.atan2(0.12, right)
	elseif move == "Opener" or move == "Finisher" then
		local rise = if move == "Opener" then -0.94 else 0.82
		return math.atan2(rise, -right * math.max(0.42, math.abs(across)))
	end
	return nil
end

type Stroke = (number, number, number) -> ()

local function strokeBuilder(root: Attachment, scale: number, transparency: NumberSequence?)
	return function(
		degrees: number,
		length: number,
		width: number,
		color: ColorSequence,
		inset: number?
	): Stroke
		local radians = math.rad(degrees)
		local axis = Vector3.new(math.cos(radians), math.sin(radians), 0)
		local offset = axis * length * scale
		local start = Vector3.new(-axis.Y, axis.X, 0) * ((inset or 0) * scale)
		local a, b = point(root), point(root)
		local line = beam(root, a, b, color)
		if color == CUT then
			line.Name = "CutFlash"
			line.Segments = 5
		elseif color == SHARD then
			line.Segments = 4
		end
		if transparency then
			line.Transparency = transparency
		end
		return function(tail: number, tip: number, thickness: number)
			a.Position = start + offset * tail
			b.Position = start + offset * tip
			line.Width0 = width * scale * thickness
		end
	end
end

-- Advance the flash on the existing impact clock. Hold its white center
-- through hit-stop, then peel the colored points away from contact.
function ImpactBurst.StrikeWeights(t: number, hold: number): (number, number, number, number)
	local spread = 1 - (1 - math.min(1, t / hold)) ^ 3
	local release = math.clamp((t - hold) / (1 - hold), 0, 1)
	local body = math.max(0, 1 - release / 0.54)
	local core = math.max(0, 1 - release / 0.42)
	return spread, release, body, core
end

local function strike(
	root: Attachment,
	scale: number,
	involved: boolean,
	reduced: boolean,
	angle: number?,
	move: unknown
): (number) -> ()
	local stroke = strokeBuilder(root, scale, STRIKE_TRANSPARENCY)
	local profile = ImpactBurst.Profile(move)
	local sweep, finish = move == "Sweep", move == "Finisher"
	local points: { Stroke }
	local core: { Stroke } = {}
	local sparks: { Stroke } = {}
	local cut: { Stroke } = {}
	local full = involved and not reduced
	if angle then
		local reach, tail, width = profile.reachStuds, profile.tailStuds, profile.widthStuds
		cut = {
			stroke(angle, reach, width, CUT),
			stroke(angle + 180, tail, width, CUT),
		}
		if sweep then
			-- A low, wide pair of forks with a long streak on the exit side.
			points = {
				stroke(angle + 26, 3.42, 1.00, SHARD),
				stroke(angle - 28, 2.29, 0.76, SHARD),
				stroke(angle + 149, 1.78, 0.75, SHARD),
				stroke(angle + 202, 3.06, 0.94, SHARD),
			}
		elseif finish then
			-- The strongest points and the long axis fan out in the rising cut.
			points = {
				stroke(angle + 32, 4.14, 1.23, SHARD),
				stroke(angle - 43, 3.71, 1.34, SHARD),
				stroke(angle + 83, 2.15, 0.96, SHARD),
				stroke(angle - 79, 2.72, 1.03, SHARD),
				stroke(angle + 144, 2.52, 0.97, SHARD),
				stroke(angle + 217, 1.85, 0.82, SHARD),
			}
		else
			points = {
				stroke(angle - 50, 2.45, 0.92, SHARD),
				stroke(angle + 65, 1.58, 0.73, SHARD),
				stroke(angle + 133, 1.97, 0.68, SHARD),
				stroke(angle + 225, 1.48, 0.58, SHARD),
			}
		end
		if full then
			core = {
				stroke(angle, reach * 0.94, width * 0.61, SPARK),
				stroke(angle + 180, tail * 0.9, width * 0.61, SPARK),
			}
			-- Offset the teeth on the two broadest rays to make a broken,
			-- asymmetric outline. Keep secondary detail out of crowded hits.
			if sweep then
				table.insert(points, stroke(angle + 42, 2.42, 0.55, SHARD, -0.18))
				table.insert(points, stroke(angle + 220, 2.10, 0.48, SHARD, -0.15))
				sparks = {
					stroke(angle + 4, 5.48, 0.18, CUT, 0.36),
					stroke(angle - 8, 4.71, 0.13, SPARK, -0.38),
					stroke(angle + 197, 4.12, 0.22, EMBER, 0.16),
				}
			elseif finish then
				table.insert(points, stroke(angle + 48, 3.01, 0.83, SHARD, -0.24))
				table.insert(points, stroke(angle - 26, 2.83, 0.70, SHARD, -0.18))
				sparks = {
					stroke(angle + 9, 6.1, 0.27, CUT),
					stroke(angle - 22, 5.42, 0.22, SPARK),
					stroke(angle + 51, 4.82, 0.3, EMBER),
					stroke(angle - 61, 5.25, 0.31, EMBER),
				}
			else
				table.insert(points, stroke(angle - 31, 1.64, 0.49, SHARD, -0.15))
				table.insert(points, stroke(angle + 111, 1.24, 0.45, SHARD, 0.14))
				sparks = {
					stroke(angle - 15, 3.73, 0.19, EMBER),
					stroke(angle + 38, 2.98, 0.21, EMBER),
				}
			end
		end
	else
		-- A missing or unrecognized move has no reliable cut direction.
		points = {
			stroke(0, 5.2, 1.3, STRIKE),
			stroke(34, 3.3, 0.77, STRIKE),
			stroke(82, 2.1, 0.54, STRIKE),
			stroke(139, 2.9, 0.72, STRIKE),
			stroke(188, 2.3, 0.85, STRIKE),
			stroke(237, 1.8, 0.48, STRIKE),
			stroke(306, 3.5, 0.9, STRIKE),
		}
		if full then
			for i = 0, 3 do
				table.insert(
					core,
					stroke(90 * i - 18, if i % 2 == 0 then 2.3 else 1.6, 1.05, SPARK)
				)
			end
		end
	end
	local hold = HitFreeze.Duration(move, false) / profile.durationSeconds
	return function(t: number)
		local spread, release, body, flash = ImpactBurst.StrikeWeights(t, hold)
		local opening = 0.62 + 0.38 * spread
		for _, draw in points do
			draw((1 - body) ^ 2, opening, body * body)
		end
		local slash = math.max(0, 1 - release / 0.66)
		local reach = 0.76 + 0.24 * spread
		for _, draw in cut do
			draw((1 - slash) ^ 2, reach, slash * slash)
		end
		for _, draw in core do
			draw(0, reach * (0.36 + 0.64 * flash), flash)
		end
		-- The narrow streaks leave at slightly different speeds. Their tails
		-- stay behind their tips and disappear inside the same effect lifetime.
		for i, draw in sparks do
			local drift = math.min(1, release * (if i % 2 == 0 then 1.22 else 1))
			local distance = 1 - (if sweep then 0.8 else 0.67) * (1 - drift) ^ 2
			local size = 4 * drift * (1 - drift)
			draw(distance - (if sweep then 0.54 else 0.29) * size, distance, size)
		end
	end
end

-- The ring travels with a surviving shell. Keep the flash and the reflected
-- sparks at the contact point even when the defender releases guard.
local function clash(root: Attachment, scale: number, broken: boolean): (number) -> ()
	local stroke = strokeBuilder(root, scale, STRIKE_TRANSPARENCY)
	local edge = if broken then FRACTURE else BLOCK
	local flash: { Stroke } = {
		stroke(73, 2.9, 0.77, edge),
		stroke(253, 2.35, 0.77, edge),
		stroke(163, 1.87, 0.92, SPARK),
		stroke(-17, 1.28, 0.92, SPARK),
	}
	local sparks: { Stroke } = {
		stroke(121, 4.4, 0.32, if broken then FRACTURE else STRIKE),
		stroke(151, 3.38, 0.23, if broken then SPARK else STRIKE),
		stroke(232, 3.97, 0.35, if broken then FRACTURE else STRIKE),
	}
	local pause = CombatRuntime.hitStop.blockSeconds
	local finished = false
	return function(seconds: number)
		if finished then
			return
		end
		local t = math.clamp((seconds - pause) / (2 * guard.rippleOpenSeconds), 0, 1)
		finished = t == 1
		local spread = if pause > 0 then 0.72 + 0.28 * math.min(1, seconds / pause) else 1
		local strength = math.max(0, 1 - 2.8 * t)
		for _, draw in flash do
			draw(0, spread, strength * strength)
		end
		local tip = 1 - 0.78 * (1 - t) ^ 2
		local width = 4 * t * (1 - t)
		for _, draw in sparks do
			draw(tip - 0.34 * width, tip, width)
		end
	end
end

-- A side view foreshortens the wave across the shell. Weight the incoming
-- edge to form a crescent, leaving the defender readable through the far rim.
local function ripple(
	root: Attachment,
	color: Color3,
	radius: number,
	width: number,
	aspect: number?
): (number) -> ()
	local nodes, arcs = {} :: { Attachment }, {} :: { Beam }
	local flat = aspect or 1
	local weights = if aspect then { 0.55, 0.12, 0.55, 1 } else { 1, 1, 1, 1 }
	for i = 1, 4 do
		nodes[i] = point(root)
	end
	for i = 1, 4 do
		local arc = beam(root, nodes[i], nodes[i % 4 + 1], ColorSequence.new(color))
		arc.Segments = 8
		arcs[i] = arc
	end
	return function(t: number)
		local r = radius * (1 - 0.91 * (1 - t) ^ 3)
		local thickness = width * (1 - t * t)
		for i, arc in arcs do
			local vertical = i % 2 == 1
			local distance = if vertical then r else r * flat
			nodes[i].CFrame = CFrame.Angles(0, 0, math.pi * 0.5 * (i - 1))
				* CFrame.new(0, -distance, 0)
			arc.CurveSize0 = 0.552285 * (if vertical then r * flat else r)
			arc.CurveSize1 = 0.552285 * distance
			arc.Width0 = thickness * weights[i]
			arc.Width1 = thickness * weights[i % 4 + 1]
		end
	end
end

-- Two separated wisps pass the blade. Leave the center empty to distinguish
-- immunity from a solid strike or a circular Shield ripple.
function ImpactBurst.Glance(owner: Trove.Trove, position: Vector3)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local scope = owner:Extend()
	local root = scope:Add(Instance.new("Attachment"))
	root.Name = "ImmunityGlance"
	root.Parent = workspace.Terrain
	root.WorldCFrame = CFrame.new(position) * camera.CFrame.Rotation * CFrame.Angles(0, 0, 0.48)
	local reduced = isReduced()
	local strokes = {}
	for _, side in { -1, 1 } do
		local a, b = point(root), point(root)
		local line = beam(root, a, b, GLANCE)
		line.Segments = 5
		line.CurveSize0 = 0.42
		line.CurveSize1 = 0.42
		local tilt = side * 0.62
		local function stroke(t: number)
			local x = if reduced then 0 else t - 0.5
			local y = side * (if reduced then 0.22 else 0.12 + 0.29 * t)
			a.CFrame = CFrame.new(x - 0.93, y, 0) * CFrame.Angles(0, 0, tilt)
			b.CFrame = CFrame.new(x + 0.93, y, 0) * CFrame.Angles(0, 0, -tilt)
			line.Width0 = 0.16 * (1 - t * t)
		end
		stroke(0)
		table.insert(strokes, stroke)
	end
	local elapsed = 0
	scope:Connect(RunService.Heartbeat, function(dt: number)
		elapsed += dt
		local t = elapsed / CombatRuntime.immunityFeedback.glanceSeconds
		if t >= 1 then
			owner:Remove(scope)
			return
		end
		for _, stroke in strokes do
			stroke(t)
		end
	end)
end

-- The server has already removed protection. Only this short-lived, nonqueryable
-- shell cracks and contracts. It cannot be picked up by another sword sweep.
function ImpactBurst.Exhaust(
	owner: Trove.Trove,
	center: Vector3,
	diameter: number,
	involved: boolean,
	direction: Vector3
)
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - center).Magnitude > 140 then
		return
	end
	local scope = owner:Extend()
	local root = scope:Add(Instance.new("Attachment"))
	root.Name = "GuardFracture"
	root.Parent = workspace.Terrain
	local view = camera.CFrame
	local side = -direction:Dot(view.RightVector)
	root.WorldCFrame = CFrame.new(center) * view.Rotation
	local reduced = isReduced()
	local radius = diameter * 0.5
	-- Keep cracks at the real bubble radius. Reserve the extra shell and
	-- flying shards for the two players whose block exhausted the Shield.
	local shell = if involved and not reduced then fragment(root, Enum.PartType.Ball, ROSE) else nil
	local shock = if shell then ripple(root, WHITE, radius * 1.38, 0.32) else nil
	local impact = Vector3.new(0.46 * side, 0.11, 0.87)
	local flash: ((number) -> ())? = nil
	if shell then
		local contact = point(root)
		contact.CFrame = CFrame.new(impact * radius)
			* CFrame.Angles(0, 0, if side > 0 then math.pi else 0)
		flash = clash(contact, 1.1, true)
	end
	local steps: { (number, number) -> () } = {}
	for i, degrees in { 12, 68, 142, 196, 251, 318 } do
		local axis = CFrame.Angles(0, 0, math.rad(degrees))
		local sign = if i % 2 == 0 then 1 else -1
		local path = {
			Vector3.new(0.08, 0, 0.995),
			Vector3.new(0.43, 0.13 * sign, 0.9),
			Vector3.new(0.52, -0.08 * sign, 0.86),
			Vector3.new(0.96, 0.12 * sign, 0.29),
		}
		for j = 2, #path do
			local a, b = point(root), point(root)
			local crack = beam(root, a, b, if i % 2 == 0 then FRACTURE else SPARK)
			local from = if j == 2 then impact else axis * path[j - 1]
			local to = axis * path[j]
			table.insert(steps, function(grow: number, collapse: number)
				local amount = math.clamp(grow * 3 - (j - 2), 0, 1)
				local scale = radius * (1 - collapse)
				a.Position = from * scale
				b.Position = from:Lerp(to, amount) * scale
				crack.Width0 = (0.32 - 0.04 * j) * amount * (1 - collapse)
				crack.Width1 = if j == #path then 0 else crack.Width0 * 0.8
			end)
		end
		if shell then
			local shard = fragment(root, Enum.PartType.Wedge, if i % 2 == 0 then ROSE else WHITE)
			table.insert(steps, function(_: number, collapse: number)
				local t = collapse
				local travel = 1 - (1 - t) ^ 3
				local frame = root.WorldCFrame
					* CFrame.new(-side * travel, 2.4 * t - 5.2 * t * t, 0)
					* axis
					* CFrame.new(
						radius
							* (
								path[#path]
								+ Vector3.new(0.63 + 0.24 * sign, sign * 0.16, 0.2) * travel
							)
					)
				shard.CFrame = frame * CFrame.Angles(0.4 * sign, math.pi / 2 + 3 * t, sign * 4 * t)
				shard.Size = Vector3.new(0.23, 0.65, 1.55 + 0.45 * sign) * (1 - t * 0.75)
				shard.Transparency = if t == 0 then 1 else t * t
			end)
		end
	end
	local function draw(seconds: number)
		local grow = math.clamp(seconds / guard.fractureSeconds, 0, 1)
		local collapse = math.clamp((seconds - guard.fractureSeconds) / guard.shatterSeconds, 0, 1)
		if flash then
			flash(seconds)
		end
		if shock then
			shock(if collapse > 0 then math.min(1, 0.18 + collapse * 1.6) else 1)
		end
		if shell then
			shell.Size = Vector3.one * diameter * math.max(0.01, 1 - collapse * 2)
			shell.CFrame = root.WorldCFrame
			shell.Transparency = math.min(1, 0.79 + 0.4 * collapse)
		end
		for _, step in steps do
			step(grow, collapse)
		end
	end
	draw(if reduced then guard.fractureSeconds else 0)
	local elapsed = 0
	scope:Connect(RunService.Heartbeat, function(dt: number)
		elapsed += dt
		if elapsed >= guard.fractureSeconds + guard.shatterSeconds then
			owner:Remove(scope)
		elseif not reduced then
			draw(elapsed)
		end
	end)
end

local function directionToAttacker(part: BasePart, attacker: Model?): Vector3
	local source = attacker and attacker:FindFirstChild("HumanoidRootPart")
	if source and source:IsA("BasePart") then
		local offset = source.Position - part.Position
		if offset.Magnitude > 0.01 then
			return offset.Unit
		end
	end
	return part.CFrame.LookVector
end

function ImpactBurst.Play(
	owner: Trove.Trove,
	part: BasePart,
	attacker: Model?,
	blocked: boolean,
	contactPoint: Vector3?,
	involved: boolean,
	launchVelocity: Vector3?,
	move: unknown,
	crowded: boolean?
)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	-- Both players may have crossed by the time the confirmation arrives.
	local planar = launchVelocity and launchVelocity * Vector3.new(1, 0, 1)
	local outward = if planar and planar.Magnitude > 0.01
		then -planar.Unit
		else directionToAttacker(part, attacker)
	local view = camera.CFrame
	local toCamera = view.Position - part.Position
	if toCamera.Magnitude > 140 or toCamera.Magnitude < 0.01 then
		return
	end
	-- At close range, placing a ripple directly toward the attacker can
	-- center it on the attacker's back. Project the incoming side onto
	-- the visible hemisphere and lift the core clear of the foreground.
	local near = toCamera.Unit
	local side = outward:Dot(view.RightVector)
	local shellSample = if blocked and contactPoint
		then part.CFrame:PointToObjectSpace(contactPoint)
		else nil
	local function surface(cf: CFrame): Vector3
		if shellSample then
			local visible = ImpactBurst.ShieldPoint(
				part.Position,
				part.Size.X * 0.5,
				part.CFrame * shellSample,
				cf.Position
			)
			if visible then
				return visible
			end
		end
		local eye = cf.Position - part.Position
		local normal = (if eye.Magnitude > 0.01 then eye.Unit else near)
			+ cf.RightVector * (outward:Dot(cf.RightVector) * 1.2)
			+ cf.UpVector * 0.25
		return part.Position
			+ (if normal.Magnitude > 0.01 then normal.Unit else near) * (part.Size.X * 0.49)
	end
	local chest = view.RightVector * (side * 0.8)
		+ view.UpVector * (0.8 * math.abs(outward:Dot(near)))
	local follows = blocked and part.Name == "GuardShell"
	local scale = if involved then 1 else CombatRuntime.observerImpact.burstScale
	if crowded then
		scale *= profiles.overlapScale
	end
	local origin = if follows
		then surface(view)
		elseif contactPoint and not blocked then ImpactBurst.VisiblePoint(
			part.CFrame,
			part.Size,
			contactPoint,
			view.Position,
			part.Parent,
			attacker
		)
		elseif part.Name == "ShieldFace" then part.Position + near * 0.28
		else part.Position + chest + near * math.min(1.2, toCamera.Magnitude * 0.25)

	if contactPoint and not blocked then
		-- Preserve the intended screen size even for a deeply occluded sample.
		local distance = (contactPoint - view.Position).Magnitude
		if distance > 0.01 then
			scale *= (origin - view.Position).Magnitude / distance
		end
	end
	local scope = owner:Extend()
	local root = scope:Add(Instance.new("Attachment"))
	root.Name = if blocked then "ShieldRipple" else "SwordImpact"
	root.Parent = if follows then part else workspace.Terrain
	-- Orient the longest rays along the projected launch, with a diagonal silhouette head-on.
	local forward = -outward
	local dx, dy = forward:Dot(view.RightVector), forward:Dot(view.UpVector)
	local heading = if dx * dx + dy * dy < 0.08 then math.rad(28) else math.atan2(dy, dx)
	root.WorldCFrame = CFrame.new(origin) * view.Rotation * CFrame.Angles(0, 0, heading)
	local steps: { (number) -> () } = {}
	local flash: ((number) -> ())? = nil
	local reduced = isReduced()
	if blocked then
		local aspect = 1 - 0.51 * math.abs(side)
		table.insert(steps, ripple(root, CYAN, 3.1 * scale, 0.36 * scale, aspect))
		if involved and not reduced then
			table.insert(steps, ripple(root, BLUE, 3.42, 0.21, aspect))
			table.insert(steps, ripple(root, WHITE, 2.62, 0.15, aspect))
			local contact = scope:Add(point(workspace.Terrain))
			contact.WorldCFrame = root.WorldCFrame
			flash = clash(contact, 1, false)
			flash(0)
		end
	else
		local cut = ImpactBurst.CutAngle(move, forward, view)
		local angle = if cut then math.deg(cut - heading) else nil
		table.insert(steps, strike(root, scale, involved and not crowded, reduced, angle, move))
	end
	local seconds = if blocked
		then CombatRuntime.hitStop.blockSeconds + guard.blockRecoilSeconds
		elseif reduced then 0.3
		else ImpactBurst.Profile(move).durationSeconds
	for _, draw in steps do
		draw(if reduced then 0.38 else 0)
	end
	local elapsed = 0
	scope:Connect(
		if follows then RunService.PreRender else RunService.Heartbeat,
		function(dt: number)
			elapsed += dt
			if elapsed >= seconds then
				owner:Remove(scope)
				return
			end
			if follows then
				if not root.Parent or not part:IsDescendantOf(workspace) then
					owner:Remove(scope)
					return
				end
				local current = workspace.CurrentCamera
				if current then
					root.WorldCFrame = CFrame.new(surface(current.CFrame))
						* current.CFrame.Rotation
						* CFrame.Angles(0, 0, heading)
				end
			end
			if reduced then
				return
			end
			if flash then
				flash(elapsed)
			end
			local t = elapsed / seconds
			for _, draw in steps do
				draw(t)
			end
		end
	)
end

return table.freeze(ImpactBurst)
