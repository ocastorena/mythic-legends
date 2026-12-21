--!strict
-- ServerScriptService/Services/DataService/Projection

local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local BaseState = require(game:GetService("ServerScriptService").Shared.BaseState)
local InventoryCapacity = require(game:GetService("ServerScriptService").Shared.InventoryCapacity)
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

function Projection.Build(data: Types.PlayerDoc): { [string]: any }
	local mythlings = {}
	for id, entry in data.mythlings do
		local visible = table.clone(entry)
		visible.pendingXp = nil
		mythlings[id] = visible
	end
	local equipment = {}
	for id, entry in pairs(data.equipment) do
		equipment[id] = { definitionId = entry.definitionId, finishId = entry.finishId }
	end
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
		currency = data.currency,
		materials = data.materials,
		consumables = data.consumables,
		equipment = equipment,
		combatLoadout = data.combatLoadout,
		mythlings = mythlings,
		mythlingShrineSlots = mythlingShrineSlots,
		base = {
			-- Preserve the existing stand view without exposing future private Base ledgers.
			stands = data.base.stands,
			status = BaseState.GetStatus(data.base),
			shrines = shrines,
		},
		inventoryUpgrades = data.inventoryUpgrades,
		-- Share only aggregate occupancy. Active jobs can reserve space without an owned card.
		inventoryCapacity = {
			mythlings = InventoryCapacity.GetUsage(data, "mythlings"),
			equipment = InventoryCapacity.GetUsage(data, "equipment"),
			materials = InventoryCapacity.GetUsage(data, "materials"),
		},
		transactionRevision = if data.transactions then data.transactions.revision else 0,
	})
end

return table.freeze(Projection)
