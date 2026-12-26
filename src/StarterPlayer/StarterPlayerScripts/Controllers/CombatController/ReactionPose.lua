--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ReactionPose
-- Layer a short R15 performance over the animator. Leave the root and both
-- colliding torso parts entirely under the existing launch controller.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trove = require(ReplicatedStorage.Packages.Trove)
local SharedTypes = require(ReplicatedStorage.Shared.Types)

local GuardAnimation = require(script.Parent.GuardAnimation)
local GuardFeedback = require(script.Parent.GuardFeedback)
local LaunchAnimation = require(script.Parent.LaunchAnimation)
local LaunchMotion = require(script.Parent.LaunchMotion)
local PresentationBus = require(script.Parent.PresentationBus)
local SwordSweep = require(script.Parent.SwordSweep)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local Equipment = require(ReplicatedStorage.Shared.Configurations.Equipment)
local defaults = Equipment.presentationDefaults
local timing = runtime.launchAnimation
local ReactionRig = require(script.Parent.ReactionRig)

type Key = { [string]: CFrame }

local ReactionPose = {}

local function rot(pitch: number, yaw: number, roll: number): CFrame
	return CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll))
end

-- The descending opener folds the torso over a lifted knee. Keep the blade
-- outside the legs as the shoulders come forward.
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

-- The reverse cut carries the shoulders across toward the shield. Let the
-- sword arm trail wide and counter the turn with the neck and near knee.
local SWEEP = table.clone(RECOIL)
SWEEP.Waist = rot(-10, -25, 17)
SWEEP.Neck = rot(-6, 14, -9)
SWEEP.LeftShoulder = rot(38, 5, -27)
SWEEP.RightShoulder = rot(-33, -19, 70)
SWEEP.RightElbow = rot(25, 0, 0)
SWEEP.LeftHip = rot(27, 12, -19)
SWEEP.LeftKnee = rot(-49, 0, 0)
SWEEP.RightHip = rot(17, -15, 21)
SWEEP.RightKnee = rot(-39, 0, 0)

-- The rising finish lifts the chest and opens both arms while the boots
-- lag below the hips.
local FINISHER = table.clone(RECOIL)
FINISHER.Waist = rot(14, 8, -8)
FINISHER.Neck = rot(5, -7, 4)
FINISHER.LeftShoulder = rot(48, 9, -68)
FINISHER.RightShoulder = rot(-35, -20, 80)
FINISHER.LeftElbow = rot(22, 0, 0)
FINISHER.RightElbow = rot(17, 0, 0)
FINISHER.LeftHip = rot(8, 5, -14)
FINISHER.LeftKnee = rot(-32, 0, 0)
FINISHER.RightHip = rot(-24, -8, 12)

-- Regain balance over a leading shield-side foot. Counter the shin at each
-- ankle so both soles are level before the short recoil reaches the floor.
local BALANCE: Key = {
	Root = CFrame.identity,
	Waist = rot(-13, -8, -3),
	Neck = rot(7, 7, 3),
	LeftShoulder = rot(38, 2, -24),
	RightShoulder = rot(-25, -12, 34),
	LeftElbow = rot(46, 0, 0),
	RightElbow = rot(49, 0, 0),
	RightWrist = rot(6, -18, -14),
	LeftHip = rot(0, 10, -14) * rot(31, 0, 0),
	RightHip = rot(0, -18, 14) * rot(4, 0, 0),
	LeftKnee = rot(-35, 0, 0),
	RightKnee = rot(-35, 0, 0),
	LeftAnkle = rot(4, 0, 14),
	RightAnkle = rot(31, 0, -14),
}

local THROWN: Key = {
	Waist = rot(10, -14, 12),
	Neck = rot(-12, 14, -8),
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

-- Draw one knee across at the apex. Counter the chest twist with the neck
-- so the head stays over the same shoulder through the reach.
local TUCK: Key = {
	Waist = rot(-10, -10, 12),
	Neck = rot(5, 10, -10),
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

local function ease(t: number): number
	local a = math.clamp(t, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Pose and bank share one observation. Keep the first two cuts readable
-- through the lift, then bring the feet under the hips before touchdown.
function ReactionPose.Airborne(
	phase: number,
	move: SharedTypes.SwordMove
): (Key, Key, number, number)
	if move ~= "Finisher" then
		local settle = ease((phase - 0.25) / 0.75)
		local lean = ease(phase / 0.25) * (1 - settle)
		if move == "Sweep" then
			return SWEEP, BALANCE, settle, 16 * lean
		end
		return RECOIL, BALANCE, settle, 9 * lean
	end
	-- Only the finisher opens into a full throw and split, feet-first catch.
	if phase < 0.23 then
		local snap = ease((phase - 0.085) / 0.145)
		return FINISHER, THROWN, snap, 57 * ease(phase / 0.23)
	elseif phase < 0.70 then
		local fold = ease((phase - 0.34) / 0.36)
		return THROWN, TUCK, fold, 57 + 13 * ease((phase - 0.23) / 0.47)
	end
	local open = ease((phase - 0.70) / 0.30)
	return TUCK, REACH, open, 70 - 58 * open
end

-- A plain rotation about the launch axis also changes yaw on diagonal hits.
-- Pitch the forward vector just enough to keep it perpendicular to the lean
-- while preserving its horizontal direction. The bank stays below 90 degrees.
function ReactionPose.Lean(facing: CFrame, axis: Vector3, bank: number): CFrame
	local up = CFrame.fromAxisAngle(axis, math.rad(bank)).UpVector
	local forward = facing.LookVector
	local tilted = forward * up.Y - Vector3.yAxis * forward:Dot(up)
	return CFrame.lookAlong(Vector3.zero, tilted, up)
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
	local blend = if exhausted then ease((age - 0.032) / 0.095) else ease((phase - 0.22) / 0.43)
	local weight = ease(age / 0.04) * (1 - ease((phase - 0.62) / 0.38))
	weight *= 1 - 0.16 * ease((age - 0.09) / 0.17)
	if slide.reduced then
		weight *= 0.5
	end
	local compression = 0.22 + (if exhausted then 0.12 else -0.10) * blend
	return blend, weight, compression * weight
end

-- Check the same clip clock as the mounted blade. PreAnimation sees the
-- previous frame's final PostSimulation sample, including the HitEnd crossing.
function ReactionPose.WaitForBlade(animationId: string, weight: number, time: number): boolean
	if animationId ~= Equipment.profiles.wooden_sword.animationId then
		return false
	end
	local _, finish = SwordSweep.Window(SwordSweep.Move(weight))
	return time < finish
end

local function cutting(humanoid: Humanoid): boolean
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in animator:GetPlayingAnimationTracks() do
			local animation = track.Animation
			if
				track.IsPlaying
				and animation
				and ReactionPose.WaitForBlade(
					animation.AnimationId,
					track.WeightTarget,
					track.TimePosition
				)
			then
				return true
			end
		end
	end
	return false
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
		or (slide and character:GetAttribute("SwingLocked") == true)
	then
		return
	end
	local scope = owner:Extend()
	local function stop()
		owner:Remove(scope)
	end
	if flight then
		flight.posing = true
		scope:Add(function()
			flight.posing = false
		end)
	end
	-- A swing can be confirmed or unlock during its owner's launch. Only a
	-- fresh action during the skid should take the visible pose back.
	local function yieldToAction()
		if slide or (flight and flight.landed) then
			stop()
		end
	end
	scope:Connect(PresentationBus.GetEvent(), function(action: string, target: Model)
		if action == "ActionStarted" and target == character then
			yieldToAction()
		end
	end)
	scope:Connect(character:GetAttributeChangedSignal("SwingLocked"), function()
		if character:GetAttribute("SwingLocked") == true then
			yieldToAction()
		end
	end)
	for _, name in { "CombatReady", "RightEquipmentInstanceId", "LeftEquipmentInstanceId" } do
		scope:Connect(character:GetAttributeChangedSignal(name), stop)
	end

	-- Create the copy just before its first joint update. Keep a trading
	-- sword visible through contact while the real launch and dust advance.
	local visual: ReactionRig.Rig? = nil
	local handoff: RBXScriptConnection
	handoff = RunService.PreAnimation:Connect(function()
		if not root:IsDescendantOf(workspace) then
			stop()
			return
		end
		if flight and cutting(humanoid) then
			return
		end
		scope:Remove(handoff)
		visual = ReactionRig.Create(scope, character)
		if not visual then
			stop()
		end
	end)
	scope:Add(handoff)
	local elapsed = 0
	local touchdown: number? = nil
	local rising: number? = nil
	local riseSeconds = timing.riseSeconds

	local upright = LaunchMotion.Facing(root.CFrame)
	local compression = 0
	local bank = 0
	local contactBank = 0
	local contactPose: Key = {}
	local brace, catch, push, recover = GuardAnimation.Block(exhausted)
	scope:Connect(RunService.PreSimulation, function(dt: number)
		local rig = visual
		if not rig then
			return
		end
		local first, second = RECOIL, THROWN
		local blend = 0
		local weight = 0
		local release = 0
		if slide then
			first, second = catch, push
			if exhausted or character:GetAttribute("ShieldGuarding") ~= true then
				release = ease((slide.elapsed / slide.duration - 0.46) / 0.48)
			end
			blend, weight, compression =
				ReactionPose.BlockWeights(slide, if slide.age == 0 then 0 else dt, exhausted)
		elseif flight then
			elapsed += dt
			local phase = flight.phase
			if flight.landed then
				local contact = touchdown or elapsed - dt
				if not touchdown then
					touchdown = contact
					contactBank = bank
					-- An early impact can cut the reach short. Start the compression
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
				first = contactPose
				if flight.move ~= "Finisher" and not flight.hardLanding then
					-- Finish a shortened reach from the displayed pose. The boots
					-- already meet the floor on a normal low hit, so skip the skid.
					second = BALANCE
					riseSeconds = timing.compressSeconds
					local recovery = defaults.landingRecoverySeconds
						* runtime.swordReaction[flight.move].recoveryScale
					blend = if recovery > 0 then ease(age / recovery) else 1
					weight = 1
					compression = 0.12 * blend
				else
					second = LAND
					blend, weight, compression =
						ReactionPose.LandingWeights(flight.hardLanding, age)
				end
				bank = contactBank * (1 - blend)
				if not rising and ((ready and blend == 1) or age > 0.75) then
					rising = elapsed
				end
				if rising then
					local remaining = 1 - ease((elapsed - rising) / riseSeconds)
					weight *= remaining
					compression *= remaining
				end
			else
				first, second, blend, bank = ReactionPose.Airborne(phase, flight.move)
				weight = ease(elapsed / 0.035)
				-- The blade may have kept the live avatar upright through takeoff.
				bank *= weight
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
			local a: CFrame?, b: CFrame? = first[ch.name], second[ch.name]
			if slide and a and b then
				-- The live Animator can already be running under the guard layer.
				-- Use the planted stance until a released guard finishes braking.
				local rest = brace[ch.name]:Lerp(recover[ch.name], release)
				local posed = rest:Lerp(a:Lerp(b, blend), weight)
				-- Unbend the legs before borrowing the live idle pose. During
				-- the first part of this blend the Animator may still be running.
				if slide.settle > 0 then
					local idle = base:Lerp(CFrame.identity, 1 - ease((slide.settle - 0.65) / 0.35))
					posed = posed:Lerp(idle, ease(slide.settle))
				end
				ch.visual.Transform = posed
			elseif touchdown and a and b then
				-- The sampled pose already includes the previous frame's weight.
				local target = if ch.name == "Root" then b else CFrame.new(base.Position) * b
				ch.visual.Transform = a:Lerp(base:Lerp(target, weight), blend)
			elseif flight and ch.name == "Root" then
				-- Keep the live falling animation's pelvic sway out of the plant.
				ch.visual.Transform = base:Lerp(CFrame.identity, weight)
			elseif a or b then
				local pose = (a or base.Rotation):Lerp(b or base.Rotation, blend)
				ch.visual.Transform = base:Lerp(CFrame.new(base.Position) * pose, weight)
			else
				ch.visual.Transform = base
			end
		end
	end)
	scope:Connect(RunService.PreRender, function()
		local rig = visual
		if not rig then
			return
		end
		local rotation = root.CFrame.Rotation
		local position = root.Position - Vector3.yAxis * compression
		if slide and rig.leftFoot and rig.rightFoot then
			-- Match the lower sole to the live root's standing height. This
			-- corrects for limb proportions without moving the physical avatar.
			local height = humanoid.HipHeight + root.Size.Y * 0.5
			local sole = math.min(
				ReactionRig.Sole(rig.leftFoot.CFrame, rig.leftFoot.Size),
				ReactionRig.Sole(rig.rightFoot.CFrame, rig.rightFoot.Size)
			) - rig.root.Position.Y
			position = root.Position - Vector3.yAxis * math.clamp(height + sole, -0.4, 0.4)
		elseif flight then
			-- Use the same phase as the limbs, even if a newer sample arrived
			-- on Heartbeat. The real assembly remains under Knockback control.
			rotation = ReactionPose.Lean(upright, flight.axis, bank)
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
				local release = ease((elapsed - rising) / riseSeconds)
				rotation = rotation:Lerp(root.CFrame.Rotation, release)
				position = position:Lerp(root.Position, release)
			end
		end
		rig.root.CFrame = CFrame.new(position) * rotation
		if rising and elapsed - rising >= riseSeconds then
			stop()
		end
	end)
end

return table.freeze(ReactionPose)
