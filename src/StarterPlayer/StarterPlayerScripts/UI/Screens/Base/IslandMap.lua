--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base/IslandMap
-- Static scenery under the selectable slots, viewed from the Arena bridge.

local Ui = script.Parent.Parent.Parent
local Primitives = require(Ui.Components.Panel.Primitives)
local Theme = require(Ui.Theme)

-- Draw in the island artwork's 440 by 364 coordinate space. These proportions scale
-- independently of card hit areas, which have minimum sizes for touch.
local function shape(
	parent: Frame,
	name: string,
	x: number,
	y: number,
	width: number,
	height: number,
	color: string,
	radius: number?
): Frame
	local frame = Primitives.NewFrame(name, parent)
	frame.Position = UDim2.fromScale(x / 440, y / 364)
	frame.Size = UDim2.fromScale(width / 440, height / 364)
	frame.BackgroundColor3 = Color3.fromHex(color)
	frame.BackgroundTransparency = 0
	if radius then
		Theme.Corner(frame, 0).CornerRadius = UDim.new(radius, 0)
	end
	return frame
end

local function trail(map: Frame, x: number, y: number, count: number, vertical: boolean)
	for _ = 1, count do
		local dash = shape(
			map,
			"Trail",
			x,
			y,
			if vertical then 2 else 6,
			if vertical then 6 else 2,
			"8DC5A3"
		)
		dash.BackgroundTransparency = 0.64
		if vertical then
			y += 13
		else
			x += 13
		end
	end
end

local function IslandMap(parent: Frame)
	local map = shape(parent, "Island", 0, 0, 440, 364, "FFFFFF", 0.04)
	local sea = Instance.new("UIGradient")
	sea.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("101F32")),
		ColorSequenceKeypoint.new(0.5, Color3.fromHex("283F54")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("101F32")),
	})
	sea.Parent = map
	shape(map, "Cliff", 20, 24, 400, 327, "132738", 0.22)
	shape(map, "Rim", 20, 18, 400, 327, "2C4351", 0.22)
	local grass = shape(map, "Grass", 20, 11, 400, 327, "FFFFFF", 0.22)
	local terrain = Instance.new("UIGradient")
	terrain.Color = ColorSequence.new(Color3.fromHex("37605A"), Color3.fromHex("21453C"))
	terrain.Rotation = 78
	terrain.Parent = grass
	Theme.Ring(grass, Color3.fromHex("558C77"), 1.5)

	trail(map, 112, 61, 17, false)
	trail(map, 80, 165, 22, false)
	trail(map, 80, 184, 8, true)
	trail(map, 353, 184, 8, true)
	trail(map, 219, 262, 5, true)
	shape(map, "Bridge", 192, 329, 56, 35, "DCC28A")
	shape(map, "Deck", 197, 329, 46, 35, "998064")

	shape(map, "Foundation", 144, 93, 152, 143, "242C3B", 0.08)
	local platform = shape(map, "Platform", 144, 85, 152, 143, "718392", 0.08)
	Theme.Ring(platform, Color3.fromHex("B8AA79"), 2)
	local floor = shape(map, "Paving", 159, 97, 122, 117, "435267", 0.05)
	Theme.Ring(floor, Color3.fromHex("293851"), 2)
	shape(map, "Rails", 189, 226, 62, 35, "DDB969")
	shape(map, "Steps", 194, 226, 52, 35, "83919A")
	for y = 235, 251, 8 do
		shape(map, "Tread", 194, y, 52, 3, "556576")
	end
	for _, x in { 158, 282 } do
		for _, y in { 100, 214 } do
			local pillar = shape(map, "Pillar", x - 9, y - 10, 18, 20, "62748A", 0.14)
			Theme.Ring(pillar, Color3.fromHex("C7923A"), 1.5)
			shape(map, "Cap", x - 5, y - 5, 10, 10, "414C67")
		end
	end
end

return IslandMap
