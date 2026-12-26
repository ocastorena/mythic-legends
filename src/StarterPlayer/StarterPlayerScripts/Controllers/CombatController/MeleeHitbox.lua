--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/MeleeHitbox

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").Shared
local CombatRuntime = require(Shared.Configurations.CombatRuntime)
local SwordContact = require(Shared.SwordContact)
local SwordSight = require(Shared.SwordSight)
local Types = require(Shared.Types)

local MeleeHitbox = {}

type Poses = {
	origin: Vector3,
	parts: { [BasePart]: CFrame },
	shieldRadii: { [BasePart]: number },
	immune: { [Model]: boolean },
}

type Contact = {
	sample: number,
	distance: number,
	rootDistance: number,
	userId: number,
}

export type TargetContact = Contact & {
	character: Model,
	point: Vector3,
	immune: boolean,
	anchor: Types.SwordContact?,
}

-- Keep each player's earliest contact. Order simultaneous reports consistently.
function MeleeHitbox.IsCloser(candidate: Contact, best: Contact?): boolean
	if not best then
		return true
	end
	if candidate.sample ~= best.sample then
		return candidate.sample < best.sample
	end
	if candidate.distance ~= best.distance then
		return candidate.distance < best.distance
	end
	if candidate.rootDistance ~= best.rootDistance then
		return candidate.rootDistance < best.rootDistance
	end
	return candidate.userId < best.userId
end

function MeleeHitbox.IsEligible(
	character: Model,
	serverTime: number,
	attackerUserId: number?,
	previousSequence: number?
): boolean
	if character:GetAttribute("CombatReady") ~= true then
		return false
	end
	local deadline = character:GetAttribute("KnockbackImmuneUntil")
	if type(deadline) ~= "number" or serverTime >= deadline then
		return true
	end
	-- Only a linked blade sample has a predecessor. Opener aim never uses this hint.
	local readyAt = character:GetAttribute("KnockbackFollowUpAt")
	return previousSequence ~= nil
		and attackerUserId ~= nil
		and character:GetAttribute("KnockbackFollowUpUserId") == attackerUserId
		and character:GetAttribute("KnockbackFollowUpSequence") == previousSequence
		and type(readyAt) == "number"
		and serverTime >= readyAt
end

function MeleeHitbox.NewPoses(): Poses
	return { origin = Vector3.zero, parts = {}, shieldRadii = {}, immune = {} }
end

export type SweepRequest = {
	attacker: Player,
	character: Model,
	hitbox: BasePart,
	startGrip: CFrame,
	endGrip: CFrame,
	gripToHitbox: CFrame,
	samples: number,
	padding: Vector3,
	previous: Poses,
	current: Poses,
	firstAlpha: number,
	lastAlpha: number,
	requireLineOfSight: boolean,
}

-- The attacker keeps two consecutive poses of each visible opponent per swing.
-- Keying by the actual part prevents a respawn from inheriting the old pose.
function MeleeHitbox.Capture(
	poses: Poses,
	character: Model,
	reported: { [number]: Model },
	glanced: { [Model]: boolean },
	previousSequence: number?
)
	poses.origin = character:GetPivot().Position
	table.clear(poses.parts)
	table.clear(poses.shieldRadii)
	table.clear(poses.immune)
	local serverTime = Workspace:GetServerTimeNow()
	for _, player in Players:GetPlayers() do
		local model = player.Character
		if
			model == character
			or reported[player.UserId]
			or not model
			or not model:IsDescendantOf(Workspace)
			or model:GetAttribute("CombatReady") ~= true
		then
			continue
		end
		if
			not MeleeHitbox.IsEligible(
				model,
				serverTime,
				Players.LocalPlayer.UserId,
				previousSequence
			)
		then
			if glanced[model] then
				continue
			end
			poses.immune[model] = true
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			continue
		end
		for _, part in model:GetChildren() do
			if not part:IsA("BasePart") or not part.CanQuery or part.Name == "HumanoidRootPart" then
				continue
			end
			if part.Name == "ShieldBubble" then
				if model:GetAttribute("ShieldGuarding") ~= true then
					continue
				end
				poses.shieldRadii[part] = part.Size.X * 0.5
			elseif humanoid:GetBodyPartR15(part) == Enum.BodyPartR15.Unknown then
				continue
			end
			poses.parts[part] = part.CFrame
		end
	end
end

-- A slow frame can cross either marker or even both. Keep just the portion
-- of the grip's motion that belongs to the active part of the clip.
function MeleeHitbox.ClipSweep(
	previousGrip: CFrame,
	currentGrip: CFrame,
	previousTime: number,
	currentTime: number,
	startTime: number,
	endTime: number
): (CFrame?, CFrame?, number, number)
	if currentTime < startTime or previousTime >= endTime or currentTime <= previousTime then
		return nil, nil, 0, 0
	end
	local elapsed = currentTime - previousTime
	local first = math.max(0, (startTime - previousTime) / elapsed)
	local last = math.min(1, (endTime - previousTime) / elapsed)
	return previousGrip:Lerp(currentGrip, first), previousGrip:Lerp(currentGrip, last), first, last
end

-- Place the local spark on the sampled blade, including when only its tip
-- reaches a limb. Query padding must not push the spark past the visible blade.
function MeleeHitbox.ContactPoint(pose: CFrame, size: Vector3, center: Vector3): Vector3
	local half = size * 0.5
	local point = pose:PointToObjectSpace(center)
	return pose * point:Max(-half):Min(half)
end

-- Separating axis test for two oriented boxes. A world overlap query would
-- always see the newest limb pose, even at the start of the blade's arc.
local function projection(box: CFrame, half: Vector3, axis: Vector3): number
	local localAxis = box:VectorToObjectSpace(axis)
	return localAxis:Abs():Dot(half)
end

function MeleeHitbox.SampleContact(
	blade: CFrame,
	bladeSize: Vector3,
	from: CFrame?,
	to: CFrame,
	bodySize: Vector3,
	alpha: number,
	previousShieldRadius: number?
): Vector3?
	local body = to
	if alpha < 1 then
		if
			not from
			or (to.Position - from.Position).Magnitude > CombatRuntime.maxContactStepStuds
		then
			return nil
		end
		body = from:Lerp(to, alpha)
	end

	-- The expanding guard is a ball. Turning it cannot extend its corners
	-- into a swing, and its latest diameter only applies at the frame end.
	if previousShieldRadius then
		local radius = previousShieldRadius + (bodySize.X * 0.5 - previousShieldRadius) * alpha
		local nearest = MeleeHitbox.ContactPoint(blade, bladeSize, body.Position)
		return if (nearest - body.Position).Magnitude <= radius then body.Position else nil
	end

	local delta = body.Position - blade.Position
	local a, b = bladeSize * 0.5, bodySize * 0.5
	-- Reject distant limbs before testing the six face normals and nine edge pairs.
	if delta.Magnitude > a.Magnitude + b.Magnitude then
		return nil
	end
	local function separated(axis: Vector3): boolean
		return math.abs(delta:Dot(axis)) > projection(blade, a, axis) + projection(body, b, axis)
	end
	local function edgeSeparated(axis: Vector3): boolean
		return separated(axis:Cross(body.XVector))
			or separated(axis:Cross(body.YVector))
			or separated(axis:Cross(body.ZVector))
	end
	if
		separated(blade.XVector)
		or separated(blade.YVector)
		or separated(blade.ZVector)
		or separated(body.XVector)
		or separated(body.YVector)
		or separated(body.ZVector)
		or edgeSeparated(blade.XVector)
		or edgeSeparated(blade.YVector)
		or edgeSeparated(blade.ZVector)
	then
		return nil
	end
	return body.Position
end

function MeleeHitbox.FindContacts(request: SweepRequest): { TargetContact }
	local attackerRoot = request.character:FindFirstChild("HumanoidRootPart")
	if not attackerRoot or not attackerRoot:IsA("BasePart") then
		return {}
	end
	local samples = math.max(1, math.floor(request.samples))
	local bladeSize = request.hitbox.Size + request.padding
	local byTarget: { [number]: TargetContact } = {}
	local visibility: { [Player]: boolean } = {}
	local blades = table.create(samples + 1) :: { CFrame }
	for i = 0, samples do
		blades[i + 1] = request.startGrip:Lerp(request.endGrip, i / samples) * request.gripToHitbox
	end

	-- Cull distant players' parts before interpolating. This sphere contains
	-- the whole rotating blade plus the largest permitted target displacement.
	local start, finish = request.startGrip.Position, request.endGrip.Position
	local midpoint = (start + finish) * 0.5
	local radius = (finish - start).Magnitude * 0.5
		+ request.gripToHitbox.Position.Magnitude
		+ bladeSize.Magnitude * 0.5
		+ CombatRuntime.maxContactStepStuds
	local continuous = (request.current.origin - request.previous.origin).Magnitude
		<= CombatRuntime.maxContactStepStuds
	for part, current in request.current.parts do
		local model = part.Parent
		if not model or not model:IsA("Model") then
			continue
		end
		-- Never turn an old immune pose into a hit when protection ends mid-frame.
		local sameState = request.previous.immune[model] == request.current.immune[model]
		local previous = if continuous and sameState then request.previous.parts[part] else nil
		local bodySize = part.Size
		local shieldRadius = request.current.shieldRadii[part]
		local previousRadius = if shieldRadius
			then request.previous.shieldRadii[part] or shieldRadius
			else nil
		local extent = math.max(bodySize.Magnitude * 0.5, previousRadius or 0)
		if (current.Position - midpoint).Magnitude > radius + extent then
			continue
		end
		for index, blade in blades do
			-- The grip interval was already clipped to the markers. The limb
			-- interval still spans the whole frame, including any inactive time.
			local alpha = request.firstAlpha
				+ (request.lastAlpha - request.firstAlpha) * ((index - 1) / samples)
			local center = MeleeHitbox.SampleContact(
				blade,
				bladeSize,
				previous,
				current,
				bodySize,
				alpha,
				previousRadius
			)
			if not center then
				continue
			end
			local target = Players:GetPlayerFromCharacter(model)
			local root = model:FindFirstChild("HumanoidRootPart")
			if not target or target == request.attacker or not root or not root:IsA("BasePart") then
				break
			end
			if request.requireLineOfSight then
				if visibility[target] == nil then
					visibility[target] = SwordSight.IsClear(attackerRoot, root)
				end
				if not visibility[target] then
					break
				end
			end
			local contact: TargetContact = {
				sample = index,
				distance = (center - blade.Position).Magnitude,
				rootDistance = (root.Position - attackerRoot.Position).Magnitude,
				userId = target.UserId,
				character = model,
				immune = request.current.immune[model] == true,
				point = MeleeHitbox.ContactPoint(blade, request.hitbox.Size, center),
			}
			if MeleeHitbox.IsCloser(contact, byTarget[target.UserId]) then
				if not contact.immune then
					-- Express the unpadded blade point in the limb pose used by the
					-- overlap test, even when contact fell between rendered frames.
					local pose = if previous and alpha < 1
						then previous:Lerp(current, alpha)
						else current
					local sampledRadius = if previousRadius and shieldRadius
						then previousRadius + (shieldRadius - previousRadius) * alpha
						else nil
					contact.anchor = SwordContact.Sample(part, pose, contact.point, sampledRadius)
				end
				byTarget[target.UserId] = contact
			end
			break
		end
	end
	local contacts: { TargetContact } = {}
	for _, hit in byTarget do
		table.insert(contacts, hit)
	end
	table.sort(contacts, MeleeHitbox.IsCloser)
	return contacts
end

return MeleeHitbox
