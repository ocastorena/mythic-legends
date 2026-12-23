--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ReactionPose
-- Layer a short R15 performance over the animator. Leave the root and both
-- colliding torso parts entirely under the existing launch controller.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trove = require(ReplicatedStorage.Packages.Trove)

local GuardFeedback = require(script.Parent.GuardFeedback)
local LaunchAnimation = require(script.Parent.LaunchAnimation)
local PresentationBus = require(script.Parent.PresentationBus)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local defaults = require(ReplicatedStorage.Shared.Configurations.Equipment).presentationDefaults
local timing = runtime.launchAnimation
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
-- Block keys are offsets from the current guard animation. The elbow folds
-- on contact, then extends on the skid or opens wide as the Shield breaks.
-- A release during the slide still lowers the arm underneath these offsets.
local BRACE: Key = {
	Waist = rot(11, -5, -4),
	Neck = rot(-10, 3, 3),
	LeftShoulder = rot(-14, 2, -5),
	LeftElbow = rot(17, 0, 0),
	RightShoulder = rot(-8, -4, 12),
	LeftHip = rot(9, 0, -3),
	RightHip = rot(4, 0, 3),
	LeftKnee = rot(-17, 0, 0),
	RightKnee = rot(-10, 0, 0),
	LeftAnkle = rot(8, 0, 0),
	RightAnkle = rot(6, 0, 0),
}

local REBOUND: Key = {
	Waist = rot(-4, 2, 1),
	Neck = rot(3, -2, 0),
	LeftShoulder = rot(10, -2, 2),
	LeftElbow = rot(-8, 0, 0),
	LeftHip = rot(4, 0, -2),
	LeftKnee = rot(-7, 0, 0),
	LeftAnkle = rot(3, 0, 0),
}

local STAGGER: Key = {
	Waist = rot(22, -9, 7),
	Neck = rot(7, 3, -5),
	LeftShoulder = rot(5, 12, -48),
	LeftElbow = rot(8, 0, 0),
	RightShoulder = rot(-13, -6, 37),
	LeftHip = rot(19, 0, -8),
	RightHip = rot(8, 0, 8),
	LeftKnee = rot(-33, 0, 0),
	RightKnee = rot(-18, 0, 0),
	LeftAnkle = rot(14, 0, 0),
	RightAnkle = rot(10, 0, 0),
}

local function ease(t: number): number
	local a = math.clamp(t, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Plant the feet, flex, then start rising during the recovery itself. Keep
-- a little bend until the live character is upright and ready to take over.
function ReactionPose.LandingWeights(hard: boolean, age: number): (number, number, number)
	local recovery = if hard
		then defaults.landingRecoverySeconds
		else runtime.landing.lightRecoverySeconds
	local compress = math.min(timing.compressSeconds, recovery * 0.5)
	if compress <= 0 then
		return 1, 0, 0
	end
	local blend = ease(age / compress)
	local rise = ease((age - compress) / (recovery - compress))
	local strength = if hard then 1 else 1 - 0.32 * blend
	local weight = strength * (1 - 0.62 * rise)
	-- Shallower knee flexion needs less vertical travel to keep the feet planted.
	return blend, weight, 0.58 * blend * weight * weight
end

-- Respond immediately to confirmation, but wait for visible movement before
-- pushing the Shield back out and easing the knees out of the slide.
function ReactionPose.BlockWeights(
	slide: GuardFeedback.Slide,
	dt: number,
	exhausted: boolean
): (number, number, number)
	-- PreSimulation poses the coming frame before Heartbeat advances the slide.
	local age = slide.age + dt
	local phase = slide.elapsed / slide.duration
	local blend = if exhausted then ease((age - 0.035) / 0.09) else ease((phase - 0.12) / 0.4)
	local weight = ease(age / 0.035) * (1 - ease((phase - 0.5) / 0.5))
	weight *= 1 - 0.25 * ease((age - 0.08) / 0.14)
	if slide.reduced then
		weight *= 0.5
	end
	local compression = 0.16 + (if exhausted then 0.16 else -0.09) * blend
	return blend, weight, compression * weight
end

function ReactionPose.Bind(
	owner: Trove.Trove,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	slide: GuardFeedback.Slide?,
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
	if flight then
		flight.posing = true
		scope:Add(function()
			flight.posing = false
		end)
		-- A predicted guard or cut can start before replicated lock attributes
		-- arrive. Hand off on the first frame of its visible animation.
		scope:Connect(PresentationBus.GetEvent(), function(action: string, target: Model)
			if action == "ActionStarted" and target == character and flight.landed then
				stop()
			end
		end)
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
		local first, second = RECOIL, FLING
		local blend = 0
		local weight = 0
		if slide then
			first, second = BRACE, if exhausted then STAGGER else REBOUND
			blend, weight, compression = ReactionPose.BlockWeights(slide, dt, exhausted)
		elseif flight then
			elapsed += dt
			weight = ease(elapsed / 0.035)
			local phase = flight.phase
			-- Let the first flinch relax while a remote launch is in transit.
			weight *= 1 - 0.8 * ease((elapsed - 0.12) / 0.15) * (1 - ease(phase / 0.1))
			if flight.landed then
				local contact = touchdown or elapsed - dt
				touchdown = contact
				local ready = not humanoid.PlatformStand and root.CFrame.UpVector.Y > 0.8
				if ready and humanoid.MoveDirection.Magnitude > 0 then
					stop()
					return
				end
				first, second = REACH, LAND
				blend, weight, compression =
					ReactionPose.LandingWeights(flight.hardLanding, elapsed - contact)
				if not rising and ((ready and blend == 1) or elapsed - contact > 0.75) then
					rising = elapsed
				end
				if rising then
					local remaining = 1 - ease((elapsed - rising) / timing.riseSeconds)
					weight *= remaining
					compression *= remaining
				end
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
				local neutral = if slide then CFrame.identity else base.Rotation
				local pose = (a or neutral):Lerp(b or neutral, blend)
				local target = if slide then base * pose else CFrame.new(base.Position) * pose
				ch.visual.Transform = base:Lerp(target, weight)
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
