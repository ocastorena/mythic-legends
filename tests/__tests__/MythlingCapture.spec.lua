--!strict
-- ServerStorage/Tests/__tests__/MythlingCapture.spec

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Types = require(ReplicatedStorage.Shared.Types)
local MythlingForms = require(ReplicatedStorage.Shared.Configurations.MythlingForms)
local MythlingSpawns = require(ReplicatedStorage.Shared.Configurations.MythlingSpawns)
local ServerTypes = require(ServerScriptService.Shared.Types)
local Mythlings = require(ServerScriptService.Services.InventoryService.Mythlings)
local ShrineView = require(ServerScriptService.Services.BaseService.ShrineView)
local ShrineWorkers = require(ServerScriptService.Services.BaseService.ShrineWorkers)
local Capacity = require(ServerScriptService.Shared.InventoryCapacity)
local Transactions = require(ServerScriptService.Services.DataService.Transactions)
local ProfileSchema = require(ServerScriptService.Services.DataService.ProfileSchema)
local Projection = require(ServerScriptService.Services.DataService.Projection)
local PlayerDataTemplate = require(ServerStorage.Databases.PlayerDataTemplate)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- The isolated place has no authored templates. Supply the active Arena roster as a fixture.
local function available(formId: string, variantId: string?): boolean
	return table.find(MythlingSpawns.prototypeFormIds, formId) ~= nil and variantId == "regular"
end

local function fixture(count: number, upgradeLevel: number?)
	-- The module uses Player only as a UserId token for these injected callbacks.
	local player = (table.freeze({ UserId = 6142 }) :: unknown) :: Player
	local owned: ServerTypes.Mythlings = {}
	for index = 1, count do
		owned[`existing_{index}`] = {
			typeId = "retained_form",
			variantId = "regular",
			claimedAt = 100,
			level = 40,
			xp = 275,
			standId = if index <= 18 then math.ceil(index / 3) else nil,
		}
	end
	local data = (
		HttpService:JSONDecode(HttpService:JSONEncode(PlayerDataTemplate)) :: unknown
	) :: Types.PlayerDoc
	local prepared, problem = ProfileSchema.Prepare(data, function()
		return "capture_station"
	end, 0)
	assert(prepared, `[MythlingCapture.spec] Fixture preparation failed: {tostring(problem)}`)
	data.profile.userId = player.UserId
	data.mythlings = owned
	data.inventoryUpgrades = if upgradeLevel then { mythlings = upgradeLevel } else nil
	local state = {
		player = player,
		data = data,
		isLoaded = true,
		canMarkDirty = true,
		dirtyCalls = 0,
		saveCalls = 0,
	}
	local dataService: ServerTypes.DataApi = {
		RegisterProfileSettlement = function() end,
		RegisterMutationPreparation = function() end,
		Checkpoint = function()
			return { ok = false, code = "DataUnavailable", revision = 0 }
		end,
		Load = function(_player)
			return state.isLoaded
		end,
		Release = function(_player) end,
		GetData = function(_player)
			return state.data
		end,
		GetLoadedData = function(_player)
			return if state.isLoaded then state.data else nil
		end,
		MarkDirty = function(_player)
			state.dirtyCalls += 1
			return state.canMarkDirty
		end,
		SaveNow = function(_player)
			state.saveCalls += 1
			return true
		end,
		Transact = function(_player, request, mutate)
			return Transactions.Run(state.data, request, function(draft)
				return mutate(draft, 100)
			end, function()
				return state.isLoaded and state.canMarkDirty
			end)
		end,
		Update = function(_player, operation, mutate)
			state.dirtyCalls += 1
			local revision = Transactions.GetRevision(state.data)
			return Transactions.Run(state.data, {
				id = `{revision}:test`,
				expectedRevision = revision,
				operation = operation,
				signature = "",
			}, function(draft)
				return mutate(draft, 100)
			end, function()
				return state.isLoaded and state.canMarkDirty
			end)
		end,
	}
	-- Init reads only DataService; no live service, profile, or remote is involved.
	local context = ({ Services = { DataService = dataService } } :: unknown) :: ServerTypes.Context
	local sessions: ServerTypes.InventorySessions = { [player.UserId] = { mythlings = owned } }
	Mythlings.Init(context, sessions, available)
	return state, dataService
end

local function snapshot(owned: ServerTypes.Mythlings): ServerTypes.Mythlings
	local copy: ServerTypes.Mythlings = {}
	for id, entry in owned do
		copy[id] = table.clone(entry)
	end
	return copy
end

local function capture(player: Player): string?
	return Mythlings.SaveWon(player, { typeId = "mythling_0001", variantId = "regular" })
end

describe("Mythling capture inventory", function()
	it("offers a newly caught Sparcub for Fire work and preserves archived copies", function()
		local f, dataService = fixture(0)
		local archived: Types.MythlingEntry = {
			typeId = "mythling_0001",
			variantId = "regular",
			claimedAt = 0,
			legacyPrototype = true,
			standId = 1,
			level = 5,
			xp = 25,
		}
		f.data.mythlings.archived = table.clone(archived)
		f.data.base.buildSlotUpgrades = 1
		f.data.base.shrines = {
			hearth = {
				id = "hearth",
				shrineId = "fire_shrine",
				buildSlotId = 2,
				level = 1,
				stored = 0,
				progress = 0,
				newWork = 0,
				workerIdsBySlot = {},
			},
		}
		local caught: { [string]: string } = {}
		for _, formId in MythlingSpawns.prototypeFormIds do
			local id = Mythlings.SaveWon(f.player, { typeId = formId, variantId = "regular" })
			assert(id, "[MythlingCapture.spec] Expected an Arena grant")
			caught[formId] = id
			expect(f.data.mythlings[id].typeId).toBe(formId)
			expect(f.data.mythlings[id].legacyPrototype).toBeNil()
		end
		local sparcub = caught.mythling_0001
		local reader = ShrineView.new(dataService, nil, available)
		local preview = reader.Get(f.player, { shrineInstanceId = "hearth" })
		local view = assert(preview.view, "[MythlingCapture.spec] Expected Shrine view")
		expect(#view.availableWorkers).toBe(1)
		expect(view.availableWorkers[1].workerId).toBe(sparcub)
		local workers = ShrineWorkers.new(dataService, function()
			return 100
		end, nil, available)
		local assigned = workers.Assign(f.player, {
			requestId = `{preview.revision}:assign`,
			expectedRevision = preview.revision,
			shrineInstanceId = "hearth",
			slotId = 1,
			workerId = sparcub,
		})
		expect(assigned.ok).toBe(true)
		local current = reader.Get(f.player, { shrineInstanceId = "hearth" })
		local active = assert(current.view, "[MythlingCapture.spec] Expected working Shrine")
		expect(active.slots[1].worker).toEqual(view.availableWorkers[1])
		expect(active.isProducing).toBe(true)
		expect(active.yieldPerHour).toBe(MythlingForms.mythling_0001.baseYieldPerHour)
		expect(f.data.mythlings.archived).toEqual(archived)
	end)

	it(
		"keeps two catches of the same form distinct through profile reload and projection",
		function()
			local f = fixture(0)
			local first = assert(capture(f.player))
			f.data.mythlings[first].level = 6
			f.data.mythlings[first].xp = 75
			local second = assert(capture(f.player))
			expect(first).never.toBe(second)

			local saved = HttpService:JSONEncode(f.data)
			f.data = (HttpService:JSONDecode(saved) :: unknown) :: Types.PlayerDoc
			local prepared = ProfileSchema.Prepare(f.data, function()
				return "capture_station"
			end, 200)
			expect(prepared).toBe(true)
			Mythlings.LoadPlayer(f.player)
			expect(Mythlings.GetCapacity(f.player)).toEqual({ used = 2, limit = 24 })
			local visible = Projection.Build(f.data, nil, available).mythlings
			expect(visible[first].level).toBe(6)
			expect(visible[first].xp).toBe(75)
			expect(visible[second].level).toBe(1)
			expect(visible[second].xp).toBe(0)
			for _, id in { first, second } do
				expect(visible[id].typeId).toBe("mythling_0001")
				expect(visible[id].variantId).toBe("regular")
				expect(visible[id]).never.toHaveProperty("pendingXp")
			end
		end
	)

	it(
		"counts assigned workers toward the starting 24 slots and rejects a full inventory",
		function()
			local f = fixture(24)
			local before = snapshot(f.data.mythlings)
			local assigned = 0
			for _, entry in f.data.mythlings do
				if entry.standId then
					assigned += 1
				end
			end
			expect(assigned).toBe(18)
			expect(Mythlings.GetCapacity(f.player)).toEqual({ used = 24, limit = 24 })
			expect(capture(f.player)).toBeNil()
			expect(f.data.mythlings).toEqual(before)
			expect(f.dirtyCalls).toBe(0)
			expect(f.saveCalls).toBe(0)
		end
	)

	it(
		"derives 36 and 48 slots from purchased upgrades without changing existing ownership",
		function()
			local f = fixture(24)
			local before = snapshot(f.data.mythlings)
			expect(Capacity.GetMythlingLimit(nil)).toBe(24)
			expect(Capacity.GetMythlingLimit(1)).toBe(36)
			expect(Capacity.GetMythlingLimit(2)).toBe(48)

			f.data.inventoryUpgrades = { mythlings = 1 }
			expect(Mythlings.GetCapacity(f.player)).toEqual({ used = 24, limit = 36 })
			f.data.inventoryUpgrades = { mythlings = 2 }
			expect(Mythlings.GetCapacity(f.player)).toEqual({ used = 24, limit = 48 })
			expect(f.data.mythlings).toEqual(before)
			expect(capture(f.player)).never.toBeNil()
			expect(Mythlings.GetCapacity(f.player)).toEqual({ used = 25, limit = 48 })
		end
	)

	it("retains every existing record when a saved inventory exceeds its current limit", function()
		local f = fixture(49, 2)
		local before = snapshot(f.data.mythlings)
		expect(Mythlings.GetCapacity(f.player)).toEqual({ used = 49, limit = 48 })
		expect(capture(f.player)).toBeNil()
		expect(f.data.mythlings).toEqual(before)
		expect(f.dirtyCalls).toBe(0)
		expect(f.saveCalls).toBe(0)
	end)

	it("grants the caught form at level 1 and zero XP without rewriting legacy records", function()
		local f = fixture(1)
		local legacy = table.freeze({
			typeId = "legacy_form",
			variantId = "legacy_variant",
			claimedAt = 50,
			lastCollectionAt = 90,
			luck = 17,
			traitId = "lucky",
		})
		-- Old saves retain opaque Luck/Trait fields outside the new-grant record shape.
		f.data.mythlings.legacy = (legacy :: unknown) :: Types.MythlingEntry
		local before = snapshot(f.data.mythlings)
		for _, typeId in { "mythling_0001", "mythling_0004", "mythling_0007" } do
			local id = Mythlings.SaveWon(f.player, { typeId = typeId, variantId = "regular" })
			assert(id, "[MythlingCapture.spec] Expected a successful grant")
			local granted = f.data.mythlings[id]
			expect(granted.typeId).toBe(typeId)
			expect(granted.variantId).toBe("regular")
			expect(granted.level).toBe(1)
			expect(granted.xp).toBe(0)
			expect(granted.pendingXp).toBe(0)
			expect(granted).never.toHaveProperty("luck")
			expect(granted).never.toHaveProperty("traitId")
		end
		for id, entry in before do
			expect(f.data.mythlings[id]).toEqual(entry)
		end
		expect(f.data.mythlings.legacy).toBe(legacy)
		expect(f.data.mythlings.legacy.level).toBeNil()
		expect(f.data.mythlings.legacy.xp).toBeNil()
		expect(f.dirtyCalls).toBe(3)
		expect(f.saveCalls).toBe(3)
	end)

	it("does not grant or request a save for unavailable or archived captures", function()
		local f = fixture(1)
		local before = snapshot(f.data.mythlings)
		for _, typeId in { "mythling_0002", "mythling_0003", "axolotl", "satyr" } do
			expect(Mythlings.SaveWon(f.player, { typeId = typeId, variantId = "regular" })).toBeNil()
		end
		local archived = { typeId = "mythling_0001", variantId = "regular", legacyPrototype = true }
		expect(Mythlings.SaveWon(f.player, archived)).toBeNil()
		expect(f.data.mythlings).toEqual(before)
		expect(f.saveCalls).toBe(0)
	end)

	it("rejects a missing loaded profile without changing the retained session", function()
		local f = fixture(3)
		local before = snapshot(f.data.mythlings)
		f.isLoaded = false
		expect(Mythlings.GetCapacity(f.player)).toBeNil()
		expect(capture(f.player)).toBeNil()
		expect(f.data.mythlings).toEqual(before)
		expect(f.dirtyCalls).toBe(0)
		expect(f.saveCalls).toBe(0)
	end)

	it(
		"rejects a stale session whose owned table no longer belongs to the loaded profile",
		function()
			local f = fixture(3)
			local staleOwned = f.data.mythlings
			local before = snapshot(staleOwned)
			f.data.mythlings = {}
			expect(Mythlings.GetCapacity(f.player)).toBeNil()
			expect(capture(f.player)).toBeNil()
			expect(staleOwned).toEqual(before)
			expect(f.data.mythlings).toEqual({})
			expect(f.dirtyCalls).toBe(0)
			expect(f.saveCalls).toBe(0)
		end
	)

	it("rejects the new grant if the active data session becomes unavailable", function()
		local f = fixture(23)
		local before = snapshot(f.data.mythlings)
		f.canMarkDirty = false
		expect(capture(f.player)).toBeNil()
		expect(f.data.mythlings).toEqual(before)
		expect(Mythlings.GetCapacity(f.player)).toEqual({ used = 23, limit = 24 })
		expect(f.dirtyCalls).toBe(1)
		expect(f.saveCalls).toBe(0)
	end)

	it("grants exactly one of two sequential attempts for the final slot", function()
		local f = fixture(23)
		local first = capture(f.player)
		local second = capture(f.player)
		assert(first, "[MythlingCapture.spec] Expected the final available slot")
		expect(second).toBeNil()
		expect(f.data.mythlings[first].typeId).toBe("mythling_0001")
		expect(Mythlings.GetCapacity(f.player)).toEqual({ used = 24, limit = 24 })
		expect(f.dirtyCalls).toBe(1)
		expect(f.saveCalls).toBe(1)
	end)
end)

describe("Legacy Mythling deletion safety", function()
	it("retains every permanent form even when unassigned with no pending XP", function()
		local f = fixture(0)
		for formId in MythlingForms do
			f.data.mythlings[formId] = {
				typeId = formId,
				variantId = "regular",
				claimedAt = 100,
				level = 6,
				xp = 37,
				pendingXp = 0,
			}
		end
		local before = snapshot(f.data.mythlings)
		for formId in MythlingForms do
			expect(Mythlings.Remove(f.player, formId)).toBe(false)
		end
		expect(f.data.mythlings).toEqual(before)
		expect(f.saveCalls).toBe(0)
	end)

	it("retains opaque forms with pending or invalid Shrine credit after unassignment", function()
		local f = fixture(1)
		local entry = f.data.mythlings.existing_1
		entry.standId = nil
		for _, pendingXp in { 0.25, -1 } do
			entry.pendingXp = pendingXp
			local before = snapshot(f.data.mythlings)
			expect(Mythlings.Remove(f.player, "existing_1")).toBe(false)
			expect(f.data.mythlings).toEqual(before)
		end
		expect(f.saveCalls).toBe(0)
	end)

	it("retains opaque forms referenced by canonical Shrine slots", function()
		local f = fixture(1)
		f.data.mythlings.existing_1.standId = nil
		f.data.mythlings.existing_1.pendingXp = 0
		local slots = { ["1"] = "existing_1" }
		f.data.base.shrines = {
			shrine_owned = {
				id = "shrine_owned",
				shrineId = "shrine_fire",
				buildSlotId = 1,
				level = 1,
				stored = 12,
				progress = 0.5,
				newWork = 0.01,
				workerIdsBySlot = slots,
			},
		}
		local before = snapshot(f.data.mythlings)
		expect(Mythlings.Remove(f.player, "existing_1")).toBe(false)
		expect(f.data.mythlings).toEqual(before)
		expect(slots).toEqual({ ["1"] = "existing_1" })
		local retainedShrines = f.data.base.shrines
		assert(retainedShrines, "[MythlingCapture.spec] Expected retained Shrines")
		expect(retainedShrines.shrine_owned.stored).toBe(12)
		expect(retainedShrines.shrine_owned.progress).toBe(0.5)
		expect(retainedShrines.shrine_owned.newWork).toBe(0.01)
		expect(f.saveCalls).toBe(0)
	end)

	it("fails closed when canonical Shrine assignment maps cannot prove unassignment", function()
		local f = fixture(1)
		f.data.mythlings.existing_1.standId = nil
		f.data.base.shrines = {
			shrine_owned = {
				id = "shrine_owned",
				shrineId = "shrine_fire",
				buildSlotId = 1,
				level = 1,
			},
		}
		local before = snapshot(f.data.mythlings)
		expect(Mythlings.Remove(f.player, "existing_1")).toBe(false)
		expect(f.data.mythlings).toEqual(before)
		expect(f.saveCalls).toBe(0)
	end)

	it("preserves ordinary prototype deletion when no Shrine work exists", function()
		for _, zeroPending in { false, true } do
			local f = fixture(2)
			f.data.mythlings.existing_1.standId = nil
			f.data.mythlings.existing_1.pendingXp = if zeroPending then 0 else nil
			f.data.base.shrines = {}
			local retained = table.clone(f.data.mythlings.existing_2)
			expect(Mythlings.Remove(f.player, "existing_1")).toBe(true)
			expect(f.data.mythlings.existing_1).toBeNil()
			expect(f.data.mythlings.existing_2).toEqual(retained)
			expect(f.saveCalls).toBe(1)
		end
	end)

	it("continues to reject prototypes assigned to legacy stands", function()
		local f = fixture(1)
		local before = snapshot(f.data.mythlings)
		expect(Mythlings.Remove(f.player, "existing_1")).toBe(false)
		expect(f.data.mythlings).toEqual(before)
		expect(f.saveCalls).toBe(0)
	end)
end)
