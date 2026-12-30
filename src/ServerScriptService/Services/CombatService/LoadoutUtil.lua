--!strict
-- ServerScriptService/Services/CombatService/LoadoutUtil
-- Read-only owned selections and exact model identity; never chooses or repairs saved slots.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage.Shared.Types)
local EquipmentCatalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local EquipmentReadiness = require(ReplicatedStorage.Shared.EquipmentReadiness)
local LoadoutRequests = require(script.Parent.LoadoutRequests)

export type Slot = Types.EquipmentSlot
export type Selection = { instanceId: string, item: Types.ResolvedEquipment }
export type Resolver = (unknown, unknown?) -> Types.ResolvedEquipment?

local LoadoutUtil = {}

local function plain(value: unknown): boolean
	return type(value) == "table" and getmetatable(value) == nil
end

local function validId(value: unknown): boolean
	return type(value) == "string" and #value > 0 and #value <= 128
end

function LoadoutUtil.Resolve(data: Types.PlayerDoc, slot: Slot, resolver: Resolver?): Selection?
	if slot == "SecondaryWeapon" or not plain(data.equipment) or not plain(data.combatLoadout) then
		return nil
	end
	local id = data.combatLoadout.primaryWeaponInstanceId
	if not validId(id) then
		return nil
	end
	local entry = data.equipment[id :: string]
	if not plain(entry) then
		return nil
	end
	local resolve = resolver or EquipmentCatalog.Resolve
	local item = resolve(entry.definitionId, entry.finishId)
	if not item or item.profile.kind ~= "PrimaryWeapon" then
		return nil
	end
	if item.profile.handsRequired == 2 then
		return if slot == "PrimaryWeapon" then { instanceId = id :: string, item = item } else nil
	end
	local component = EquipmentCatalog.Component(item, slot)
	if not component then
		return nil
	end
	return { instanceId = id :: string, item = component }
end

function LoadoutUtil.Same(left: Selection, right: Selection): boolean
	return left.instanceId == right.instanceId
		and left.item.definitionId == right.item.definitionId
		and left.item.finishId == right.item.finishId
end

function LoadoutUtil.WriteAttributes(
	character: Model,
	data: Types.PlayerDoc,
	isAvailable: ((string, string?) -> boolean)?
): Selection?
	local available = isAvailable or EquipmentReadiness.IsAvailable
	local id = if plain(data.combatLoadout) then data.combatLoadout.primaryWeaponInstanceId else nil
	local entry = if id and plain(data.equipment) then data.equipment[id] else nil
	local ready = entry and plain(entry) and available(entry.definitionId, entry.finishId)
	local shield: Selection? = nil
	for _, slot in { "PrimaryWeapon", "Shield" } do
		local selection = if ready then LoadoutUtil.Resolve(data, slot :: Slot) else nil
		if slot == "Shield" then
			shield = selection
		end
		local hand = if slot == "PrimaryWeapon" then "Right" else "Left"
		character:SetAttribute(
			`{hand}Equipped`,
			if selection then selection.item.definitionId else ""
		)
		character:SetAttribute(
			`{hand}EquipmentInstanceId`,
			if selection then selection.instanceId else ""
		)
		character:SetAttribute(
			`{hand}EquipmentFinishId`,
			if selection then selection.item.finishId or "" else ""
		)
	end
	return shield
end

function LoadoutUtil.GetMounted(data: Types.PlayerDoc, character: Model, slot: Slot): Selection?
	local selection = LoadoutUtil.Resolve(data, slot)
	if not selection then
		return nil
	end
	local hand = if slot == "PrimaryWeapon" then "Right" else "Left"
	local finish = selection.item.finishId or ""
	if
		character:GetAttribute(`{hand}Equipped`) ~= selection.item.definitionId
		or character:GetAttribute(`{hand}EquipmentInstanceId`) ~= selection.instanceId
		or character:GetAttribute(`{hand}EquipmentFinishId`) ~= finish
	then
		return nil
	end
	local folder = character:FindFirstChild("EquippedEquipment")
	local model = folder and folder:FindFirstChild(`{hand}Equipment`)
	local limb = character:FindFirstChild(`{hand}Hand`)
	local motor = limb and limb:FindFirstChild(`{hand}HandMotor`)
	if
		not model
		or not model:IsA("Model")
		or not model.PrimaryPart
		or model:GetAttribute("EquipmentId") ~= selection.item.definitionId
		or model:GetAttribute("EquipmentInstanceId") ~= selection.instanceId
		or model:GetAttribute("EquipmentFinishId") ~= finish
		or not limb
		or not limb:IsA("BasePart")
		or not motor
		or not motor:IsA("Motor6D")
		or motor.Part0 ~= limb
		or motor.Part1 ~= model.PrimaryPart
	then
		return nil
	end
	return selection
end

function LoadoutUtil.Snapshot(
	data: Types.PlayerDoc,
	isAvailable: ((string, string?) -> boolean)?
): LoadoutRequests.Snapshot
	local available = isAvailable or EquipmentReadiness.IsAvailable
	local hidden: { [string]: boolean } = {}
	local entries: { { instanceId: string, definitionId: string, finishId: string? } } = {}
	if plain(data.equipment) then
		for instanceId, entry in data.equipment do
			if validId(instanceId) and plain(entry) then
				local item = EquipmentCatalog.Resolve(entry.definitionId, entry.finishId)
				if not item then
					continue
				end
				if not available(item.definitionId, item.finishId) then
					hidden[instanceId] = true
				elseif item.profile.components or item.profile.handsRequired == 2 then
					table.insert(entries, {
						instanceId = instanceId,
						definitionId = item.definitionId,
						finishId = item.finishId,
					})
				end
			end
		end
	end
	table.sort(
		entries,
		function(left: { instanceId: string }, right: { instanceId: string }): boolean
			return left.instanceId < right.instanceId
		end
	)
	local loadout = data.combatLoadout
	local function visible(id: string?): string?
		return if id and validId(id) and not hidden[id] then id else nil
	end
	return {
		equipment = entries,
		-- Preserve bounded dangling references for explicit removal, never substitute another item.
		primaryWeaponInstanceId = if plain(loadout)
			then visible(loadout.primaryWeaponInstanceId)
			else nil,
		secondaryWeaponInstanceId = if plain(loadout)
			then visible(loadout.secondaryWeaponInstanceId)
			else nil,
		shieldInstanceId = if plain(loadout) then visible(loadout.shieldInstanceId) else nil,
	}
end

return table.freeze(LoadoutUtil)
