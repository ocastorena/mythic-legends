--!strict
-- ReplicatedStorage/Shared/Configurations/ShrineWorkerPads
-- Coordinates are in the Shrine model's ground-pivot space, facing local -Z.
-- The view from the altar puts +X on the left. The first pad is part of each mesh.

local FreezeUtil = require(script.Parent.Parent.FreezeUtil)

export type Layout = {
	pads: { { pose: CFrame, supportBaseY: number? } },
	stone: Color3,
	trim: Color3,
	top: Color3,
}

local layouts: { [string]: Layout } = {
	fire_shrine = {
		pads = {
			{ pose = CFrame.new(3.314, 4.442, -0.227) * CFrame.Angles(0, math.rad(14), 0) },
			{
				pose = CFrame.new(-4.08, 5.15, -0.4) * CFrame.Angles(0, math.rad(-14), 0),
				supportBaseY = 3.72,
			},
			-- Place the column behind the hearth, leaving the flame unobstructed.
			{ pose = CFrame.new(-0.42, 8.45, 5.55), supportBaseY = 0 },
		},
		stone = Color3.fromHex("483d61"),
		trim = Color3.fromHex("f6a638"),
		top = Color3.fromHex("ffde8b"),
	},
	water_shrine = {
		pads = {
			{ pose = CFrame.new(3.72, 4.437, -0.695) * CFrame.Angles(0, math.rad(14), 0) },
			{
				pose = CFrame.new(-3.97, 5.35, -0.96) * CFrame.Angles(0, math.rad(-14), 0),
				supportBaseY = 4.38,
			},
			{ pose = CFrame.new(-0.08, 10.05, 3.1), supportBaseY = 9.21 },
		},
		stone = Color3.fromHex("355078"),
		trim = Color3.fromHex("e5b557"),
		top = Color3.fromHex("ffdf94"),
	},
}

return FreezeUtil.DeepFreeze(layouts)
