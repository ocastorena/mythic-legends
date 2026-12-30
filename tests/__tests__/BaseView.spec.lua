--!strict
-- ServerStorage/Tests/__tests__/BaseView.spec

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Types = require(ReplicatedStorage.Shared.Types)
local BaseView = require(ServerScriptService.Services.BaseService.BaseView)
local ShrineConstruction = require(ServerScriptService.Services.BaseService.ShrineConstruction)
local BaseExpansionPurchase =
	require(ServerScriptService.Services.BaseService.BaseExpansionPurchase)
local CraftingJobs = require(ServerScriptService.Services.CraftingService.CraftingJobs)
local ProfileSchema = require(ServerScriptService.Services.DataService.ProfileSchema)
local Transactions = require(ServerScriptService.Services.DataService.Transactions)
local PlayerDataTemplate = require(ServerStorage.Databases.PlayerDataTemplate)

local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
local SHRINES =
	{ "air_shrine", "dark_shrine", "earth_shrine", "fire_shrine", "light_shrine", "water_shrine" }
local MATERIALS = {
	"air_material",
	"dark_material",
	"earth_material",
	"fire_material",
	"light_material",
	"water_material",
}
local GOLD = { 10_000, 50_000, 500_000 }

local function copy<T>(value: T): T
	return (HttpService:JSONDecode(HttpService:JSONEncode(value)) :: unknown) :: T
end

local function shrine(id: string, slot: number): Types.ShrineRecord
	return {
		id = id,
		shrineId = "fire_shrine",
		buildSlotId = slot,
		level = 1,
		stored = 123,
		progress = 0.5,
		newWork = 0.25,
		workerIdsBySlot = {},
	}
end

local function fixture(
	saved: Types.PlayerDoc?,
	prepareDue: boolean?,
	isAvailable: ((string) -> boolean)?
)
	local data = saved or copy(PlayerDataTemplate)
	if not saved then
		assert(ProfileSchema.Prepare(data, function()
			return "base_station"
		end, 0))
		data.currency.gold = 1_000_000
		for _, materialId in MATERIALS do
			data.materials[materialId] = { total = 1_000 }
		end
	end
	local player = (table.freeze({ UserId = 1001 }) :: unknown) :: Player
	local state = { loaded = true, reads = 0, transactions = 0, ids = 0, loads = 0, saves = 0 }
	local source = {
		GetLoadedData = function(caller: Player): Types.PlayerDoc?
			expect(caller).toBe(player)
			state.reads += 1
			return if state.loaded then data else nil
		end,
		Transact = function(
			_caller: Player,
			request: Types.TransactionRequest,
			mutation: (Types.PlayerDoc, number) -> Types.TransactionOutcome
		): Types.TransactionResult
			state.transactions += 1
			return Transactions.Run(data, request, function(draft)
				local now = if prepareDue then 2 else 0
				if prepareDue then
					local settled = CraftingJobs.new().SettleDueToDraft(draft, now)
					if not settled.ok then
						return settled
					end
				end
				return mutation(draft, now)
			end, function()
				return true
			end)
		end,
		Load = function()
			state.loads += 1
			error("Base views must not load profiles")
		end,
		SaveNow = function()
			state.saves += 1
			error("Base views must not save profiles")
		end,
	}
	-- Exercise all six catalogue quotes independently of the authored place by default.
	local available = isAvailable or function(_shrineId: string)
		return true
	end
	return {
		data = data,
		player = player,
		state = state,
		api = BaseView.new(source, nil, available),
		build = ShrineConstruction.new(source, function()
			state.ids += 1
			return `new_shrine_{state.ids}`
		end, nil, nil, available),
		expand = BaseExpansionPurchase.new(source),
	}
end

local function getView(api: { Get: (Player) -> Types.BaseViewResult }, player: Player)
	local result = api.Get(player)
	assert(result.ok, `Expected Base view, got {tostring(result.code)}`)
	return (assert(result.view, "Expected Base projection"))
end

local function buildRequest(offer: Types.ShrineBuildOffer): Types.BuildShrineRequest
	return {
		requestId = "0:build",
		expectedRevision = 0,
		shrineId = offer.shrineId,
		expectedMaterialId = offer.materialId,
		expectedMaterialQuantity = offer.materialQuantity,
	}
end

local function expandRequest(
	offer: Types.BaseExpansionOffer,
	revision: number
): Types.ExpandBaseRequest
	return {
		requestId = `{revision}:expand`,
		expectedRevision = revision,
		expectedUpgradeCount = offer.expectedUpgradeCount,
		expectedGoldCost = offer.goldCost,
	}
end

describe("BaseView", function()
	it(
		"offers only released Shrines while retaining the exact occupied slot and worker earnings",
		function()
			local f = fixture(nil, nil, function(id)
				return id ~= "light_shrine" and id ~= "dark_shrine"
			end)
			local retained = shrine("retained", 1)
			retained.shrineId = "light_shrine"
			retained.workerIdsBySlot = { ["1"] = "worker" }
			f.data.base.shrines = { retained = retained }
			f.data.mythlings.worker = {
				typeId = "mythling_0013",
				variantId = "regular",
				claimedAt = 0,
				level = 51,
				xp = 123,
				pendingXp = 0,
			}
			local before = copy(f.data)
			local view = getView(f.api, f.player)
			local ids = {}
			for _, offer in view.buildOffers do
				table.insert(ids, offer.shrineId)
				expect(offer.buildCode).toBe("BaseFull")
			end
			expect(ids).toEqual({ "air_shrine", "earth_shrine", "fire_shrine", "water_shrine" })
			expect(view.status.usedShrineSlots).toBe(1)
			expect(view.shrines).toEqual({
				{
					id = "retained",
					shrineId = "light_shrine",
					buildSlotId = 1,
					level = 1,
					stored = 123,
					workerCount = 1,
					yieldPerHour = 18,
				},
			})
			expect(f.data).toEqual(before)
		end
	)

	it("keeps Base management usable when no Shrines are ready", function()
		local f = fixture(nil, nil, function()
			return false
		end)
		local view = getView(f.api, f.player)
		expect(view.buildOffers).toEqual({})
		expect(view.status.usedShrineSlots).toBe(0)
		expect(view.expansion).toBeDefined()
	end)

	it("rechecks availability after a valid quote and preserves that rejection on retry", function()
		local ready = true
		local f = fixture(nil, nil, function(id)
			return ready and id == "water_shrine"
		end)
		local offer = getView(f.api, f.player).buildOffers[1]
		expect(offer.canBuild).toBe(true)
		local request = buildRequest(offer)
		local before = copy(f.data.materials)
		ready = false
		expect(f.build.Build(f.player, request)).toEqual({
			ok = false,
			code = "ShrineUnavailable",
			revision = 1,
		})
		ready = true
		expect(f.build.Build(f.player, request)).toEqual({
			ok = false,
			code = "ShrineUnavailable",
			revision = 1,
			replayed = true,
		})
		expect(f.data.base.shrines).toEqual({})
		expect(f.data.materials).toEqual(before)
		expect(f.state.ids).toBe(0)
	end)

	it("returns six sorted Material quotes and a detached Gold expansion without writes", function()
		local f = fixture()
		local raw = f.data :: any
		raw.secret, raw.base.secret, raw.base.craftingStation.secret = "profile", "base", "station"
		local before = copy(f.data)
		local result = f.api.Get(f.player)
		local view = assert(result.view, "Expected view")
		local expansion = assert(view.expansion, "Expected initial expansion")
		expect(result).toEqual({ ok = true, revision = 0, view = view })
		expect(view).toEqual({
			status = {
				usedShrineSlots = 0,
				unlockedShrineSlots = 1,
				maxShrineSlots = 2,
				craftingStation = {
					id = "base_station",
					craftingStationId = "basic_crafting_station",
				},
			},
			buildSlotUpgradeCount = 0,
			shrines = {},
			buildOffers = view.buildOffers,
			expansion = expansion,
		})
		expect(#view.buildOffers).toBe(6)
		for index, offer in view.buildOffers do
			expect(offer).toEqual({
				shrineId = SHRINES[index],
				materialId = MATERIALS[index],
				materialQuantity = 10,
				ownedQuantity = 1_000,
				canBuild = true,
			})
			local other = fixture(copy(f.data))
			local built = other.build.Build(other.player, buildRequest(offer))
			expect(built.ok).toBe(true)
			expect(assert(built.values).buildSlotId).toBe(1)
			expect(other.state.ids).toBe(1)
		end
		expect(expansion).toEqual({
			expectedUpgradeCount = 0,
			goldCost = 10_000,
			ownedGold = 1_000_000,
			nextUnlockedSlots = 2,
			canPurchase = true,
		})
		expect(f.data).toEqual(before)
		expect(f.state).toEqual({
			loaded = true,
			reads = 1,
			transactions = 0,
			ids = 0,
			loads = 0,
			saves = 0,
		})
	end)

	it("quotes only the second island in each available pair and hides later offers", function()
		for pair, price in GOLD do
			local f = fixture()
			local count = (pair - 1) * 2
			f.data.base.buildSlotUpgrades = count
			local before = copy(f.data)
			local result = f.api.Get(f.player)
			local view = assert(result.view, "Expected Base view")
			local offer = assert(view.expansion, "Expected next expansion")
			expect(result.revision).toBe(0)
			expect(view.buildSlotUpgradeCount).toBe(count)
			expect(view.status.unlockedShrineSlots).toBe(count + 1)
			expect(view.status.maxShrineSlots).toBe(count + 2)
			expect(view.status.usedShrineSlots).toBe(0)
			expect(offer.expectedUpgradeCount).toBe(count)
			expect(offer.goldCost).toBe(price)
			expect(offer.ownedGold).toBe(1_000_000)
			expect(offer.nextUnlockedSlots).toBe(count + 2)
			expect(offer.canPurchase).toBe(true)
			for _, build in view.buildOffers do
				expect(build.ownedQuantity).toBe(1_000)
			end
			expect(f.data).toEqual(before)
			expect(f.expand.Expand(f.player, expandRequest(offer, result.revision)).ok).toBe(true)
			local purchased = copy(f.data)
			local full = getView(f.api, f.player)
			expect(full.buildSlotUpgradeCount).toBe(count + 1)
			expect(full.status.unlockedShrineSlots).toBe(count + 2)
			expect(full.expansion).toBeNil()
			expect(full.expansionCode).toBe("MaxBaseSlots")
			for _, build in full.buildOffers do
				expect(build.canBuild).toBe(true)
			end
			expect(f.state.transactions).toBe(1)
			expect(f.state.ids).toBe(0)
			expect(f.data).toEqual(purchased)
		end
	end)

	it(
		"sorts duplicate-element Shrines by build slot and excludes the permanent station from capacity",
		function()
			local f = fixture()
			f.data.base.buildSlotUpgrades = 1
			f.data.base.shrines = { alpha = shrine("alpha", 2), zeta = shrine("zeta", 1) }
			local owned = assert(f.data.base.shrines, "Expected duplicate-element layout")
			f.data.mythlings.retained_worker = {
				typeId = "mythling_0001",
				variantId = "retained_variant",
				claimedAt = 0,
				level = 51,
				xp = 1,
				pendingXp = 0,
			}
			local raw = owned.alpha :: any
			raw.secret, raw.workerIdsBySlot["1"] = "private-shrine", "retained_worker"
			local before = copy(f.data)
			local view = getView(f.api, f.player)
			expect(view.shrines).toEqual({
				{
					id = "zeta",
					shrineId = "fire_shrine",
					buildSlotId = 1,
					level = 1,
					stored = 123,
					workerCount = 0,
					yieldPerHour = 0,
				},
				{
					id = "alpha",
					shrineId = "fire_shrine",
					buildSlotId = 2,
					level = 1,
					stored = 123,
					workerCount = 1,
					yieldPerHour = 18,
				},
			})
			expect(view.status.usedShrineSlots).toBe(2)
			for index, offer in view.buildOffers do
				expect(offer).toEqual({
					shrineId = SHRINES[index],
					materialId = MATERIALS[index],
					materialQuantity = 10,
					ownedQuantity = 1_000,
					canBuild = false,
					buildCode = "BaseFull",
				})
				local other = fixture(copy(f.data))
				expect(other.build.Build(other.player, buildRequest(offer)).code).toBe("BaseFull")
				expect(other.state.ids).toBe(0)
			end
			expect(view.expansion).toBeNil()
			expect(view.expansionCode).toBe("MaxBaseSlots")
			expect(f.data).toEqual(before)
			f.data.base.buildSlotUpgrades = 2
			local expanded = getView(f.api, f.player)
			for _, offer in expanded.buildOffers do
				expect(offer.canBuild).toBe(true)
			end
			local build = f.build.Build(f.player, buildRequest(expanded.buildOffers[1]))
			expect(build.ok).toBe(true)
			expect(assert(build.values).buildSlotId).toBe(3)
		end
	)

	it("matches mutation eligibility for Gold and collected Materials independently", function()
		for _, enoughGold in { true, false } do
			local f = fixture()
			f.data.base.buildSlotUpgrades = 2
			f.data.currency.gold = if enoughGold then 50_000 else 49_999
			f.data.materials.fire_material = nil
			f.data.base.shrines = { fire = shrine("fire", 1) }
			f.data.craftingJobs = {
				legacy = {
					status = "Active",
					reservations = { equipment = 1, materials = { fire_material = 50 } },
				},
			}
			local before = copy(f.data)
			local view = getView(f.api, f.player)
			local expansion = assert(view.expansion, "Expected Gold quote")
			expect(expansion.canPurchase).toBe(enoughGold)
			expect(expansion.purchaseCode).toBe(if enoughGold then nil else "InsufficientGold")
			local other = fixture(copy(f.data))
			local purchase = other.expand.Expand(other.player, expandRequest(expansion, 0))
			expect(purchase.ok).toBe(enoughGold)
			expect(purchase.code).toBe(expansion.purchaseCode)
			for _, offer in view.buildOffers do
				-- Neither stored output nor a crafting refund is collected stock.
				if offer.materialId == "fire_material" then
					expect(offer.ownedQuantity).toBe(0)
					expect(offer.canBuild).toBe(false)
					expect(offer.buildCode).toBe("InsufficientMaterials")
				else
					expect(offer.canBuild).toBe(true)
				end
				local builder = fixture(copy(f.data))
				local result = builder.build.Build(builder.player, buildRequest(offer))
				expect(result.ok).toBe(offer.canBuild)
				expect(result.code).toBe(offer.buildCode)
			end
			expect(f.data).toEqual(before)
			expect(f.state.transactions + f.state.ids + f.state.loads + f.state.saves).toBe(0)
		end
	end)

	it(
		"allows retained over-cap holdings while reporting only owned ingredients and preserving reservations",
		function()
			local f = fixture()
			f.data.materials.retained_legacy_material = { total = 50_000 }
			f.data.craftingJobs = {
				legacy = {
					status = "Active",
					reservations = { equipment = 1, materials = { water_material = 5 } },
				},
			}
			local before = copy(f.data)
			local view = getView(f.api, f.player)
			local expansion = assert(view.expansion, "Expected retained-holdings quote")
			expect(expansion.canPurchase).toBe(true)
			for _, ingredient in view.buildOffers do
				expect(ingredient.ownedQuantity).toBe(1_000)
			end
			expect(f.data).toEqual(before)
			local other = fixture(copy(f.data))
			expect(other.expand.Expand(other.player, expandRequest(expansion, 0)).ok).toBe(true)
			expect(other.data.materials.retained_legacy_material).toEqual({ total = 50_000 })
			expect(other.data.craftingJobs).toEqual(before.craftingJobs)
			expect(f.state.transactions + f.state.ids).toBe(0)
		end
	)

	it(
		"returns detached nested station, Shrine and ingredient rows without exposing private state",
		function()
			local f = fixture()
			f.data.base.shrines = { selected = shrine("selected", 1) }
			local before = copy(f.data)
			local view = getView(f.api, f.player)
			local original = copy(view)
			local expansion = assert(view.expansion, "Expected expansion")
			pcall(function()
				view.status.craftingStation.id = "tampered"
			end)
			pcall(function()
				view.shrines[1].level = 3
			end)
			pcall(function()
				view.buildOffers[1].materialQuantity = 0
			end)
			pcall(function()
				expansion.ownedGold = 0
			end)
			pcall(function()
				view.buildOffers[1] = view.buildOffers[2]
			end)
			expect(f.data).toEqual(before)
			expect(getView(f.api, f.player)).toEqual(original)
			expect(f.state.transactions + f.state.ids + f.state.loads + f.state.saves).toBe(0)
		end
	)

	it(
		"ignores refund capacity for a Gold unlock and leaves due-job settlement to authoritative preparation",
		function()
			local f = fixture()
			f.data.craftingJobs = {
				due = {
					status = "Active",
					reservations = { equipment = 1, materials = { fire_material = 12_000 } },
					receipt = {
						version = 1,
						recipeId = "retired_recipe",
						stationId = "base_station",
						craftingStationId = "basic_crafting_station",
						startedAt = 0,
						completesAt = 1,
						result = {
							definitionId = "elemental_sword",
							finishId = "fire",
							quantity = 1,
							instanceIds = { "due_output" },
						},
						paid = { gold = 50, materials = { fire_material = 12_000 } },
					},
				},
			}
			local before = copy(f.data)
			local view = getView(f.api, f.player)
			local expansion = assert(view.expansion, "Expected Gold quote")
			expect(expansion.canPurchase).toBe(true)
			expect(f.data).toEqual(before)
			expect(f.data.equipment.due_output).toBeNil()
			expect(f.state.transactions + f.state.ids).toBe(0)
			-- Only the mutation runs shared due-job preparation.
			local transaction = fixture(copy(f.data), true)
			expect(transaction.expand.Expand(transaction.player, expandRequest(expansion, 0)).ok).toBe(
				true
			)
			expect(transaction.data.equipment.due_output).toEqual({
				definitionId = "elemental_sword_shield",
				finishId = "fire",
			})
			local jobs = assert(transaction.data.craftingJobs, "Expected settled receipt")
			expect(jobs.due.status).toBe("Completed")
			expect(jobs.due.reservations).toEqual({ equipment = 0, materials = {} })
			expect(f.data).toEqual(before)
		end
	)

	it(
		"fails the whole view for unavailable profiles or malformed revision, schema, Base and resources",
		function()
			local cases: { { code: string, revision: number, change: (any) -> () } } = {
				{
					code = "InvalidTransaction",
					revision = -1,
					change = function(data)
						data.transactions = { revision = 0.5, receipts = {} }
					end,
				},
				{
					code = "UnsupportedVersion",
					revision = 0,
					change = function(data)
						data.version = 6
					end,
				},
				{
					code = "InvalidBaseState",
					revision = 0,
					change = function(data)
						data.base = false
					end,
				},
				{
					code = "InvalidBaseState",
					revision = 0,
					change = function(data)
						data.base.craftingStation = nil
					end,
				},
				{
					code = "InvalidBaseState",
					revision = 0,
					change = function(data)
						data.base.buildSlotUpgrades = 6
					end,
				},
				{
					code = "InvalidBaseState",
					revision = 0,
					change = function(data)
						data.base.shrines =
							{ first = shrine("first", 1), second = shrine("second", 1) }
					end,
				},
				{
					code = "InvalidAssignment",
					revision = 0,
					change = function(data)
						data.base.shrines = { selected = shrine("selected", 1) }
						data.base.shrines.selected.workerIdsBySlot = { ["1"] = "missing" }
					end,
				},
				{
					code = "InvalidCurrency",
					revision = 0,
					change = function(data)
						data.currency.gold = "100"
					end,
				},
				{
					code = "InvalidInventoryState",
					revision = 0,
					change = function(data)
						data.materials.fire_material.total = -1
					end,
				},
				{
					code = "InvalidReservations",
					revision = 0,
					change = function(data)
						data.craftingJobs = {
							legacy = {
								status = "Active",
								reservations = { equipment = -1, materials = {} },
							},
						}
					end,
				},
			}
			for _, case in cases do
				local f = fixture()
				case.change(f.data)
				local before = copy(f.data)
				expect(f.api.Get(f.player)).toEqual({
					ok = false,
					code = case.code,
					revision = case.revision,
				})
				expect(f.data).toEqual(before)
				expect(f.state.transactions + f.state.ids + f.state.loads + f.state.saves).toBe(0)
			end
			local f = fixture()
			f.state.loaded = false
			expect(f.api.Get(f.player)).toEqual({
				ok = false,
				code = "DataUnavailable",
				revision = 0,
			})
			f.state.loaded = true
			f.data.transactions = nil
			expect(f.api.Get(f.player).revision).toBe(0)
			f.data.base.buildSlotUpgrades = 5
			local raw = f.data :: any
			raw.currency.gold = "bad"
			expect(f.api.Get(f.player)).toEqual({
				ok = false,
				code = "InvalidCurrency",
				revision = 0,
			})
		end
	)
end)
