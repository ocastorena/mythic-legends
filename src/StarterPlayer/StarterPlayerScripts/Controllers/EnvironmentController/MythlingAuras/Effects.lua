--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/EnvironmentController/MythlingAuras/Effects
-- The model pivot is at the feet. All effects belong to a single local attachment.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage.Shared.Types)
local Effects = {}

type Update = (number) -> ()
export type View = {
	root: BasePart,
	detailed: boolean,
	quality: number,
	update: Update?,
	destroy: () -> (),
}

local TAU = 2 * math.pi
local COLORS = {
	Fire = Color3.fromHex("ff5823"),
	Water = Color3.fromHex("22c7ff"),
	Earth = Color3.fromHex("75e540"),
	Air = Color3.fromHex("94fff6"),
	Light = Color3.fromHex("ffcf48"),
	Dark = Color3.fromHex("ab55ff"),
}
local WHITE = Color3.fromHex("fffdfa")
local FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.14, 0.05),
	NumberSequenceKeypoint.new(0.6, 0.12),
	NumberSequenceKeypoint.new(1, 1),
})

local function point(parent: Attachment, position: Vector3): Attachment
	local node = Instance.new("Attachment")
	node.Position = position
	node.Parent = parent
	return node
end

local function particles(node: Attachment, color: Color3, texture: string, rate: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/" .. texture
	emitter.Transparency = FADE
	emitter.Color = ColorSequence.new(color:Lerp(WHITE, 0.65), color)
	emitter.Size = NumberSequence.new(0.55, 0.12)
	emitter.Lifetime = NumberRange.new(1.2, 1.8)
	emitter.Speed = NumberRange.new(1.5, 2.6)
	emitter.SpreadAngle = Vector2.new(18, 18)
	emitter.RotSpeed = NumberRange.new(-50, 50)
	emitter.LightInfluence = 0
	emitter.LightEmission = 0.35
	emitter.Rate = rate
	emitter.Parent = node
	return emitter
end

local function wisps(node: Attachment, color: Color3, fire: boolean, quality: number)
	local texture = if fire then "particles/fire_main.dds" else "particles/smoke_main.dds"
	local plume = particles(node, color, texture, 6 * quality)
	plume.Size = NumberSequence.new(if fire then 1.6 else 1.35, 0.5)
	if fire then
		plume.Squash = NumberSequence.new(-0.32)
	end
	plume.Speed = NumberRange.new(1, 1.8)
	plume.Lifetime = NumberRange.new(0.8, 1.4)
	plume.Color = if fire
		then ColorSequence.new(Color3.fromHex("ffcc38"), color)
		else ColorSequence.new(Color3.fromHex("53228c"), color)
	plume.LightEmission = if fire then 0.6 else 0.1
	plume.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.24, if fire then 0.12 else 0.32),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function round(parent: Instance, size: number, x: number, y: number, color: Color3)
	local shape = Instance.new("Frame")
	shape.AnchorPoint = Vector2.one * 0.5
	shape.Position = UDim2.fromScale(x, y)
	shape.Size = UDim2.fromScale(size, size)
	shape.BorderSizePixel = 0
	shape.BackgroundColor3 = color
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = shape
	shape.Parent = parent
	return shape, corner
end

-- Each small sprite sits in world space, so it can pass behind the creature.
local function sprite(node: Attachment, element: Types.Element, color: Color3)
	local gui = Instance.new("BillboardGui")
	gui.Adornee = node
	gui.LightInfluence = 0
	gui.Name = element
	gui.Parent = node
	local body, corners = round(gui, 0.85, 0.5, 0.5, color)
	if element == "Earth" then
		body.Size = UDim2.fromScale(0.72, 0.72)
		corners.TopLeftRadius = UDim.new(1, 0)
		corners.BottomRightRadius = UDim.new(1, 0)
		corners.TopRightRadius = UDim.new()
		corners.BottomLeftRadius = UDim.new()
		body.BackgroundColor3 = Color3.fromHex("44b93a")
		local vein = round(body, 0.75, 0.5, 0.5, Color3.fromHex("c1ff73"))
		vein.Size = UDim2.fromScale(0.96, 0.115)
		vein.Rotation = -45
	else
		local water = element == "Water"
		body.BackgroundTransparency = if water then 0.52 else 0.05
		if not water then
			body.BackgroundColor3 = Color3.fromHex("421073")
		end
		local rim = Instance.new("UIStroke")
		rim.Color = color:Lerp(WHITE, 0.45)
		rim.Thickness = 1.25
		rim.Parent = body
		round(body, 0.26, 0.32, 0.27, WHITE)
	end
	return gui, body
end

local function orbit(
	origin: Attachment,
	element: Types.Element,
	color: Color3,
	count: number
): Update
	local sprites = {}
	for i = 1, count do
		local node = point(origin, Vector3.zero)
		local gui, body = sprite(node, element, color)
		sprites[i] = { node = node, gui = gui, body = body }
	end
	return function(t: number)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = origin.WorldCFrame:PointToObjectSpace(camera.CFrame.Position)
		local front = math.atan2(eye.Z, eye.X)
		for i, item in sprites do
			local phase = (t * 0.36 + i / count) % 1
			local angle = t * 1.15 + i * 2.4
			local y = 0.25 + 4.1 * phase
			local size = 0.55 * math.min(1, phase * 6, (1 - phase) * 5)
			if element == "Dark" then
				y = 1.9 + 1.2 * math.sin(angle * 2)
				size = 0.35
			elseif element == "Earth" then
				item.body.Rotation = 38 + 58 * math.sin(angle * 2)
				size *= 1.25
			end
			-- Shrink away before crossing the face, even when viewed from the side.
			local relative = angle - front
			if math.cos(relative) > 0 then
				size *= math.clamp((math.abs(math.sin(relative)) - 0.54) * 4, 0, 1)
			end
			item.gui.Enabled = size > 0.08
			item.gui.Size = UDim2.fromScale(size, size)
			item.node.Position = Vector3.new(2.15 * math.cos(angle), y, 2.15 * math.sin(angle))
		end
	end
end

local function windRibbons(origin: Attachment, color: Color3): Update
	local arcs = {}
	local radius = 2.4
	for i = 1, 2 do
		local a, b = point(origin, Vector3.zero), point(origin, Vector3.zero)
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a, b
		beam.FaceCamera = true
		beam.LightInfluence = 0
		beam.LightEmission = 0.4
		beam.Segments = 10
		beam.Color = ColorSequence.new(color, WHITE)
		beam.Transparency = NumberSequence.new(0.22)
		beam.Width0 = 0
		beam.Width1 = 0.18
		beam.CurveSize0 = radius * 0.552285
		beam.CurveSize1 = beam.CurveSize0
		beam.Parent = origin
		arcs[i] = { a = a, b = b }
	end
	return function(t: number)
		for i, arc in arcs do
			local angle = t * 2.5 + i * math.pi
			local y = 0.65 + (i - 1) * 1.35 + 0.25 * math.sin(2 * t)
			local plane = CFrame.new(0, y, 0) * CFrame.Angles(0, angle, 0)
			arc.a.CFrame = plane * CFrame.new(0, 0, radius)
			arc.b.CFrame = plane * CFrame.Angles(0, TAU / 4, 0) * CFrame.new(0, 0.68, radius)
		end
	end
end

function Effects.Create(
	root: BasePart,
	element: Types.Element,
	detailed: boolean,
	quality: number
): View
	local color = COLORS[element]
	local origin = Instance.new("Attachment")
	origin.Name = "MythlingAura"
	origin.CFrame = root.PivotOffset
	origin.Parent = root
	local rim = Instance.new("Highlight")
	rim.Name = "ElementRim"
	rim.Adornee = root
	rim.DepthMode = Enum.HighlightDepthMode.Occluded
	rim.FillColor = color
	rim.FillTransparency = 0.94
	rim.OutlineColor = color
	rim.OutlineTransparency = 0.23
	rim.Parent = origin
	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Brightness = 1.7
	glow.Range = 5.5
	glow.Shadows = false
	glow.Parent = point(origin, Vector3.yAxis * 1.15)

	local update: Update? = nil
	if detailed then
		local fire = element == "Fire"
		local light = element == "Light"
		for i = 1, 3 do
			local angle = TAU * i / 3
			local node =
				point(origin, Vector3.new(1.6 * math.sin(angle), 0.28, 1.6 * math.cos(angle)))
			local texture = if fire
				then "particles/SquareParticle.png"
				elseif light then "sparkle.png"
				else "particles/sparkles_main.dds"
			local flecks = particles(node, color, texture, (if fire then 5 else 2.5) * quality)
			if fire then
				flecks.Size = NumberSequence.new(0.14, 0.035)
				flecks.Squash = NumberSequence.new(-0.38)
				flecks.Speed = NumberRange.new(2, 3.5)
			elseif light then
				flecks.LightEmission = 1
				flecks.Size = NumberSequence.new(1, 0.45)
			end
			if fire or element == "Dark" then
				wisps(node, color, fire, quality)
			end
		end
		if element == "Air" then
			update = windRibbons(origin, color)
		elseif not fire and not light then
			update = orbit(origin, element, color, if quality < 0.6 then 4 else 6)
		end
	end

	local offset = (root.Position.X + root.Position.Z * 0.73) % TAU
	local animate = update
	return {
		root = root,
		quality = quality,
		detailed = detailed,
		update = if animate
			then function(t: number)
				animate(t + offset)
			end
			else nil,
		destroy = function()
			origin:Destroy()
		end,
	}
end

return table.freeze(Effects)
