--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ImpactBurst
-- Strikes and fractures stay at contact. A surviving GuardShell carries its ripple.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trove = require(ReplicatedStorage.Packages.Trove)
local CombatRuntime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local GuardFeedback = require(script.Parent.GuardFeedback)
local guard = CombatRuntime.guard

local ImpactBurst = {}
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
local CUT = ColorSequence.new({
	ColorSequenceKeypoint.new(0, WHITE),
	ColorSequenceKeypoint.new(0.22, Color3.fromRGB(203, 255, 48)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(9, 248, 118)),
})
local SHARD = ColorSequence.new({
	ColorSequenceKeypoint.new(0, WHITE),
	ColorSequenceKeypoint.new(0.33, GOLD),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 58, 12)),
})
local BLOCK = ColorSequence.new(WHITE, CYAN)
local FRACTURE = ColorSequence.new(WHITE, ROSE)
local EMBER = ColorSequence.new(GOLD, AMBER)
local STRIKE_TRANSPARENCY = NumberSequence.new(0.08)

local function isReduced(): boolean
	return require(script.Parent.Parent.Parent.UI.Motion).IsReduced()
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
	local right = if across < 0 then -1 else 1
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
	return function(degrees: number, length: number, width: number, color: ColorSequence): Stroke
		local radians = math.rad(degrees)
		local offset = Vector3.new(math.cos(radians), math.sin(radians), 0) * length * scale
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
			a.Position = offset * tail
			b.Position = offset * tip
			line.Width0 = width * scale * thickness
		end
	end
end

local function strike(
	root: Attachment,
	scale: number,
	involved: boolean,
	reduced: boolean,
	angle: number?,
	finisher: boolean
): (number) -> ()
	local stroke = strokeBuilder(root, scale, STRIKE_TRANSPARENCY)
	-- Keep the gold spokes in the launch plane. The longer, two-sided
	-- white-hot line cuts across them in the direction of the blade.
	local points: { Stroke }
	local core: { Stroke } = {}
	local sparks: { Stroke } = {}
	local cut: { Stroke } = {}
	local full = involved and not reduced
	if angle then
		local reach = if finisher then 5.8 else 4.65
		cut = {
			stroke(angle, reach, 0.76, CUT),
			stroke(angle + 180, reach * 0.76, 0.76, CUT),
		}
		points = {
			stroke(0, 3.95, 1.22, SHARD),
			stroke(47, 2.15, 0.74, SHARD),
			stroke(112, 1.73, 0.64, SHARD),
			stroke(197, 2.16, 0.86, SHARD),
			stroke(294, 2.88, 0.88, SHARD),
		}
		if full then
			core = {
				stroke(angle, reach * 0.93, 0.34, SPARK),
				stroke(angle + 180, reach * 0.7, 0.34, SPARK),
				stroke(angle + 88, 1.78, 0.84, SPARK),
				stroke(angle - 92, 1.4, 0.84, SPARK),
			}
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
	if full then
		sparks = {
			stroke(16, 5.35, 0.32, EMBER),
			stroke(-27, 4.5, 0.44, EMBER),
			stroke(158, 3.8, 0.32, EMBER),
		}
	end
	return function(t: number)
		-- Hold the white center through the first hit pause, then peel off
		-- the small sparks as the spokes open a gap around the defender.
		local spread = 1 - math.max(0, 1 - 2.6 * t) ^ 3
		local fade = math.max(0, 1 - (t / 0.8) ^ 2)
		for _, draw in points do
			draw((1 - fade) ^ 2, 0.58 + 0.42 * spread, fade ^ 2)
		end
		local slash = 1 - math.clamp((t - 0.22) / 0.42, 0, 1)
		for _, draw in cut do
			draw((1 - slash) ^ 2, 0.72 + 0.28 * spread, slash ^ 2)
		end
		local flash = math.clamp((0.5 - t) / 0.3, 0, 1)
		for _, draw in core do
			draw(0, flash, flash)
		end
		local drift = math.max(0, (t - 0.2) / 0.8)
		local tip = 1 - 0.55 * (1 - drift) ^ 2
		local size = 4 * drift * (1 - drift)
		for _, draw in sparks do
			draw(tip - 0.33 * size, tip, size)
		end
	end
end

-- The ring travels with a surviving shell. Keep the flash and the reflected
-- sparks at the contact point, even if replication delays the start of the skid.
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
	local pause = CombatRuntime.hitStop.durationSeconds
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
-- immunity from a solid strike, a contact glint or a circular Shield ripple.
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
	slide: GuardFeedback.Slide?,
	contactPoint: Vector3?,
	involved: boolean,
	launchVelocity: Vector3?,
	move: unknown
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
	local function surface(cf: CFrame): Vector3
		local eye = cf.Position - part.Position
		local normal = (if eye.Magnitude > 0.01 then eye.Unit else near)
			+ cf.RightVector * (outward:Dot(cf.RightVector) * 1.2)
			+ cf.UpVector * 0.25
		return part.Position
			+ (if normal.Magnitude > 0.01 then normal.Unit else near) * (part.Size.X * 0.49)
	end
	local chest = view.RightVector * (side * 0.8)
		+ view.UpVector * (0.8 * math.abs(outward:Dot(near)))
	local predicted = contactPoint ~= nil
	local follows = slide ~= nil and part.Name == "GuardShell"
	local scale = if involved then 1 else CombatRuntime.observerImpact.burstScale
	local origin = if contactPoint
		then contactPoint
		elseif follows then surface(view)
		elseif part.Name == "ShieldFace" then part.Position + near * 0.28
		else part.Position + chest + near * math.min(1.2, toCamera.Magnitude * 0.25)

	local scope = owner:Extend()
	local root = scope:Add(Instance.new("Attachment"))
	root.Name = if predicted then "ContactGlint" elseif slide then "ShieldRipple" else "SwordImpact"
	root.Parent = if follows then part else workspace.Terrain
	-- Orient the longest rays along the projected launch, with a diagonal silhouette head-on.
	local forward = -outward
	local dx, dy = forward:Dot(view.RightVector), forward:Dot(view.UpVector)
	local heading = if dx * dx + dy * dy < 0.08 then math.rad(28) else math.atan2(dy, dx)
	root.WorldCFrame = CFrame.new(origin) * view.Rotation * CFrame.Angles(0, 0, heading)
	local steps: { (number) -> () } = {}
	local flash: ((number) -> ())? = nil
	local reduced = isReduced()
	if predicted then
		local stroke = strokeBuilder(root, scale, nil)
		for i = 0, 3 do
			local glint = stroke(90 * i, if i % 2 == 0 then 0.98 else 0.58, 0.24, SPARK)
			table.insert(steps, function(t: number)
				local travel = 1 - (1 - t) ^ 3
				glint(t ^ 3, 0.44 + 0.56 * travel, (1 - t) ^ 2)
			end)
		end
	elseif slide then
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
		table.insert(steps, strike(root, scale, involved, reduced, angle, move == "Finisher"))
	end
	local seconds = if slide and follows
		then slide.duration + guard.slideWaitSeconds
		elseif reduced then 0.3
		elseif predicted then 0.09
		elseif slide then slide.duration
		else 0.245
	for _, draw in steps do
		draw(if reduced then 0.38 else 0)
	end
	local elapsed = 0
	scope:Connect(
		if follows then RunService.PreRender else RunService.Heartbeat,
		function(dt: number)
			elapsed += dt
			if elapsed >= seconds or (slide and slide.elapsed >= slide.duration) then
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
			local t = if slide and follows then GuardFeedback.Ripple(slide) else elapsed / seconds
			for _, draw in steps do
				draw(t)
			end
		end
	)
end

return table.freeze(ImpactBurst)
