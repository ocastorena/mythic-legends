--!strict
-- ServerScriptService/Services/CraftingService/CraftingJobs
-- Pure transaction-draft transitions; receipts preserve agreed output, refunds, and deadlines.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Crafting = require(ReplicatedStorage.Shared.Configurations.Crafting)
local Recipes = require(ReplicatedStorage.Shared.Configurations.CraftingRecipes)
local Potions = require(ReplicatedStorage.Shared.Configurations.CraftedPotions)
local Materials = require(ReplicatedStorage.Shared.Configurations.Materials)
local Inventory = require(ReplicatedStorage.Shared.Configurations.Inventory)
local PlayerData = require(ReplicatedStorage.Shared.Configurations.PlayerData)
local EquipmentCatalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local EquipmentReadiness = require(ReplicatedStorage.Shared.EquipmentReadiness)
local BaseState = require(ServerScriptService.Shared.BaseState)
local EquipmentMigration = require(ServerScriptService.Shared.EquipmentMigration)
local InventoryCapacity = require(ServerScriptService.Shared.InventoryCapacity)
local GoldCreditUtil = require(ServerScriptService.Shared.GoldCreditUtil)
local CraftingQueue = require(script.Parent.CraftingQueue)

export type Options = {
	recipes: { [string]: Types.EquipmentRecipe }?,
	isEquipmentAvailable: ((string, string?) -> boolean)?,
	createId: ((string) -> string)?,
}
export type CraftingJobs = {
	ReadStation: (Types.PlayerDoc, number, string) -> (Types.CraftingStationView?, string?),
	SettleDueToDraft: (Types.PlayerDoc, number) -> Types.TransactionOutcome,
	StartToDraft: (Types.PlayerDoc, number, Types.StartCraftingRequest) -> Types.TransactionOutcome,
	CancelToDraft: (Types.PlayerDoc, number, string) -> Types.TransactionOutcome,
	CollectToDraft: (Types.PlayerDoc, number, { string }) -> Types.TransactionOutcome,
}
type JobMap = { [string]: Types.CraftingJob }
type Record = { [string]: unknown }
type StartCapacity = {
	materialsFit: boolean,
	equipmentRoom: number,
	potionRoom: { [string]: number },
}

local CraftingJobs = {}
local MAX_SAFE_INTEGER = 9007199254740991
local CATEGORIES = { "materials", "mythlings", "equipment" }

local function plain(value: unknown): boolean
	return type(value) == "table" and getmetatable(value) == nil
end

local function isId(value: unknown): boolean
	return type(value) == "string" and #value > 0 and #value <= 128
end

local function number(value: unknown): boolean
	return type(value) == "number" and value == value and value >= 0 and value < 2 ^ 53
end

local function whole(value: unknown): boolean
	return number(value) and (value :: number) % 1 == 0
end

local function positiveWhole(value: unknown): boolean
	return whole(value) and (value :: number) > 0
end

local function reject(code: string): Types.TransactionOutcome
	return { ok = false, code = code }
end

local function validQuantities(value: unknown, allowEmpty: boolean): boolean
	if not plain(value) then
		return false
	end
	local count = 0
	for id, quantity in value :: Record do
		if not isId(id) or not positiveWhole(quantity) then
			return false
		end
		count += 1
	end
	return allowEmpty or count > 0
end

local function equalQuantities(left: { [string]: number }, right: { [string]: number }): boolean
	for id, quantity in left do
		if right[id] ~= quantity then
			return false
		end
	end
	for id, quantity in right do
		if left[id] ~= quantity then
			return false
		end
	end
	return true
end

local function validReceipt(job: Types.CraftingJob): boolean
	local rawReceipt: unknown = job.receipt
	if not plain(rawReceipt) then
		return false
	end
	local receipt = rawReceipt :: Record
	if
		receipt.version ~= Crafting.receiptVersion
		or not isId(receipt.recipeId)
		or not isId(receipt.stationId)
		or not isId(receipt.craftingStationId)
		or not number(receipt.startedAt)
		or (receipt.enqueuedAt ~= nil and (not number(receipt.enqueuedAt) or (receipt.enqueuedAt :: number) > (receipt.startedAt :: number)))
		or not number(receipt.completesAt)
		or (receipt.completesAt :: number) <= (receipt.startedAt :: number)
		or not plain(receipt.result)
		or not plain(receipt.paid)
	then
		return false
	end
	local result = receipt.result :: Record
	local paid = receipt.paid :: Record
	if
		not isId(result.definitionId)
		or (result.kind ~= nil and result.kind ~= "Consumable")
		or (result.kind == "Consumable" and receipt.enqueuedAt == nil)
		or not isId(result.finishId)
		or not positiveWhole(result.quantity)
		or not plain(result.instanceIds)
		or not whole(paid.gold)
		or not validQuantities(paid.materials, false)
	then
		return false
	end
	local count = 0
	local identities: { [string]: boolean } = {}
	for index, instanceId in result.instanceIds :: { [unknown]: unknown } do
		if
			not positiveWhole(index)
			or (index :: number) > (result.quantity :: number)
			or not isId(instanceId)
			or identities[instanceId :: string]
		then
			return false
		end
		identities[instanceId :: string] = true
		count += 1
	end
	if count ~= result.quantity then
		return false
	end
	local reservations = job.reservations
	if not plain(reservations) or not validQuantities(reservations.materials, true) then
		return false
	end
	local reserved = if result.kind == "Consumable" then 0 else result.quantity
	if job.status == "Ready" then
		return receipt.enqueuedAt ~= nil
			and receipt.resolvedAt == nil
			and reservations.equipment == reserved
			and next(reservations.materials) == nil
	end
	if job.status == "Active" then
		return receipt.resolvedAt == nil
			and reservations.equipment == reserved
			and equalQuantities(reservations.materials, paid.materials :: { [string]: number })
	end
	if
		not number(receipt.resolvedAt)
		or (receipt.resolvedAt :: number) < ((receipt.enqueuedAt or receipt.startedAt) :: number)
		or reservations.equipment ~= 0
		or next(reservations.materials) ~= nil
	then
		return false
	end
	return if job.status == "Completed"
		then (receipt.resolvedAt :: number) >= (receipt.completesAt :: number)
		else (receipt.resolvedAt :: number) < (receipt.completesAt :: number)
end

local function validateJobs(draft: Types.PlayerDoc, now: number): (JobMap?, string?)
	if draft.version ~= PlayerData.schemaVersion then
		return nil, "UnsupportedVersion"
	end
	if not number(now) then
		return nil, "InvalidTimestamp"
	end
	if
		Crafting.receiptVersion ~= 1
		or not positiveWhole(Crafting.maxResolvedJobs)
		or not positiveWhole(Crafting.maxQueue)
		or not positiveWhole(Crafting.maxInbox)
	then
		return nil, "InvalidCraftingState"
	end
	if draft.discoveredRecipes ~= nil then
		if not plain(draft.discoveredRecipes) then
			return nil, "InvalidCraftingState"
		end
		for id, learned in draft.discoveredRecipes do
			if not isId(id) or learned ~= true then
				return nil, "InvalidCraftingState"
			end
		end
	end
	if draft.craftedConsumables ~= nil and not validQuantities(draft.craftedConsumables, true) then
		return nil, "InvalidInventoryState"
	end
	local jobs = draft.craftingJobs
	if jobs == nil then
		return {}, nil
	end
	if not plain(jobs) then
		return nil, "InvalidCraftingState"
	end
	local promisedIds: { [string]: boolean } = {}
	for id, job in jobs do
		if
			not isId(id)
			or not plain(job)
			or (job.status ~= "Active" and job.status ~= "Ready" and job.status ~= "Completed" and job.status ~= "Cancelled")
			or (job.status == "Ready" and not job.receipt)
		then
			return nil, "InvalidCraftingState"
		end
		if job.receipt ~= nil then
			if not validReceipt(job :: Types.CraftingJob) then
				return nil, "InvalidCraftingState"
			end
			for _, instanceId in (job.receipt :: Types.CraftingReceipt).result.instanceIds do
				if promisedIds[instanceId] or jobs[instanceId] ~= nil then
					return nil, "InvalidCraftingState"
				end
				promisedIds[instanceId] = true
			end
		end
	end
	if not CraftingQueue.Valid(jobs) then
		return nil, "InvalidCraftingState"
	end
	return jobs, nil
end

local function validateInventory(draft: Types.PlayerDoc): string?
	local materialError = InventoryCapacity.ValidateMaterialState(draft)
	if materialError then
		return materialError
	end
	local upgrades = draft.inventoryUpgrades
	if upgrades ~= nil then
		if not plain(upgrades) then
			return "InvalidInventoryUpgrade"
		end
		for _, category in CATEGORIES do
			local level = upgrades[category]
			if
				level ~= nil
				and (not whole(level) or level >= #Inventory.capacityByCategory[category])
			then
				return "InvalidInventoryUpgrade"
			end
		end
	end
	if not plain(draft.equipment) then
		return "InvalidInventoryState"
	end
	for id, entry in draft.equipment do
		if
			not isId(id)
			or not plain(entry)
			or not isId(entry.definitionId)
			or (entry.finishId ~= nil and not isId(entry.finishId))
		then
			return "InvalidInventoryState"
		end
	end
	return nil
end

local function validateResources(data: Types.PlayerDoc): string?
	local inventoryError = validateInventory(data)
	if inventoryError then
		return inventoryError
	end
	if not plain(data.currency) or not whole(data.currency.gold) then
		return "InvalidCurrency"
	end
	local refundGold, refundError = GoldCreditUtil.GetRefundReserve(data)
	if refundGold == nil then
		return refundError or "InvalidCraftingState"
	end
	if refundGold > MAX_SAFE_INTEGER - data.currency.gold then
		return "ArithmeticOverflow"
	end
	return nil
end

local function getStation(data: Types.PlayerDoc): Types.CraftingStationRecord?
	if not plain(data.base) or not plain(data.base.craftingStation) then
		return nil
	end
	local base = BaseState.GetStatus(data.base)
	return if base then base.craftingStation else nil
end

-- Scan the receipts and bag once for the entire catalogue. The same capacity snapshot
-- is rebuilt on a start, so an earlier preview can never authorize a purchase.
local function startCapacity(data: Types.PlayerDoc): StartCapacity
	local materials = InventoryCapacity.GetUsage(data, "materials")
	local equipment = InventoryCapacity.GetUsage(data, "equipment")
	local room: { [string]: number } = {}
	for id, amount in data.craftedConsumables or {} do
		room[id] = MAX_SAFE_INTEGER - amount
	end
	for _, job in data.craftingJobs or {} do
		local result = if job.receipt then job.receipt.result else nil
		if
			(job.status == "Ready" or job.status == "Active")
			and result
			and result.kind == "Consumable"
		then
			local id = result.definitionId
			room[id] = (room[id] or MAX_SAFE_INTEGER) - result.quantity
		end
	end
	return {
		materialsFit = materials.used <= materials.limit,
		equipmentRoom = equipment.limit - equipment.used,
		potionRoom = room,
	}
end

local function startEligibility(
	data: Types.PlayerDoc,
	now: number,
	recipe: Types.EquipmentRecipe,
	capacity: StartCapacity
): (number?, string?)
	if not capacity.materialsFit then
		return nil, "MaterialCapacityTooSmall"
	end
	if recipe.resultKind == "Consumable" then
		if
			recipe.quantity > (capacity.potionRoom[recipe.resultDefinitionId] or MAX_SAFE_INTEGER)
		then
			return nil, "ArithmeticOverflow"
		end
	elseif recipe.quantity > capacity.equipmentRoom then
		return nil, "InventoryFull"
	end
	if data.currency.gold < recipe.goldCost then
		return nil, "InsufficientGold"
	end
	for id, quantity in recipe.materials do
		local owned = data.materials[id]
		if not owned or owned.total < quantity then
			return nil, "InsufficientMaterials"
		end
	end
	local completesAt = now + recipe.durationSeconds
	if
		recipe.durationSeconds > MAX_SAFE_INTEGER - now
		or not number(completesAt)
		or completesAt <= now
	then
		return nil, "ArithmeticOverflow"
	end
	return completesAt, nil
end

local function pruneResolved(jobs: JobMap, keepId: string?)
	local resolved: { { id: string, time: number } } = {}
	for id, job in jobs do
		local receipt = job.receipt
		if receipt and (job.status == "Completed" or job.status == "Cancelled") then
			table.insert(resolved, { id = id, time = receipt.resolvedAt :: number })
		end
	end
	table.sort(
		resolved,
		function(left: { id: string, time: number }, right: { id: string, time: number })
			return if left.time == right.time then left.id < right.id else left.time < right.time
		end
	)
	local remove = #resolved - Crafting.maxResolvedJobs
	for _, entry in resolved do
		if remove <= 0 then
			break
		end
		if entry.id ~= keepId then
			jobs[entry.id] = nil
			remove -= 1
		end
	end
end

local function releaseReservations(
	job: Types.CraftingJob,
	now: number,
	status: "Completed" | "Cancelled"
)
	job.status = status
	job.reservations.equipment = 0
	table.clear(job.reservations.materials)
	local receipt = job.receipt :: Types.CraftingReceipt
	receipt.resolvedAt = now
end

local function deliver(draft: Types.PlayerDoc, job: Types.CraftingJob, now: number)
	local receipt = job.receipt :: Types.CraftingReceipt
	if receipt.result.kind == "Consumable" then
		local potions = draft.craftedConsumables or {}
		local id = receipt.result.definitionId
		potions[id] = (potions[id] or 0) + receipt.result.quantity
		draft.craftedConsumables = potions
		releaseReservations(job, now, "Completed")
		return
	end
	-- Keep the paid receipt and promised IDs intact. Old component jobs deliver the same
	-- matching set they would have become if completed before the equipment migration.
	local definitionId =
		EquipmentMigration.DefinitionId(receipt.result.definitionId, receipt.result.finishId)
	for _, instanceId in receipt.result.instanceIds do
		draft.equipment[instanceId] = {
			definitionId = definitionId,
			finishId = receipt.result.finishId,
		}
	end
	releaseReservations(job, now, "Completed")
end

local function discover(draft: Types.PlayerDoc, receipt: Types.CraftingReceipt)
	local learned = draft.discoveredRecipes or {}
	local id = receipt.recipeId
	local output = receipt.result
	if
		EquipmentMigration.DefinitionId(output.definitionId, output.finishId) ~= output.definitionId
	then
		id = "elemental_sword_shield_" .. output.finishId
	end
	learned[id] = true
	draft.discoveredRecipes = learned
end

local function recipeMaterial(recipe: Types.EquipmentRecipe?): (string?, string?)
	if
		not recipe
		or not plain(recipe)
		or not isId(recipe.craftingStationId)
		or not positiveWhole(recipe.goldCost)
		or not positiveWhole(recipe.quantity)
		or not positiveWhole(recipe.durationSeconds)
		or not validQuantities(recipe.materials, false)
	then
		return nil, "InvalidRecipe"
	end
	local element: string
	if recipe.resultKind == "Consumable" then
		local potion = Potions[recipe.resultDefinitionId]
		if not potion or potion.element ~= recipe.resultFinishId then
			return nil, "InvalidRecipe"
		end
		element = potion.element
	elseif recipe.resultKind == nil then
		local result = EquipmentCatalog.Resolve(recipe.resultDefinitionId, recipe.resultFinishId)
		if not result or not result.element or not result.finishId or result.profile.stage ~= 1 then
			return nil, "InvalidRecipe"
		end
		element = string.lower(result.element)
	else
		return nil, "InvalidRecipe"
	end
	local materialId: string? = nil
	for id in recipe.materials do
		local definition = Materials[id]
		if
			materialId ~= nil
			or not definition
			or definition.launchEnabled ~= true
			or definition.category ~= "material"
			or not definition.element
			or string.lower(definition.element) ~= element
			or definition.stackLimit ~= Inventory.materialStackLimit
		then
			return nil, "InvalidRecipe"
		end
		materialId = id
	end
	return materialId, nil
end

function CraftingJobs.new(options: Options?): CraftingJobs
	local recipes = if options and options.recipes then options.recipes else Recipes
	local isEquipmentAvailable = if options and options.isEquipmentAvailable
		then options.isEquipmentAvailable
		else EquipmentReadiness.IsAvailable
	local function offered(recipe: Types.EquipmentRecipe): boolean
		return recipe.resultKind == "Consumable"
			or isEquipmentAvailable(recipe.resultDefinitionId, recipe.resultFinishId)
	end
	local function visibleResult(receipt: Types.CraftingReceipt): boolean
		local result = receipt.result
		return result.kind == "Consumable"
			or isEquipmentAvailable(
				EquipmentMigration.DefinitionId(result.definitionId, result.finishId),
				result.finishId
			)
	end
	local createId = if options and options.createId
		then options.createId
		else function(prefix: string): string
			return `{prefix}_{HttpService:GenerateGUID(false)}`
		end
	local api = {}

	function api.ReadStation(
		data: Types.PlayerDoc,
		now: number,
		stationInstanceId: string
	): (Types.CraftingStationView?, string?)
		local jobs, jobsError = validateJobs(data, now)
		if not jobs then
			return nil, jobsError or "InvalidCraftingState"
		end
		local station = getStation(data)
		if not station then
			return nil, "InvalidBaseState"
		end
		if station.id ~= stationInstanceId then
			return nil, "StationChanged"
		end
		local queue: { Types.CraftingActiveJobView } = {}
		local inbox: { Types.CraftingInboxItem } = {}
		local nextStart, blockingCode = CraftingQueue.Next(jobs, now, station)
		if blockingCode == "InvalidTimestamp" or blockingCode == "InvalidCraftingState" then
			return nil, blockingCode
		end
		for id, job in jobs do
			if job.status ~= "Active" and job.status ~= "Ready" then
				continue
			end
			local receipt = job.receipt
			if not receipt then
				continue
			end
			local visible = visibleResult(receipt)
			if job.status == "Ready" then
				-- Keep the paid receipt and its reservation until the set returns.
				if not visible then
					continue
				end
				table.insert(inbox, {
					jobId = id,
					recipeId = receipt.recipeId,
					resultKind = receipt.result.kind,
					resultDefinitionId = receipt.result.definitionId,
					resultFinishId = receipt.result.finishId,
					quantity = receipt.result.quantity,
					completedAt = receipt.completesAt,
				})
				continue
			end
			local due = now >= receipt.completesAt
			-- Players can still cancel a paid job by ID without seeing an unreleased set.
			local queued: Types.CraftingActiveJobView = {
				jobId = id,
				resultKind = receipt.result.kind,
				recipeId = if visible then receipt.recipeId else "",
				stationInstanceId = receipt.stationId,
				status = "Active",
				startedAt = receipt.startedAt,
				completesAt = receipt.completesAt,
				remainingSeconds = math.max(0, receipt.completesAt - now),
				completionPending = due,
				resultDefinitionId = if visible
					then EquipmentMigration.DefinitionId(
						receipt.result.definitionId,
						receipt.result.finishId
					)
					else "",
				resultFinishId = if visible then receipt.result.finishId else "",
				quantity = receipt.result.quantity,
				canCancel = not due,
				cancelRefundGold = if due then 0 else receipt.paid.gold,
				cancelRefundMaterials = if due then {} else table.clone(receipt.paid.materials),
			}
			table.insert(queue, queued)
		end
		table.sort(
			queue,
			function(left: Types.CraftingActiveJobView, right: Types.CraftingActiveJobView)
				return left.startedAt < right.startedAt
			end
		)
		table.sort(inbox, function(left: Types.CraftingInboxItem, right: Types.CraftingInboxItem)
			return if left.completedAt == right.completedAt
				then left.jobId < right.jobId
				else left.completedAt < right.completedAt
		end)
		-- Corrupt resources are a failed view, not an ordinary unaffordable recipe.
		local resourcesError = validateResources(data)
		if resourcesError then
			return nil, resourcesError
		end
		if not plain(recipes) then
			return nil, "InvalidRecipe"
		end
		local recipeIds: { string } = {}
		for id, recipe in recipes do
			if not isId(id) or not plain(recipe) or not isId(recipe.craftingStationId) then
				return nil, "InvalidRecipe"
			end
			if recipe.craftingStationId == station.craftingStationId then
				table.insert(recipeIds, id)
			end
		end
		table.sort(recipeIds)
		local rows: { Types.CraftingRecipeView } = {}
		local capacity = startCapacity(data)
		for _, id in recipeIds do
			local recipe = recipes[id]
			local materialId, recipeError = recipeMaterial(recipe)
			if not materialId then
				return nil, recipeError or "InvalidRecipe"
			end
			if not offered(recipe) then
				continue
			end
			local startCode = blockingCode
			if not startCode then
				local _, eligibilityError = startEligibility(data, nextStart, recipe, capacity)
				startCode = eligibilityError
			end
			table.insert(rows, {
				discovered = data.discoveredRecipes ~= nil and data.discoveredRecipes[id] == true,
				materialOwned = if data.materials[materialId]
					then data.materials[materialId].total
					else 0,
				resultKind = recipe.resultKind,
				recipeId = id,
				goldCost = recipe.goldCost,
				materialId = materialId,
				materialQuantity = recipe.materials[materialId],
				resultDefinitionId = recipe.resultDefinitionId,
				resultFinishId = recipe.resultFinishId,
				quantity = recipe.quantity,
				durationSeconds = recipe.durationSeconds,
				canStart = startCode == nil,
				startCode = startCode,
			})
		end
		return {
			sampledAt = now,
			stationInstanceId = station.id,
			craftingStationId = station.craftingStationId,
			busy = #queue > 0 or blockingCode == "UnsupportedLegacyJob",
			blockingCode = blockingCode,
			recipes = rows,
			activeJob = queue[1],
			queue = queue,
			inbox = inbox,
			gold = data.currency.gold,
		},
			nil
	end

	function api.SettleDueToDraft(draft: Types.PlayerDoc, now: number): Types.TransactionOutcome
		local jobs, problem = validateJobs(draft, now)
		if not jobs then
			return reject(problem or "InvalidCraftingState")
		end
		local due: { Types.CraftingJob } = {}
		for _, job in jobs do
			local receipt = job.receipt
			if receipt and job.status == "Active" and now >= receipt.completesAt then
				table.insert(due, job)
			end
		end
		if #due > 0 then
			local inventoryError = validateInventory(draft)
			if inventoryError then
				return reject(inventoryError)
			end
			for _, job in due do
				local receipt = job.receipt :: Types.CraftingReceipt
				for _, instanceId in receipt.result.instanceIds do
					if draft.equipment[instanceId] ~= nil then
						return reject("InstanceIdConflict")
					end
				end
			end
		end
		local completedId: string? = nil
		for id, job in jobs do
			local receipt = job.receipt
			if not receipt then
				continue
			end
			if job.status == "Completed" and not receipt.enqueuedAt then
				-- Import retained successful crafts before pruning old history.
				discover(draft, receipt)
			elseif job.status == "Active" and now >= receipt.completesAt then
				discover(draft, receipt)
				if receipt.enqueuedAt then
					-- Keep the Equipment promise until the player collects this specific copy.
					job.status = "Ready"
					table.clear(job.reservations.materials)
				else
					-- Jobs bought before the Inbox keep their original automatic delivery.
					deliver(draft, job, now)
					completedId = id
				end
			end
		end
		if completedId then
			-- Preserve the just-resolved job so a cancellation at this boundary can report that
			-- completion won, including when retained resolved records share this timestamp.
			pruneResolved(jobs, completedId)
		end
		return { ok = true }
	end

	function api.StartToDraft(
		draft: Types.PlayerDoc,
		now: number,
		request: Types.StartCraftingRequest
	): Types.TransactionOutcome
		local settled = api.SettleDueToDraft(draft, now)
		if not settled.ok then
			return settled
		end
		local jobs: JobMap = draft.craftingJobs or {}
		local station = getStation(draft)
		if not station then
			return reject("InvalidBaseState")
		end
		if station.id ~= request.stationInstanceId then
			return reject("StationChanged")
		end
		local startAt, blocked = CraftingQueue.Next(jobs, now, station)
		if blocked then
			return reject(if blocked == "UnsupportedLegacyJob" then "StationBusy" else blocked)
		end
		local recipe = recipes[request.recipeId]
		local materialId, recipeError = recipeMaterial(recipe)
		if
			not materialId
			or not recipe
			or recipe.craftingStationId ~= station.craftingStationId
			or not offered(recipe)
		then
			return reject(recipeError or "InvalidRecipe")
		end
		if
			recipe.goldCost ~= request.expectedGoldCost
			or materialId ~= request.expectedMaterialId
			or recipe.materials[materialId] ~= request.expectedMaterialQuantity
			or recipe.resultDefinitionId ~= request.expectedDefinitionId
			or recipe.resultFinishId ~= request.expectedFinishId
			or recipe.quantity ~= request.expectedQuantity
			or recipe.durationSeconds ~= request.expectedDurationSeconds
		then
			return reject("RecipeChanged")
		end
		local resourcesError = validateResources(draft)
		if resourcesError then
			return reject(resourcesError)
		end
		local completesAt, eligibilityError =
			startEligibility(draft, startAt, recipe, startCapacity(draft))
		if not completesAt then
			return reject(eligibilityError or "InvalidCraftingState")
		end
		-- Allocate only after eligibility/payment/capacity checks. The owning transaction catches
		-- a throwing/yielding generator and discards the entire detached transition.
		local usedIds: { [string]: boolean } = {}
		for id in draft.equipment do
			usedIds[id] = true
		end
		for id, job in jobs do
			usedIds[id] = true
			if job.receipt then
				for _, instanceId in job.receipt.result.instanceIds do
					usedIds[instanceId] = true
				end
			end
		end
		local jobId = createId("craft")
		if not isId(jobId) or usedIds[jobId] then
			return reject("InstanceIdConflict")
		end
		usedIds[jobId] = true
		local instanceIds: { string } = {}
		for _ = 1, recipe.quantity do
			local instanceId =
				createId(if recipe.resultKind == "Consumable" then "consumable" else "equipment")
			if not isId(instanceId) or usedIds[instanceId] then
				return reject("InstanceIdConflict")
			end
			usedIds[instanceId] = true
			table.insert(instanceIds, instanceId)
		end
		local receipt: Types.CraftingReceipt = {
			version = Crafting.receiptVersion,
			recipeId = request.recipeId,
			stationId = station.id,
			craftingStationId = station.craftingStationId,
			enqueuedAt = now,
			startedAt = startAt,
			completesAt = completesAt,
			result = {
				kind = recipe.resultKind,
				definitionId = recipe.resultDefinitionId,
				finishId = recipe.resultFinishId,
				quantity = recipe.quantity,
				instanceIds = instanceIds,
			},
			paid = { gold = recipe.goldCost, materials = table.clone(recipe.materials) },
		}
		for id, quantity in receipt.paid.materials do
			local owned = draft.materials[id]
			owned.total -= quantity
			if owned.total == 0 then
				draft.materials[id] = nil
			end
		end
		draft.currency.gold -= receipt.paid.gold
		jobs[jobId] = {
			status = "Active",
			reservations = {
				equipment = if recipe.resultKind == "Consumable" then 0 else recipe.quantity,
				materials = table.clone(receipt.paid.materials),
			},
			receipt = receipt,
		}
		draft.craftingJobs = jobs
		pruneResolved(jobs, nil)
		return {
			ok = true,
			values = {
				jobId = jobId,
				status = "Active",
				completesAt = completesAt,
				resultDefinitionId = receipt.result.definitionId,
				resultFinishId = receipt.result.finishId,
				quantity = receipt.result.quantity,
				stationInstanceId = station.id,
				goldSpent = receipt.paid.gold,
			},
		}
	end

	function api.CancelToDraft(
		draft: Types.PlayerDoc,
		now: number,
		jobId: string
	): Types.TransactionOutcome
		local settled = api.SettleDueToDraft(draft, now)
		if not settled.ok then
			return settled
		end
		local jobs = draft.craftingJobs
		local job = if jobs then jobs[jobId] else nil
		if not job then
			return reject("JobNotFound")
		end
		local receipt = job.receipt
		if not receipt then
			return reject("UnsupportedLegacyJob")
		end
		if job.status ~= "Active" then
			return { ok = true, values = { jobId = jobId, status = job.status, goldRefunded = 0 } }
		end
		if now < (receipt.enqueuedAt or receipt.startedAt) then
			return reject("InvalidTimestamp")
		end
		local inventoryError = validateInventory(draft)
		if inventoryError then
			return reject(inventoryError)
		end
		for id, quantity in receipt.paid.materials do
			local owned = draft.materials[id]
			local total = if owned then owned.total else 0
			if quantity > MAX_SAFE_INTEGER - total then
				return reject("ArithmeticOverflow")
			end
		end
		-- Retire this claim before crediting it. Other active paid claims remain protected by the
		-- shared Gold-credit guard; a failure is discarded by the caller's transaction.
		if not CraftingQueue.Remove(jobs :: JobMap, jobId, now) then
			return reject("InvalidTimestamp")
		end
		releaseReservations(job, now, "Cancelled")
		local goldError = GoldCreditUtil.CreditToDraft(draft, receipt.paid.gold)
		if goldError then
			return reject(goldError)
		end
		for id, quantity in receipt.paid.materials do
			local owned = draft.materials[id]
			if owned then
				owned.total += quantity
			else
				draft.materials[id] = { total = quantity }
			end
		end
		pruneResolved(jobs :: JobMap, jobId)
		return {
			ok = true,
			values = { jobId = jobId, status = "Cancelled", goldRefunded = receipt.paid.gold },
		}
	end

	function api.CollectToDraft(
		draft: Types.PlayerDoc,
		now: number,
		jobIds: { string }
	): Types.TransactionOutcome
		local settled = api.SettleDueToDraft(draft, now)
		if not settled.ok then
			return settled
		end
		local station = getStation(draft)
		if not station then
			return reject("InvalidBaseState")
		end
		local inventoryError = validateInventory(draft)
		if inventoryError then
			return reject(inventoryError)
		end
		if not plain(jobIds) or #jobIds == 0 or #jobIds > Crafting.maxInbox then
			return reject("InboxChanged")
		end
		-- A selection contains receipt IDs, never item names, quantities or client grants.
		-- Validate the entire batch before changing a single reservation or inventory entry.
		local selected: JobMap = {}
		local potionTotals: { [string]: number } = {}
		local count = 0
		local jobs: JobMap = draft.craftingJobs or {}
		for index, id in jobIds do
			if not positiveWhole(index) or index > #jobIds or not isId(id) or selected[id] then
				return reject("InboxChanged")
			end
			local job = jobs[id]
			if
				not job
				or job.status ~= "Ready"
				or not job.receipt
				or not visibleResult(job.receipt)
			then
				return reject("InboxChanged")
			end
			local receipt = job.receipt
			if
				receipt.stationId ~= station.id
				or receipt.craftingStationId ~= station.craftingStationId
			then
				return reject("StationChanged")
			end
			if now < receipt.completesAt then
				return reject("InvalidTimestamp")
			end
			local result = receipt.result
			if result.kind == "Consumable" then
				local key = result.definitionId
				local current = potionTotals[key]
					or (if draft.craftedConsumables then draft.craftedConsumables[key] else nil)
					or 0
				if result.quantity > MAX_SAFE_INTEGER - current then
					return reject("ArithmeticOverflow")
				end
				potionTotals[key] = current + result.quantity
			else
				for _, instanceId in result.instanceIds do
					if draft.equipment[instanceId] ~= nil then
						return reject("InstanceIdConflict")
					end
				end
			end
			selected[id] = job
			count += 1
		end
		if count ~= #jobIds then
			return reject("InboxChanged")
		end
		for _, job in selected do
			deliver(draft, job, now)
		end
		pruneResolved(jobs, nil)
		return { ok = true, values = { collected = count, stationInstanceId = station.id } }
	end

	return api
end

return table.freeze(CraftingJobs)
