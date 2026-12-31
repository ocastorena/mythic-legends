--!strict
-- ServerScriptService/Services/DataService/Projection

local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local ServerTypes = require(game:GetService("ServerScriptService").Shared.Types)
local GuideView = require(script.Parent.GuideView)
local EquipmentReadiness = require(game:GetService("ReplicatedStorage").Shared.EquipmentReadiness)
local Materials = require(game:GetService("ReplicatedStorage").Shared.Configurations.Materials)
local BaseState = require(game:GetService("ServerScriptService").Shared.BaseState)
local InventoryCapacity = require(game:GetService("ServerScriptService").Shared.InventoryCapacity)
local MythlingAvailability =
	require(game:GetService("ServerScriptService").Shared.MythlingAvailability)
local MythlingForms =
	require(game:GetService("ReplicatedStorage").Shared.Configurations.MythlingForms)
local Projection = {}

local function clone(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, child in pairs(value) do
		result[key] = clone(child)
	end
	return result
end

function Projection.Build(
	data: Types.PlayerDoc,
	isEquipmentAvailable: ((string, string?) -> boolean)?,
	isMythlingAvailable: ((string, string?) -> boolean)?,
	services: ServerTypes.Services?
): { [string]: any }
	-- At the slot limit, matching stacks may still have space. Expose only usable
	-- quantities, never private job records or the ingredients reserved for refunds.
	local materialUsage = InventoryCapacity.GetUsage(data, "materials")
	if materialUsage.used == materialUsage.limit then
		local room: { [string]: number } = {}
		for id, material in Materials do
			if material.launchEnabled then
				room[id] = InventoryCapacity.GetMaterialRoom(data, id, material.stackLimit)
			end
		end
		materialUsage.roomById = room
	end
	-- Include unowned targets so Inventory can offer a released next form. Never replicate
	-- the private templates or derive release from XP, wild spawn odds or a saved copy.
	local isAvailable = isMythlingAvailable or MythlingAvailability.IsAvailable
	local availableMythlingForms: { [string]: boolean } = {}
	for formId in MythlingForms do
		if isAvailable(formId, "regular") then
			availableMythlingForms[formId] = true
		end
	end
	local mythlings = {}
	for id, entry in data.mythlings do
		if
			entry.legacyPrototype
			or entry.variantId ~= "regular"
			or not availableMythlingForms[entry.typeId]
		then
			continue
		end
		local visible = table.clone(entry)
		visible.pendingXp = nil
		mythlings[id] = visible
	end
	local available = isEquipmentAvailable or EquipmentReadiness.IsAvailable
	local equipment = {}
	for id, entry in pairs(data.equipment) do
		if available(entry.definitionId, entry.finishId) then
			equipment[id] = { definitionId = entry.definitionId, finishId = entry.finishId }
		end
	end
	-- Keep saved ownership and capacity intact while a finish is unpublished.
	local function visible(id: string?): string?
		return if id and equipment[id] then id else nil
	end
	local loadout = data.combatLoadout
	local shrines = {}
	local mythlingShrineSlots: { [string]: number } = {}
	for id, shrine in data.base.shrines or {} do
		-- Inventory only needs the location of each owned worker, never the work ledger.
		for _, workerId in shrine.workerIdsBySlot or {} do
			if mythlings[workerId] then
				mythlingShrineSlots[workerId] = shrine.buildSlotId
			end
		end
		shrines[id] = {
			id = shrine.id,
			shrineId = shrine.shrineId,
			buildSlotId = shrine.buildSlotId,
			level = shrine.level,
		}
	end
	-- Explicit allowlist. Profile identity, starter-grant authority, jobs/reservations,
	-- request signatures and resolution receipts never cross the replication boundary.
	return clone({
		guideStatus = if data.guideStatus == "active" or data.guideStatus == "complete"
			then data.guideStatus
			else "dismissed",
		guide = if services and data.guideStatus == "active"
			then GuideView.Build(data, services, workspace:GetServerTimeNow())
			else nil,
		currency = data.currency,
		materials = data.materials,
		consumables = data.consumables,
		craftedConsumables = data.craftedConsumables,
		equipment = equipment,
		combatLoadout = {
			primaryWeaponInstanceId = visible(loadout.primaryWeaponInstanceId),
			secondaryWeaponInstanceId = visible(loadout.secondaryWeaponInstanceId),
			shieldInstanceId = visible(loadout.shieldInstanceId),
		},
		mythlings = mythlings,
		availableMythlingForms = availableMythlingForms,
		mythlingShrineSlots = mythlingShrineSlots,
		base = {
			status = BaseState.GetStatus(data.base),
			shrines = shrines,
		},
		inventoryUpgrades = data.inventoryUpgrades,
		-- Share only aggregate occupancy. Active jobs can reserve space without an owned card.
		inventoryCapacity = {
			mythlings = InventoryCapacity.GetUsage(data, "mythlings"),
			equipment = InventoryCapacity.GetUsage(data, "equipment"),
			materials = materialUsage,
		},
		transactionRevision = if data.transactions then data.transactions.revision else 0,
	})
end

return table.freeze(Projection)
