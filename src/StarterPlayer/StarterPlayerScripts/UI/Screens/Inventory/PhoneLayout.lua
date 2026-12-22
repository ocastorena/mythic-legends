--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/PhoneLayout
-- Sizes use the ScreenGui's safe canvas. Spend vertical space on controls before art.
local PhoneLayout = {}

PhoneLayout.inset = 8
PhoneLayout.gap = 6
PhoneLayout.control = 44
PhoneLayout.edge = 4

function PhoneLayout.Details(safeSize: Vector2)
	local available = safeSize - Vector2.new(20, 12)
	-- Two 44px controls, with clearance above, between and below.
	local minHero = 2 * PhoneLayout.control + 3 * PhoneLayout.edge
	local fixed = 2 * PhoneLayout.inset + PhoneLayout.gap + minHero
	local height = math.clamp(available.Y, fixed + 146, 440)
	local width = math.clamp(height + 44, 312, 336)
	return {
		size = UDim2.fromOffset(width, height),
		body = math.min(174, height - fixed),
		scale = math.clamp(math.min(available.X / width, available.Y / height), 0.1, 1),
	}
end

-- Leave the existing popup artwork and row spacing intact at smaller scales.
function PhoneLayout.PopupHeight(scale: number): number
	return math.clamp(math.ceil(PhoneLayout.control / scale), 46, 52)
end

return table.freeze(PhoneLayout)
