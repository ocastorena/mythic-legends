--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ReactionPose
-- Layer a short R15 performance over the animator. Leave the root and both
-- colliding torso parts entirely under the existing launch controller.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trove = require(ReplicatedStorage.Packages.Trove)

local ReactionRig = require(script.Parent.ReactionRig)

type Key = { [string]: CFrame }

local ReactionPose = {}

local function rot(pitch: number, yaw: number, roll: number): CFrame
	return CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll))
end

-- Reach out on impact, pull the shield-side knee in through the turn,
-- then open up before contact. Elbows and knees bend in opposite directions.
local RECOIL: Key = {
	Neck = rot(17, -8, 9),
	LeftShoulder = rot(32, 12, -68),
	RightShoulder = rot(-35, -12, 78),
	LeftElbow = rot(23, 0, 0),
	RightElbow = rot(19, 0, 0),
	LeftHip = rot(36, -9, -16),
	RightHip = rot(-20, 9, 14),
	LeftKnee = rot(-27, 0, 0),
	RightKnee = rot(-15, 0, 0),
}
local TUCK: Key = {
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
	exhausted: boolean
): (number) -> ()
	local camera = workspace.CurrentCamera
	if
		not camera
		or (root.Position - camera.CFrame.Position).Magnitude > 140
		or humanoid.RigType ~= Enum.HumanoidRigType.R15
		or character:GetAttribute("SwingLocked") == true
	then
		return function() end
	end
	local scope = owner:Extend()
	local rig = ReactionRig.Create(scope, character)
	if not rig then
		owner:Remove(scope)
		return function() end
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
	local groundY: number? = nil
	-- A second accepted hit can arrive mid-roll. Its starting tilt is not
	-- the orientation we want to return to at touchdown.
	local facing = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local upright = if facing.Magnitude > 0.001
		then CFrame.lookAlong(Vector3.zero, facing.Unit)
		else CFrame.identity
	local peakedAt: number? = nil
	local peakRotation = upright
	local turnAxis, turnAngle = Vector3.yAxis, 0
	local climbing = false
	local compression = 0
	scope:Connect(RunService.PreSimulation, function(dt: number)
		elapsed += dt

		local first, second = RECOIL, TUCK
		local blend: number = ease((elapsed - 0.095) / 0.22)
		local weight = ease(elapsed / 0.07)
		if slideSeconds then
			first, second = BRACE, STAGGER
			blend = if exhausted then ease(elapsed / 0.105) else 0
			weight *= 1 - ease((elapsed / slideSeconds - 0.48) / 0.52)
			compression = (if exhausted then 0.29 else 0.18) * weight
		elseif touchdown then
			first, second = REACH, LAND
			blend = ease((elapsed - touchdown) / 0.09)
			-- The existing physics recovery can include a bounce. Release the
			-- compression when the humanoid regains control, with a bounded fallback.
			if
				not rising
				and (
					(not humanoid.PlatformStand and root.CFrame.UpVector.Y > 0.8)
					or elapsed - touchdown > 0.75
				)
			then
				rising = elapsed
			end
			if rising then
				weight *= 1 - ease((elapsed - rising) / 0.22)
			end
			compression = 0.49 * weight * blend
		elseif elapsed > 0.315 then
			first, second = TUCK, REACH
			blend = ease((elapsed - 0.315) / 0.31)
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
		-- Keep the physical arc through takeoff, then finish the visible roll
		-- feet first even if the underlying controller bounces on its side.
		local velocity = root.AssemblyLinearVelocity
		if velocity.Y > 2 then
			climbing = true
		end
		if not slideSeconds and climbing and not peakedAt and velocity.Y <= 0 then
			peakedAt = elapsed
			peakRotation = root.CFrame.Rotation
			turnAxis, turnAngle = (upright * peakRotation:Inverse()):ToAxisAngle()
			if turnAxis:Dot(root.AssemblyAngularVelocity) < 0 then
				turnAngle -= 2 * math.pi
			end
		end
		local rotation = root.CFrame.Rotation
		local position = root.Position
		if peakedAt then
			local phase = math.clamp((elapsed - peakedAt) / 0.33, 0, 1)
			local turn = phase + phase * phase * (1 - phase)
			rotation = CFrame.fromAxisAngle(turnAxis, turnAngle * turn) * peakRotation
			if groundY then
				local height = groundY + humanoid.HipHeight + root.Size.Y * 0.5
				position = Vector3.new(position.X, math.max(position.Y, height), position.Z)
			end
			if rising then
				rotation = rotation:Lerp(root.CFrame.Rotation, ease((elapsed - rising) / 0.22))
			end
		end
		rig.root.CFrame = CFrame.new(position - Vector3.yAxis * compression) * rotation
		if rising and elapsed - rising > 0.22 then
			stop()
		end
	end)
	return function(height: number)
		touchdown = elapsed
		groundY = height
	end
end

return table.freeze(ReactionPose)
