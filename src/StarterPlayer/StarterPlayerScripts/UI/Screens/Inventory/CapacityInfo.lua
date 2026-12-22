--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/CapacityInfo
local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)

type Usage = Types.InventoryCapacity
type Snapshot = { [string]: Usage }

local CapacityInfo = {}
local names: { [string]: string } =
	{ mythlings = "Mythling", equipment = "Equipment", materials = "Material" }

function CapacityInfo.FreeSlots(usage: Usage?): number
	return if usage then math.max(0, usage.limit - usage.used) else 0
end

-- Compare consecutive authoritative snapshots only. Opening the menu, selecting a
-- tab and changes within an already occupied stack never trigger a fresh notice.
function CapacityInfo.Notice(previous: Snapshot?, current: Snapshot?): string?
	if not previous or not current then
		return nil
	end
	local reached: { string } = {}
	for _, key in { "mythlings", "equipment", "materials" } do
		local before, after = previous[key], current[key]
		if before and after and before.used < before.limit and after.used >= after.limit then
			table.insert(reached, names[key])
		end
	end
	if #reached == 3 then
		return "All inventory slots used"
	elseif #reached > 0 then
		return table.concat(reached, " and ") .. " slots full"
	end
	return nil
end

return table.freeze(CapacityInfo)
