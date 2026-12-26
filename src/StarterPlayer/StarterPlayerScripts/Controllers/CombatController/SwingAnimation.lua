--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwingAnimation
-- Compose the sampled sword pose with locomotion, upper-body aim and a linked draw.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local trailStart =
	require(ReplicatedStorage.Shared.Configurations.CombatRuntime).bladeTrail.startSeconds
local CombatMovement = require(script.Parent.CombatMovement)
local FootPlant = require(script.Parent.FootPlant)
local SwordSweep = require(script.Parent.SwordSweep)

type Pose = { [string]: CFrame }
export type State = { endSample: number?, from: Pose?, initialHeel: number?, heel: number? }
local SwingAnimation = {}
local SETTLE_SECONDS = 0.525
local LEGS: { [string]: boolean } = {
	LeftHip = true,
	RightHip = true,
	LeftKnee = true,
	RightKnee = true,
	LeftAnkle = true,
	RightAnkle = true,
}

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

function SwingAnimation.Begin(
	previous: SharedTypes.SwordMove?,
	move: SharedTypes.SwordMove?,
	pose: Pose,
	previousHeel: number?
): State
	if
		(previous == "Opener" and move == "Sweep") or (previous == "Sweep" and move == "Finisher")
	then
		return { from = table.clone(pose), initialHeel = previousHeel }
	end
	return {}
end

-- The same turn must be present on both samples straddling HitEnd.
function SwingAnimation.AimWeight(state: State, t: number): number
	local finish = state.endSample
	if t < trailStart then
		return smooth(math.max(0, t / trailStart))
	elseif not finish or t <= finish then
		return 1
	elseif t >= SETTLE_SECONDS then
		return 0
	end
	return smooth((SETTLE_SECONDS - t) / (SETTLE_SECONDS - finish))
end

-- The hips, knees and ankles are solved together after the upper-body
-- handoff. Never carry a leg sample from the previous stride into a new one.
local function blendFrom(pose: Pose, from: Pose, alpha: number, plant: number)
	for name, previous in from do
		if pose[name] and not LEGS[name] and (name ~= "Root" or plant > 0) then
			pose[name] = previous:Lerp(pose[name], alpha)
		end
	end
end

-- Follow the boot's arc back to flat instead of blending two sets of joint
-- angles, which pushes the foot through the floor halfway through release.
function SwingAnimation.Release(
	pose: Pose,
	from: Pose,
	alpha: number,
	plant: number,
	fit: CombatMovement.Fit?,
	support: number,
	heel: number
): number
	local stride = pose.Root
	blendFrom(pose, from, alpha, plant)
	local roll = heel * (1 - alpha)
	if fit and fit.feet and plant > 0 then
		FootPlant.Apply(fit.feet, pose, stride, pose.Root, roll, support)
	end
	return roll
end

function SwingAnimation.Apply(
	state: State,
	pose: Pose,
	move: SharedTypes.SwordMove,
	t: number,
	fit: CombatMovement.Fit?,
	plant: number,
	reduced: boolean,
	aimYaw: number,
	support: number?
)
	local stride = pose.Root
	local keys, weight, pelvis, heel = SwordSweep.Sample(t, move)
	local _, stop = SwordSweep.Window(move)
	if t >= stop and not state.endSample then
		state.endSample = t
	end
	local from = state.from
	local alpha = if from then 1 else weight
	-- First build the original upper-body trajectory, including the portion
	-- of the travel retained while running. The leg solve preserves this frame.
	for name, key in keys do
		local base = pose[name]
		if not base then
			continue
		end
		if name == "Root" then
			if fit and plant > 0 then
				pose.Root = base * CFrame.new(key.Position * (plant * alpha))
			end
			continue
		end
		if name == "Waist" and move == "Opener" then
			local yaw = aimYaw * SwingAnimation.AimWeight(state, t)
			key = CFrame.Angles(0, yaw, 0) * key
		end
		pose[name] = base:Lerp(CFrame.new(base.Position) * key, alpha)
	end
	if from then
		if weight >= 1 then
			state.from = nil
		else
			blendFrom(pose, from, weight, plant)
		end
	end

	local feet = fit and fit.feet
	local amount = support or plant
	if not feet or plant <= 0 or not pose.LeftHip then
		state.heel = 0
		return
	end
	if amount <= 0 then
		state.heel = 0
		FootPlant.Apply(feet, pose, stride, stride, 0, 0)
		return
	end
	local accent = if reduced then 0.55 else 1
	local pivot = CFrame.new():Lerp(pelvis.Rotation, accent)
	local offset = feet.root:VectorToObjectSpace(pelvis.Position * feet.scale)
	local target = (feet.ready + offset) * pivot
	local start = if from then from.Root or feet.ready else feet.ready
	local initial = state.initialHeel or 0
	local roll = initial + (heel * accent - initial) * weight
	state.heel = roll
	FootPlant.Apply(feet, pose, stride, start:Lerp(target, weight), roll, amount)
end

return table.freeze(SwingAnimation)
