--!strict
-- ReplicatedStorage/Shared/ShieldPressure
-- Derive pressure from the same Stamina and minimum used to authorize each block.

local guard = require(script.Parent.Configurations.CombatRuntime).guard
local ShieldPressure = {}

function ShieldPressure.Level(
	stamina: number,
	maximum: number,
	cost: number,
	minimum: number
): number
	if cost <= 0 or minimum < cost or stamina < minimum or maximum < minimum then
		return 0
	end
	-- Reserve the minimum for the last affordable block. Any excess buys
	-- additional full blocks. Releasing or switching gear stores no pressure.
	local spare = math.floor((stamina - minimum) / cost)
	local full = math.floor((maximum - minimum) / cost)
	if full == 0 then
		return 1
	end
	return 1 - math.clamp(spare / full, 0, 1)
end

function ShieldPressure.SlideScale(level: number): number
	return guard.freshSlideFraction + (1 - guard.freshSlideFraction) * level
end

function ShieldPressure.Color(level: number): Color3?
	return if level >= 1 then guard.criticalColor elseif level > 0 then guard.wornColor else nil
end

return table.freeze(ShieldPressure)
