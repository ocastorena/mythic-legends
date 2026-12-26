--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwordStance
-- Keep the shield-side boot forward. The torso offset belongs to the existing
-- blade arc. The hips move separately relative to the fitted ready stance.

export type Key = { travel: Vector3, pelvis: CFrame, heel: number }

local function stance(
	travel: Vector3,
	side: number,
	drop: number,
	forward: number,
	pivot: number,
	heel: number
): Key
	return {
		travel = travel,
		pelvis = CFrame.new(side, -drop, -forward) * CFrame.Angles(0, math.rad(pivot), 0),
		heel = math.rad(heel),
	}
end

local shift = Vector3.new
return table.freeze({
	-- Load the rear leg, drive across the lead knee and brake low.
	Load = stance(shift(-0.02, -0.293, -0.04), 0.065, 0.08, -0.035, -10, 0),
	Drive = stance(shift(0, -0.26, -0.115), 0.015, 0.09, 0.075, 5, 4),
	Strike = stance(shift(0.045, -0.29, -0.145), -0.025, 0.12, 0.135, 16, 9),
	Sink = stance(shift(0.08, -0.33, -0.18), -0.055, 0.16, 0.175, 25, 14),
	Plant = stance(shift(0.10, -0.38, -0.22), -0.065, 0.20, 0.20, 31, 17),

	-- Reverse on the ball of the rear foot, then settle the heel to reload.
	Reverse = stance(shift(0.09, -0.31, -0.14), -0.045, 0.16, 0.16, 27, 13),
	Pivot = stance(shift(0.04, -0.26, -0.095), 0.015, 0.115, 0.09, 8, 6),
	Open = stance(shift(0, -0.258, -0.04), 0.07, 0.10, 0.015, -6, 0),
	Coil = stance(shift(-0.02, -0.29, -0.04), 0.085, 0.13, -0.02, -13, 0),

	-- Compress before the rising cut. Extend over the front foot and settle.
	Low = stance(shift(0, -0.31, -0.12), 0.045, 0.235, 0.06, -5, 3),
	Push = stance(shift(0.04, -0.26, -0.13), -0.01, 0.125, 0.125, 12, 12),
	Rise = stance(shift(0.10, -0.20, -0.125), -0.055, -0.025, 0.165, 27, 21),
	High = stance(shift(0.08, -0.22, -0.10), -0.035, 0.035, 0.11, 30, 13),
})
