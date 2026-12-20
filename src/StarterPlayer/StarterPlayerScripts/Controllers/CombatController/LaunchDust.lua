--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/LaunchDust
-- Short world-space smoke clusters and a low fan aligned to the landing surface.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Trove = require(ReplicatedStorage.Packages.Trove)

local LaunchDust = {}
local CREAM = Color3.fromRGB(255, 245, 214)
local SHADE = Color3.fromRGB(218, 204, 185)
local HONEY = Color3.fromRGB(255, 204, 100)
local SPACING_STUDS = 3.4
local PUFF_SECONDS = 0.48
local FAN_SECONDS = 0.38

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

local function cluster(owner: Trove.Trove, name: string, duration: number): Folder
	local folder = owner:Add(Instance.new("Folder"))
	folder.Name = name
	folder.Parent = workspace
	local timer = task.delay(duration, function()
		owner:Pop(coroutine.running())
		owner:Remove(folder)
	end)
	owner:Add(timer)
	return folder
end

local function puff(
	folder: Folder,
	origin: Vector3,
	drift: Vector3,
	diameter: number,
	color: Color3,
	duration: number
)
	local part =
		createPart(folder, "Puff", CFrame.new(origin), Vector3.one * (diameter * 0.6), color)
	part.Shape = Enum.PartType.Ball
	part.Transparency = 0.05
	TweenService
		:Create(part, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = origin + drift,
			Size = Vector3.one * diameter,
			Transparency = 1,
		})
		:Play()
end

local function visible(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < 140
end

function LaunchDust.Start(owner: Trove.Trove, origin: Vector3): (Vector3) -> ()
	local previous = origin
	local remainder = 0
	local index = 0
	return function(position: Vector3)
		local delta = position - previous
		local distance = delta.Magnitude
		-- Do not connect discontinuities or fill a long replication gap in a single frame.
		if distance > SPACING_STUDS * 3 then
			remainder = 0
		elseif distance > 0.001 then
			local direction = delta.Unit
			local side = direction:Cross(Vector3.yAxis)
			local nextDistance = SPACING_STUDS - remainder
			while nextDistance <= distance do
				local center = previous + direction * nextDistance
				index += 1
				if visible(center) then
					local folder = cluster(owner, "LaunchSmoke", PUFF_SECONDS)
					local drift = Vector3.yAxis * 1.3 - direction * 0.6
					local flank = side * (if index % 2 == 0 then 1 else -1)
					local size = if index % 3 == 0 then 2.9 else 2.35
					puff(folder, center, drift, size, CREAM, PUFF_SECONDS)
					puff(
						folder,
						center + flank * 0.48 - direction * 0.41,
						drift + flank * 0.85,
						size * 0.72,
						SHADE,
						PUFF_SECONDS
					)
					puff(
						folder,
						center - flank * 0.35 + direction * 0.56,
						drift - flank * 0.64,
						size * 0.52,
						CREAM,
						PUFF_SECONDS
					)
					-- Narrow speed lines leave space around the silhouette.
					if index % 2 == 1 then
						local start = center + flank * 1.15 + Vector3.yAxis * 0.55
						local streak = createPart(
							folder,
							"SpeedLine",
							CFrame.lookAlong(start, direction),
							Vector3.new(0.095, 0.095, 4.8),
							CREAM
						)
						streak.Material = Enum.Material.Neon
						TweenService:Create(streak, TweenInfo.new(0.16), {
							Size = Vector3.new(0.02, 0.02, 0.2),
							Position = start - direction * 1.5,
							Transparency = 1,
						}):Play()
					end
				end
				nextDistance += SPACING_STUDS
			end
			remainder = (remainder + distance) % SPACING_STUDS
		end
		previous = position
	end
end

function LaunchDust.Land(owner: Trove.Trove, floor: RaycastResult)
	if not visible(floor.Position) then
		return
	end
	local folder = cluster(owner, "LandingDust", FAN_SECONDS)
	local normal = floor.Normal
	local origin = floor.Position + normal * 0.12
	local tangent = normal:Cross(Vector3.zAxis).Unit
	local across = normal:Cross(tangent)
	for i = 1, 10 do
		local theta = i * math.pi * 0.2 + 0.09 * math.sin(i * 4)
		local dir = tangent * math.cos(theta) + across * math.sin(theta)
		local long = i % 2 == 0
		local reach = if long then 4.2 else 2.7
		local drift = dir * reach + normal * 0.34
		puff(
			folder,
			origin + dir * 0.85,
			drift,
			if long then 1.65 else 1.15,
			if long then CREAM else SHADE,
			FAN_SECONDS
		)
		if long then
			local flank = normal:Cross(dir)
			puff(
				folder,
				origin + dir + flank * 0.3,
				drift * 0.86 + flank * 0.72,
				1.2,
				SHADE,
				FAN_SECONDS
			)
			puff(folder, origin + dir * 0.7, drift * 0.56 + normal * 0.8, 0.68, CREAM, FAN_SECONDS)
			local shard = createPart(
				folder,
				"Skid",
				CFrame.lookAlong(origin + dir * 1.3, dir, normal),
				Vector3.new(0.17, 0.07, 1.55),
				HONEY
			)
			shard.Material = Enum.Material.Neon
			TweenService
				:Create(
					shard,
					TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{
						Position = origin + dir * 4.65,
						Size = Vector3.new(0.04, 0.02, 0.15),
						Transparency = 1,
					}
				)
				:Play()
		end
	end
end

return table.freeze(LaunchDust)
