--!strict
-- ReplicatedStorage/Shared/EquipmentHands
-- Shared preview rules. The server calculates the choices again against its transaction draft.
local Types = require(script.Parent.Types)
local EquipmentHands = {}

function EquipmentHands.Slot(loadout: Types.CombatLoadout, id: string): Types.EquipmentSlot?
	if loadout.primaryWeaponInstanceId == id then
		return "PrimaryWeapon"
	end
	if loadout.secondaryWeaponInstanceId == id then
		return "SecondaryWeapon"
	end
	if loadout.shieldInstanceId == id then
		return "Shield"
	end
	return nil
end

function EquipmentHands.Occupant(loadout: Types.CombatLoadout, slot: Types.EquipmentSlot): string?
	if slot == "PrimaryWeapon" then
		return loadout.primaryWeaponInstanceId
	end
	if slot == "SecondaryWeapon" then
		return loadout.secondaryWeaponInstanceId
	end
	return loadout.shieldInstanceId
end

-- A choice identifies the item to put away. The surviving sword moves to the right
-- if the player replaces the right sword with a Shield.
function EquipmentHands.Replacement(
	loadout: Types.CombatLoadout,
	incoming: Types.EquipmentDefinition,
	primary: Types.EquipmentDefinition?
): "Free" | "Either" | "Left" | "Blocked"
	if incoming.handsRequired == 2 then
		return "Free"
	end
	if incoming.kind == "Shield" then
		if primary and primary.handsRequired == 2 then
			return "Blocked"
		end
		if loadout.shieldInstanceId then
			return "Left"
		end
	end
	if
		loadout.primaryWeaponInstanceId
		and (loadout.shieldInstanceId or loadout.secondaryWeaponInstanceId)
	then
		return "Either"
	end
	return "Free"
end

return table.freeze(EquipmentHands)
