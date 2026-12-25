--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwordStance
-- Grounded R15 keys layered on the same clip clock as the mounted sword.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local Equipment = require(ReplicatedStorage.Shared.Configurations.Equipment)
local SwordSweep = require(script.Parent.SwordSweep)

type Pose = { [string]: CFrame }
export type Cut = "Opener" | "Sweep" | "Finisher"
export type Transition = { from: Pose, duration: number, first: number }
local SwordStance = {}
local markers = assert(Equipment.profiles.wooden_sword.hitMarkers, "Missing wooden hit markers")

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Open each thigh outwards before bending it. Counter the shin's remaining
-- pitch and roll at the ankle, then lift the back heel as the weight moves forward.
local function leg(
	pose: Pose,
	side: string,
	yaw: number,
	spread: number,
	lift: number,
	bend: number,
	heel: number?
)
	pose[side .. "Hip"] = turn(0, yaw, spread) * turn(lift, 0, 0)
	pose[side .. "Knee"] = turn(-bend, 0, 0)
	pose[side .. "Ankle"] = turn(bend - lift, 0, -spread) * turn(-(heel or 0), 0, 0)
end

-- Pelvis keys are relative to the animated Root joint, never the world root.
-- Step onto the sword foot, pivot across that stance, then push up out of it.
local LOAD: Pose = { Root = CFrame.new(0, -0.235, -0.06) * turn(0, -3, 0) }
leg(LOAD, "Right", -8, 11, 44, 22)
leg(LOAD, "Left", 27, -29, -5, 35)
local DRIVE: Pose = { Root = CFrame.new(0.06, -0.19, -0.09) * turn(0, 15, 0) }
leg(DRIVE, "Right", -26, 11, 44, 38)
leg(DRIVE, "Left", 9, -28, 0, 33)
local PLANT: Pose = { Root = CFrame.new(0.12, -0.39, -0.22) * turn(0, 17, 0) }
leg(PLANT, "Right", -28, 11, 57, 76)
leg(PLANT, "Left", 7, -41, 8, 67, 11)
local WIND: Pose = { Root = CFrame.new(-0.01, -0.245, -0.04) * turn(0, -5, 0) }
leg(WIND, "Right", -6, 12, 43, 17)
leg(WIND, "Left", 29, -29, -5, 36)
local PIVOT: Pose = { Root = CFrame.new(0.055, -0.18, -0.06) * turn(0, 29, 0) }
leg(PIVOT, "Right", -40, 14, 42, 40)
leg(PIVOT, "Left", -5, -28, 8, 40)
local LOW: Pose = { Root = CFrame.new(0.08, -0.31, -0.09) * turn(0, 31, 0) }
leg(LOW, "Right", -42, 14, 51, 63)
leg(LOW, "Left", -7, -34, 17, 65, 6)
local COIL: Pose = { Root = CFrame.new(0.045, -0.20, -0.05) * turn(0, 23, 0) }
leg(COIL, "Right", -34, 13, 44, 40)
leg(COIL, "Left", 1, -28, 7, 43)
local RISE: Pose = { Root = CFrame.new(0.01, -0.19, -0.072) }
leg(RISE, "Right", -11, 11, 40, 18)
leg(RISE, "Left", 24, -28, -8, 26)
local HIGH: Pose = { Root = CFrame.new(-0.02, -0.135, -0.04) * turn(0, -7, 0) }
leg(HIGH, "Right", -4, 11, 36, 16)
leg(HIGH, "Left", 31, -22, 0, 36)

-- Finish low on the sword side, wrapped across the shield side, then high
-- outside the shoulder. These keys only take over after the last blade sample.
local FINISH: { [Cut]: Pose } = {
	Opener = {
		Waist = turn(-23, 4, 6),
		Neck = turn(18, -15, -5),
		RightShoulder = turn(30, 6, 7),
		RightElbow = turn(18, 0, 0),
		RightWrist = turn(-38, 0, 12),
		LeftShoulder = turn(-34, 0, -36),
		LeftElbow = turn(23, 0, 0),
	},
	Sweep = {
		Waist = turn(-12, 38, 8),
		Neck = turn(6, -50, -5),
		RightShoulder = turn(0, 18, 0) * turn(49, 0, 0),
		RightElbow = turn(32, 0, 0),
		RightWrist = turn(-88, 0, -26),
		LeftShoulder = turn(-30, 0, -49),
		LeftElbow = turn(17, 0, 0),
	},
	Finisher = {
		Waist = turn(10, -28, -12),
		Neck = turn(-9, 26, 10),
		RightShoulder = turn(0, -25, 0) * turn(108, 0, 0),
		RightElbow = turn(22, 0, 0),
		RightWrist = turn(-80, 0, 28),
		LeftShoulder = turn(26, 0, -36),
		LeftElbow = turn(26, 0, 0),
	},
}

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

local function stance(move: Cut): (Pose, Pose, Pose, number, number)
	if move == "Opener" then
		return LOAD, DRIVE, PLANT, markers.startSeconds, markers.endSeconds
	elseif move == "Sweep" then
		return WIND, PIVOT, LOW, SwordSweep.Window(move)
	end
	return COIL, RISE, HIGH, SwordSweep.Window(move)
end

function SwordStance.Link(
	previous: SharedTypes.SwordMove?,
	move: SharedTypes.SwordMove?,
	pose: Pose
): Transition?
	if
		(previous == "Opener" and move == "Sweep") or (previous == "Sweep" and move == "Finisher")
	then
		local first = SwordSweep.Window(move)
		return { from = table.clone(pose), duration = 0.11, first = first }
	end
	return nil
end

-- Aim the blend at the incoming wind-up, bypassing its fade from idle.
-- Reserve a full simulation step before contact for the interpolated grip.
function SwordStance.DrawTime(link: Transition?, t: number, step: number): number
	if not link or t >= link.duration then
		return t
	end
	link.duration = math.min(link.duration, link.first - step)
	return math.max(t, link.duration)
end

-- Pose already contains the animated stride, the blade keys and any aim correction.
function SwordStance.Apply(
	pose: Pose,
	move: Cut,
	t: number,
	endSample: number?,
	bridge: CFrame?,
	plant: number,
	reduced: boolean,
	link: Transition?
)
	local wind, strike, finish, first, last = stance(move)
	local reach = smooth((t - first * 0.65) / (last - first * 0.65))
	local follow = if endSample then smooth((t - endSample) / 0.105) else 0
	local weight = (if link then 1 else smooth(t / 0.12)) * (if reduced then 0.55 else 1)
	if follow > 0 then
		for name, key in FINISH[move] do
			local base = pose[name]
			if base then
				pose[name] = base:Lerp(CFrame.new(base.Position) * key, follow * weight)
			end
		end
	end

	local waist = pose.Waist
	if bridge and pose.Root and waist then
		local amount = weight * plant
		for name, key in wind do
			local base = pose[name]
			if base then
				local target = key:Lerp(strike[name], reach):Lerp(finish[name], follow)
				if name == "Root" then
					local delta = CFrame.new():Lerp(target, amount)
					pose.Root = base * delta
					-- Keep Root * bridge * Waist identical through the entire blade
					-- window, including its two interpolated boundary samples.
					local correction = bridge:Inverse() * delta:Inverse() * bridge
					pose.Waist = correction:Lerp(CFrame.identity, follow) * waist
				else
					pose[name] = base:Lerp(CFrame.new(base.Position) * target, amount)
				end
			end
		end
	end
	if link and t < link.duration then
		local blend = smooth(t / link.duration)
		for name, old in link.from do
			if pose[name] then
				pose[name] = old:Lerp(pose[name], blend)
			end
		end
	end
end

return table.freeze(SwordStance)
