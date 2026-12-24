--!strict
-- ReplicatedStorage/Shared/ShieldPressure
-- Only complete charges can block. Partial recovery stays on the button ring.

local guard = require(script.Parent.Configurations.CombatRuntime).guard
local ShieldPressure = {}

function ShieldPressure.Level(strength: number, capacity: number): number
	local available = math.floor(strength)
	if available < 1 or capacity < 1 then
		return 0
	end
	if capacity == 1 then
		return 1
	end
	return math.clamp((capacity - available) / (capacity - 1), 0, 1)
end

function ShieldPressure.SlideScale(level: number): number
	return guard.freshSlideFraction + (1 - guard.freshSlideFraction) * level
end

function ShieldPressure.Color(level: number): Color3?
	return if level >= 1 then guard.criticalColor elseif level > 0 then guard.wornColor else nil
end

return table.freeze(ShieldPressure)
