--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/PhoneLayout
-- Sizes use the ScreenGui's safe canvas. Spend vertical space on controls before art.
local PhoneLayout = {}

PhoneLayout.sideMargin = UDim.new(0.025, 0)
PhoneLayout.control = 44
PhoneLayout.gap = 10
PhoneLayout.minHeight = 200

-- Reserve enough width for the name, portrait and Info target before fitting columns.
function PhoneLayout.Split(width: number)
	local detail =
		math.min(math.clamp(math.round(width * 0.38), 288, 336), math.max(0, width - 108))
	return math.max(0, width - detail - PhoneLayout.gap), detail
end

function PhoneLayout.Body(height: number, effect: boolean): number
	local minimum = if effect then 140 else 128
	return math.clamp(math.round(height * 0.6), minimum, 174)
end

-- Leave the existing popup artwork and row spacing intact at smaller scales.
function PhoneLayout.PopupHeight(scale: number): number
	return math.clamp(math.ceil(PhoneLayout.control / scale), 46, 52)
end

return table.freeze(PhoneLayout)
