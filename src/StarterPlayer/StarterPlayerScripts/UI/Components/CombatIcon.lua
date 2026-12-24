--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Components/CombatIcon

local Types = require(script.Parent.Parent.Parent.Types)
local Theme = require(script.Parent.Parent.Theme)
local ShieldRing = require(script.Parent.ShieldRing)
local ShieldPressure = require(game:GetService("ReplicatedStorage").Shared.ShieldPressure)

local CombatIcon = {}
CombatIcon.RingWidth = ShieldRing.Width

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
	return function(pressed: boolean, tint: Color3?)
		local style = if pressed then down else idle
		if tint then
			style = if pressed
				then palette(WHITE, tint, 0.2, 1)
				else palette(BLACK, tint, 128 / 255, 1)
		end
		gradient.Color = style.color
		gradient.Transparency = style.transparency
	end
end

local function shield(center: Frame)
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
	return function(pressed: boolean, tint: Color3?)
		for _, side in sides do
			side.BackgroundColor3 = if pressed then WHITE else BLACK
			side.BackgroundTransparency = if pressed then 0.8 else 127 / 255
		end
		upperLeft(pressed, tint)
		upperRight(pressed, tint)
		lowerLeft(pressed, tint)
		lowerRight(pressed, tint)
	end
end

function CombatIcon.MountShield(button: ImageButton): Types.GuardButtonRenderer
	local inset = ShieldRing.Width
	local outer = Instance.new("CanvasGroup")
	outer.Name = "TouchArt"
	outer.Position = UDim2.fromOffset(inset, inset)
	outer.Size = UDim2.new(1, -2 * inset, 1, -2 * inset)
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
	local paint = shield(center)

	local drawRing = ShieldRing.Mount(button)
	-- Make the last usable block readable without relying on color or motion.
	local lastBlock = Instance.new("TextLabel")
	lastBlock.Name = "LastBlock"
	lastBlock.BackgroundTransparency = 1
	lastBlock.AnchorPoint = Vector2.new(0.5, 0.5)
	lastBlock.Position = UDim2.fromScale(0.5, 0.46)
	lastBlock.Size = UDim2.fromScale(0.4, 0.75)
	lastBlock.FontFace = Theme.font.heavy
	lastBlock.Text = "!"
	lastBlock.TextScaled = true
	lastBlock.TextColor3 = PRESSED_INK
	lastBlock.ZIndex = 2
	lastBlock.Parent = center

	-- A held input gets a rim until the server confirms protection.
	local pending = Instance.new("Frame")
	pending.Name = "Pending"
	pending.BackgroundTransparency = 1
	pending.AnchorPoint = Vector2.new(0.5, 0.5)
	pending.Position = UDim2.fromScale(0.5, 0.5)
	pending.Size = UDim2.new(1, -6 - 2 * inset, 1, -6 - 2 * inset)
	pending.ZIndex = 2
	pending.Visible = false
	Theme.Pill(pending)
	Theme.Ring(pending, Theme.accent.gold, 2)
	pending.Parent = button

	-- Round the shared edges once to avoid gaps at phone and tablet sizes.
	local function resize()
		local size = math.max(0, math.round(button.AbsoluteSize.X) - 2 * inset)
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

	local current: Types.GuardButtonState? = nil
	local currentPressure = 0
	local function show(state: Types.GuardButtonState, strength: number, capacity: number)
		local pressure = ShieldPressure.Level(strength, capacity)
		drawRing(strength, capacity, ShieldPressure.Color(pressure))
		if state == "Unavailable" then
			pressure = 0
		end
		if current == state and currentPressure == pressure then
			return
		end
		current = state
		currentPressure = pressure
		lastBlock.Visible = pressure >= 1
		pending.Visible = state == "Pending"
		outer.GroupTransparency = if state == "Unavailable" then 0.5 else 0
		local guarding = state == "Guarding"
		local origin = if guarding then PRESS else REST
		top.ImageRectOffset = origin
		bottom.ImageRectOffset = origin + Vector2.new(0, 96)
		left.ImageRectOffset = origin + Vector2.new(0, 48)
		right.ImageRectOffset = origin + Vector2.new(96, 48)
		paint(guarding, ShieldPressure.Color(pressure))
	end
	show("Unavailable", 0, 0)
	return show
end

return table.freeze(CombatIcon)
