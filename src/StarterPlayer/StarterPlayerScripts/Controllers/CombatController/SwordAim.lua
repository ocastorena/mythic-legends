--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwordAim
-- Choose one upper-body turn at the start of a cut. Never steer the root or track a target.

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local tuning = require(Shared.Configurations.CombatRuntime).swordOpener
local SwordSight = require(Shared.SwordSight)
local MeleeHitbox = require(script.Parent.MeleeHitbox)

local SwordAim = {}
local maxYaw = math.rad(tuning.maxYawDegrees)
local coneSlope = math.tan(math.rad(tuning.coneHalfDegrees))

function SwordAim.Correction(position: Vector3, lateralSpeed: number, reach: number): number?
	local forward = -position.Z
	if
		forward <= 0
		or math.abs(position.X) > forward * coneSlope
		or math.abs(position.Y) > tuning.maxHeightStuds
		or position.X ^ 2 + forward ^ 2 > reach ^ 2
	then
		return nil
	end
	local lead =
		math.clamp(lateralSpeed * tuning.leadSeconds, -tuning.maxLeadStuds, tuning.maxLeadStuds)
	local yaw = math.atan2(-position.X - lead, forward)
	return if math.abs(yaw) < math.rad(tuning.deadZoneDegrees)
		then 0
		else math.clamp(yaw, -maxYaw, maxYaw)
end

function SwordAim.Choose(character: Model, reach: number): number
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return 0
	end
	local now = workspace:GetServerTimeNow()
	local bestAngle, bestDistance, bestId = math.huge, math.huge, math.huge
	local yaw = 0
	for _, player in Players:GetPlayers() do
		local other = player.Character
		if
			not other
			or other == character
			or not other:IsDescendantOf(workspace)
			or not MeleeHitbox.IsEligible(other, now)
		then
			continue
		end
		local target = other:FindFirstChild("HumanoidRootPart")
		local humanoid = other:FindFirstChildOfClass("Humanoid")
		if not target or not target:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
			continue
		end
		local position = root.CFrame:PointToObjectSpace(target.Position)
		local relative = target.AssemblyLinearVelocity - root.AssemblyLinearVelocity
		local correction =
			SwordAim.Correction(position, relative:Dot(root.CFrame.RightVector), reach)
		if not correction then
			continue
		end
		-- Prefer the player already in front, even when others are at the turn limit.
		local angle = math.abs(position.X / position.Z)
		local distance = position.Magnitude
		local preferred = if angle ~= bestAngle
			then angle < bestAngle
			elseif distance ~= bestDistance then distance < bestDistance
			else player.UserId < bestId
		if preferred and SwordSight.IsClear(root, target) then
			bestAngle, bestDistance, bestId = angle, distance, player.UserId
			yaw = correction
		end
	end
	return yaw
end

return table.freeze(SwordAim)
