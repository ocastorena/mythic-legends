--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Components/CombatIcon

local CombatIcon = {}

-- The native touch sheet contains the arrow inside each 144px jump sprite.
-- Only sample the four strips around its central 48px square.
local SHEET = "rbxasset://textures/ui/Input/TouchControlsSheetV2.png"
local REST = Vector2.new(1, 146)
local PRESS = Vector2.new(146, 146)
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local PRESSED_INK = Color3.fromRGB(41, 41, 41)

local function strip(parent: GuiObject, name: string, offset: Vector2, size: Vector2): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = name
	image.BackgroundTransparency = 1
	image.Image = SHEET
	image.ImageRectOffset = REST + offset
	image.ImageRectSize = size
	image.Parent = parent
	return image
end

-- Each quadrant draws the icon and the space around it in one pass. The
-- symbol is translucent like Jump, with no dark disk showing through it.
local function quadrant(
	parent: Frame,
	x: number,
	y: number,
	angle: number,
	start: number,
	stop: number,
	inset: number?
)
	local tile = Instance.new("Frame")
	tile.Name = "Quadrant"
	local margin = inset or 0
	tile.Position = UDim2.fromScale(if x == 0 then margin else 0.5, y / 2)
	tile.Size = UDim2.fromScale(0.5 - margin, 0.5)
	tile.BackgroundColor3 = WHITE
	tile.BorderSizePixel = 0
	tile.Parent = parent
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = angle
	gradient.Parent = tile

	local function palette(bg: Color3, ink: Color3, bgAlpha: number, inkAlpha: number)
		local colors = {}
		local transparency = {}
		local function point(t: number, foreground: boolean)
			table.insert(colors, ColorSequenceKeypoint.new(t, if foreground then ink else bg))
			table.insert(
				transparency,
				NumberSequenceKeypoint.new(t, 1 - (if foreground then inkAlpha else bgAlpha))
			)
		end
		point(0, start == 0)
		if start > 0 then
			point(start - 0.025, false)
			point(start + 0.025, true)
		end
		if stop < 1 then
			point(stop - 0.025, true)
			point(stop + 0.025, false)
		end
		point(1, stop == 1)
		return { color = ColorSequence.new(colors), transparency = NumberSequence.new(transparency) }
	end
	local idle = palette(BLACK, WHITE, 128 / 255, 0.2)
	local down = palette(WHITE, PRESSED_INK, 0.2, 0.6)
	return function(pressed: boolean)
		local style = if pressed then down else idle
		gradient.Color = style.color
		gradient.Transparency = style.transparency
	end
end

function CombatIcon.Sword(center: Frame)
	local left = quadrant(center, 0, 0, 45, 0.8, 1)
	local blade = quadrant(center, 1, 0, 45, 0.3, 0.7)
	local grip = quadrant(center, 0, 1, 45, 0.37, 0.63)
	local right = quadrant(center, 1, 1, 45, 0, 0.2)
	local guard = Instance.new("Frame")
	guard.Name = "Crossguard"
	guard.AnchorPoint = Vector2.new(0.5, 0.5)
	guard.Position = UDim2.fromScale(0.28, 0.72)
	guard.Size = UDim2.fromScale(0.7, 0.16)
	guard.Rotation = 45
	guard.BorderSizePixel = 0
	guard.Parent = center
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = guard
	-- Leave the grip visible through the crossguard without adding opacity.
	local gap = Instance.new("UIGradient")
	gap.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.345, 0),
		NumberSequenceKeypoint.new(0.39, 1),
		NumberSequenceKeypoint.new(0.61, 1),
		NumberSequenceKeypoint.new(0.655, 0),
		NumberSequenceKeypoint.new(1, 0),
	})
	gap.Parent = guard
	return function(pressed: boolean)
		left(pressed)
		blade(pressed)
		grip(pressed)
		right(pressed)
		guard.BackgroundColor3 = if pressed then PRESSED_INK else WHITE
		guard.BackgroundTransparency = if pressed then 0.5 else 0.44
	end
end

function CombatIcon.Shield(center: Frame)
	local inset = 0.1
	local sides = {}
	for _, x in { 0, 1 - inset } do
		local side = Instance.new("Frame")
		side.Name = "Margin"
		side.Position = UDim2.fromScale(x, 0)
		side.Size = UDim2.fromScale(inset, 1)
		side.BorderSizePixel = 0
		side.Parent = center
		table.insert(sides, side)
	end
	local upperLeft = quadrant(center, 0, 0, 67, 0.3, 1, inset)
	local upperRight = quadrant(center, 1, 0, 113, 0.3, 1, inset)
	local lowerLeft = quadrant(center, 0, 1, -54, 0.42, 1, inset)
	local lowerRight = quadrant(center, 1, 1, -126, 0.42, 1, inset)
	return function(pressed: boolean)
		for _, side in sides do
			side.BackgroundColor3 = if pressed then WHITE else BLACK
			side.BackgroundTransparency = if pressed then 0.8 else 127 / 255
		end
		upperLeft(pressed)
		upperRight(pressed)
		lowerLeft(pressed)
		lowerRight(pressed)
	end
end

function CombatIcon.Mount(button: ImageButton, draw: (Frame) -> (boolean) -> ())
	local outer = Instance.new("CanvasGroup")
	outer.GroupTransparency = 0.5
	outer.Name = "TouchArt"
	outer.Size = UDim2.fromScale(1, 1)
	outer.BackgroundTransparency = 1
	outer.Parent = button
	local top = strip(outer, "Top", Vector2.zero, Vector2.new(144, 48))
	local bottom = strip(outer, "Bottom", Vector2.new(0, 96), Vector2.new(144, 48))
	local left = strip(outer, "Left", Vector2.new(0, 48), Vector2.new(48, 48))
	local right = strip(outer, "Right", Vector2.new(96, 48), Vector2.new(48, 48))
	local center = Instance.new("Frame")
	center.Name = "Symbol"
	center.BackgroundTransparency = 1
	center.Parent = outer
	local paint = draw(center)

	-- Round the shared edges once to avoid gaps at phone and tablet sizes.
	local function resize()
		local size = math.round(button.AbsoluteSize.X)
		local rim = math.round(size / 3)
		local middle = size - 2 * rim
		top.Size = UDim2.fromOffset(size, rim)
		bottom.Size = top.Size
		bottom.Position = UDim2.fromOffset(0, size - rim)
		left.Size = UDim2.fromOffset(rim, middle)
		left.Position = UDim2.fromOffset(0, rim)
		right.Size = left.Size
		right.Position = UDim2.fromOffset(size - rim, rim)
		center.Size = UDim2.fromOffset(middle, middle)
		center.Position = UDim2.fromOffset(rim, rim)
	end
	button:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()

	local available, held = false, false
	local lastPressed: boolean? = nil
	local function refresh()
		local pressed = held or (available and button.GuiState == Enum.GuiState.Press)
		if pressed ~= lastPressed then
			lastPressed = pressed
			local origin = if pressed then PRESS else REST
			top.ImageRectOffset = origin
			bottom.ImageRectOffset = origin + Vector2.new(0, 96)
			left.ImageRectOffset = origin + Vector2.new(0, 48)
			right.ImageRectOffset = origin + Vector2.new(96, 48)
			paint(pressed)
		end
	end
	button:GetPropertyChangedSignal("GuiState"):Connect(refresh)
	refresh()
	return function(enabled: boolean, guarding: boolean)
		if enabled == available and guarding == held then
			return
		end
		available, held = enabled, guarding
		outer.GroupTransparency = if enabled or guarding then 0 else 0.5
		refresh()
	end
end

return table.freeze(CombatIcon)
