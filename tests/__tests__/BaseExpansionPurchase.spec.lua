--!strict
-- ServerStorage/Tests/__tests__/BaseExpansionPurchase.spec

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Types = require(ReplicatedStorage.Shared.Types)
local BaseExpansionPurchase =
	require(ServerScriptService.Services.BaseService.BaseExpansionPurchase)
local BaseState = require(ServerScriptService.Shared.BaseState)
local InventoryCapacity = require(ServerScriptService.Shared.InventoryCapacity)
local ProfileSchema = require(ServerScriptService.Services.DataService.ProfileSchema)
local Transactions = require(ServerScriptService.Services.DataService.Transactions)
local PlayerDataTemplate = require(ServerStorage.Databases.PlayerDataTemplate)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it
local MATERIALS = {
	"fire_material",
	"water_material",
	"earth_material",
	"air_material",
	"light_material",
	"dark_material",
}
local GOLD_COSTS = { 10_000, 10_000, 50_000, 150_000, 500_000 }

local function copy<T>(value: T): T
	return (HttpService:JSONDecode(HttpService:JSONEncode(value)) :: unknown) :: T
end

local function gameplay(data: Types.PlayerDoc): Types.PlayerDoc
	local result = copy(data)
	result.transactions = nil
	return result
end

local function profile(upgrades: number?): Types.PlayerDoc
	local data = copy(PlayerDataTemplate)
	local prepared, problem = ProfileSchema.Prepare(data, function()
		return "expansion_station"
	end, 0)
	assert(prepared, `[BaseExpansionPurchase.spec] Fixture preparation failed: {tostring(problem)}`)
	data.currency.gold = 710_000
	for _, materialId in MATERIALS do
		data.materials[materialId] = { total = 500 }
	end
	data.mythlings = {
		first = {
			typeId = "mythling_0001",
			variantId = "regular",
			claimedAt = 10,
			level = 6,
			xp = 100,
			pendingXp = 0.5,
		},
		second = {
			typeId = "mythling_0002",
			variantId = "regular",
			claimedAt = 20,
			level = 40,
			xp = 25,
			pendingXp = 0.25,
		},
	}
	data.base.buildSlotUpgrades = upgrades or 0
	data.base.shrines = {
		first = {
			id = "first",
			shrineId = "fire_shrine",
			buildSlotId = 1,
			level = 1,
			stored = 100,
			progress = 0.5,
			newWork = 0.01,
			workerIdsBySlot = { ["1"] = "first" },
		},
		second = if upgrades and upgrades > 0
			then {
				id = "second",
				shrineId = "fire_shrine",
				buildSlotId = 2,
				level = 1,
				stored = 200,
				progress = 0.25,
				newWork = 0.02,
				workerIdsBySlot = { ["1"] = "second" },
			}
			else nil,
	}
	return data
end

local function expand(revision: number, token: string, purchased: number?): Types.ExpandBaseRequest
	local count = purchased or 0
	return {
		requestId = `{revision}:{token}`,
		expectedRevision = revision,
		expectedUpgradeCount = count,
		expectedGoldCost = GOLD_COSTS[count + 1] or 500_000,
	}
end

local function fixture(firstProfile: Types.PlayerDoc?, checkSlot: ((Player, number) -> string?)?)
	local first = (table.freeze({ UserId = 1001 }) :: unknown) :: Player
	local second = (table.freeze({ UserId = 1002 }) :: unknown) :: Player
	local profiles: { [Player]: Types.PlayerDoc } =
		{ [first] = firstProfile or profile(), [second] = profile() }
	local state = {
		active = true,
		available = true,
		loseSessionAfterCallback = false,
		transactionCalls = 0,
		callbackCalls = 0,
		operations = {} :: { string },
	}
	local dataSource: BaseExpansionPurchase.DataSource = {
		GetLoadedData = function(player: Player): Types.PlayerDoc?
			return if state.active and state.available then profiles[player] else nil
		end,
		Transact = function(player, request, mutate)
			state.transactionCalls += 1
			table.insert(state.operations, request.operation)
			local data = profiles[player]
			if not data or not state.available then
				return { ok = false, code = "DataUnavailable", revision = 0 }
			end
			return Transactions.Run(data, request, function(draft)
				state.callbackCalls += 1
				local result = mutate(draft, 0)
				if state.loseSessionAfterCallback then
					state.active = false
				end
				return result
			end, function()
				return state.active
			end)
		end,
	}
	return {
		first = first,
		second = second,
		profiles = profiles,
		state = state,
		api = BaseExpansionPurchase.new(dataSource, nil, checkSlot),
	}
end

describe("BaseExpansionPurchase", function()
	it(
		"charges only for the second island in each available pair and rejects hidden slots",
		function()
			for _, count in { 0, 2, 4 } do
				local f = fixture(profile(count))
				local data = f.profiles[f.first]
				data.materials = {}
				local price = GOLD_COSTS[count + 1]
				data.currency.gold = price
				local maximum = count + 2
				expect(f.api.Expand(f.first, expand(0, "unlock", count))).toEqual({
					ok = true,
					revision = 1,
					values = {
						previousUpgradeCount = count,
						upgradeCount = count + 1,
						unlockedShrineSlots = maximum,
						maxShrineSlots = maximum,
						goldSpent = price,
					},
				})
				expect(data.base.buildSlotUpgrades).toBe(count + 1)
				local status = assert(BaseState.GetStatus(data.base))
				expect(status.unlockedShrineSlots).toBe(maximum)
				expect(status.usedShrineSlots).toBe(if count == 0 then 1 else 2)
				expect(data.currency.gold).toBe(0)
				expect(data.materials).toEqual({})
				expect(f.state.operations).toEqual({ "Base.Expand" })
				-- Even a fully funded request with the next configured price cannot skip a stage.
				data.currency.gold = 500_000
				local before = gameplay(data)
				expect(f.api.Expand(f.first, expand(1, "maximum", count + 1)).code).toBe(
					"MaxBaseSlots"
				)
				expect(gameplay(data)).toEqual(before)
			end
		end
	)

	it("allows expansion on empty and duplicate-element layouts outside the Station", function()
		for _, count in { 0, 2 } do
			local f = fixture(profile(count))
			local data = f.profiles[f.first]
			if count == 0 then
				data.base.shrines = {}
			end
			local station = data.base.craftingStation
			local before = copy(data.base.shrines)
			expect(f.api.Expand(f.first, expand(0, "layout", count)).ok).toBe(true)
			expect(data.base.shrines).toEqual(before)
			expect(data.base.craftingStation).toBe(station)
			local status = assert(BaseState.GetStatus(data.base))
			expect(status.usedShrineSlots).toBe(count)
			expect(status.unlockedShrineSlots).toBe(count + 2)
			local slot = BaseState.GetLowestFreeShrineSlot(data.base)
			expect(slot).toBe(count + 1)
		end
	end)

	it("rejects skipped or stale upgrade counts and a stale Gold price", function()
		for _, failure in { "skip", "old", "gold" } do
			local f = fixture()
			local data = f.profiles[f.first]
			local request = expand(0, "stale")
			local code = "PriceChanged"
			if failure == "skip" then
				request.expectedUpgradeCount = 1
				code = "UpgradeCountChanged"
			elseif failure == "old" then
				data.base.buildSlotUpgrades = 1
				code = "UpgradeCountChanged"
			else
				request.expectedGoldCost -= 1
			end
			local before = gameplay(data)
			expect(f.api.Expand(f.first, request).code).toBe(code)
			expect(gameplay(data)).toEqual(before)
		end
	end)

	it("quotes the next Gold cost without requiring Materials or free Inventory space", function()
		local data = profile()
		data.materials = {}
		data.currency.gold = 9_999
		local before = copy(data)
		local offer = BaseExpansionPurchase.ReadOffer(data)
		expect(offer).toEqual({
			expectedUpgradeCount = 0,
			nextUnlockedSlots = 2,
			goldCost = 10_000,
			ownedGold = 9_999,
			canPurchase = false,
			purchaseCode = "InsufficientGold",
		})
		expect(data).toEqual(before)
		data.currency.gold = 10_000
		local funded = BaseExpansionPurchase.ReadOffer(data)
		expect(funded and funded.canPurchase).toBe(true)
	end)

	it("leaves all collected Materials and active refund reservations untouched", function()
		local f = fixture()
		local data = f.profiles[f.first]
		data.craftingJobs = {
			active = {
				status = "Active",
				reservations = {
					equipment = 1,
					materials = { fire_material = 50, water_material = 25 },
				},
			},
			completed = {
				status = "Completed",
				reservations = { equipment = 1, materials = { fire_material = 10_000 } },
			},
		}
		local jobs = data.craftingJobs
		local before = copy(jobs)
		expect(f.api.Expand(f.first, expand(0, "reserved")).ok).toBe(true)
		expect(data.materials.fire_material.total).toBe(500)
		expect(data.materials.water_material.total).toBe(500)
		expect(data.craftingJobs).toBe(jobs)
		expect(data.craftingJobs).toEqual(before)
	end)

	it("replays old mixed-payment receipts without accepting fresh mixed quotes", function()
		local f = fixture()
		local data = f.profiles[f.first]
		local oldRequest = {
			requestId = "0:previous",
			expectedRevision = 0,
			expectedUpgradeCount = 0,
			expectedGoldCost = 10_000,
			expectedMaterialQuantity = 50,
		}
		local result = Transactions.Run(data, {
			id = oldRequest.requestId,
			expectedRevision = 0,
			operation = "Base.Expand",
			signature = "count=0;gold=10000;quantity=50",
		}, function(draft)
			draft.base.buildSlotUpgrades = 1
			draft.currency.gold -= 10_000
			for _, materialId in MATERIALS do
				draft.materials[materialId].total -= 50
			end
			return { ok = true, values = { goldSpent = 10_000, materialsSpentPerType = 50 } }
		end, function()
			return true
		end)
		local before = copy(data)
		local replay = f.api.Expand(f.first, oldRequest)
		expect(replay.replayed).toBe(true)
		expect(replay.values).toEqual(result.values)
		expect(f.api.Expand(f.first, expand(0, "previous")).code).toBe("RequestConflict")
		oldRequest.expectedMaterialQuantity = 49
		expect(f.api.Expand(f.first, oldRequest).code).toBe("RequestConflict")
		oldRequest.expectedRevision = 1
		oldRequest.requestId = "1:legacy"
		expect(f.api.Expand(f.first, oldRequest).code).toBe("InvalidRequest")
		expect(f.state.callbackCalls).toBe(0)
		expect(data).toEqual(before)
	end)

	it(
		"rejects insufficient Gold or malformed payment state without changing any purchase inputs",
		function()
			for _, failure in
				{
					"poor",
					"currency",
					"material",
					"reservation",
					"base",
					"upgrade",
					"station",
					"version",
				}
			do
				local f = fixture()
				local data = f.profiles[f.first]
				if failure == "poor" then
					data.currency.gold = 9_999
				elseif failure == "currency" then
					data.currency.gold = -1
				elseif failure == "material" then
					data.materials.fire_material.total = -1
				elseif failure == "reservation" then
					data.craftingJobs = {
						active = {
							status = "Active",
							reservations = { equipment = 1, materials = { fire_material = -1 } },
						},
					}
				elseif failure == "base" then
					data.base.buildSlotUpgrades = -1
				elseif failure == "upgrade" then
					data.inventoryUpgrades = { materials = -1 }
				elseif failure == "version" then
					data.version = 3
				else
					data.base.craftingStation = nil
				end
				local before = gameplay(data)
				local result = f.api.Expand(f.first, expand(0, "bad-payment"))
				expect(result.ok).toBe(false)
				if failure == "poor" then
					expect(result.code).toBe("InsufficientGold")
				elseif failure == "currency" then
					expect(result.code).toBe("InvalidCurrency")
				elseif failure == "version" then
					expect(result.code).toBe("UnsupportedVersion")
				end
				expect(gameplay(data)).toEqual(before)
			end
		end
	)

	it("can unlock a slot while retaining legacy over-capacity holdings", function()
		local f = fixture()
		local data = f.profiles[f.first]
		data.materials.retained_legacy = { total = 13_000 }
		expect(InventoryCapacity.GetUsage(data, "materials")).toEqual({ used = 160, limit = 12 })
		expect(f.api.Expand(f.first, expand(0, "retained-overflow")).ok).toBe(true)
		expect(data.materials.retained_legacy.total).toBe(13_000)
		expect(data.base.buildSlotUpgrades).toBe(1)
		for _, materialId in MATERIALS do
			expect(data.materials[materialId].total).toBe(500)
		end
	end)

	it("rejects malformed request envelopes before entering a transaction", function()
		local invalid: { any } = { false, "purchase", setmetatable(expand(0, "meta"), {}) }
		for _, field in
			{
				"requestId",
				"expectedRevision",
				"expectedUpgradeCount",
				"expectedGoldCost",
			}
		do
			local request: any = expand(0, "missing")
			request[field] = nil
			table.insert(invalid, request)
		end
		for _, field in
			{
				"player",
				"gold",
				"materials",
				"materialId",
				"expectedMaterialQuantity",
				"upgradeCount",
				"unlockedShrineSlots",
				"signature",
				"operation",
			}
		do
			local request: any = expand(0, "extra")
			request[field] = 1
			table.insert(invalid, request)
		end
		for _, field in
			{
				"expectedRevision",
				"expectedUpgradeCount",
				"expectedGoldCost",
			}
		do
			for _, value in { -1, 0.5, math.huge, 0 / 0, 2 ^ 53, "1" } do
				local request: any = expand(0, "number")
				request[field] = value
				table.insert(invalid, request)
			end
		end
		for _, request in invalid do
			local f = fixture()
			local before = copy(f.profiles[f.first])
			expect(f.api.Expand(f.first, request).code).toBe("InvalidRequest")
			expect(f.profiles[f.first]).toEqual(before)
			expect(f.state.transactionCalls).toBe(0)
		end
	end)

	it("checks the next slot before spending and leaves recorded results unchanged", function()
		local missing = true
		local checked = {}
		local f = fixture(nil, function(player, slot)
			table.insert(checked, { player.UserId, slot })
			return if missing then "ShrineUnavailable" else nil
		end)
		local data = f.profiles[f.first]
		local before = gameplay(data)
		local request = expand(0, "missing")
		local denied = f.api.Expand(f.first, request)
		expect(denied.ok).toBe(false)
		expect(denied.code).toBe("ShrineUnavailable")
		expect(gameplay(data)).toEqual(before)

		missing = false
		expect(f.api.Expand(f.first, request).replayed).toBe(true)
		local repaired = expand(denied.revision, "repaired")
		local success = f.api.Expand(f.first, repaired)
		expect(success.ok).toBe(true)
		local after = gameplay(data)
		missing = true
		expect(f.api.Expand(f.first, repaired).replayed).toBe(true)
		expect(f.api.Expand(f.first, expand(success.revision, "hidden", 1)).code).toBe(
			"MaxBaseSlots"
		)
		expect(gameplay(data)).toEqual(after)
		expect(checked).toEqual({ { 1001, 2 }, { 1001, 2 } })
	end)

	it("replays the original purchase without charging or unlocking another slot", function()
		local f = fixture()
		local request = expand(0, "retry")
		local result = f.api.Expand(f.first, request)
		expect(result.ok).toBe(true)
		local after = copy(f.profiles[f.first])
		expect(f.api.Expand(f.first, request)).toEqual({
			ok = true,
			revision = 1,
			values = result.values,
			replayed = true,
		})
		expect(f.profiles[f.first]).toEqual(after)
		expect(f.state.callbackCalls).toBe(1)
	end)

	it("binds all quote fields exactly, including adjacent large safe integers", function()
		local f = fixture()
		expect(f.api.Expand(f.first, expand(0, "binding")).ok).toBe(true)
		local after = copy(f.profiles[f.first])
		for _, field in { "expectedUpgradeCount", "expectedGoldCost" } do
			local changed: any = expand(0, "binding")
			changed[field] += 1
			expect(f.api.Expand(f.first, changed).code).toBe("RequestConflict")
			local large = fixture()
			local request: any = expand(0, "large")
			request[field] = 2 ^ 52
			expect(large.api.Expand(large.first, request).ok).toBe(false)
			request[field] += 1
			expect(large.api.Expand(large.first, request).code).toBe("RequestConflict")
			expect(large.state.callbackCalls).toBe(1)
		end
		expect(f.profiles[f.first]).toEqual(after)
		expect(f.state.callbackCalls).toBe(1)
	end)

	it(
		"retains a rejected quote receipt after sufficient funds make a later purchase valid",
		function()
			local f = fixture()
			local data = f.profiles[f.first]
			data.currency.gold = 9_999
			local request = expand(0, "poor")
			expect(f.api.Expand(f.first, request).code).toBe("InsufficientGold")
			data.currency.gold = 10_000
			expect(f.api.Expand(f.first, expand(1, "funded")).ok).toBe(true)
			local after = copy(data)
			expect(f.api.Expand(f.first, request)).toEqual({
				ok = false,
				code = "InsufficientGold",
				revision = 1,
				replayed = true,
			})
			expect(data).toEqual(after)
		end
	)

	it(
		"preserves purchased slots and receipts through JSON continuation and Shrine removal",
		function()
			local f = fixture()
			local request = expand(0, "before-save")
			local result = f.api.Expand(f.first, request)
			local saved = copy(f.profiles[f.first])
			-- A persisted layout may be empty; permanent slot purchases do not follow occupancy.
			saved.base.shrines = {}
			local restored = fixture(saved)
			expect(restored.api.Expand(restored.first, request)).toEqual({
				ok = true,
				revision = 1,
				values = result.values,
				replayed = true,
			})
			expect(restored.state.callbackCalls).toBe(0)
			expect(restored.api.Expand(restored.first, expand(1, "next", 1)).code).toBe(
				"MaxBaseSlots"
			)
			local data = restored.profiles[restored.first]
			expect(data.base.buildSlotUpgrades).toBe(1)
			local status = assert(
				BaseState.GetStatus(data.base),
				"[BaseExpansionPurchase.spec] Expected restored Base"
			)
			expect(status.unlockedShrineSlots).toBe(2)
			expect(status.usedShrineSlots).toBe(0)
			expect(data.currency.gold).toBe(700_000)
			for _, materialId in MATERIALS do
				expect(data.materials[materialId].total).toBe(500)
			end
		end
	)

	it("rejects unavailable profiles and stale revisions without trying the purchase", function()
		local f = fixture()
		local before = copy(f.profiles[f.first])
		f.state.available = false
		expect(f.api.Expand(f.first, expand(0, "unavailable")).code).toBe("DataUnavailable")
		expect(f.state.transactionCalls).toBe(0)
		f.state.available = true
		expect(f.api.Expand(f.first, expand(1, "stale")).code).toBe("StaleRevision")
		expect(f.state.callbackCalls).toBe(0)
		expect(f.profiles[f.first]).toEqual(before)
	end)

	it("rolls back Gold, purchased capacity, and receipt on session loss", function()
		local f = fixture()
		local before = copy(f.profiles[f.first])
		f.state.loseSessionAfterCallback = true
		expect(f.api.Expand(f.first, expand(0, "lost-session"))).toEqual({
			ok = false,
			code = "DataUnavailable",
			revision = 0,
		})
		expect(f.profiles[f.first]).toEqual(before)
	end)

	it("isolates the request to the authenticated profile", function()
		local f = fixture()
		local secondBefore = copy(f.profiles[f.second])
		local request = expand(0, "shared-token")
		expect(f.api.Expand(f.first, request).ok).toBe(true)
		expect(f.profiles[f.second]).toEqual(secondBefore)
		local firstAfter = copy(f.profiles[f.first])
		local result = f.api.Expand(f.second, request)
		expect(result.ok).toBe(true)
		expect(result.replayed).toBeNil()
		expect(f.profiles[f.first]).toEqual(firstAfter)
	end)

	it(
		"preserves live identities and all existing accounting without settling production",
		function()
			local f = fixture()
			local data = f.profiles[f.first]
			data.materials.legacy_material = { total = 11 }
			local fire = data.materials.fire_material :: any
			fire.custom = { retained = true }
			local currency = data.currency :: any
			currency.legacyTokens = 17
			local firstWorker = data.mythlings.first :: any
			firstWorker.luck = 77
			firstWorker.traitIds = { "lucky", "insomniac" }
			local before = gameplay(data)
			local base, shrines, station, workers, clock, materials =
				data.base,
				data.base.shrines,
				data.base.craftingStation,
				data.mythlings,
				data.productionClock,
				data.materials
			expect(f.api.Expand(f.first, expand(0, "preserve")).ok).toBe(true)
			local expected = copy(before)
			expected.base.buildSlotUpgrades = 1
			expected.currency.gold -= 10_000
			expect(gameplay(data)).toEqual(expected)
			expect(data.base).toBe(base)
			expect(data.base.shrines).toBe(shrines)
			expect(data.base.craftingStation).toBe(station)
			expect(data.mythlings).toBe(workers)
			expect(data.mythlings.first).toBe(firstWorker)
			expect(data.productionClock).toBe(clock)
			expect(data.materials).toBe(materials)
			expect(data.materials.fire_material).toBe(fire)
			expect(data.currency).toBe(currency)
		end
	)
end)
