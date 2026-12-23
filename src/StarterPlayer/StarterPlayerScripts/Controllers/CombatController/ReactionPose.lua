--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ReactionPose
-- Layer a short R15 performance over the animator. Leave the root and both
-- colliding torso parts entirely under the existing launch controller.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trove = require(ReplicatedStorage.Packages.Trove)

local LaunchAnimation = require(script.Parent.LaunchAnimation)
local timing = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).launchAnimation
local ReactionRig = require(script.Parent.ReactionRig)

type Key = { [string]: CFrame }

local ReactionPose = {}

local function rot(pitch: number, yaw: number, roll: number): CFrame
	return CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll))
end

-- Reach out on impact, pull the shield-side knee in through the turn,
-- then open up before contact. Elbows and knees bend in opposite directions.
local RECOIL: Key = {
	Waist = rot(20, 14, -8),
	Neck = rot(18, -8, 9),
	LeftShoulder = rot(32, 12, -68),
	RightShoulder = rot(-35, -12, 78),
	LeftElbow = rot(23, 0, 0),
	RightElbow = rot(19, 0, 0),
	LeftHip = rot(36, -9, -16),
	RightHip = rot(-20, 9, 14),
	LeftKnee = rot(-27, 0, 0),
	RightKnee = rot(-15, 0, 0),
}
-- Open the silhouette just as the blade releases, then fold into the turn.
local FLING: Key = {
	Waist = rot(11, -15, 9),
	Neck = rot(-9, 15, -5),
	LeftShoulder = rot(55, 9, -101),
	RightShoulder = rot(-43, -21, 113),
	LeftElbow = rot(13, 0, 0),
	RightElbow = rot(9, 0, 0),
	LeftHip = rot(49, -12, -21),
	RightHip = rot(-29, 16, 20),
	LeftKnee = rot(-55, 0, 0),
	RightKnee = rot(-12, 0, 0),
	RightAnkle = rot(-20, 0, 0),
}
local TUCK: Key = {
	Waist = rot(-26, -12, 6),
	Neck = rot(-21, 12, -6),
	LeftShoulder = rot(48, 8, -31),
	RightShoulder = rot(-18, -22, 54),
	LeftElbow = rot(66, 0, 0),
	RightElbow = rot(48, 0, 0),
	LeftHip = rot(88, -8, -12),
	RightHip = rot(30, 8, 18),
	LeftKnee = rot(-101, 0, 0),
	RightKnee = rot(-61, 0, 0),
}
local REACH: Key = {
	Waist = rot(-5, 10, 0),
	Neck = rot(-9, 0, 5),
	LeftShoulder = rot(14, 5, -62),
	RightShoulder = rot(45, -8, 72),
	LeftElbow = rot(30, 0, 0),
	RightElbow = rot(16, 0, 0),
	LeftHip = rot(15, -7, -20),
	RightHip = rot(41, 10, 15),
	LeftKnee = rot(-30, 0, 0),
	RightKnee = rot(-54, 0, 0),
}
local LAND: Key = {
	Waist = rot(-27, 13, -7),
	Neck = rot(-18, 0, 0),
	LeftShoulder = rot(12, 4, -31),
	RightShoulder = rot(-22, 0, 39),
	LeftElbow = rot(34, 0, 0),
	RightElbow = rot(42, 0, 0),
	LeftHip = rot(28, -8, -13),
	RightHip = rot(41, 12, 10),
	LeftKnee = rot(-68, 0, 0),
	RightKnee = rot(-65, 0, 0),
	LeftAnkle = rot(29, 0, 0),
	RightAnkle = rot(24, 0, 0),
}
-- Keep the Shield hold and lower tracks in control of the upper body.
local BRACE: Key = {
	Neck = rot(-12, 0, 0),
	LeftHip = rot(36, -12, -16),
	RightHip = rot(-8, 8, 18),
	LeftKnee = rot(-50, 0, 0),
	RightKnee = rot(-22, 0, 0),
	LeftAnkle = rot(15, 0, 0),
	RightAnkle = rot(26, 0, 0),
}

local STAGGER: Key = table.clone(BRACE)
STAGGER.Neck = rot(14, -7, 3)
STAGGER.Waist = rot(17, -10, 7)
STAGGER.LeftShoulder = rot(22, 12, -54)
STAGGER.LeftElbow = rot(39, 0, 0)
STAGGER.RightShoulder = rot(-22, -10, 48)
STAGGER.LeftKnee = rot(-64, 0, 0)

local function ease(t: number): number
	local a = math.clamp(t, 0, 1)
	return a * a * (3 - 2 * a)
end

function ReactionPose.Bind(
	owner: Trove.Trove,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	slideSeconds: number?,
	exhausted: boolean,
	flight: LaunchAnimation.Flight?
)
	local camera = workspace.CurrentCamera
	if
		not camera
		or (root.Position - camera.CFrame.Position).Magnitude > 140
		or humanoid.RigType ~= Enum.HumanoidRigType.R15
		or character:GetAttribute("SwingLocked") == true
	then
		return
	end
	local scope = owner:Extend()
	local rig = ReactionRig.Create(scope, character)
	if not rig then
		owner:Remove(scope)
		return
	end
	local function stop()
		owner:Remove(scope)
	end
	for _, name in
		{ "SwingLocked", "CombatReady", "RightEquipmentInstanceId", "LeftEquipmentInstanceId" }
	do
		scope:Connect(character:GetAttributeChangedSignal(name), stop)
	end
	local elapsed = 0
	local touchdown: number? = nil
	local rising: number? = nil

	-- A second accepted hit can arrive mid-roll. Its starting tilt is not
	-- the orientation we want to return to at touchdown.
	local facing = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local upright = if facing.Magnitude > 0.001
		then CFrame.lookAlong(Vector3.zero, facing.Unit)
		else CFrame.identity
	local compression = 0
	scope:Connect(RunService.PreSimulation, function(dt: number)
		elapsed += dt
		local first, second = RECOIL, FLING
		local blend = 0
		local weight = ease(elapsed / 0.035)
		if slideSeconds then
			first, second = BRACE, STAGGER
			blend = if exhausted then ease(elapsed / 0.105) else 0
			weight *= 1 - ease((elapsed / slideSeconds - 0.48) / 0.52)
			compression = (if exhausted then 0.29 else 0.18) * weight
		elseif flight then
			local phase = flight.phase
			-- Let the first flinch relax while a remote launch is in transit.
			weight *= 1 - 0.8 * ease((elapsed - 0.12) / 0.15) * (1 - ease(phase / 0.1))
			if flight.landed then
				local contact = touchdown or elapsed
				touchdown = contact
				first, second = REACH, LAND
				blend = ease((elapsed - contact) / timing.compressSeconds)
				if
					not rising
					and (
						(
							not humanoid.PlatformStand
							and root.CFrame.UpVector.Y > 0.8
							and elapsed - contact >= timing.compressSeconds
						) or elapsed - contact > 0.75
					)
				then
					rising = elapsed
				end
				if rising then
					weight *= 1 - ease((elapsed - rising) / timing.riseSeconds)
				end
				compression = 0.58 * weight * blend
			elseif phase < 0.25 then
				blend = ease((phase - 0.08) / 0.17)
			elseif phase < 0.62 then
				first, second = FLING, TUCK
				blend = ease((phase - 0.25) / 0.29)
			else
				first, second = TUCK, REACH
				blend = ease((phase - 0.62) / 0.32)
			end
			if flight.reduced then
				weight *= 0.55
				compression *= 0.55
			end
		end
		for _, ch in rig.channels do
			local base = ch.source.Transform
			local a, b = first[ch.name], second[ch.name]
			if a or b then
				local pose = (a or base.Rotation):Lerp(b or base.Rotation, blend)
				ch.visual.Transform = base:Lerp(CFrame.new(base.Position) * pose, weight)
			else
				ch.visual.Transform = base
			end
		end
	end)
	scope:Connect(RunService.PreRender, function()
		local rotation = root.CFrame.Rotation
		local position = root.Position
		if flight then
			-- The visual rig turns around the server's launch axis. Neither
			-- replication jitter nor the avatar's initial facing reverses it.
			local phase = if flight.landed then 1 else flight.phase
			local angle = if flight.reduced then 0 else 2 * math.pi * ease(phase)
			rotation = CFrame.fromAxisAngle(flight.axis, angle) * upright
			if flight.floorY then
				local height = flight.floorY + humanoid.HipHeight + root.Size.Y * 0.5
				position = Vector3.new(position.X, math.max(position.Y, height), position.Z)
			end
			if rising then
				local release = ease((elapsed - rising) / timing.riseSeconds)
				rotation = rotation:Lerp(root.CFrame.Rotation, release)
				position = position:Lerp(root.Position, release)
			end
		end
		rig.root.CFrame = CFrame.new(position - Vector3.yAxis * compression) * rotation
		if rising and elapsed - rising >= timing.riseSeconds then
			stop()
		end
	end)
end

return table.freeze(ReactionPose)
