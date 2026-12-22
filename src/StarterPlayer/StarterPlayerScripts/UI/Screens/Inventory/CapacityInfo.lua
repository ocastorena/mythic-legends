--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/CapacityInfo
local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local Inventory = require(Shared.Configurations.Inventory)
local Potions = require(Shared.Configurations.StudioPotions)

type Usage = Types.InventoryCapacity
type Snapshot = { [string]: Usage }

local CapacityInfo = {}
local names: { [string]: string } =
	{ mythlings = "Mythling", equipment = "Equipment", materials = "Material" }

function CapacityInfo.Potions(entries: { [string]: Types.ConsumableEntry }?): number
	local total = 0
	for id in Potions do
		local entry = entries and entries[id]
		if entry and type(entry.quantity) == "number" and entry.quantity > 0 then
			total += entry.quantity
		end
	end
	return total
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

function CapacityInfo.Status(key: string, usage: Usage): (string, string)
	local limits = Inventory.capacityByCategory[key]
	local maxed = usage.limit >= limits[#limits]
	local remaining = usage.limit - usage.used
	local summary = if remaining < 0
		then `{-remaining} over limit`
		elseif remaining == 0 then "All slots used"
		elseif remaining == 1 then "1 slot free"
		else `{remaining} slots free`
	local status = if maxed then "Maximum capacity" else summary
	local guidance: string
	if key == "mythlings" then
		guidance = if remaining <= 0
			then "Captures are paused. Sell an unassigned Mythling to free a slot."
			else "Each Mythling uses one slot, even while working at a Shrine."
	elseif key == "equipment" then
		guidance =
			"Crafting can reserve slots. Sell unequipped gear to free space. Starter gear is protected."
	elseif remaining < 0 then
		guidance = "Sell or use Materials to free space. Crafting reservations still count."
	elseif remaining == 0 then
		local open = false
		for _, amount in usage.roomById or {} do
			if amount > 0 then
				open = true
				break
			end
		end
		guidance = if not usage.roomById
			then "Matching stacks may still have room. Sell or use Materials to free space."
			elseif
				open
			then "Room in matching stacks after reservations. Use or sell Materials to free slots."
			else "All stacks are full. Sell or use Materials to free space."
	else
		guidance =
			`Each type stacks separately, up to {Inventory.materialStackLimit} per slot. Crafting can reserve space for refunds.`
	end
	if maxed and remaining < 0 then
		guidance = summary .. ". " .. guidance
	end
	return status, guidance
end

return table.freeze(CapacityInfo)
