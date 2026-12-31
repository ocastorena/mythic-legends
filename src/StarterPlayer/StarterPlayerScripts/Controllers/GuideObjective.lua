--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/GuideObjective
-- Choose one reachable next action from the latest confirmed snapshot. No step counter.

local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local Materials = require(Shared.Configurations.Materials)
local Forms = require(Shared.Configurations.MythlingForms)
local Mythlings = require(Shared.Configurations.Mythlings)
local Shrines = require(Shared.Configurations.Shrines)
local GuideWild = require(script.Parent.GuideWild)

local GuideObjective = {}

export type Destination =
	{ kind: "Arena" }
	| { kind: "Mythling", model: Model }
	| { kind: "Base" }
	| { kind: "Shrine", shrineInstanceId: string }

-- A menu resolves its own controls. Never infer an action from localized text or a card index.
export type Hint =
	{ kind: "Buy", materialId: string, quantity: number, cost: number }
	| { kind: "Build", shrineId: string }
	| { kind: "Assign", shrineInstanceId: string, workerId: string }
	| { kind: "Collect", shrineInstanceId: string }
	| { kind: "Sell", workerId: string }

export type Objective = {
	title: string,
	body: string,
	detail: string?,
	element: Types.Element?,
	readyAt: number?,
	refreshAt: number?,
	destination: Destination?,
	hint: Hint?,
}

type Route = {
	shrineId: string,
	def: Types.ShrineDef,
	workerId: string?,
	missing: number,
	cost: number,
	inStock: boolean,
}

local function room(capacity: Types.InventoryCapacity, id: string, quantity: number): boolean
	return capacity.used < capacity.limit
		or (capacity.roomById ~= nil and (capacity.roomById[id] or 0) >= quantity)
end

-- Keep the stronger copy for work. Equal copies keep their original recommendation
-- across unrelated State packets, even when the inventory table changes order.
local function preferWorker(
	owned: { [string]: Types.MythlingEntry },
	aId: string,
	bId: string
): boolean
	local a, b = owned[aId], owned[bId]
	local formA, formB = Forms[a.typeId], Forms[b.typeId]
	if formA.baseYieldPerHour ~= formB.baseYieldPerHour then
		return formA.baseYieldPerHour > formB.baseYieldPerHour
	elseif (a.level or 1) ~= (b.level or 1) then
		return (a.level or 1) > (b.level or 1)
	elseif (a.xp or 0) ~= (b.xp or 0) then
		return (a.xp or 0) > (b.xp or 0)
	elseif a.claimedAt ~= b.claimedAt then
		return a.claimedAt < b.claimedAt
	end
	return aId < bId
end

local function freeSpace(category: string): Objective
	return {
		title = "Make room in Inventory",
		body = `Your {category} slots are full. Sell extras in Inventory to free space.`,
	}
end

local function choose(
	wild: { GuideWild.Candidate },
	eligible: { [string]: boolean },
	element: Types.Element?
): GuideWild.Candidate?
	for _, candidate in wild do
		if eligible[candidate.id] and (not element or Forms[candidate.id].element == element) then
			return candidate
		end
	end
	return nil
end

local function capture(
	inArena: boolean,
	wild: { GuideWild.Candidate },
	eligible: { [string]: boolean },
	capacity: Types.InventoryCapacity,
	reason: string?,
	element: Types.Element?
): Objective
	if capacity.used >= capacity.limit then
		return freeSpace("Mythling")
	end
	if not inArena then
		return {
			title = if element
				then `Find a match · {element}`
				elseif reason then "Find a Shrine worker"
				else "Your first Mythling",
			body = "Cross the bridge by the Crafting Station. Catch a Mythling in the Arena to work at your Shrine.",
			detail = reason or "Save your Gold for building Materials.",
			element = element,
			destination = { kind = "Arena" },
		}
	end

	local candidate = choose(wild, eligible, element)
	if candidate then
		local id = candidate.id
		local form = Forms[id]
		return {
			title = `Try catching {Mythlings[id].displayName}`,
			body = "Stay inside its ring to fill the green meter. The clock shows time left in the wild.",
			detail = reason or `{form.element} · Look for a quiet ring.`,
			element = form.element,
			destination = { kind = "Mythling", model = candidate.model },
		}
	end
	return {
		title = if element then `Look for {element}` else "Find a Shrine worker",
		body = "Check new arrivals for a match. Stay in a ring to fill the green meter.",
		detail = reason,
		element = element,
	}
end

local function prefer(a: Route, b: Route): boolean
	if a.inStock ~= b.inStock then
		return a.inStock
	elseif a.cost ~= b.cost then
		return a.cost < b.cost
	end
	return a.def.element < b.def.element
end

function GuideObjective.Resolve(
	peek: (string) -> any?,
	inArena: boolean,
	wild: { GuideWild.Candidate }
): Objective?
	local guide: Types.GuideView? = peek("guide")
	if not guide or peek("guideStatus") ~= "active" then
		return nil
	end
	local base = peek("base")
	local capacity = peek("inventoryCapacity")
	local currency = peek("currency")
	local owned: { [string]: Types.MythlingEntry }? = peek("mythlings")
	local slots: { [string]: number }? = peek("mythlingShrineSlots")
	local available: { [string]: boolean }? = peek("availableMythlingForms")
	local materials: { [string]: Types.MaterialEntry }? = peek("materials")
	if not (base and capacity and currency and owned and slots and available and materials) then
		return nil
	end

	local released: { [string]: boolean } = {}
	for id, ready in available do
		if ready and Forms[id] then
			released[Forms[id].element] = true
		end
	end
	local workers: { [string]: string } = {}
	local unassigned: { [string]: Types.MythlingEntry } = {}
	local unassignedGold = 0
	local lastCatch: Types.MythlingEntry? = nil
	for id, entry in owned do
		local form = Forms[entry.typeId]
		if
			not slots[id]
			and not entry.standId
			and not entry.legacyPrototype
			and form
			and available[entry.typeId]
		then
			unassigned[id] = entry
			unassignedGold += form.sale.gold
			local previous = workers[form.element]
			if not previous or preferWorker(unassigned, id, previous) then
				workers[form.element] = id
			end
			if not lastCatch or entry.claimedAt > lastCatch.claimedAt then
				lastCatch = entry
			end
		end
	end

	-- Stored output always takes priority, even after offline work or unassignment.
	local existing: { Types.ShrineRecord } = {}
	for _, shrine in base.shrines do
		table.insert(existing, shrine)
	end
	table.sort(existing, function(a: Types.ShrineRecord, b: Types.ShrineRecord)
		return a.buildSlotId < b.buildSlotId
	end)
	local working: Objective? = nil
	local assign: Objective? = nil
	local target: Types.Element? = nil
	local blocked = false
	for _, shrine in existing do
		local def = Shrines[shrine.shrineId]
		local production = guide.production[shrine.id]
		if not def or not production then
			continue
		end
		local worker = workers[def.element]
		if production.stored > 0 then
			if not room(capacity.materials, def.materialId, 1) then
				blocked = true
				continue
			end
			return {
				title = "Collect your harvest",
				body = `Visit your {def.displayName}. Select the basin, then Collect Materials.`,
				detail = `Slot {shrine.buildSlotId} · {production.stored} ready`,
				element = def.element,
				destination = { kind = "Shrine", shrineInstanceId = shrine.id },
				hint = { kind = "Collect", shrineInstanceId = shrine.id },
			}
		elseif production.working and not working then
			working = {
				title = `{def.displayName} at work`,
				body = "Work continues offline. While you wait, you can sell extra catches for Gold.",
				readyAt = production.readyAt,
				element = def.element,
			} :: Objective
		elseif worker and not assign then
			assign = {
				title = `Assign {Mythlings[owned[worker].typeId].displayName}`,
				body = `Visit your {def.displayName}. Choose the empty slot, then Assign Mythling.`,
				detail = `Base slot {shrine.buildSlotId} · Manage Shrine`,
				element = def.element,
				destination = { kind = "Shrine", shrineInstanceId = shrine.id },
				hint = { kind = "Assign", shrineInstanceId = shrine.id, workerId = worker },
			} :: Objective
		end
		if released[def.element] and not target then
			target = def.element
		end
	end
	if blocked then
		return freeSpace("Material")
	elseif working or assign then
		return working or assign
	end

	if target then
		return capture(
			inArena,
			wild,
			available,
			capacity.mythlings,
			"Your Shrine needs a matching worker.",
			target
		)
	end
	if base.status and base.status.usedShrineSlots >= base.status.unlockedShrineSlots then
		return nil
	end

	local eligible: { [string]: boolean } = {}
	local choices: { Route } = {}
	local cheapest: Route? = nil
	for id, def in Shrines do
		if not released[def.element] or not guide.buildable[id] then
			continue
		end
		local material = materials[def.materialId]
		local missing =
			math.max(0, def.buildMaterialQuantity - (if material then material.total else 0))
		local unit = Materials[def.materialId].buyGold
		local worker = workers[def.element]
		if unit then
			local option: Route = {
				shrineId = id,
				def = def,
				workerId = worker,
				missing = missing,
				cost = unit * missing,
				inStock = missing <= (guide.stock[def.materialId] or 0),
			}
			if worker or missing == 0 then
				table.insert(choices, option)
			end
			if option.inStock then
				for formId, ready in available do
					if ready and Forms[formId] and Forms[formId].element == def.element then
						eligible[formId] = true
					end
				end
			end
			if not cheapest or prefer(option, cheapest) then
				cheapest = option
			end
		end
	end
	if not cheapest then
		return nil
	end
	if not cheapest.inStock then
		return {
			title = "Wait for the Shop",
			body = "Materials are low on stock. You can catch more Mythlings while you wait.",
			refreshAt = guide.refreshAt,
		}
	end
	table.sort(choices, prefer)
	local route = choices[1]
	if not route then
		local reason: string? = nil
		local preferred: Types.Element? = nil
		if cheapest.missing < cheapest.def.buildMaterialQuantity then
			preferred = cheapest.def.element
			reason = `You already have {preferred} Materials.`
		end
		if cheapest.cost > currency.gold then
			reason = "Sell extra catches in Inventory for Gold."
		elseif lastCatch and not eligible[lastCatch.typeId] then
			reason = `{Mythlings[lastCatch.typeId].displayName} can’t work at a Shrine yet.`
		end
		return capture(inArena, wild, eligible, capacity.mythlings, reason, preferred)
	end

	local def = route.def
	if route.missing == 0 then
		return {
			title = `Build your {def.displayName}`,
			body = `At your Base Altar, open Manage Base. Choose Build Shrine, then {def.element}.`,
			detail = `{def.buildMaterialQuantity} {def.element} Materials ready`,
			element = def.element,
			destination = { kind = "Base" },
			hint = { kind = "Build", shrineId = route.shrineId },
		}
	elseif not route.inStock then
		return {
			title = `{def.element} stock is low`,
			body = "Wait for the Shop to restock or catch a worker of another element.",
			element = def.element,
			refreshAt = guide.refreshAt,
		}
	elseif not room(capacity.materials, def.materialId, route.missing) then
		return freeSpace("Material")
	end
	local keep = route.workerId
	if not keep then
		return nil
	end
	local worker = owned[keep]
	if route.cost > currency.gold then
		-- Keep one matching worker. When extras already cover the shortfall, send
		-- the player to Inventory without pointing them back into the Arena.
		local shortfall = route.cost - currency.gold
		local extras = unassignedGold - Forms[worker.typeId].sale.gold
		local needCatch = extras < shortfall and capacity.mythlings.used < capacity.mythlings.limit
		local destination: Destination? = nil
		local hint: Hint? = nil
		if needCatch then
			local candidate = choose(wild, available, nil)
			if not inArena then
				destination = { kind = "Arena" } :: Destination
			elseif candidate then
				destination = { kind = "Mythling", model = candidate.model } :: Destination
			end
		else
			local spare: string? = nil
			for id in unassigned do
				if id ~= keep and (not spare or preferWorker(unassigned, spare, id)) then
					spare = id
				end
			end
			if spare then
				hint = { kind = "Sell", workerId = spare } :: Hint
			end
		end
		return {
			title = `Earn {shortfall} more Gold`,
			body = if needCatch
				then "Catch extras in the Arena. In Inventory, select an extra and choose … → Sell."
				else "In Inventory, select an extra Mythling and choose … → Sell.",
			detail = `Keep one {def.element} worker for your Shrine.`,
			element = def.element,
			destination = destination,
			hint = hint,
		}
	end
	local noun = if route.missing == 1 then "Material" else "Materials"
	return {
		title = `Plan your {def.displayName}`,
		body = `Buy {route.missing} {def.element} {noun} in the Shop for {route.cost} Gold.`,
		detail = `{def.buildMaterialQuantity - route.missing} / {def.buildMaterialQuantity} owned · {Mythlings[worker.typeId].displayName} can work here.`,
		element = def.element,
		hint = {
			kind = "Buy",
			materialId = def.materialId,
			quantity = route.missing,
			cost = route.cost,
		},
	}
end

return table.freeze(GuideObjective)
