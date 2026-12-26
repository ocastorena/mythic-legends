--!strict
-- ServerScriptService/Services/BaseService/BaseExpansionPurchase
-- Spend Gold and permanently add one empty Shrine build slot atomically.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerTypes = require(ServerScriptService.Shared.Types)

local Types = require(ReplicatedStorage.Shared.Types)
local Bases = require(ReplicatedStorage.Shared.Configurations.Bases)
local PlayerData = require(ReplicatedStorage.Shared.Configurations.PlayerData)
local BaseState = require(ServerScriptService.Shared.BaseState)
local InventoryCapacity = require(ServerScriptService.Shared.InventoryCapacity)

export type DataSource = {
	GetLoadedData: (Player) -> Types.PlayerDoc?,
	Transact: (
		Player,
		Types.TransactionRequest,
		ServerTypes.ProfileMutation
	) -> Types.TransactionResult,
}
export type BaseExpansionPurchase = {
	Expand: (Player, Types.ExpandBaseRequest) -> Types.TransactionResult,
}

local BaseExpansionPurchase = {}
local REQUEST_FIELDS = {
	requestId = true,
	expectedRevision = true,
	expectedUpgradeCount = true,
	expectedGoldCost = true,
	expectedMaterialQuantity = true, -- Replay only, for receipts recorded before Gold-only expansion.
}

local function whole(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value >= 0
		and value < 2 ^ 53
		and value % 1 == 0
end

local function isId(value: unknown): boolean
	return type(value) == "string" and #value > 0 and #value <= 128
end

local function isPlain(value: unknown): boolean
	return type(value) == "table" and getmetatable(value) == nil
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

local function parseRequest(value: unknown, revision: number): (Types.ExpandBaseRequest?, number?)
	if not isPlain(value) then
		return nil, nil
	end
	local fields = value :: { [string]: unknown }
	for key in fields do
		if type(key) ~= "string" or not REQUEST_FIELDS[key] then
			return nil, nil
		end
	end
	if
		not isId(fields.requestId)
		or not whole(fields.expectedRevision)
		or not whole(fields.expectedUpgradeCount)
		or not whole(fields.expectedGoldCost)
		or (
			fields.expectedMaterialQuantity ~= nil
			and (
				not whole(fields.expectedMaterialQuantity)
				or (fields.expectedRevision :: number) >= revision
			)
		)
	then
		return nil, nil
	end
	return {
		requestId = fields.requestId :: string,
		expectedRevision = fields.expectedRevision :: number,
		expectedUpgradeCount = fields.expectedUpgradeCount :: number,
		expectedGoldCost = fields.expectedGoldCost :: number,
	},
		fields.expectedMaterialQuantity :: number?
end

local function hasValidConfiguration(): boolean
	if
		not whole(Bases.initialShrineSlots)
		or Bases.initialShrineSlots < 1
		or not isPlain(Bases.buildSlotGrants)
		or not isPlain(Bases.buildSlotUpgradeCosts)
		or #Bases.buildSlotGrants == 0
		or #Bases.buildSlotUpgradeCosts ~= #Bases.buildSlotGrants
	then
		return false
	end
	local count = 0
	for index, grant in Bases.buildSlotGrants do
		if not whole(index) or index < 1 or index > #Bases.buildSlotGrants or grant ~= 1 then
			return false
		end
		count += 1
	end
	if count ~= #Bases.buildSlotGrants then
		return false
	end
	count = 0
	for index, cost in Bases.buildSlotUpgradeCosts do
		if
			not whole(index)
			or index < 1
			or index > #Bases.buildSlotGrants
			or not whole(cost)
			or cost <= 0
		then
			return false
		end
		count += 1
	end
	if count ~= #Bases.buildSlotGrants then
		return false
	end
	return whole(Bases.initialShrineSlots + #Bases.buildSlotGrants)
end

local function readStatus(data: Types.PlayerDoc): (Types.BaseStatus?, string?)
	if data.version ~= PlayerData.schemaVersion then
		return nil, "UnsupportedVersion"
	end
	if not hasValidConfiguration() then
		return nil, "InvalidExpansionConfiguration"
	end
	if not isPlain(data.base) then
		return nil, "InvalidBaseState"
	end
	local status = BaseState.GetStatus(data.base)
	if not status then
		return nil, "InvalidBaseState"
	end
	if not isPlain(data.currency) or not whole(data.currency.gold) then
		return nil, "InvalidCurrency"
	end
	local inventoryError = InventoryCapacity.ValidateMaterialState(data)
	if inventoryError then
		return nil, inventoryError
	end
	return status, nil
end

function BaseExpansionPurchase.ReadOffer(
	data: Types.PlayerDoc
): (Types.BaseExpansionOffer?, string?)
	local status, statusError = readStatus(data)
	if not status then
		return nil, statusError or "InvalidBaseState"
	end
	if status.unlockedShrineSlots >= status.maxShrineSlots then
		return nil, "MaxBaseSlots"
	end
	local previousCount = data.base.buildSlotUpgrades
	if previousCount == nil then
		return nil, "InvalidBaseState"
	end
	local cost = Bases.buildSlotUpgradeCosts[previousCount + 1]
	if not cost then
		return nil, "InvalidExpansionConfiguration"
	end
	local canPurchase = data.currency.gold >= cost
	return {
		expectedUpgradeCount = previousCount,
		goldCost = cost,
		ownedGold = data.currency.gold,
		nextUnlockedSlots = status.unlockedShrineSlots + 1,
		canPurchase = canPurchase,
		purchaseCode = if canPurchase then nil else "InsufficientGold",
	},
		nil
end

function BaseExpansionPurchase.new(
	DataService: DataSource,
	checkAccess: ((Player, Types.PlayerDoc) -> string?)?,
	checkSlot: ((Player, number) -> string?)?
): BaseExpansionPurchase
	assert(
		type(DataService) == "table"
			and type(DataService.GetLoadedData) == "function"
			and type(DataService.Transact) == "function",
		"[BaseService.BaseExpansionPurchase] DataService.GetLoadedData and Transact required"
	)
	local api = {}

	function api.Expand(
		player: Player,
		rawRequest: Types.ExpandBaseRequest
	): Types.TransactionResult
		local loaded = DataService.GetLoadedData(player)
		if not loaded then
			return { ok = false, code = "DataUnavailable", revision = 0 }
		end
		local request, legacyQuantity = parseRequest(rawRequest, currentRevision(loaded))
		if not request then
			return { ok = false, code = "InvalidRequest", revision = currentRevision(loaded) }
		end
		local count = string.format("%.0f", request.expectedUpgradeCount + 0)
		local gold = string.format("%.0f", request.expectedGoldCost + 0)
		local signature = `count={count};gold={gold}`
		if legacyQuantity ~= nil then
			signature ..= `;quantity={string.format("%.0f", legacyQuantity + 0)}`
		end
		return DataService.Transact(player, {
			id = request.requestId,
			expectedRevision = request.expectedRevision,
			operation = "Base.Expand",
			signature = signature,
		}, function(draft: Types.PlayerDoc): Types.TransactionOutcome
			if legacyQuantity ~= nil then
				return { ok = false, code = "InvalidRequest" }
			end
			-- Do not let displacement, reset, or missing models rewrite a committed retry.
			local accessProblem = if checkAccess then checkAccess(player, draft) else nil
			if accessProblem then
				return { ok = false, code = accessProblem }
			end
			local status, statusError = readStatus(draft)
			if not status then
				return { ok = false, code = statusError or "InvalidBaseState" }
			end
			local base = draft.base
			local previousCount = base.buildSlotUpgrades
			if previousCount ~= request.expectedUpgradeCount then
				return { ok = false, code = "UpgradeCountChanged" }
			end
			if status.unlockedShrineSlots >= status.maxShrineSlots then
				return { ok = false, code = "MaxBaseSlots" }
			end
			local nextCount = request.expectedUpgradeCount + 1
			local cost = Bases.buildSlotUpgradeCosts[nextCount]
			if not cost then
				return { ok = false, code = "InvalidExpansionConfiguration" }
			end
			if request.expectedGoldCost ~= cost then
				return { ok = false, code = "PriceChanged" }
			end
			-- A saved expansion must unlock a usable marker on the caller's current island.
			local nextSlot = status.unlockedShrineSlots + 1
			local slotProblem = if checkSlot then checkSlot(player, nextSlot) else nil
			if slotProblem then
				return { ok = false, code = slotProblem }
			end
			if draft.currency.gold < cost then
				return { ok = false, code = "InsufficientGold" }
			end
			draft.currency.gold -= cost
			base.buildSlotUpgrades = nextCount
			local expanded = BaseState.GetStatus(base)
			if not expanded or expanded.unlockedShrineSlots ~= nextSlot then
				return { ok = false, code = "InvalidExpansionConfiguration" }
			end
			-- Only empty build capacity changed: no production inputs or accounting cursors move.
			return {
				ok = true,
				values = {
					previousUpgradeCount = request.expectedUpgradeCount,
					upgradeCount = nextCount,
					unlockedShrineSlots = expanded.unlockedShrineSlots,
					maxShrineSlots = expanded.maxShrineSlots,
					goldSpent = cost,
				},
			}
		end)
	end

	return api
end

return table.freeze(BaseExpansionPurchase)
