--!strict
-- ServerScriptService/Services/BaseService/ShrineConstruction
-- Headless Shrine construction. World presentation and client transport are separate concerns.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerTypes = require(ServerScriptService.Shared.Types)

local BaseState = require(ServerScriptService.Shared.BaseState)
local InventoryCapacity = require(ServerScriptService.Shared.InventoryCapacity)
local Materials = require(ReplicatedStorage.Shared.Configurations.Materials)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local Types = require(ReplicatedStorage.Shared.Types)
local ShrineReadiness = require(script.Parent.ShrineReadiness)

local ShrineConstruction = {}

local OPERATION = "Base.BuildShrine"
local ALLOWED_REQUEST_FIELDS: { [string]: boolean } = {
	requestId = true,
	expectedRevision = true,
	shrineId = true,
	expectedMaterialId = true,
	expectedMaterialQuantity = true,
	expectedGoldCost = true, -- Replay only, for receipts recorded before Material pricing.
	buildSlotId = true,
}

export type DataSource = {
	GetLoadedData: (Player) -> Types.PlayerDoc?,
	Transact: (
		Player,
		Types.TransactionRequest,
		ServerTypes.ProfileMutation
	) -> Types.TransactionResult,
}
export type ShrineConstruction = {
	Build: (Player, Types.BuildShrineRequest) -> Types.TransactionResult,
}

local function whole(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value >= 0
		and value < 2 ^ 53
		and value % 1 == 0
end

local function validId(value: unknown): boolean
	return type(value) == "string" and #value > 0 and #value <= 128
end

local function currentRevision(data: Types.PlayerDoc): number
	local state: unknown = data.transactions
	if state == nil then
		return 0
	end
	if type(state) == "table" then
		local revision = (state :: { [string]: unknown }).revision
		if whole(revision) then
			return revision :: number
		end
	end
	return -1
end

local function parseRequest(
	value: unknown,
	revision: number
): (Types.BuildShrineRequest?, Types.TransactionRequest?)
	if type(value) ~= "table" or getmetatable(value) ~= nil then
		return nil, nil
	end
	local fields = value :: { [any]: unknown }
	for key in fields do
		if type(key) ~= "string" or not ALLOWED_REQUEST_FIELDS[key] then
			return nil, nil
		end
	end
	local slot = fields.buildSlotId
	if
		not validId(fields.requestId)
		or not whole(fields.expectedRevision)
		or not validId(fields.shrineId)
		or (slot ~= nil and (not whole(slot) or slot == 0))
	then
		return nil, nil
	end
	-- A legacy quote can match a saved receipt, but can never start a fresh purchase.
	if fields.expectedGoldCost ~= nil then
		if
			not whole(fields.expectedGoldCost)
			or fields.expectedMaterialId ~= nil
			or fields.expectedMaterialQuantity ~= nil
			or (fields.expectedRevision :: number) >= revision
		then
			return nil, nil
		end
		local shrineId = fields.shrineId :: string
		local signature =
			`shrineId={#shrineId}:{shrineId};expectedGoldCost={fields.expectedGoldCost}`
		if slot ~= nil then
			signature ..= `;buildSlotId={slot}`
		end
		return nil,
			{
				id = fields.requestId :: string,
				expectedRevision = fields.expectedRevision :: number,
				operation = OPERATION,
				signature = signature,
			}
	end
	if not validId(fields.expectedMaterialId) or not whole(fields.expectedMaterialQuantity) then
		return nil, nil
	end
	return {
		requestId = fields.requestId :: string,
		expectedRevision = fields.expectedRevision :: number,
		shrineId = fields.shrineId :: string,
		expectedMaterialId = fields.expectedMaterialId :: string,
		expectedMaterialQuantity = fields.expectedMaterialQuantity :: number,
		buildSlotId = slot :: number?,
	},
		nil
end

local function reject(code: string, revision: number): Types.TransactionResult
	return { ok = false, code = code, revision = revision }
end

local function getDefinition(
	shrineId: string,
	isAvailable: (string) -> boolean
): (Types.ShrineDef?, string?)
	local definition = Shrines[shrineId]
	if not definition then
		return nil, "InvalidShrine"
	end
	if not isAvailable(shrineId) then
		return nil, "ShrineUnavailable"
	end
	local cost = definition.buildMaterialQuantity
	local material = Materials[definition.materialId]
	local initialLevel = definition.initialLevel
	if
		not whole(cost)
		or cost <= 0
		or not material
		or not material.launchEnabled
		or material.category ~= "material"
		or material.element ~= definition.element
		or not whole(initialLevel)
		or initialLevel < 1
		or not whole(definition.maxLevel)
		or initialLevel > definition.maxLevel
	then
		return nil, "InvalidShrine"
	end
	return definition, nil
end

local function resolveBuildSlot(base: Types.BaseRecord, requestedSlot: number?): (number?, string?)
	if requestedSlot == nil then
		return BaseState.GetLowestFreeShrineSlot(base)
	end
	local status = BaseState.GetStatus(base)
	if not status or not base.shrines then
		return nil, "InvalidBaseState"
	end
	if requestedSlot > status.maxShrineSlots then
		return nil, "InvalidRequest"
	end
	if requestedSlot > status.unlockedShrineSlots then
		return nil, "BuildSlotLocked"
	end
	for _, shrine in base.shrines do
		if shrine.buildSlotId == requestedSlot then
			return nil, "BuildSlotOccupied"
		end
	end
	return requestedSlot, nil
end

local function buildEligibility(
	data: Types.PlayerDoc,
	definition: Types.ShrineDef,
	requestedSlot: number?
): (number?, number?, string?)
	local materialProblem = InventoryCapacity.ValidateMaterialState(data)
	if materialProblem then
		return nil, nil, materialProblem
	end
	local owned = data.materials[definition.materialId]
	local quantity = if owned then owned.total else 0
	local buildSlotId, slotCode = resolveBuildSlot(data.base, requestedSlot)
	if not buildSlotId then
		return nil, quantity, slotCode or "InvalidBaseState"
	end
	if quantity < definition.buildMaterialQuantity then
		return nil, quantity, "InsufficientMaterials"
	end
	return buildSlotId, quantity, nil
end

function ShrineConstruction.ReadOffer(
	data: Types.PlayerDoc,
	shrineId: string,
	isAvailable: ((string) -> boolean)?
): (Types.ShrineBuildOffer?, string?)
	local definition, definitionError =
		getDefinition(shrineId, isAvailable or ShrineReadiness.IsAvailable)
	if not definition then
		return nil, definitionError
	end
	local _, owned, problem = buildEligibility(data, definition, nil)
	if not owned or (problem and problem ~= "BaseFull" and problem ~= "InsufficientMaterials") then
		return nil, problem
	end
	return {
		shrineId = shrineId,
		materialId = definition.materialId,
		materialQuantity = definition.buildMaterialQuantity,
		ownedQuantity = owned,
		canBuild = problem == nil,
		buildCode = problem,
	},
		nil
end

function ShrineConstruction.new(
	DataService: DataSource,
	makeId: (() -> string)?,
	checkAccess: ((Player, Types.PlayerDoc) -> string?)?,
	checkPlacement: ((Player, string, number) -> string?)?,
	isAvailable: ((string) -> boolean)?
): ShrineConstruction
	assert(type(DataService) == "table", "[BaseService.ShrineConstruction] DataService required")
	assert(
		type(DataService.GetLoadedData) == "function" and type(DataService.Transact) == "function",
		"[BaseService.ShrineConstruction] invalid DataService"
	)
	local generateId = makeId
		or function(): string
			return `shrine_{HttpService:GenerateGUID(false)}`
		end
	local api = {}

	function api.Build(
		player: Player,
		rawRequest: Types.BuildShrineRequest
	): Types.TransactionResult
		local loaded = DataService.GetLoadedData(player)
		if not loaded then
			return reject("DataUnavailable", 0)
		end
		local request, legacy = parseRequest(rawRequest, currentRevision(loaded))
		if legacy then
			return DataService.Transact(player, legacy, function()
				return { ok = false, code = "InvalidRequest" }
			end)
		end
		if not request then
			return reject("InvalidRequest", currentRevision(loaded))
		end

		local materialId = request.expectedMaterialId
		local quantity = string.format("%.0f", request.expectedMaterialQuantity + 0)
		local signature =
			`shrineId={#request.shrineId}:{request.shrineId};material={#materialId}:{materialId};quantity={quantity}`
		if request.buildSlotId ~= nil then
			signature ..= `;buildSlotId={string.format("%.0f", request.buildSlotId)}`
		end
		return DataService.Transact(player, {
			id = request.requestId,
			expectedRevision = request.expectedRevision,
			operation = OPERATION,
			signature = signature,
		}, function(draft: Types.PlayerDoc): Types.TransactionOutcome
			-- Receipt replay and revision admission precede current-world eligibility.
			local accessProblem = if checkAccess then checkAccess(player, draft) else nil
			if accessProblem then
				return { ok = false, code = accessProblem }
			end
			local definition, definitionError =
				getDefinition(request.shrineId, isAvailable or ShrineReadiness.IsAvailable)
			if not definition then
				return { ok = false, code = definitionError }
			end
			local cost = definition.buildMaterialQuantity
			local initialLevel = definition.initialLevel
			if materialId ~= definition.materialId then
				return { ok = false, code = "MaterialChanged" }
			end
			if request.expectedMaterialQuantity ~= cost then
				return { ok = false, code = "PriceChanged" }
			end

			local buildSlotId, owned, eligibilityError =
				buildEligibility(draft, definition, request.buildSlotId)
			if not buildSlotId or owned == nil then
				return { ok = false, code = eligibilityError or "InvalidBaseState" }
			end
			if checkPlacement then
				local problem = checkPlacement(player, request.shrineId, buildSlotId)
				if problem then
					return { ok = false, code = problem }
				end
			end

			local shrines = draft.base.shrines
			local station = draft.base.craftingStation
			if type(shrines) ~= "table" or type(station) ~= "table" then
				return { ok = false, code = "InvalidBaseState" }
			end
			local instanceId = generateId()
			if
				not validId(instanceId)
				or shrines[instanceId] ~= nil
				or station.id == instanceId
			then
				return { ok = false, code = "InstanceIdConflict" }
			end

			shrines[instanceId] = {
				id = instanceId,
				shrineId = request.shrineId,
				buildSlotId = buildSlotId,
				level = initialLevel,
				stored = 0,
				progress = 0,
				newWork = 0,
				workerIdsBySlot = {},
			}
			if not BaseState.GetStatus(draft.base) then
				return { ok = false, code = "InvalidBaseState" }
			end
			-- Only collected Inventory stock can pay. Leave storage and job reservations intact.
			if owned == cost then
				draft.materials[materialId] = nil
			else
				draft.materials[materialId].total = owned - cost
			end
			return {
				ok = true,
				values = {
					shrineInstanceId = instanceId,
					shrineId = request.shrineId,
					buildSlotId = buildSlotId,
					level = initialLevel,
					materialId = materialId,
					materialsSpent = cost,
				},
			}
		end)
	end

	return api
end

return table.freeze(ShrineConstruction)
