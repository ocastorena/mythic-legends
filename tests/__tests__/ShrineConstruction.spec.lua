--!strict
-- ServerStorage/Tests/__tests__/ShrineConstruction.spec

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Bases = require(ReplicatedStorage.Shared.Configurations.Bases)
local Production = require(ReplicatedStorage.Shared.Configurations.Production)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local Types = require(ReplicatedStorage.Shared.Types)
local ShrineConstruction = require(ServerScriptService.Services.BaseService.ShrineConstruction)
local ProfileSchema = require(ServerScriptService.Services.DataService.ProfileSchema)
local ShopCommands = require(ServerScriptService.Services.ShopService.ShopCommands)
local Transactions = require(ServerScriptService.Services.DataService.Transactions)
local PlayerDataTemplate = require(ServerStorage.Databases.PlayerDataTemplate)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local SHRINE_IDS = {
	"fire_shrine",
	"water_shrine",
	"earth_shrine",
	"air_shrine",
	"light_shrine",
	"dark_shrine",
}

local function copy(value: any): any
	return HttpService:JSONDecode(HttpService:JSONEncode(value))
end

local function gameplaySnapshot(data: Types.PlayerDoc): any
	local result = copy(data)
	result.transactions = nil
	return result
end

local function freshData(gold: number?): Types.PlayerDoc
	local data = (copy(PlayerDataTemplate) :: unknown) :: Types.PlayerDoc
	data.currency.gold = gold or data.currency.gold
	for _, definition in Shrines do
		data.materials[definition.materialId] = { total = 20 }
	end
	data.mythlings = {}
	data.base.stands = {}
	data.base.buildSlotUpgrades = 0
	data.base.shrines = {}
	data.base.craftingStation = {
		id = "station_123",
		craftingStationId = Bases.craftingStationId,
	}
	data.productionClock = {
		lastAccruedAt = 1_000,
		nextBatchAt = 1_000 + Production.batchIntervalSeconds,
	}
	return data
end

local function buildRequest(
	revision: number,
	token: string,
	shrineId: string,
	expectedMaterialQuantity: number?,
	buildSlotId: number?
): Types.BuildShrineRequest
	return {
		requestId = `{revision}:{token}`,
		expectedRevision = revision,
		shrineId = shrineId,
		expectedMaterialId = if Shrines[shrineId] then Shrines[shrineId].materialId else "unknown",
		expectedMaterialQuantity = expectedMaterialQuantity or 10,
		buildSlotId = buildSlotId,
	}
end

local function shrineCount(data: Types.PlayerDoc): number
	local shrines = assert(data.base.shrines, "[ShrineConstruction.spec] Expected Shrine map")
	local count = 0
	for _ in shrines do
		count += 1
	end
	return count
end

-- Simulate completed bindings for catalogue-wide construction and accounting tests.
local function available(shrineId: string): boolean
	return Shrines[shrineId] ~= nil
end

local function fixture(data: Types.PlayerDoc?, generatedIds: { string }?)
	local player = (table.freeze({}) :: unknown) :: Player
	local state = {
		data = data or freshData(),
		generatedIds = generatedIds or {},
		generated = 0,
		active = true,
	}
	local dataSource: ShrineConstruction.DataSource = {
		GetLoadedData = function(_player: Player): Types.PlayerDoc?
			return if state.active then state.data else nil
		end,
		Transact = function(_player: Player, request, mutate)
			return Transactions.Run(state.data, request, function(draft)
				return mutate(draft, 0)
			end, function()
				return state.active
			end)
		end,
	}
	local api = ShrineConstruction.new(dataSource, function(): string
		state.generated += 1
		return state.generatedIds[state.generated] or `generated_{state.generated}`
	end, nil, nil, available)
	return { player = player, state = state, dataSource = dataSource, api = api }
end

describe("ShrineConstruction", function()
	it("rejects direct Light and Dark builds with a free slot and enough Materials", function()
		for _, id in { "light_shrine", "dark_shrine" } do
			local f = fixture()
			local before = gameplaySnapshot(f.state.data)
			local offer, problem = ShrineConstruction.ReadOffer(f.state.data, id)
			expect(offer).toBeNil()
			expect(problem).toBe("ShrineUnavailable")
			local command = ShrineConstruction.new(f.dataSource, function(): string
				error("unreleased Shrines cannot allocate an ID")
			end)
			local request = buildRequest(0, "unreleased", id, 10, 1)
			expect(command.Build(f.player, request)).toEqual({
				ok = false,
				code = "ShrineUnavailable",
				revision = 1,
			})
			expect(gameplaySnapshot(f.state.data)).toEqual(before)
		end
	end)

	it("builds each level-1 Shrine from a single Shop allowance with the starting Gold", function()
		for index, shrineId in SHRINE_IDS do
			local instanceId = `shrine_instance_{index}`
			local data = (copy(PlayerDataTemplate) :: unknown) :: Types.PlayerDoc
			assert(ProfileSchema.Prepare(data, function()
				return "starter_station"
			end, 0))
			local f = fixture(data, { instanceId })
			local definition =
				assert(Shrines[shrineId], "[ShrineConstruction.spec] Expected configured Shrine")
			expect(definition.buildMaterialQuantity).toBe(10)
			expect(definition.initialLevel).toBe(1)
			expect(data.currency.gold).toBe(100)
			local empty = assert(ShrineConstruction.ReadOffer(data, shrineId, available))
			expect(empty.canBuild).toBe(false)
			expect(empty.buildCode).toBe("InsufficientMaterials")

			local shop = ShopCommands.new(f.dataSource, {
				clock = function()
					return 0
				end,
			})
			local view = assert(shop.Get(f.player).view, "[ShrineConstruction.spec] Missing Shop")
			local offer = nil :: Types.ShopOfferView?
			for _, entry in view.offers do
				if entry.materialId == definition.materialId then
					offer = entry
					break
				end
			end
			assert(offer, "[ShrineConstruction.spec] Missing matching Material")
			local purchase = shop.Buy(f.player, {
				requestId = "0:initial-stock",
				expectedRevision = 0,
				periodId = view.periodId,
				offerId = offer.offerId,
				offerRevision = offer.offerRevision,
				quantity = definition.buildMaterialQuantity,
			})
			expect(purchase.ok).toBe(true)
			expect(f.state.data.currency.gold).toBe(0)
			local funded = assert(ShrineConstruction.ReadOffer(data, shrineId, available))
			expect(funded.canBuild).toBe(true)
			expect(funded.ownedQuantity).toBe(10)
			local result = f.api.Build(
				f.player,
				buildRequest(1, `definition-{index}`, shrineId, definition.buildMaterialQuantity)
			)

			expect(result).toEqual({
				ok = true,
				values = {
					shrineInstanceId = instanceId,
					shrineId = shrineId,
					buildSlotId = 1,
					level = 1,
					materialId = definition.materialId,
					materialsSpent = 10,
				},
				revision = 2,
			})
			expect(f.state.data.currency.gold).toBe(0)
			expect(f.state.data.materials).toEqual({})
			expect(f.state.data.mythlings).toEqual({})

			local shrines =
				assert(f.state.data.base.shrines, "[ShrineConstruction.spec] Expected Shrine map")
			local record = shrines[instanceId]
			expect(record).toEqual({
				id = instanceId,
				shrineId = shrineId,
				buildSlotId = 1,
				level = 1,
				stored = 0,
				progress = 0,
				newWork = 0,
				workerIdsBySlot = {},
			})
			expect(getmetatable(record)).toBeNil()
			local encoded, json = pcall(function()
				return HttpService:JSONEncode(record)
			end)
			expect(encoded).toBe(true)
			expect(HttpService:JSONDecode(json :: string)).toEqual(record)
			local documentEncoded, documentJson = pcall(function()
				return HttpService:JSONEncode(f.state.data)
			end)
			expect(documentEncoded).toBe(true)
			expect(HttpService:JSONDecode(documentJson :: string)).toEqual(f.state.data)
		end
	end)

	it("requires the exact Material quote and rejects unknown fields before transacting", function()
		local requiredFields = {
			"requestId",
			"expectedRevision",
			"shrineId",
			"expectedMaterialId",
			"expectedMaterialQuantity",
		}
		for index, field in requiredFields do
			local f = fixture()
			local raw: { [string]: any } = buildRequest(0, `missing-{index}`, "fire_shrine") :: any
			raw[field] = nil
			local before = copy(f.state.data)

			local result = f.api.Build(f.player, raw :: any)

			expect(result).toEqual({ ok = false, code = "InvalidRequest", revision = 0 })
			expect(f.state.data).toEqual(before)
			expect(f.state.generated).toBe(0)
		end

		local f = fixture()
		local raw: { [string]: any } = buildRequest(0, "extra", "fire_shrine") :: any
		raw.extra = true
		local before = copy(f.state.data)
		expect(f.api.Build(f.player, raw :: any)).toEqual({
			ok = false,
			code = "InvalidRequest",
			revision = 0,
		})
		expect(f.state.data).toEqual(before)
	end)

	it("rejects legacy Gold and mixed quotes for new builds", function()
		local f = fixture()
		local before = copy(f.state.data)
		local raw: any = buildRequest(0, "mixed", "fire_shrine")
		raw.expectedGoldCost = 100
		expect(f.api.Build(f.player, raw).code).toBe("InvalidRequest")
		raw.expectedMaterialId, raw.expectedMaterialQuantity = nil, nil
		expect(f.api.Build(f.player, raw).code).toBe("InvalidRequest")
		expect(f.state.data).toEqual(before)
		expect(f.state.generated).toBe(0)
	end)

	it("rejects malformed slot choices without starting a transaction", function()
		local f = fixture()
		local before = copy(f.state.data)
		for index, invalid in { "2", false, {}, 0, -1, 1.5, 0 / 0, math.huge, 2 ^ 53 } do
			local raw: any = buildRequest(0, `malformed-{index}`, "fire_shrine")
			raw.buildSlotId = invalid
			expect(f.api.Build(f.player, raw)).toEqual({
				ok = false,
				code = "InvalidRequest",
				revision = 0,
			})
		end
		expect(f.state.data).toEqual(before)
		expect(f.state.generated).toBe(0)
	end)

	it("allows only slot one on a fresh Base and refuses hidden or locked islands", function()
		local f = fixture(freshData(200), { "first" })
		local before = gameplaySnapshot(f.state.data)
		for slot = 2, 6 do
			local request = buildRequest(slot - 2, "locked", "fire_shrine", 10, slot)
			local result = f.api.Build(f.player, request)
			expect(result.code).toBe(if slot == 2 then "BuildSlotLocked" else "InvalidRequest")
		end
		expect(gameplaySnapshot(f.state.data)).toEqual(before)
		expect(f.state.generated).toBe(0)
		local built = f.api.Build(f.player, buildRequest(5, "first", "fire_shrine"))
		expect(assert(built.values).buildSlotId).toBe(1)
		local full = f.api.Build(f.player, buildRequest(6, "second", "water_shrine"))
		expect(full.code).toBe("BaseFull")
		expect(f.state.generated).toBe(1)
	end)

	it("keeps the purchased second slot and binds that choice to the saved receipt", function()
		local data = freshData(200)
		data.base.buildSlotUpgrades = 1
		local f = fixture(data, { "chosen" })
		local request = buildRequest(0, "chosen", "fire_shrine", 10, 2)
		local result = f.api.Build(f.player, request)
		expect(result.ok).toBe(true)
		local values = assert(result.values, "[ShrineConstruction.spec] Expected build values")
		local shrines =
			assert(f.state.data.base.shrines, "[ShrineConstruction.spec] Expected Shrines")
		expect(values.buildSlotId).toBe(2)
		expect(shrines.chosen.buildSlotId).toBe(2)

		local restored = fixture(copy(f.state.data))
		local replay = restored.api.Build(restored.player, request)
		expect(replay.replayed).toBe(true)
		expect(replay.values).toEqual(result.values)
		local other = buildRequest(0, "chosen", "fire_shrine", 10, 1)
		expect(restored.api.Build(restored.player, other).code).toBe("RequestConflict")
		local automatic = buildRequest(0, "chosen", "fire_shrine")
		expect(restored.api.Build(restored.player, automatic).code).toBe("RequestConflict")
		expect(restored.state.generated).toBe(0)
		expect(restored.state.data.currency.gold).toBe(200)
		expect(restored.state.data.materials.fire_material.total).toBe(10)
		expect(shrineCount(restored.state.data)).toBe(1)
	end)

	it("never substitutes another slot when a chosen slot is unavailable", function()
		local f = fixture(freshData(300))
		f.state.data.base.buildSlotUpgrades = 1
		local first = buildRequest(0, "first", "fire_shrine", 10, 2)
		expect(f.api.Build(f.player, first).ok).toBe(true)
		local before = gameplaySnapshot(f.state.data)
		local stale = buildRequest(0, "stale", "fire_shrine", 10, 2)
		expect(f.api.Build(f.player, stale).code).toBe("StaleRevision")
		local occupied = buildRequest(1, "occupied", "fire_shrine", 10, 2)
		expect(f.api.Build(f.player, occupied).code).toBe("BuildSlotOccupied")
		local hidden = buildRequest(2, "hidden", "fire_shrine", 10, 3)
		expect(f.api.Build(f.player, hidden).code).toBe("InvalidRequest")
		local invalid = buildRequest(3, "invalid", "fire_shrine", 10, 7)
		expect(f.api.Build(f.player, invalid).code).toBe("InvalidRequest")
		expect(f.state.generated).toBe(1)
		expect(gameplaySnapshot(f.state.data)).toEqual(before)
	end)

	it("allows the last unlocked slot after every expansion even with earlier gaps", function()
		for upgrades = 1, 5 do
			local data = freshData(100)
			data.base.buildSlotUpgrades = upgrades
			local f = fixture(data, { "expanded" })
			local slot = 1 + upgrades
			local request = buildRequest(0, "expanded", "fire_shrine", 10, slot)
			expect(f.api.Build(f.player, request).ok).toBe(true)
			local shrines = assert(data.base.shrines, "[ShrineConstruction.spec] Expected Shrines")
			expect(shrines.expanded.buildSlotId).toBe(slot)
			expect(data.currency.gold).toBe(100)
			expect(data.materials.fire_material.total).toBe(10)
		end
	end)

	it("checks the chosen world location before spending and skips it on replay", function()
		local f = fixture()
		f.state.data.base.buildSlotUpgrades = 1
		local before = gameplaySnapshot(f.state.data)
		local checks = 0
		local api = ShrineConstruction.new(
			f.dataSource,
			function(): string
				error("unavailable locations cannot allocate an ID")
			end,
			nil,
			function(player, shrineId, slot)
				checks += 1
				expect(player).toBe(f.player)
				expect(shrineId).toBe("fire_shrine")
				expect(slot).toBe(2)
				return "ShrineUnavailable"
			end,
			available
		)
		local request = buildRequest(0, "unavailable", "fire_shrine", 10, 2)
		expect(api.Build(f.player, request).code).toBe("ShrineUnavailable")
		expect(api.Build(f.player, request).replayed).toBe(true)
		expect(checks).toBe(1)
		expect(gameplaySnapshot(f.state.data)).toEqual(before)
	end)

	it("allows duplicate elements after buying slot two and enforces the stage cap", function()
		local data = freshData(300)
		data.base.buildSlotUpgrades = 1
		data.base.stands["legacy"] = {}
		local f = fixture(data, { "fire_one", "fire_two", "must_not_generate" })

		local first = f.api.Build(f.player, buildRequest(0, "first-fire", "fire_shrine"))
		local second = f.api.Build(f.player, buildRequest(1, "second-fire", "fire_shrine"))
		local full = f.api.Build(f.player, buildRequest(2, "third-fire", "fire_shrine"))

		expect(first.ok).toBe(true)
		expect(second.ok).toBe(true)
		expect(assert(first.values, "[ShrineConstruction.spec] Expected first values").buildSlotId).toBe(
			1
		)
		expect(
			assert(second.values, "[ShrineConstruction.spec] Expected second values").buildSlotId
		).toBe(2)
		expect(full).toEqual({ ok = false, code = "BaseFull", revision = 3 })
		expect(f.state.data.currency.gold).toBe(300)
		expect(f.state.data.materials.fire_material).toBeNil()
		expect(shrineCount(f.state.data)).toBe(2)
		local shrines = assert(
			f.state.data.base.shrines,
			"[ShrineConstruction.spec] Expected duplicate Shrine map"
		)
		expect(shrines.fire_one.shrineId).toBe("fire_shrine")
		expect(shrines.fire_two.shrineId).toBe("fire_shrine")
		expect(shrines.fire_one.workerIdsBySlot).never.toBe(shrines.fire_two.workerIdsBySlot)
		expect(shrines.fire_one.workerIdsBySlot).toEqual({})
		expect(shrines.fire_two.workerIdsBySlot).toEqual({})
		expect(f.state.generated).toBe(2)
	end)

	it("supports all six purchased slots before reporting the expanded Base full", function()
		local data = freshData(700)
		data.base.buildSlotUpgrades = 5
		local generatedIds = {
			"expanded_one",
			"expanded_two",
			"expanded_three",
			"expanded_four",
			"expanded_five",
			"expanded_six",
			"must_not_generate",
		}
		local f = fixture(data, generatedIds)

		for index, shrineId in SHRINE_IDS do
			local result =
				f.api.Build(f.player, buildRequest(index - 1, `expanded-{index}`, shrineId))
			expect(result.ok).toBe(true)
			expect(
				assert(result.values, "[ShrineConstruction.spec] Expected expanded build values").buildSlotId
			).toBe(index)
		end
		local full = f.api.Build(f.player, buildRequest(6, "expanded-full", "fire_shrine"))

		expect(full).toEqual({ ok = false, code = "BaseFull", revision = 7 })
		expect(shrineCount(data)).toBe(6)
		expect(data.currency.gold).toBe(700)
		for _, material in data.materials do
			expect(material.total).toBe(10)
		end
		expect(f.state.generated).toBe(6)
	end)

	it("automatically fills the lowest free Shrine-slot hole", function()
		local data = freshData(200)
		data.base.buildSlotUpgrades = 1
		data.base.shrines = {
			existing = {
				id = "existing",
				shrineId = "earth_shrine",
				buildSlotId = 2,
				level = 1,
			},
		}
		local f = fixture(data, { "fills_hole" })

		local result = f.api.Build(f.player, buildRequest(0, "fill-hole", "water_shrine"))

		expect(result.ok).toBe(true)
		expect(
			assert(result.values, "[ShrineConstruction.spec] Expected result values").buildSlotId
		).toBe(1)
		local shrines =
			assert(data.base.shrines, "[ShrineConstruction.spec] Expected hole-filled Shrine map")
		expect(shrines.fills_hole.buildSlotId).toBe(1)
		expect(shrines.existing.buildSlotId).toBe(2)
	end)

	it("replays the paid build after it becomes unavailable without charging twice", function()
		local f = fixture(freshData(200), { "stable_shrine", "must_not_generate" })
		local request = buildRequest(0, "replay", "air_shrine")

		local first = f.api.Build(f.player, request)
		local replayGeneratorCalls = 0
		local replayApi = ShrineConstruction.new(
			f.dataSource,
			function(): string
				replayGeneratorCalls += 1
				error("a replay must never generate a second instance ID")
			end,
			nil,
			nil,
			function()
				return false
			end
		)
		local replay = replayApi.Build(f.player, request)

		expect(first.ok).toBe(true)
		expect(replay.ok).toBe(true)
		expect(replay.replayed).toBe(true)
		expect(replay.revision).toBe(first.revision)
		local replayValues =
			assert(replay.values, "[ShrineConstruction.spec] Expected replay values")
		local firstValues =
			assert(first.values, "[ShrineConstruction.spec] Expected original values")
		expect(replayValues.shrineInstanceId).toBe(firstValues.shrineInstanceId)
		expect(replayValues.shrineInstanceId).toBe("stable_shrine")
		expect(f.state.data.currency.gold).toBe(200)
		expect(f.state.data.materials.air_material.total).toBe(10)
		expect(shrineCount(f.state.data)).toBe(1)
		expect(f.state.generated).toBe(1)
		expect(replayGeneratorCalls).toBe(0)
	end)

	it("rejects reused request IDs when the Shrine or quoted cost changes", function()
		local f = fixture(freshData(300), { "original_shrine", "must_not_generate" })
		local original = buildRequest(0, "conflict", "fire_shrine")
		expect(f.api.Build(f.player, original).ok).toBe(true)

		local changedShrine = f.api.Build(f.player, buildRequest(0, "conflict", "water_shrine"))
		local changedCost = f.api.Build(f.player, buildRequest(0, "conflict", "fire_shrine", 99))

		expect(changedShrine).toEqual({ ok = false, code = "RequestConflict", revision = 1 })
		expect(changedCost).toEqual({ ok = false, code = "RequestConflict", revision = 1 })
		expect(f.state.data.currency.gold).toBe(300)
		expect(f.state.data.materials.fire_material.total).toBe(10)
		expect(shrineCount(f.state.data)).toBe(1)
		expect(f.state.generated).toBe(1)
	end)

	it("commits only one of two same-revision requests for the last free slot", function()
		local data = freshData(300)
		data.base.buildSlotUpgrades = 1
		data.base.shrines = {
			existing = {
				id = "existing",
				shrineId = "earth_shrine",
				buildSlotId = 1,
				level = 1,
			},
		}
		local f = fixture(data, { "winner", "must_not_generate" })

		local winner = f.api.Build(f.player, buildRequest(0, "winner", "light_shrine"))
		local stale = f.api.Build(f.player, buildRequest(0, "loser", "dark_shrine"))

		expect(winner.ok).toBe(true)
		expect(
			assert(winner.values, "[ShrineConstruction.spec] Expected winning build values").buildSlotId
		).toBe(2)
		expect(stale).toEqual({ ok = false, code = "StaleRevision", revision = 1 })
		expect(data.currency.gold).toBe(300)
		expect(data.materials.light_material.total).toBe(10)
		expect(data.materials.dark_material.total).toBe(20)
		expect(shrineCount(data)).toBe(2)
		expect(f.state.generated).toBe(1)
	end)

	it(
		"replays a saved old-price receipt before current price validation or ID generation",
		function()
			local data = freshData(200)
			local historicalRequest = {
				requestId = "0:historical-price",
				expectedRevision = 0,
				shrineId = "fire_shrine",
				expectedGoldCost = 99,
			}
			local signature =
				`shrineId={#historicalRequest.shrineId}:{historicalRequest.shrineId};expectedGoldCost={historicalRequest.expectedGoldCost}`
			local seeded = Transactions.Run(data, {
				id = historicalRequest.requestId,
				expectedRevision = historicalRequest.expectedRevision,
				operation = "Base.BuildShrine",
				signature = signature,
			}, function(draft)
				local shrines =
					assert(draft.base.shrines, "[ShrineConstruction.spec] Expected Shrines")
				draft.currency.gold -= historicalRequest.expectedGoldCost
				shrines.historical_shrine = {
					id = "historical_shrine",
					shrineId = historicalRequest.shrineId,
					buildSlotId = 1,
					level = 1,
				}
				return {
					ok = true,
					values = {
						shrineInstanceId = "historical_shrine",
						shrineId = historicalRequest.shrineId,
						buildSlotId = 1,
						level = 1,
						goldSpent = historicalRequest.expectedGoldCost,
					},
				}
			end, function()
				return true
			end)
			expect(seeded.ok).toBe(true)
			expect(data.currency.gold).toBe(101)
			data = (copy(data) :: unknown) :: Types.PlayerDoc
			expect(HttpService:JSONDecode(HttpService:JSONEncode(data))).toEqual(data)

			local generatorCalls = 0
			local dataSource: ShrineConstruction.DataSource = {
				GetLoadedData = function(_player: Player): Types.PlayerDoc?
					return data
				end,
				Transact = function(_player: Player, request, mutate)
					return Transactions.Run(data, request, function(draft)
						return mutate(draft, 0)
					end, function()
						return true
					end)
				end,
			}
			local api = ShrineConstruction.new(dataSource, function(): string
				generatorCalls += 1
				error("historical replay must bypass ID generation")
			end)
			local player = (table.freeze({}) :: unknown) :: Player

			local replay =
				api.Build(player, (historicalRequest :: unknown) :: Types.BuildShrineRequest)

			expect(replay).toEqual({
				ok = true,
				values = {
					shrineInstanceId = "historical_shrine",
					shrineId = "fire_shrine",
					buildSlotId = 1,
					level = 1,
					goldSpent = 99,
				},
				revision = 1,
				replayed = true,
			})
			expect(generatorCalls).toBe(0)
			expect(data.currency.gold).toBe(101)
			expect(shrineCount(data)).toBe(1)
		end
	)

	it(
		"does not generate IDs for invalid definitions, malformed stock, or insufficient Materials",
		function()
			local unknown = fixture(freshData(200), { "must_not_generate" })
			local unknownBefore = gameplaySnapshot(unknown.state.data)
			expect(unknown.api.Build(unknown.player, buildRequest(0, "unknown", "unknown_shrine"))).toEqual({
				ok = false,
				code = "InvalidShrine",
				revision = 1,
			})
			expect(gameplaySnapshot(unknown.state.data)).toEqual(unknownBefore)
			expect(unknown.state.generated).toBe(0)

			local invalidStockData = freshData(200)
			invalidStockData.materials.fire_material.total = -1
			local invalidStock = fixture(invalidStockData, { "must_not_generate" })
			local stockBefore = gameplaySnapshot(invalidStock.state.data)
			expect(
				invalidStock.api.Build(
					invalidStock.player,
					buildRequest(0, "invalid-stock", "fire_shrine")
				)
			).toEqual({ ok = false, code = "InvalidInventoryState", revision = 1 })
			expect(gameplaySnapshot(invalidStock.state.data)).toEqual(stockBefore)
			expect(invalidStock.state.generated).toBe(0)

			local poor = fixture(freshData(100_000), { "must_not_generate" })
			poor.state.data.materials.fire_material.total = 9
			local poorBefore = gameplaySnapshot(poor.state.data)
			expect(poor.api.Build(poor.player, buildRequest(0, "poor", "fire_shrine"))).toEqual({
				ok = false,
				code = "InsufficientMaterials",
				revision = 1,
			})
			expect(gameplaySnapshot(poor.state.data)).toEqual(poorBefore)
			expect(poor.state.generated).toBe(0)
		end
	)

	it("rolls back when instance-ID generation errors or yields", function()
		local failing = fixture(freshData(200))
		local failingBefore = copy(failing.state.data)
		local failingCalls = 0
		local failingApi = ShrineConstruction.new(failing.dataSource, function(): string
			failingCalls += 1
			error("intentional generator failure")
		end, nil, nil, available)

		expect(failingApi.Build(failing.player, buildRequest(0, "generator-error", "fire_shrine"))).toEqual({
			ok = false,
			code = "MutationFailed",
			revision = 0,
		})
		expect(failing.state.data).toEqual(failingBefore)
		expect(failingCalls).toBe(1)

		local yielding = fixture(freshData(200))
		local yieldingBefore = copy(yielding.state.data)
		local yieldingCalls = 0
		local yieldingApi = ShrineConstruction.new(yielding.dataSource, function(): string
			yieldingCalls += 1
			coroutine.yield()
			return "late_id"
		end, nil, nil, available)

		expect(
			yieldingApi.Build(yielding.player, buildRequest(0, "generator-yield", "fire_shrine"))
		).toEqual({ ok = false, code = "MutationYielded", revision = 0 })
		expect(yielding.state.data).toEqual(yieldingBefore)
		expect(yieldingCalls).toBe(1)
	end)

	it("rejects stale revisions and changed prices without allocating or charging", function()
		local stale = fixture(freshData(200), { "must_not_generate" })
		local staleBefore = gameplaySnapshot(stale.state.data)
		expect(stale.api.Build(stale.player, buildRequest(1, "stale", "light_shrine"))).toEqual({
			ok = false,
			code = "StaleRevision",
			revision = 0,
		})
		expect(gameplaySnapshot(stale.state.data)).toEqual(staleBefore)
		expect(stale.state.generated).toBe(0)

		local changed = fixture(freshData(200), { "must_not_generate" })
		local changedBefore = gameplaySnapshot(changed.state.data)
		expect(
			changed.api.Build(changed.player, buildRequest(0, "changed-price", "light_shrine", 99))
		).toEqual({ ok = false, code = "PriceChanged", revision = 1 })
		expect(gameplaySnapshot(changed.state.data)).toEqual(changedBefore)
		expect(changed.state.generated).toBe(0)

		local otherMaterial = buildRequest(1, "changed-material", "light_shrine")
		otherMaterial.expectedMaterialId = "water_material"
		expect(changed.api.Build(changed.player, otherMaterial).code).toBe("MaterialChanged")
		expect(gameplaySnapshot(changed.state.data)).toEqual(changedBefore)
		expect(changed.state.generated).toBe(0)
	end)

	it("rolls back a build against invalid Base state", function()
		local data = freshData(200)
		data.base.buildSlotUpgrades = -1
		local before = gameplaySnapshot(data)
		local f = fixture(data, { "must_not_generate" })

		local result = f.api.Build(f.player, buildRequest(0, "invalid-base", "dark_shrine"))

		expect(result).toEqual({ ok = false, code = "InvalidBaseState", revision = 1 })
		expect(gameplaySnapshot(data)).toEqual(before)
		expect(data.currency.gold).toBe(200)
		expect(shrineCount(data)).toBe(0)
		expect(f.state.generated).toBe(0)
	end)

	it("rejects generated IDs that collide with the Station or an existing Shrine", function()
		local stationCollision = freshData(200)
		local station = assert(
			stationCollision.base.craftingStation,
			"[ShrineConstruction.spec] Expected Station"
		)
		local stationFixture = fixture(stationCollision, { station.id })
		local stationBefore = gameplaySnapshot(stationCollision)

		expect(
			stationFixture.api.Build(
				stationFixture.player,
				buildRequest(0, "station-collision", "fire_shrine")
			)
		).toEqual({ ok = false, code = "InstanceIdConflict", revision = 1 })
		expect(gameplaySnapshot(stationCollision)).toEqual(stationBefore)

		local shrineCollision = freshData(200)
		shrineCollision.base.buildSlotUpgrades = 1
		shrineCollision.base.shrines = {
			occupied = {
				id = "occupied",
				shrineId = "water_shrine",
				buildSlotId = 1,
				level = 1,
			},
		}
		local shrineFixture = fixture(shrineCollision, { "occupied" })
		local shrineBefore = gameplaySnapshot(shrineCollision)

		expect(
			shrineFixture.api.Build(
				shrineFixture.player,
				buildRequest(0, "shrine-collision", "water_shrine")
			)
		).toEqual({ ok = false, code = "InstanceIdConflict", revision = 1 })
		expect(gameplaySnapshot(shrineCollision)).toEqual(shrineBefore)
	end)

	it("preserves prototype stands, the permanent Station, and unrelated saved state", function()
		local data = freshData(200)
		data.base.stands["1"] = {
			production = {
				lastAccruedAt = 123,
				materials = { fire = { stored = 4, progress = 0.25 } },
			},
		}
		data.materials.fire = { total = 7 }
		data.mythlings.legacy = {
			typeId = "legacy_type",
			variantId = "regular",
			claimedAt = 50,
			level = 4,
			xp = 25,
		}

		local stands = data.base.stands
		local stand = stands["1"]
		local station =
			assert(data.base.craftingStation, "[ShrineConstruction.spec] Expected Station")
		local materials = data.materials
		local material = data.materials.fire
		local mythlings = data.mythlings
		local mythling = data.mythlings.legacy
		local profile = data.profile
		local clock = data.productionClock
		local equipment = data.equipment
		local loadout = data.combatLoadout
		local preserved = copy({
			stands = data.base.stands,
			station = data.base.craftingStation,
			profile = data.profile,
			materials = data.materials,
			mythlings = data.mythlings,
			equipment = data.equipment,
			inventoryUpgrades = data.inventoryUpgrades,
			craftingJobs = data.craftingJobs,
			combatLoadout = data.combatLoadout,
			productionClock = data.productionClock,
		})
		preserved.materials.earth_material.total -= 10
		local f = fixture(data, { "preserving_build" })

		expect(f.api.Build(f.player, buildRequest(0, "preserve", "earth_shrine")).ok).toBe(true)

		expect(data.base.stands).toBe(stands)
		expect(data.base.stands["1"]).toBe(stand)
		expect(data.base.craftingStation).toBe(station)
		expect(data.materials).toBe(materials)
		expect(data.materials.fire).toBe(material)
		expect(data.mythlings).toBe(mythlings)
		expect(data.mythlings.legacy).toBe(mythling)
		expect(data.profile).toBe(profile)
		expect(data.productionClock).toBe(clock)
		expect(data.equipment).toBe(equipment)
		expect(data.combatLoadout).toBe(loadout)
		expect(copy({
			stands = data.base.stands,
			station = data.base.craftingStation,
			profile = data.profile,
			materials = data.materials,
			mythlings = data.mythlings,
			equipment = data.equipment,
			inventoryUpgrades = data.inventoryUpgrades,
			craftingJobs = data.craftingJobs,
			combatLoadout = data.combatLoadout,
			productionClock = data.productionClock,
		})).toEqual(preserved)
		expect(data.currency.gold).toBe(200)
		expect(
			assert(data.base.shrines, "[ShrineConstruction.spec] Expected preserved Shrine map").preserving_build
		).toEqual({
			id = "preserving_build",
			shrineId = "earth_shrine",
			buildSlotId = 1,
			level = 1,
			stored = 0,
			progress = 0,
			newWork = 0,
			workerIdsBySlot = {},
		})
	end)
end)
