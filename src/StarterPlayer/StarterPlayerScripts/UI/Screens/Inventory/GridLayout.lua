--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/GridLayout
-- Logical pixels inside the gallery, after the panel scale and details split.
local GridLayout = {}

GridLayout.gap = 8
GridLayout.edge = 5
GridLayout.scrollbar = 5
-- Allow for rounding at fractional panel scales and the outside selection stroke.
local clearance = 2
GridLayout.verticalPadding = GridLayout.edge * 2 + clearance
local horizontalPadding = GridLayout.verticalPadding + GridLayout.scrollbar + 1
local minimum = 80

function GridLayout.Measure(size: Vector2, phone: boolean, gamepad: boolean, touch: boolean)
	local gap = GridLayout.gap
	local target = if gamepad then 114 elseif phone then 91 elseif touch then 98 else 92
	local maxColumns = if gamepad then 6 elseif phone or not touch then 8 else 7
	local usable = math.max(0, size.X - horizontalPadding)
	-- Prefer the nearest pitch, but drop a column before crowding a quantity badge.
	local fit = math.max(1, math.floor((usable + gap) / (minimum + gap)))
	local columns =
		math.clamp(math.round((usable + gap) / (target + gap)), 1, math.min(maxColumns, fit))
	local width = math.max(1, math.floor((usable + gap) / columns) - gap)
	-- Fit another complete row only when the cells can stay close to square.
	local available = math.max(0, size.Y - GridLayout.verticalPadding)
	local rows = math.max(1, math.ceil((available + gap) / (width + gap)))
	local fitted = math.floor((available + gap) / rows) - gap
	local height = if fitted >= math.max(minimum, width * 0.875) then fitted else width
	return columns, UDim2.fromOffset(width, height)
end

return table.freeze(GridLayout)
