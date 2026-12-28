--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base/IslandMap
-- View from the Arena. Slot cards and their islands share the same scaled centers.

local Ui = script.Parent.Parent.Parent
local Primitives = require(Ui.Components.Panel.Primitives)
local Theme = require(Ui.Theme)

local WIDTH, HEIGHT = 440, 364
local BRIDGE_END = 308
local CORNER_CUT = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.21, 1),
	NumberSequenceKeypoint.new(0.22, 0),
	NumberSequenceKeypoint.new(1, 0),
})

local function shape(
	map: Frame,
	name: string,
	x: number,
	y: number,
	width: number,
	height: number,
	color: string
): Frame
	local frame = Primitives.NewFrame(name, map)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(x / WIDTH, y / HEIGHT)
	frame.Size = UDim2.fromScale(width / WIDTH, height / HEIGHT)
	frame.BackgroundColor3 = Color3.fromHex(color)
	frame.BackgroundTransparency = 0
	return frame
end

-- Each quadrant cuts its outer corner so the octagon can stretch with the panel.
local function island(map: Frame, x: number, y: number, width: number, height: number): UDim2
	local land = Primitives.NewFrame("Island", map)
	land.AnchorPoint = Vector2.new(0.5, 0.5)
	land.Position = UDim2.fromScale(x / WIDTH, y / HEIGHT)
	land.Size = UDim2.fromScale(width / WIDTH, height / HEIGHT)
	for row = 0, 1 do
		for column = 0, 1 do
			local corner = Primitives.NewFrame("Grass", land)
			corner.Position = UDim2.fromScale(column, row)
			corner.AnchorPoint = Vector2.new(column, row)
			corner.Size = UDim2.new(0.5, 1, 0.5, 1)
			corner.BackgroundTransparency = 0
			corner.BackgroundColor3 = Color3.fromHex("39685C")
			local cut = Instance.new("UIGradient")
			cut.Rotation = (45 + 90 * column) * (1 - 2 * row)
			cut.Transparency = CORNER_CUT
			cut.Parent = corner
		end
	end
	return land.Position
end

local function temple(map: Frame)
	island(map, 220, 336, 178, 50)
	shape(map, "Steps", 220, 352, 52, 24, "D9B484")
	shape(map, "Foundation", 220, 346, 128, 8, "FFDA98")
	shape(map, "Sanctuary", 220, 330, 110, 26, "A04F40")
	shape(map, "Entrance", 220, 332, 26, 22, "362D3E")
	for _, x in { 174, 199, 241, 266 } do
		shape(map, "Column", x, 330, 8, 26, "FFE1AE")
	end
	shape(map, "Eaves", 220, 317, 140, 10, "1B9487")
	shape(map, "Trim", 220, 311, 140, 3, "EDBF65")
	for _, side in { -1, 1 } do
		local wing = shape(map, "Wing", 220 + side * 21, 305, 42, 9, "31B49A")
		wing.Rotation = -side * 16
	end
	local sun = shape(map, "Sun", 220, 303, 24, 24, "FFCE55")
	Instance.new("UIAspectRatioConstraint").Parent = sun
	Theme.Pill(sun)
end

local function IslandMap(parent: Frame, slotCount: number): ({ UDim2 }, UDim2)
	local map = shape(parent, "Islands", 220, 182, WIDTH, HEIGHT, "FFFFFF")
	Theme.Corner(map, Theme.radius.cell)
	local sea = Instance.new("UIGradient")
	sea.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("101F32")),
		ColorSequenceKeypoint.new(0.5, Color3.fromHex("283F54")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("101F32")),
	})
	sea.Parent = map

	local positions: { UDim2 } = {}
	-- Space the visible pairs above the temple. End the bridge at the last junction.
	local pairsShown = math.ceil(slotCount / 2)
	local spacing = 312 / pairsShown
	local top = spacing / 2 - 10
	local middle = (BRIDGE_END + top) / 2
	shape(map, "ShrineBridge", 220, middle, 30, BRIDGE_END - top, "EAC68F")
	shape(map, "Deck", 220, middle, 22, BRIDGE_END - top, "A48568")
	local width = math.min(176, spacing + 46)
	local height = math.min(164, spacing - 8)
	for row = pairsShown, 1, -1 do
		local y = (row - 0.5) * spacing + 2
		shape(map, "Branch", 220, y, 220, 20, "EAC68F")
		shape(map, "Paving", 220, y, 220, 14, "A48568")
		local junction = shape(map, "Junction", 220, y, 12, 12, "FFDA98")
		Instance.new("UIAspectRatioConstraint").Parent = junction
		junction.Rotation = 45
		for _, x in { 110, 330 } do
			table.insert(positions, island(map, x, y, width, height))
		end
	end
	temple(map)
	return positions, UDim2.fromScale((width - 44) / WIDTH, (height - 12) / HEIGHT)
end

return IslandMap
