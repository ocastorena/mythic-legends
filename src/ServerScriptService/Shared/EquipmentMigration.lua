--!strict
-- ServerScriptService/Shared/EquipmentMigration
-- Resolve legacy single-item ownership and paid crafting results to the same sets.

local Shared = game:GetService("ReplicatedStorage").Shared
local EquipmentCatalog = require(Shared.EquipmentCatalog)
local Types = require(Shared.Types)

type Group = { swords: { string }, shields: { string } }

local EquipmentMigration = {}
local REPLACEMENTS: { [string]: string } = {
	wooden_sword = "wooden_sword_shield",
	wooden_shield = "wooden_sword_shield",
	elemental_sword = "elemental_sword_shield",
	elemental_shield = "elemental_sword_shield",
}

function EquipmentMigration.DefinitionId(definitionId: string, finishId: string?): string
	local replacement = REPLACEMENTS[definitionId]
	if replacement and EquipmentCatalog.Resolve(replacement, finishId) then
		return replacement
	end
	return definitionId
end

-- Never retire an entry carrying unknown mutable state.
local function canMerge(entry: unknown): boolean
	if type(entry) ~= "table" then
		return false
	end
	for key in entry do
		if key ~= "definitionId" and key ~= "finishId" and key ~= "isStarterGrant" then
			return false
		end
	end
	return true
end

-- Called only after profile validation. Keep the sword's ID for a pair, and each
-- unmatched component's own ID. Canonical items never participate in a later merge.
function EquipmentMigration.Apply(data: Types.PlayerDoc)
	local equipment = data.equipment
	if type(equipment) ~= "table" then
		return
	end
	local groups: { [string]: Group } = {}
	for id, entry in equipment do
		if
			type(id) ~= "string"
			or type(entry) ~= "table"
			or (entry.isStarterGrant ~= nil and type(entry.isStarterGrant) ~= "boolean")
		then
			continue
		end
		local original = entry.definitionId
		local replacement = EquipmentMigration.DefinitionId(original, entry.finishId)
		if replacement == original then
			continue
		end
		entry.definitionId = replacement
		local key = `{replacement}:{entry.finishId or ""}:{entry.isStarterGrant == true}`
		local group = groups[key]
		if not group then
			group = { swords = {}, shields = {} }
			groups[key] = group
		end
		if original == "wooden_sword" or original == "elemental_sword" then
			table.insert(group.swords, id)
		elseif canMerge(entry) then
			table.insert(group.shields, id)
		end
	end
	if next(groups) == nil then
		return
	end

	local loadout = data.combatLoadout
	local selected = if type(loadout) == "table"
		then loadout.primaryWeaponInstanceId
			or loadout.shieldInstanceId
			or loadout.secondaryWeaponInstanceId
		else nil
	for _, group in groups do
		table.sort(group.swords)
		table.sort(group.shields)
		for index = 1, math.min(#group.swords, #group.shields) do
			local shield = group.shields[index]
			if selected == shield then
				selected = group.swords[index]
			end
			equipment[shield] = nil
		end
	end
	if type(loadout) == "table" then
		loadout.primaryWeaponInstanceId = selected
		loadout.shieldInstanceId = nil
		loadout.secondaryWeaponInstanceId = nil
	end
end

return table.freeze(EquipmentMigration)
