--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwordStance
-- Local R15 leg keys for the three standing cuts. The right foot leads.
-- Root is the pelvis joint, never a displacement of the character assembly.

export type Pose = { [string]: CFrame }

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Counter the thigh's spread and the shin's pitch at the ankle. The rear
-- heel rolls up as weight moves over the bent front knee.
local function leg(
	pose: Pose,
	side: string,
	yaw: number,
	spread: number,
	lift: number,
	bend: number,
	heel: number
)
	pose[side .. "Hip"] = turn(0, yaw, spread) * turn(lift, 0, 0)
	pose[side .. "Knee"] = turn(-bend, 0, 0)
	pose[side .. "Ankle"] = turn(bend - lift, 0, -spread) * turn(-heel, 0, 0)
end

-- Each foot keeps the same heading as the pelvis turns under the shoulders.
local function stance(
	x: number,
	drop: number,
	forward: number,
	pivot: number,
	right: Vector3,
	left: Vector3,
	heel: number
): Pose
	local pose: Pose = { Root = CFrame.new(x, -drop, -forward) * turn(0, pivot, 0) }
	leg(pose, "Right", -11 - pivot, right.X, right.Y, right.Z, 0)
	leg(pose, "Left", 24 - pivot, left.X, left.Y, left.Z, heel)
	return pose
end

-- Thigh spread, thigh lift and knee bend in degrees, right then left.
local angles = Vector3.new
return table.freeze({
	Load = stance(-0.02, 0.293, 0.04, -8, angles(12, 45, 13), angles(-30, -6, 40), 0),
	Drive = stance(0, 0.26, 0.115, -1, angles(12, 47, 29), angles(-30, -9, 31), 0),
	Strike = stance(0.045, 0.29, 0.145, 12, angles(12, 52, 51), angles(-32, 1, 51), 4),
	Sink = stance(0.08, 0.33, 0.18, 22, angles(13, 54, 64), angles(-36, 8, 63), 8),
	Plant = stance(0.10, 0.38, 0.22, 31, angles(15, 54, 75), angles(-40, 13, 72), 12),

	Reverse = stance(0.09, 0.31, 0.14, 29, angles(14, 52, 62), angles(-35, 14, 66), 9),
	Pivot = stance(0.04, 0.26, 0.095, 13, angles(12, 49, 42), angles(-31, 4, 52), 4),
	Open = stance(0, 0.258, 0.04, -4, angles(12, 43, 12), angles(-29, -6, 37), 0),
	Coil = stance(-0.02, 0.29, 0.04, -9, angles(12, 44, 9), angles(-30, -7, 38), 0),

	Low = stance(0, 0.31, 0.12, -6, angles(12, 51, 32), angles(-32, -9, 39), 2),
	Push = stance(0.04, 0.26, 0.13, 14, angles(12, 49, 45), angles(-32, 3, 53), 6),
	Rise = stance(0.10, 0.20, 0.125, 27, angles(12, 44, 45), angles(-33, 9, 52), 9),
	High = stance(0.08, 0.22, 0.10, 31, angles(14, 46, 48), angles(-32, 12, 56), 7),
})
