--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/LaunchDust
-- Follow the flight arc in world space without adding anything to the live rig.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Trove = require(ReplicatedStorage.Packages.Trove)

type Cluster = { folder: Folder, scope: Trove.Trove }

local LaunchDust = {}
local CREAM = Color3.fromRGB(255, 245, 214)
local SHADE = Color3.fromRGB(218, 204, 185)
local HONEY = Color3.fromRGB(255, 192, 66)
local MAX_STEP_STUDS = 10
local PUFF_SECONDS = 0.41
local FAN_SECONDS = 0.34
local TAPER = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.4),
	NumberSequenceKeypoint.new(0.19, 1),
	NumberSequenceKeypoint.new(1, 0),
})
local FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.62),
	NumberSequenceKeypoint.new(0.22, 0.15),
	NumberSequenceKeypoint.new(1, 1),
})

local function createPart(
	parent: Folder,
	name: string,
	cf: CFrame,
	size: Vector3,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CFrame = cf
	part.Size = size
	part.Parent = parent
	return part
end

local function cluster(owner: Trove.Trove, name: string, duration: number): Cluster
	local scope = owner:Extend()
	local folder = scope:Add(Instance.new("Folder"))
	folder.Name = name
	folder.Parent = workspace
	scope:Add(task.delay(duration, function()
		scope:Pop(coroutine.running())
		owner:Remove(scope)
	end))
	return { folder = folder, scope = scope }
end

local function puff(
	group: Cluster,
	origin: Vector3,
	drift: Vector3,
	diameter: number,
	color: Color3,
	duration: number,
	transparency: number
)
	local part =
		createPart(group.folder, "Puff", CFrame.new(origin), Vector3.one * (diameter * 0.58), color)
	part.Shape = Enum.PartType.Ball
	part.Transparency = transparency
	local tween = TweenService:Create(part, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		Position = origin + drift,
		Size = Vector3.one * diameter,
		Transparency = 1,
	})
	group.scope:Add(tween)
	tween:Play()
end

local function visible(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < 140
end

local function ribbon(
	owner: Trove.Trove,
	origin: Vector3,
	side: Vector3,
	involved: boolean
): (Attachment, Trail)
	local root = owner:Add(Instance.new("Attachment"))
	root.Name = "LaunchRibbonRoot"
	root.Parent = workspace.Terrain
	root.WorldPosition = origin
	local left, right = Instance.new("Attachment"), Instance.new("Attachment")
	left.Position = side * (if involved then 0.47 else 0.25)
	right.Position = -left.Position
	left.Parent = root
	right.Parent = root

	local trail = Instance.new("Trail")
	trail.Name = "LaunchRibbon"
	trail.Attachment0 = left
	trail.Attachment1 = right
	trail.Enabled = visible(origin)
	trail.FaceCamera = true
	trail.MinLength = 0.08
	trail.Lifetime = if involved then 0.14 else 0.095
	trail.WidthScale = TAPER
	trail.Color = ColorSequence.new(CREAM, HONEY)
	trail.Transparency = FADE
	trail.LightEmission = 0.45
	trail.LightInfluence = 0
	trail.Parent = root
	return root, trail
end

function LaunchDust.Start(
	owner: Trove.Trove,
	origin: Vector3,
	direction: Vector3,
	involved: boolean,
	reduced: boolean
): ((Vector3) -> (), () -> ())
	if reduced then
		return function(_: Vector3) end, function() end
	end
	local side = direction:Cross(Vector3.yAxis)
	local anchor, trail = ribbon(owner, origin, side, involved)
	local spacing = if involved then 3.6 else 5.2
	local previous = origin
	local remainder = 0
	local index = 0
	local stopped = false
	local function sample(position: Vector3)
		if stopped then
			return
		end
		local delta = position - previous
		local distance = delta.Magnitude
		-- Disable for one sample so a replication jump cannot draw a long
		-- segment from the last rendered position, even after Clear().
		if distance > MAX_STEP_STUDS or not visible(position) then
			if trail.Enabled then
				trail.Enabled = false
				trail:Clear()
			end
			remainder = 0
		elseif distance > 0.001 then
			trail.Enabled = true
			local flight = delta.Unit
			local nextDistance = spacing - remainder
			while nextDistance <= distance do
				index += 1
				local center = previous + flight * (nextDistance - 0.8)
				local group = cluster(owner, "LaunchSmoke", PUFF_SECONDS)
				local drift = Vector3.yAxis * 0.86 - flight * 0.55
				local size = if index % 3 == 0 then 2.7 else 2.1
				if involved then
					-- Separate the lobes vertically as well as sideways so the
					-- cluster keeps its shape in a side view of the launch.
					local flank = side * (if index % 2 == 0 then 1 else -1)
					local offset = flank * 0.64 + side:Cross(flight) * 0.42
					puff(group, center, drift, size, CREAM, PUFF_SECONDS, 0.16)
					puff(
						group,
						center + offset - flight * 0.4,
						drift + offset,
						size * 0.69,
						SHADE,
						PUFF_SECONDS,
						0.18
					)
					puff(
						group,
						center - offset + flight * 0.44,
						drift - offset,
						size * 0.48,
						CREAM,
						PUFF_SECONDS,
						0.2
					)
				else
					puff(group, center, drift, size * 0.7, CREAM, PUFF_SECONDS, 0.35)
				end
				nextDistance += spacing
			end
			remainder = (remainder + distance) % spacing
		end
		anchor.WorldPosition = position
		previous = position
	end
	local function stop()
		stopped = true
		-- Let the final segments taper away in place.
		trail.Enabled = false
		owner:Add(task.delay(trail.Lifetime, function()
			owner:Pop(coroutine.running())
			owner:Remove(anchor)
		end))
	end
	return sample, stop
end

function LaunchDust.Slam(
	owner: Trove.Trove,
	floor: RaycastResult,
	radius: number,
	involved: boolean,
	reduced: boolean
)
	if not visible(floor.Position) then
		return
	end
	local group = cluster(owner, "SlamLanding", FAN_SECONDS)
	local origin = floor.Position + floor.Normal * 0.09
	local plane = CFrame.lookAlong(origin, floor.Normal:Cross(Vector3.xAxis), floor.Normal)
	-- A broken circle marks the actual landing reach even when nobody was hit.
	local count = if involved then 16 else 12
	for i = 1, count do
		local ray = plane * CFrame.Angles(0, 2 * math.pi * i / count, 0)
		local size = Vector3.new(4.9 * radius / count, 0.06, 0.16)
		local arc = createPart(
			group.folder,
			"Rim",
			ray + ray.LookVector * (if reduced then radius else radius * 0.65),
			size,
			HONEY
		)
		arc.Material = Enum.Material.Neon
		arc.Transparency = if reduced or not involved then 0.52 else 0.18
		local fade = TweenService:Create(arc, TweenInfo.new(0.26, Enum.EasingStyle.Quad), {
			Position = origin + ray.LookVector * radius,
			Transparency = 1,
		})
		group.scope:Add(fade)
		fade:Play()
		if not reduced and i % 2 == 0 then
			puff(
				group,
				origin + ray.LookVector,
				ray.LookVector * 2.6,
				1.05,
				CREAM,
				FAN_SECONDS,
				0.32
			)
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
)
	if not visible(floor.Position) then
		return
	end
	local group = cluster(owner, "LandingDust", FAN_SECONDS)
	local normal = floor.Normal
	local origin = floor.Position + normal * 0.12
	local forward = (direction - normal * direction:Dot(normal)).Unit
	local side = normal:Cross(forward)
	for _, sign in { -1, 1 } do
		local flank = side * sign
		if reduced or not hard then
			-- A short drop only kicks out a puff at each foot. Keep the skid
			-- streaks and wide fan for a fast descent.
			local drift = if reduced then Vector3.zero else flank * 1.15 + normal * 0.25
			local size = if reduced
				then (if hard then 0.86 else 0.58)
				elseif involved then 1.15
				else 0.76
			puff(
				group,
				origin + flank * 0.8,
				drift,
				size,
				CREAM,
				FAN_SECONDS,
				if reduced then 0.53 else 0.28
			)
			continue
		end

		-- Throw dust out to each side and back, leaving the recovery pose clear.
		local scale = if involved then 1 else 0.65
		for i, degrees in { 66, 116, 154 } do
			local angle = math.rad(degrees)
			local dir = forward * math.cos(angle) + flank * math.sin(angle)
			local drift = dir * (if i == 2 then 3.85 else 2.6) * scale + normal * 0.42
			puff(
				group,
				origin + dir * 0.62,
				drift,
				(if i == 2 then 1.8 else 1.2) * scale,
				if i == 2 then CREAM else SHADE,
				FAN_SECONDS,
				0.12
			)
			if involved then
				puff(
					group,
					origin + dir + flank * 0.36,
					drift * 0.78 + normal * 0.52,
					0.86,
					CREAM,
					FAN_SECONDS,
					0.22
				)
			end
		end
		if involved then
			local start = origin + flank * 0.88
			local skid = createPart(
				group.folder,
				"Skid",
				CFrame.lookAlong(start, forward, normal),
				Vector3.new(0.16, 0.065, 1.9),
				HONEY
			)
			skid.Material = Enum.Material.Neon
			local tween = TweenService:Create(
				skid,
				TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{
					Position = start + forward * 3.9,
					Size = Vector3.new(0.04, 0.02, 0.15),
					Transparency = 1,
				}
			)
			group.scope:Add(tween)
			tween:Play()
		end
	end
end

return table.freeze(LaunchDust)
