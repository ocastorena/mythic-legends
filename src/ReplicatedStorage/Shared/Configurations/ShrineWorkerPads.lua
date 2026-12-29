--!strict
-- ReplicatedStorage/Shared/Configurations/ShrineWorkerPads
-- Ground-pivot coordinates at Bases.shrinePadReferenceScale, facing local -Z.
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
	earth_shrine = {
		pads = {
			{ pose = CFrame.new(3.477, 4.846, -0.002) * CFrame.Angles(0, math.rad(14), 0) },
			{
				pose = CFrame.new(-4.82, 5.68, 1.32) * CFrame.Angles(0, math.rad(-14), 0),
				supportBaseY = 3.3,
			},
			-- Keep the upper support behind the sprout and clear of the seed.
			{ pose = CFrame.new(-0.327, 10.66, 4.55), supportBaseY = 0 },
		},
		stone = Color3.fromHex("8b3924"),
		trim = Color3.fromHex("f1a122"),
		top = Color3.fromHex("ffe3ba"),
	},
	air_shrine = {
		pads = {
			{ pose = CFrame.new(1.96, 4.844, 1.911) * CFrame.Angles(0, math.rad(14), 0) },
			{
				pose = CFrame.new(-4.8, 5.35, -0.3) * CFrame.Angles(0, math.rad(-14), 0),
				supportBaseY = 2.7,
			},
			-- The right perch rests in the cloud. Keep the upper column behind the blades.
			{ pose = CFrame.new(-0.6, 10.7, 5.1), supportBaseY = 0 },
		},
		stone = Color3.fromHex("7479b0"),
		trim = Color3.fromHex("f1a122"),
		top = Color3.fromHex("ffe3ba"),
	},
}

return FreezeUtil.DeepFreeze(layouts)
