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

-- The hit folds the torso first. Keep the blade outside the knees, then
-- open the chest and let the boots and hands trail the throw.
local RECOIL: Key = {
	Waist = rot(-29, 19, -14),
	Neck = rot(-16, -11, 8),
	LeftShoulder = rot(24, 9, -39),
	RightShoulder = rot(-20, -23, 47),
	LeftElbow = rot(42, 0, 0),
	RightElbow = rot(48, 0, 0),
	RightWrist = rot(12, -18, -22),
	LeftHip = rot(53, 6, -15),
	RightHip = rot(-12, -8, 15),
	LeftKnee = rot(-74, 0, 0),
	RightKnee = rot(-18, 0, 0),
	LeftAnkle = rot(-16, 0, 0),
	RightAnkle = rot(-22, 0, 0),
}

local THROWN: Key = {
	Waist = rot(15, -18, 12),
	Neck = rot(9, 15, -8),
	LeftShoulder = rot(65, 12, -65),
	RightShoulder = rot(-55, -26, 78),
	LeftElbow = rot(24, 0, 0),
	RightElbow = rot(12, 0, 0),
	RightWrist = rot(-21, -27, 19),
	LeftHip = rot(23, 9, -19),
	RightHip = rot(-14, -12, 14),
	LeftKnee = rot(-47, 0, 0),
	RightKnee = rot(-9, 0, 0),
	LeftAnkle = rot(-16, 0, 0),
	RightAnkle = rot(-27, 0, 0),
}

-- Pull one leg across the other at the apex. The head leads the turn
-- and the sword arm stays extended until the hips come back underneath.
local TURN: Key = {
	Waist = rot(-17, -30, 18),
	Neck = rot(-15, -16, -12),
	LeftShoulder = rot(24, 11, -34),
	RightShoulder = rot(-42, -26, 92),
	LeftElbow = rot(52, 0, 0),
	RightElbow = rot(23, 0, 0),
	RightWrist = rot(-24, -16, 23),
	LeftHip = rot(94, -10, -12),
	RightHip = rot(19, -5, 21),
	LeftKnee = rot(-97, 0, 0),
	RightKnee = rot(-36, 0, 0),
	LeftAnkle = rot(-24, 0, 0),
	RightAnkle = rot(-12, 0, 0),
}

local REACH: Key = {
	Waist = rot(-10, 21, -8),
	Neck = rot(1, -16, 4),
	LeftShoulder = rot(34, 11, -47),
	RightShoulder = rot(-49, -34, 64),
	LeftElbow = rot(19, 0, 0),
	RightElbow = rot(24, 0, 0),
	RightWrist = rot(32, -26, 11),
	LeftHip = rot(0, 16, -20) * rot(-24, 0, 0),
	RightHip = rot(0, -10, 14) * rot(28, 0, 0),
	LeftKnee = rot(-33, 0, 0),
	RightKnee = rot(-16, 0, 0),
	LeftAnkle = rot(14, 0, 20),
	RightAnkle = rot(-5, 0, -14),
}

-- Catch the skid over the sword-side boot. Counter the shin at the ankle
-- and roll the rear heel up as the shield and head dip past the front knee.
local LAND: Key = {
	Root = CFrame.identity,
	Waist = rot(-42, -15, 9),
	Neck = rot(20, 15, -8),
	LeftShoulder = rot(91, -7, -45),
	RightShoulder = rot(-31, -35, 72),
	LeftElbow = rot(44, 0, 0),
	RightElbow = rot(28, 0, 0),
	RightWrist = rot(-20, -33, -13),
	LeftHip = rot(0, 22, -25) * rot(12, 0, 0),
	RightHip = rot(0, -12, 14) * rot(70, 0, 0),
	LeftKnee = rot(-112, 0, 0),
	RightKnee = rot(-94, 0, 0),
	LeftAnkle = rot(100, 0, 25) * rot(-15, 0, 0),
	RightAnkle = rot(24, 0, -14),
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

-- Pose and bank share one observation. The chest snaps open on release,
-- hangs through the apex, then rolls toward a split, feet-first catch.
function ReactionPose.Airborne(phase: number): (Key, Key, number, number)
	if phase < 0.23 then
		local snap = ease((phase - 0.085) / 0.145)
		return RECOIL, THROWN, snap, 57 * ease(phase / 0.23)
	elseif phase < 0.70 then
		local fold = ease((phase - 0.34) / 0.36)
		return THROWN, TURN, fold, 57 + 13 * ease((phase - 0.23) / 0.47)
	end
	local open = ease((phase - 0.70) / 0.30)
	return TURN, REACH, open, 70 - 58 * open
end

-- Follow the live heading once its pitch clears vertical. Blending from
-- the last displayed heading avoids a half-turn after the boots plant.
function ReactionPose.Heading(previous: CFrame, live: CFrame, dt: number): CFrame
	local flat = live.LookVector * Vector3.new(1, 0, 1)
	if flat.Magnitude < 0.28 then
		return previous
	end
	local goal = CFrame.lookAlong(Vector3.zero, flat.Unit)
	local _, angle = previous:ToObjectSpace(goal):ToAxisAngle()
	local limit = math.rad(960) * dt / math.max(angle, 0.001)
	return previous:Lerp(goal, math.min(limit, 1 - math.exp(-16 * dt)))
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
	-- Let the hard catch carry through the first part of the skid.
	local pushOff = if hard then compress + 0.2 * (recovery - compress) else compress
	local rise = ease((age - pushOff) / (recovery - pushOff))
	local strength = if hard then 1 else 1 - 0.32 * blend
	local weight = strength * (1 - 0.76 * rise)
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
	local bank = 0
	local contactBank = 0
	local contactPose: Key = {}
	scope:Connect(RunService.PreSimulation, function(dt: number)
		local first, second = RECOIL, THROWN
		local blend = 0
		local weight = 0
		if slide then
			first, second = BRACE, if exhausted then STAGGER else REBOUND
			blend, weight, compression = ReactionPose.BlockWeights(slide, dt, exhausted)
		elseif flight then
			elapsed += dt
			local phase = flight.phase
			if phase >= 0.56 or flight.landed then
				upright = ReactionPose.Heading(upright, root.CFrame, dt)
			end
			if flight.landed then
				local contact = touchdown or elapsed - dt
				if not touchdown then
					touchdown = contact
					contactBank = bank
					-- An early impact can cut the turn short. Start the compression
					-- from the displayed joints, including the current ankle angles.
					for _, ch in rig.channels do
						if LAND[ch.name] then
							contactPose[ch.name] = ch.visual.Transform
						end
					end
				end
				local age = elapsed - contact
				local ready = not humanoid.PlatformStand and root.CFrame.UpVector.Y > 0.8
				if ready and humanoid.MoveDirection.Magnitude > 0 then
					stop()
					return
				end
				first, second = contactPose, LAND
				blend, weight, compression = ReactionPose.LandingWeights(flight.hardLanding, age)
				bank = contactBank * (1 - blend)
				if not rising and ((ready and blend == 1) or age > 0.75) then
					rising = elapsed
				end
				if rising then
					local remaining = 1 - ease((elapsed - rising) / timing.riseSeconds)
					weight *= remaining
					compression *= remaining
				end
			else
				first, second, blend, bank = ReactionPose.Airborne(phase)
				weight = ease(elapsed / 0.035)
				-- Let the first flinch relax while a remote launch is in transit.
				weight *= 1 - 0.8 * ease((elapsed - 0.12) / 0.15) * (1 - ease(phase / 0.1))
			end
			if flight.reduced then
				weight *= 0.55
				compression *= 0.55
				bank = 0
			end
		end
		for _, ch in rig.channels do
			local base = ch.source.Transform
			local a, b = first[ch.name], second[ch.name]
			if touchdown and a and b then
				-- The sampled pose already includes the previous frame's weight.
				local target = if ch.name == "Root" then b else CFrame.new(base.Position) * b
				ch.visual.Transform = a:Lerp(base:Lerp(target, weight), blend)
			elseif flight and ch.name == "Root" then
				-- Keep the live falling animation's pelvic sway out of the plant.
				ch.visual.Transform = base:Lerp(CFrame.identity, weight)
			elseif a or b then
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
		local position = root.Position - Vector3.yAxis * compression
		if flight then
			-- Use the same phase as the limbs, even if a newer sample arrived
			-- on Heartbeat. The real assembly remains under Knockback control.
			rotation = CFrame.fromAxisAngle(flight.axis, math.rad(bank)) * upright
			local floor = flight.floorY
			if floor then
				local left, right = rig.leftFoot, rig.rightFoot
				local height = humanoid.HipHeight + root.Size.Y * 0.5
				if left and right then
					local relative = rotation * rig.root.CFrame:Inverse()
					local sole = math.min(
						ReactionRig.Sole(relative * left.CFrame, left.Size),
						ReactionRig.Sole(relative * right.CFrame, right.Size)
					)
					height = math.clamp(-sole, height * 0.5, height + 0.3)
				else
					height -= compression
				end
				-- Contact can arrive between the joint update and this render.
				-- Clear the floor, but wait for the plant before lowering the hips.
				local y = if touchdown then floor + height else math.max(position.Y, floor + height)
				position = Vector3.new(position.X, y, position.Z)
			end
			if rising then
				local release = ease((elapsed - rising) / timing.riseSeconds)
				rotation = rotation:Lerp(root.CFrame.Rotation, release)
				position = position:Lerp(root.Position, release)
			end
		end
		rig.root.CFrame = CFrame.new(position) * rotation
		if rising and elapsed - rising >= timing.riseSeconds then
			stop()
		end
	end)
end

return table.freeze(ReactionPose)
