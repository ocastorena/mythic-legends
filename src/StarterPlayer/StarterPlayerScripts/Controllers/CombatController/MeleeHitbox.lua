--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/MeleeHitbox

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local MeleeHitbox = {}

export type SweepRequest = {
	attacker: Player,
	character: Model,
	hitbox: BasePart,
	startGrip: CFrame,
	endGrip: CFrame,
	gripToHitbox: CFrame,
	samples: number,
	padding: Vector3,
	maxParts: number,
	requireLineOfSight: boolean,
}

type CandidateScore = {
	contact: number,
	rootDistance: number,
	pose: CFrame,
	center: Vector3,
}

-- R15 limbs and the server's protective bubble are direct children. An
-- accessory handle must never spend the swing's one report ahead of the body.
local function getPlayerFromPart(part: BasePart): Player?
	local model = part.Parent
	if not model or not model:IsA("Model") or part.Name == "HumanoidRootPart" then
		return nil
	end
	local player = Players:GetPlayerFromCharacter(model)
	if not player then
		return nil
	end
	if part.Name == "ShieldBubble" then
		return if model:GetAttribute("ShieldGuarding") == true then player else nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid:GetBodyPartR15(part) ~= Enum.BodyPartR15.Unknown then
		return player
	end
	return nil
end

local function hasLineOfSight(attackerCharacter: Model, targetCharacter: Model): boolean
	local attackerRoot = attackerCharacter:FindFirstChild("HumanoidRootPart")
	local targetRoot = targetCharacter:FindFirstChild("HumanoidRootPart")
	if
		not attackerRoot
		or not attackerRoot:IsA("BasePart")
		or not targetRoot
		or not targetRoot:IsA("BasePart")
	then
		return false
	end

	local origin = attackerRoot.Position + Vector3.yAxis * 1.5
	local direction = targetRoot.Position + Vector3.yAxis * 1.5 - origin
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { attackerCharacter }
	params.IgnoreWater = true
	local result = Workspace:Raycast(origin, direction, params)
	return result == nil or result.Instance:IsDescendantOf(targetCharacter)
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
): (CFrame?, CFrame?)
	if currentTime < startTime or previousTime >= endTime or currentTime <= previousTime then
		return nil, nil
	end
	local elapsed = currentTime - previousTime
	local first = math.max(0, (startTime - previousTime) / elapsed)
	local last = math.min(1, (endTime - previousTime) / elapsed)
	return previousGrip:Lerp(currentGrip, first), previousGrip:Lerp(currentGrip, last)
end

-- Place the local spark on the sampled blade, including when only its tip
-- reaches a limb. Query padding must not push the spark past the visible blade.
function MeleeHitbox.ContactPoint(pose: CFrame, size: Vector3, center: Vector3): Vector3
	local half = size * 0.5
	local point = pose:PointToObjectSpace(center)
	return pose * point:Max(-half):Min(half)
end

function MeleeHitbox.FindClosestTarget(request: SweepRequest): (Player?, Vector3?)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { request.character }
	params.MaxParts = request.maxParts

	local attackerRoot = request.character:FindFirstChild("HumanoidRootPart")
	local candidates: { [Player]: CandidateScore } = {}
	local samples = math.max(1, math.floor(request.samples))

	-- Rotate around the grip so the tip follows the arc, including the first and last poses.
	for sampleIndex = 0, samples do
		local sample = request.startGrip:Lerp(request.endGrip, sampleIndex / samples)
			* request.gripToHitbox
		for _, part in
			Workspace:GetPartBoundsInBox(sample, request.hitbox.Size + request.padding, params)
		do
			local target = getPlayerFromPart(part)
			local targetCharacter = target and target.Character
			local humanoid = targetCharacter and targetCharacter:FindFirstChildOfClass("Humanoid")
			local targetRoot = targetCharacter
				and targetCharacter:FindFirstChild("HumanoidRootPart")
			if
				target
				and target ~= request.attacker
				and targetCharacter
				and humanoid
				and humanoid.Health > 0
				and targetCharacter:GetAttribute("CombatReady") == true
				and targetRoot
				and targetRoot:IsA("BasePart")
				and (
					not request.requireLineOfSight
					or hasLineOfSight(request.character, targetCharacter)
				)
			then
				local contact = (part.Position - sample.Position).Magnitude
				local rootDistance = if attackerRoot and attackerRoot:IsA("BasePart")
					then (targetRoot.Position - attackerRoot.Position).Magnitude
					else math.huge
				local existing = candidates[target]
				if not existing or contact < existing.contact then
					candidates[target] = {
						contact = contact,
						rootDistance = rootDistance,
						pose = sample,
						center = part.Position,
					}
				end
			end
		end
	end

	local bestTarget: Player? = nil
	local bestContact = math.huge
	local bestRootDistance = math.huge
	for target, score in candidates do
		if
			score.contact < bestContact
			or (score.contact == bestContact and score.rootDistance < bestRootDistance)
			or (
				score.contact == bestContact
				and score.rootDistance == bestRootDistance
				and (not bestTarget or target.UserId < bestTarget.UserId)
			)
		then
			bestTarget = target
			bestContact = score.contact
			bestRootDistance = score.rootDistance
		end
	end

	if not bestTarget then
		return nil, nil
	end
	local best = candidates[bestTarget]
	return bestTarget, MeleeHitbox.ContactPoint(best.pose, request.hitbox.Size, best.center)
end

return MeleeHitbox
