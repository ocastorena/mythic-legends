--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwingAnimation
-- Compose the sampled sword pose with locomotion, upper-body aim and a linked draw.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local trailStart =
	require(ReplicatedStorage.Shared.Configurations.CombatRuntime).bladeTrail.startSeconds
local SwordSweep = require(script.Parent.SwordSweep)

type Pose = { [string]: CFrame }
export type State = { endSample: number?, from: Pose? }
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
	pose: Pose
): State
	if
		(previous == "Opener" and move == "Sweep") or (previous == "Sweep" and move == "Finisher")
	then
		return { from = table.clone(pose) }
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

-- A jump can start between cuts or during release. Let the Animator keep
-- moving the legs instead of carrying a planted foot into the air.
function SwingAnimation.BlendFrom(pose: Pose, from: Pose, alpha: number, plant: number)
	for name, previous in from do
		if pose[name] and (plant > 0 or (name ~= "Root" and not LEGS[name])) then
			pose[name] = previous:Lerp(pose[name], alpha)
		end
	end
end

-- The server still receives contact from the mounted sword. Reduce Motion
-- can soften the leg pivot but must not change the attacking hand's path.
function SwingAnimation.Apply(
	state: State,
	pose: Pose,
	move: SharedTypes.SwordMove,
	t: number,
	bridge: CFrame?,
	plant: number,
	reduced: boolean,
	aimYaw: number
)
	local keys, weight = SwordSweep.Sample(t, move)
	local _, stop = SwordSweep.Window(move)
	if t >= stop and not state.endSample then
		state.endSample = t
	end
	local from = state.from
	local alpha = if from then 1 else weight
	local root, keyRoot = pose.Root, keys.Root
	local legWeight = 0
	local hipCounter = CFrame.identity
	local counter = CFrame.identity
	if bridge and root and pose.Waist and keyRoot then
		legWeight = plant * alpha
		local turn = CFrame.new():Lerp(keyRoot.Rotation, legWeight)
		if reduced then
			-- Reduce the twist, keeping the knees bent enough for the same
			-- drop and the feet pointed along their planted headings.
			local soft = CFrame.new():Lerp(turn, 0.55)
			hipCounter = soft:Inverse() * turn
			turn = soft
		end
		local shift = CFrame.new(keyRoot.Position * legWeight)
		pose.Root = root * shift * turn
		-- Let the body travel with the hips but apply the chest heading only
		-- once, even with non-aligned attachment frames on the lower torso.
		counter = bridge:Inverse() * turn:Inverse() * bridge
	end
	for name, key in keys do
		local base = pose[name]
		if not base or name == "Root" then
			continue
		end
		if name == "Waist" and move == "Opener" then
			local yaw = aimYaw * SwingAnimation.AimWeight(state, t)
			key = CFrame.Angles(0, yaw, 0) * key
		end
		local amount = if LEGS[name] then legWeight else alpha
		local target = base:Lerp(CFrame.new(base.Position) * key, amount)
		if name == "Waist" then
			pose[name] = counter * target
		elseif name == "LeftHip" or name == "RightHip" then
			pose[name] = hipCounter * target
		else
			pose[name] = target
		end
	end
	if from then
		if weight >= 1 then
			state.from = nil
		else
			SwingAnimation.BlendFrom(pose, from, weight, plant)
		end
	end
end

return table.freeze(SwingAnimation)
