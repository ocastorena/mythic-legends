--!strict
-- ServerStorage/Tests/__tests__/CraftingJobs.spec

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Types = require(ReplicatedStorage.Shared.Types)
local Recipes = require(ReplicatedStorage.Shared.Configurations.EquipmentRecipes)
local AllRecipes = require(ReplicatedStorage.Shared.Configurations.CraftingRecipes)
local Crafting = require(ReplicatedStorage.Shared.Configurations.Crafting)
local CraftingJobs = require(ServerScriptService.Services.CraftingService.CraftingJobs)
local ProfileSchema = require(ServerScriptService.Services.DataService.ProfileSchema)
local InventoryCapacity = require(ServerScriptService.Shared.InventoryCapacity)
local PlayerDataTemplate = require(ServerStorage.Databases.PlayerDataTemplate)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local function copy<T>(value: T): T
	return (HttpService:JSONDecode(HttpService:JSONEncode(value)) :: unknown) :: T
end

local function request(recipeId: string?): Types.StartCraftingRequest
	local id = recipeId or "elemental_sword_shield_fire"
	local recipe = AllRecipes[id]
	local materialId, quantity = next(recipe.materials)
	assert(materialId and quantity, "[CraftingJobs.spec] Expected recipe input")
	return {
		requestId = "0:start",
		expectedRevision = 0,
		stationInstanceId = "craft_station",
		recipeId = id,
		expectedGoldCost = recipe.goldCost,
		expectedMaterialId = materialId,
		expectedMaterialQuantity = quantity,
		expectedDefinitionId = recipe.resultDefinitionId,
		expectedFinishId = recipe.resultFinishId,
		expectedQuantity = recipe.quantity,
		expectedDurationSeconds = recipe.durationSeconds,
	}
end

local function fixture(recipes: { [string]: Types.EquipmentRecipe }?)
	local data = copy(PlayerDataTemplate)
	local ready = ProfileSchema.Prepare(data, function()
		return "craft_station"
	end, 0)
	assert(ready, "[CraftingJobs.spec] Fixture preparation failed")
	data.currency.gold = 1_000
	for _, element in { "fire", "water", "earth", "air", "light", "dark" } do
		data.materials[`{element}_material`] = { total = 100 }
	end
	local ids: { string } = {}
	local jobs = CraftingJobs.new({
		isEquipmentAvailable = function()
			return true
		end,
		recipes = recipes,
		createId = function(prefix: string): string
			local id = `{prefix}_{#ids + 1}`
			table.insert(ids, id)
			return id
		end,
	})
	return { data = data, jobs = jobs, ids = ids }
end

local function onlyJob(data: Types.PlayerDoc): (string, Types.CraftingJob)
	local saved = assert(data.craftingJobs, "[CraftingJobs.spec] Expected jobs")
	local id, job = next(saved)
	assert(id and job, "[CraftingJobs.spec] Expected one job")
	return id, job
end

describe("CraftingJobs", function()
	it("hides inactive sets before and after discovery and rejects their exact quotes", function()
		local f = fixture()
		f.data.discoveredRecipes = { elemental_sword_shield_fire = true }
		local live = CraftingJobs.new()
		local before = copy(f.data)
		local view = assert(live.ReadStation(f.data, 0, "craft_station"))
		expect(#view.recipes).toBe(6)
		for _, row in view.recipes do
			expect(row.resultKind).toBe("Consumable")
		end
		for id in Recipes do
			expect(live.StartToDraft(f.data, 0, request(id)).code).toBe("InvalidRecipe")
		end
		expect(f.data).toEqual(before)
		expect(live.StartToDraft(f.data, 0, request("ember_tonic")).ok).toBe(true)
	end)

	it(
		"shows and starts only the available finish from a partially released recipe list",
		function()
			local f = fixture()
			local jobs = CraftingJobs.new({
				recipes = Recipes,
				isEquipmentAvailable = function(id, finish)
					return id == "elemental_sword_shield" and finish == "water"
				end,
			})
			local view = assert(jobs.ReadStation(f.data, 0, "craft_station"))
			expect(#view.recipes).toBe(1)
			expect(view.recipes[1].recipeId).toBe("elemental_sword_shield_water")
			expect(jobs.StartToDraft(f.data, 0, request()).code).toBe("InvalidRecipe")
			expect(jobs.StartToDraft(f.data, 0, request(view.recipes[1].recipeId)).ok).toBe(true)
		end
	)

	it("keeps the refund and deadline available for a hidden paid job", function()
		local f = fixture()
		expect(f.jobs.StartToDraft(f.data, 0, request()).ok).toBe(true)
		local live = CraftingJobs.new()
		local view = assert(live.ReadStation(f.data, 20, "craft_station"))
		local job = assert(view.activeJob, "Expected a cancellable job")
		expect(job.recipeId).toBe("")
		expect(job.resultDefinitionId).toBe("")
		expect(job.resultFinishId).toBe("")
		expect(job.canCancel).toBe(true)
		expect(job.remainingSeconds).toBe(40)
		expect(live.CancelToDraft(f.data, 20, job.jobId).ok).toBe(true)
		expect(f.data.currency.gold).toBe(1000)
		expect(f.data.materials.fire_material.total).toBe(100)
	end)

	it("preserves hidden paid output while collecting other Inbox items", function()
		local f = fixture()
		expect(f.jobs.StartToDraft(f.data, 0, request()).ok).toBe(true)
		local id, job = onlyJob(f.data)
		local outputId = assert(job.receipt, "Expected a paid receipt").result.instanceIds[1]
		local live = CraftingJobs.new()
		expect(live.StartToDraft(f.data, 1, request("ember_tonic")).ok).toBe(true)
		expect(live.SettleDueToDraft(f.data, 90).ok).toBe(true)
		local view = assert(live.ReadStation(f.data, 90, "craft_station"))
		expect(#view.inbox).toBe(1)
		local potion = view.inbox[1]
		expect(potion.resultKind).toBe("Consumable")
		expect(live.CollectToDraft(f.data, 90, { potion.jobId, id }).code).toBe("InboxChanged")
		expect(live.CollectToDraft(f.data, 90, { potion.jobId }).ok).toBe(true)
		expect(job.status).toBe("Ready")
		expect(job.reservations.equipment).toBe(1)
		expect(f.data.equipment[outputId]).toBeNil()
		expect(f.jobs.CollectToDraft(f.data, 90, { id }).ok).toBe(true)
		expect(f.data.equipment[outputId].finishId).toBe("fire")
		expect(job.reservations.equipment).toBe(0)
	end)

	it(
		"starts every launch recipe with exact costs, promised IDs, and both reservations",
		function()
			for recipeId, recipe in Recipes do
				local f = fixture()
				local before = copy(f.data)
				local result = f.jobs.StartToDraft(f.data, 10, request(recipeId))
				expect(result.ok).toBe(true)
				local id, job = onlyJob(f.data)
				local receipt = assert(job.receipt, "[CraftingJobs.spec] Expected receipt")
				expect(result.values).toEqual({
					jobId = id,
					status = "Active",
					completesAt = 70,
					resultDefinitionId = recipe.resultDefinitionId,
					resultFinishId = recipe.resultFinishId,
					quantity = 1,
					stationInstanceId = "craft_station",
					goldSpent = 100,
				})
				expect(job.status).toBe("Active")
				expect(job.reservations).toEqual({ equipment = 1, materials = recipe.materials })
				expect(receipt.version).toBe(1)
				expect(receipt.recipeId).toBe(recipeId)
				expect(receipt.stationId).toBe("craft_station")
				expect(receipt.craftingStationId).toBe("basic_crafting_station")
				expect(receipt.startedAt).toBe(10)
				expect(receipt.completesAt).toBe(70)
				expect(receipt.paid).toEqual({ gold = 100, materials = recipe.materials })
				expect(receipt.result.definitionId).toBe(recipe.resultDefinitionId)
				expect(receipt.result.finishId).toBe(recipe.resultFinishId)
				expect(#receipt.result.instanceIds).toBe(1)
				expect(f.data.currency.gold).toBe(900)
				for materialId in recipe.materials do
					expect(f.data.materials[materialId].total).toBe(90)
				end
				expect(f.data.equipment).toEqual(before.equipment)
				expect(f.data.combatLoadout).toEqual(before.combatLoadout)
				expect(f.data.mythlings).toEqual(before.mythlings)
				expect(f.data.productionClock).toEqual(before.productionClock)
				expect(f.data.base).toEqual(before.base)
				expect(InventoryCapacity.GetUsage(f.data, "equipment")).toEqual({
					used = 2,
					limit = 12,
				})
				expect(InventoryCapacity.GetUsage(f.data, "materials").used).toBe(6)
			end
		end
	)

	it(
		"settles at the saved deadline into the Inbox, then delivers once without auto-equip",
		function()
			for _, now in { 70, 100_000 } do
				local f = fixture()
				expect(f.jobs.StartToDraft(f.data, 10, request()).ok).toBe(true)
				local id, active = onlyJob(f.data)
				local receipt = assert(active.receipt, "[CraftingJobs.spec] Expected receipt")
				local outputId = receipt.result.instanceIds[1]
				local before = copy(f.data)
				expect(f.jobs.SettleDueToDraft(f.data, 69.999).ok).toBe(true)
				expect(f.data).toEqual(before)
				f.data = copy(f.data)
				expect(f.jobs.SettleDueToDraft(f.data, now).ok).toBe(true)
				local _, completed = onlyJob(f.data)
				expect(completed.status).toBe("Ready")
				expect(completed.reservations).toEqual({ equipment = 1, materials = {} })
				expect(f.data.equipment[outputId]).toBeNil()
				expect(f.jobs.CollectToDraft(f.data, now, { id }).ok).toBe(true)
				expect(completed.status).toBe("Completed")
				expect(completed.reservations).toEqual({ equipment = 0, materials = {} })
				expect(f.data.equipment[outputId]).toEqual({
					definitionId = "elemental_sword_shield",
					finishId = "fire",
				})
				expect(f.data.currency.gold).toBe(900)
				expect(f.data.materials.fire_material.total).toBe(90)
				expect(f.data.combatLoadout).toEqual(before.combatLoadout)
				local after = copy(f.data)
				expect(f.jobs.CollectToDraft(f.data, now + 1, { id }).code).toBe("InboxChanged")
				expect(f.jobs.SettleDueToDraft(f.data, now + 1).ok).toBe(true)
				expect(f.jobs.CancelToDraft(f.data, now + 1, id).values).toEqual({
					jobId = id,
					status = "Completed",
					goldRefunded = 0,
				})
				expect(f.data).toEqual(after)
			end
		end
	)

	it(
		"refunds exactly paid costs only before the deadline and lets due completion win cancellation",
		function()
			for _, now in { 69.999, 70 } do
				local f = fixture()
				expect(f.jobs.StartToDraft(f.data, 10, request()).ok).toBe(true)
				local id, job = onlyJob(f.data)
				local receipt = assert(job.receipt, "[CraftingJobs.spec] Expected receipt")
				local outputId = receipt.result.instanceIds[1]
				local cancelled = now < 70
				expect(f.jobs.CancelToDraft(f.data, now, id).values).toEqual({
					jobId = id,
					status = if cancelled then "Cancelled" else "Ready",
					goldRefunded = if cancelled then 100 else 0,
				})
				expect(f.data.currency.gold).toBe(if cancelled then 1_000 else 900)
				expect(f.data.materials.fire_material.total).toBe(if cancelled then 100 else 90)
				expect(f.data.equipment[outputId]).toBeNil()
				expect(job.reservations).toEqual({
					equipment = if cancelled then 0 else 1,
					materials = {},
				})
				local after = copy(f.data)
				expect(f.jobs.CancelToDraft(f.data, 100, id).ok).toBe(true)
				expect(f.jobs.SettleDueToDraft(f.data, 1_000).ok).toBe(true)
				expect(f.data).toEqual(after)
			end
		end
	)

	it("honors saved output, costs, and deadline after recipe removal or tuning changes", function()
		for _, cancel in { true, false } do
			local f = fixture()
			expect(f.jobs.StartToDraft(f.data, 10, request()).ok).toBe(true)
			local id, job = onlyJob(f.data)
			local receipt = assert(job.receipt, "[CraftingJobs.spec] Expected receipt")
			local beforeReceipt = copy(receipt)
			local changed = CraftingJobs.new({
				recipes = {},
				isEquipmentAvailable = function()
					return true
				end,
			})
			local result = if cancel
				then changed.CancelToDraft(f.data, 50, id)
				else changed.SettleDueToDraft(f.data, 70)
			expect(result.ok).toBe(true)
			if not cancel then
				expect(changed.CollectToDraft(f.data, 70, { id }).ok).toBe(true)
			end
			expect(receipt.paid).toEqual(beforeReceipt.paid)
			expect(receipt.result).toEqual(beforeReceipt.result)
			expect(receipt.completesAt).toBe(70)
			expect(f.data.currency.gold).toBe(if cancel then 1_000 else 900)
		end
	end)

	it(
		"shows an old Shield job as a set while honoring its original refund and deadline",
		function()
			for _, now in { 69, 70 } do
				local f = fixture()
				f.data.craftingJobs = {
					old = {
						status = "Active",
						reservations = { equipment = 1, materials = { fire_material = 5 } },
						receipt = {
							version = 1,
							recipeId = "elemental_shield_fire",
							stationId = "craft_station",
							craftingStationId = "basic_crafting_station",
							startedAt = 10,
							completesAt = 70,
							result = {
								definitionId = "elemental_shield",
								finishId = "fire",
								quantity = 1,
								instanceIds = { "promised" },
							},
							paid = { gold = 50, materials = { fire_material = 5 } },
						},
					},
				}
				local view = assert(f.jobs.ReadStation(f.data, 60, "craft_station"))
				local active = assert(view.activeJob, "[CraftingJobs.spec] Expected active job")
				expect(active.resultDefinitionId).toBe("elemental_sword_shield")
				expect(active.resultFinishId).toBe("fire")
				expect(active.remainingSeconds).toBe(10)
				expect(active.cancelRefundGold).toBe(50)
				expect(active.cancelRefundMaterials).toEqual({ fire_material = 5 })
				expect(f.jobs.CancelToDraft(f.data, now, "old").ok).toBe(true)
				local _, job = onlyJob(f.data)
				local receipt = assert(job.receipt, "[CraftingJobs.spec] Expected receipt")
				expect(receipt.result.definitionId).toBe("elemental_shield")
				expect(job.reservations).toEqual({ equipment = 0, materials = {} })
				if now == 69 then
					expect(f.data.equipment.promised).toBeNil()
					expect(f.data.discoveredRecipes).toBeNil()
					expect(f.data.currency.gold).toBe(1_050)
					expect(f.data.materials.fire_material.total).toBe(105)
				else
					local discovered = assert(f.data.discoveredRecipes, "Expected migrated recipe")
					expect(discovered.elemental_sword_shield_fire).toBe(true)
					expect(f.data.equipment.promised).toEqual({
						definitionId = "elemental_sword_shield",
						finishId = "fire",
					})
					expect(f.data.currency.gold).toBe(1_000)
					expect(f.data.materials.fire_material.total).toBe(100)
				end
			end
		end
	)

	it(
		"reserves and delivers each configured output copy with a distinct retained instance ID",
		function()
			local recipes = copy(Recipes)
			recipes.elemental_sword_shield_fire.quantity = 2
			local f = fixture(recipes)
			local selected = request()
			selected.expectedQuantity = 2
			expect(f.jobs.StartToDraft(f.data, 0, selected).ok).toBe(true)
			local jobId, job = onlyJob(f.data)
			local receipt = assert(job.receipt, "[CraftingJobs.spec] Expected receipt")
			expect(job.reservations.equipment).toBe(2)
			expect(#receipt.result.instanceIds).toBe(2)
			expect(receipt.result.instanceIds[1] == receipt.result.instanceIds[2]).toBe(false)
			expect(f.jobs.SettleDueToDraft(f.data, 60).ok).toBe(true)
			expect(f.jobs.CollectToDraft(f.data, 60, { jobId }).ok).toBe(true)
			for _, id in receipt.result.instanceIds do
				expect(f.data.equipment[id]).toEqual({
					definitionId = "elemental_sword_shield",
					finishId = "fire",
				})
			end
		end
	)

	it(
		"counts one equipped starter and rejects starting without output or existing Material room",
		function()
			for _, reason in { "equipment", "materials", "gold", "ingredients", "station", "quote" } do
				local f = fixture()
				local selected = request()
				local code = "InventoryFull"
				if reason == "equipment" then
					for index = 1, 11 do
						f.data.equipment[`old_{index}`] = { definitionId = "retained_gear" }
					end
				elseif reason == "materials" then
					f.data.materials.legacy = { total = 7_000 }
					code = "MaterialCapacityTooSmall"
				elseif reason == "gold" then
					f.data.currency.gold = 99
					code = "InsufficientGold"
				elseif reason == "ingredients" then
					f.data.materials.fire_material.total = 9
					code = "InsufficientMaterials"
				elseif reason == "station" then
					selected.stationInstanceId = "other_station"
					code = "StationChanged"
				else
					selected.expectedFinishId = "water"
					code = "RecipeChanged"
				end
				local before = copy(f.data)
				expect(f.jobs.StartToDraft(f.data, 0, selected).code).toBe(code)
				expect(f.data).toEqual(before)
			end
			local f = fixture()
			for index = 1, 10 do
				f.data.equipment[`old_{index}`] = { definitionId = "retained_gear" }
			end
			expect(f.jobs.StartToDraft(f.data, 0, request()).ok).toBe(true)
			expect(InventoryCapacity.GetUsage(f.data, "equipment")).toEqual({
				used = 12,
				limit = 12,
			})
		end
	)

	it(
		"preserves multiple opaque active legacy jobs without imposing the canonical job limit",
		function()
			local f = fixture()
			local saved = assert(f.data.craftingJobs, "[CraftingJobs.spec] Expected jobs")
			for _, id in { "legacy_first", "legacy_second" } do
				saved[id] = {
					status = "Active",
					reservations = { equipment = 1, materials = { fire_material = 5 } },
				}
			end
			local before = copy(f.data)
			expect(f.jobs.SettleDueToDraft(f.data, 1_000).ok).toBe(true)
			for _, id in { "legacy_first", "legacy_second" } do
				expect(f.jobs.CancelToDraft(f.data, 1_000, id).code).toBe("UnsupportedLegacyJob")
			end
			expect(f.jobs.StartToDraft(f.data, 1_000, request()).code).toBe("StationBusy")
			expect(f.data).toEqual(before)
		end
	)

	it(
		"settles a canonical promise alongside multiple active legacy jobs without resolving them",
		function()
			local f = fixture()
			expect(f.jobs.StartToDraft(f.data, 0, request()).ok).toBe(true)
			local id, job = onlyJob(f.data)
			local receipt = assert(job.receipt, "[CraftingJobs.spec] Expected receipt")
			local saved = assert(f.data.craftingJobs, "[CraftingJobs.spec] Expected jobs")
			for _, legacyId in { "legacy_first", "legacy_second" } do
				saved[legacyId] = {
					status = "Active",
					reservations = { equipment = 1, materials = { water_material = 5 } },
				}
			end
			local first, second = copy(saved.legacy_first), copy(saved.legacy_second)
			expect(f.jobs.SettleDueToDraft(f.data, 60).ok).toBe(true)
			expect(saved[id].status).toBe("Ready")
			expect(f.jobs.CollectToDraft(f.data, 60, { id }).ok).toBe(true)
			expect(f.data.equipment[receipt.result.instanceIds[1]]).toEqual({
				definitionId = "elemental_sword_shield",
				finishId = "fire",
			})
			expect(saved.legacy_first).toEqual(first)
			expect(saved.legacy_second).toEqual(second)
			expect(f.data.currency.gold).toBe(900)
			expect(f.data.materials.fire_material.total).toBe(90)
			expect(f.data.materials.water_material.total).toBe(100)
			expect(f.jobs.StartToDraft(f.data, 60, request()).code).toBe("StationBusy")
		end
	)

	it("rejects colliding generated IDs before charging or reserving anything", function()
		for _, id in { "starter_wooden_sword", "", string.rep("x", 129) } do
			local f = fixture()
			local jobs = CraftingJobs.new({
				isEquipmentAvailable = function()
					return true
				end,
				createId = function(_prefix: string): string
					return id
				end,
			})
			local before = copy(f.data)
			expect(jobs.StartToDraft(f.data, 0, request()).code).toBe("InstanceIdConflict")
			expect(f.data).toEqual(before)
		end
	end)

	it(
		"rejects malformed canonical receipts instead of delivering partial output or refund",
		function()
			for _, reason in { "version", "deadline", "reservation", "quantity", "paid" } do
				local f = fixture()
				expect(f.jobs.StartToDraft(f.data, 0, request()).ok).toBe(true)
				local id, job = onlyJob(f.data)
				local raw = job :: any
				if reason == "version" then
					raw.receipt.version = 2
				elseif reason == "deadline" then
					raw.receipt.completesAt = -1
				elseif reason == "reservation" then
					raw.reservations.equipment = 0
				elseif reason == "quantity" then
					raw.receipt.result.quantity = 2
				else
					raw.receipt.paid.gold = -1
				end
				local before = copy(f.data)
				expect(f.jobs.SettleDueToDraft(f.data, 100).ok).toBe(false)
				expect(f.jobs.CancelToDraft(f.data, 100, id).ok).toBe(false)
				expect(f.data).toEqual(before)
			end
		end
	)

	it(
		"checks every promised output ID before granting any part of a due multi-copy job",
		function()
			local recipes = copy(Recipes)
			recipes.elemental_sword_shield_fire.quantity = 2
			local f = fixture(recipes)
			local selected = request()
			selected.expectedQuantity = 2
			expect(f.jobs.StartToDraft(f.data, 0, selected).ok).toBe(true)
			local _, job = onlyJob(f.data)
			local receipt = assert(job.receipt, "[CraftingJobs.spec] Expected receipt")
			f.data.equipment[receipt.result.instanceIds[2]] = { definitionId = "retained_gear" }
			local before = copy(f.data)
			expect(f.jobs.SettleDueToDraft(f.data, 60).code).toBe("InstanceIdConflict")
			expect(f.data).toEqual(before)
		end
	)

	it(
		"queues mixed recipes serially and preserves uncollected copies through offline time",
		function()
			local f = fixture()
			local function start(id: string, now: number): string
				local values =
					assert(f.jobs.StartToDraft(f.data, now, request(id)).values, "Expected craft")
				return values.jobId :: string
			end
			local first = start("ember_tonic", 10.25)
			local weapon = start("elemental_sword_shield_fire", 11)
			local third = start("ember_tonic", 12)
			local view = assert(f.jobs.ReadStation(f.data, 13, "craft_station"))
			expect(view.blockingCode).toBe("QueueFull")
			expect(view.queue[1].jobId).toBe(first)
			expect(view.queue[2].jobId).toBe(weapon)
			expect(view.queue[3].jobId).toBe(third)
			expect(view.queue[1].completesAt).toBe(40.25)
			expect(view.queue[2].startedAt).toBe(40.25)
			expect(view.queue[2].completesAt).toBe(100.25)
			expect(view.queue[3].completesAt).toBe(130.25)
			expect(view.queue[1].resultKind).toBe("Consumable")
			expect(#view.inbox).toBe(0)
			expect(view.gold).toBe(860)
			expect(f.data.materials.fire_material.total).toBe(84)
			expect(InventoryCapacity.GetUsage(f.data, "equipment").used).toBe(2)
			local before = copy(f.data)
			expect(f.jobs.StartToDraft(f.data, 14, request()).code).toBe("QueueFull")
			expect(f.jobs.CollectToDraft(f.data, 14, { first }).code).toBe("InboxChanged")
			expect(f.data).toEqual(before)
			f.data = copy(f.data)
			expect(f.jobs.SettleDueToDraft(f.data, 40.25).ok).toBe(true)
			local learned = assert(f.data.discoveredRecipes, "Expected discovered recipe")
			expect(learned.ember_tonic).toBe(true)
			expect(learned.elemental_sword_shield_fire).toBeNil()
			expect(f.data.craftedConsumables).toBeNil()
			expect(f.jobs.SettleDueToDraft(f.data, 1000).ok).toBe(true)
			local ready = assert(f.jobs.ReadStation(f.data, 1000, "craft_station"))
			expect(#ready.queue).toBe(0)
			expect(#ready.inbox).toBe(3)
			expect(ready.inbox[1].jobId).toBe(first)
			expect(ready.inbox[2].jobId).toBe(weapon)
			expect(ready.inbox[3].jobId).toBe(third)
			expect(ready.inbox[3].completedAt).toBe(130.25)
			expect(InventoryCapacity.GetUsage(f.data, "equipment").used).toBe(2)
			local untouched = copy(f.data)
			for _, selection in { { first, first }, { third, "missing" }, {} } do
				expect(f.jobs.CollectToDraft(f.data, 1001, selection).code).toBe("InboxChanged")
				expect(f.data).toEqual(untouched)
			end
			expect(f.jobs.CollectToDraft(f.data, 1001, { third, weapon }).ok).toBe(true)
			expect(assert(f.data.craftedConsumables, "Expected collected tonic").ember_tonic).toBe(
				1
			)
			expect(InventoryCapacity.GetUsage(f.data, "equipment").used).toBe(2)
			local remaining = assert(f.jobs.ReadStation(f.data, 1001, "craft_station"))
			expect(#remaining.inbox).toBe(1)
			expect(remaining.inbox[1].jobId).toBe(first)
			expect(f.jobs.CollectToDraft(f.data, 1002, { first }).ok).toBe(true)
			expect(assert(f.data.craftedConsumables, "Expected collected tonics").ember_tonic).toBe(
				2
			)
			expect(f.data.currency.gold).toBe(860)
			expect(f.data.materials.fire_material.total).toBe(84)
		end
	)

	it("refunds waiting jobs or the active job without resetting earlier work", function()
		for _, index in { 1, 2, 3 } do
			local f = fixture()
			for _, recipe in { "ember_tonic", "elemental_sword_shield_fire", "dusk_elixir" } do
				expect(f.jobs.StartToDraft(f.data, 0, request(recipe)).ok).toBe(true)
			end
			local before = assert(f.jobs.ReadStation(f.data, 1, "craft_station"))
			local cancelled = before.queue[index]
			local result = f.jobs.CancelToDraft(f.data, 5.75, cancelled.jobId)
			expect(result.ok).toBe(true)
			expect(f.data.currency.gold).toBe(before.gold + cancelled.cancelRefundGold)
			local after = assert(f.jobs.ReadStation(f.data, 5.75, "craft_station"))
			expect(#after.queue).toBe(2)
			expect(after.queue[1].startedAt).toBe(if index == 1 then 5.75 else 0)
			expect(after.queue[1].completesAt).toBe(if index == 1 then 65.75 else 30)
			expect(after.queue[2].startedAt).toBe(after.queue[1].completesAt)
			expect(after.queue[2].completesAt).toBe(
				if index == 1 then 95.75 elseif index == 2 then 60 else 90
			)
			expect(f.jobs.SettleDueToDraft(f.data, 200).ok).toBe(true)
			expect(assert(f.data.discoveredRecipes, "Expected other recipes")[cancelled.recipeId]).toBeNil()
			expect(f.jobs.CollectToDraft(f.data, 200, { cancelled.jobId }).code).toBe(
				"InboxChanged"
			)
		end
	end)

	it("allows potions with full Equipment but reserves room for the promised stack", function()
		local f = fixture()
		for index = 1, 11 do
			f.data.equipment[`gear_{index}`] = { definitionId = "retained_gear" }
		end
		f.data.craftedConsumables = { ember_tonic = 2 ^ 53 - 2 }
		expect(f.jobs.StartToDraft(f.data, 0, request("ember_tonic")).ok).toBe(true)
		local id = onlyJob(f.data)
		expect(f.jobs.StartToDraft(f.data, 1, request()).code).toBe("InventoryFull")
		expect(f.jobs.StartToDraft(f.data, 1, request("ember_tonic")).code).toBe(
			"ArithmeticOverflow"
		)
		expect(f.jobs.SettleDueToDraft(f.data, 30).ok).toBe(true)
		expect(f.jobs.StartToDraft(f.data, 31, request("ember_tonic")).code).toBe(
			"ArithmeticOverflow"
		)
		expect(f.jobs.CollectToDraft(f.data, 32, { id }).ok).toBe(true)
		local owned = assert(f.data.craftedConsumables, "Expected tonic stack")
		expect(owned.ember_tonic).toBe(2 ^ 53 - 1)
	end)

	it("rejects overlapping promises and a backward clock before moving the queue", function()
		local f = fixture()
		expect(f.jobs.StartToDraft(f.data, 1, request()).ok).toBe(true)
		local first = onlyJob(f.data)
		expect(f.jobs.StartToDraft(f.data, 8, request()).ok).toBe(true)
		local original = copy(f.data)
		expect(f.jobs.CancelToDraft(f.data, 7, first).code).toBe("InvalidTimestamp")
		expect(f.data).toEqual(original)
		local jobs = assert(f.data.craftingJobs, "Expected pending jobs")
		local receipt = assert(jobs[first].receipt, "Expected receipt")
		receipt.completesAt += 1
		expect(f.jobs.SettleDueToDraft(f.data, 200).code).toBe("InvalidCraftingState")
	end)

	it("bounds outstanding deliveries without pruning any paid Inbox entry", function()
		local f = fixture()
		f.data.currency.gold = 10_000
		f.data.materials.fire_material.total = 300
		local selected = request("ember_tonic")
		local now = 0
		for _ = 1, Crafting.maxInbox do
			expect(f.jobs.StartToDraft(f.data, now, selected).ok).toBe(true)
			now += selected.expectedDurationSeconds
		end
		expect(f.jobs.SettleDueToDraft(f.data, now).ok).toBe(true)
		local view = assert(f.jobs.ReadStation(f.data, now, "craft_station"))
		expect(#view.inbox).toBe(Crafting.maxInbox)
		expect(view.blockingCode).toBe("InboxFull")
		expect(f.jobs.StartToDraft(f.data, now, selected).code).toBe("InboxFull")
		local ids: { string } = {}
		for _, item in view.inbox do
			table.insert(ids, item.jobId)
		end
		expect(f.jobs.CollectToDraft(f.data, now, ids).ok).toBe(true)
		expect(assert(f.data.craftedConsumables, "Expected collected Inbox").ember_tonic).toBe(
			Crafting.maxInbox
		)
		expect(f.jobs.StartToDraft(f.data, now, selected).ok).toBe(true)
	end)

	it("keeps refund addition exact at the maximum safe Gold balance", function()
		local f = fixture()
		expect(f.jobs.StartToDraft(f.data, 0, request()).ok).toBe(true)
		local id = onlyJob(f.data)
		f.data.currency.gold = 2 ^ 53 - 1 - 100
		expect(f.jobs.CancelToDraft(f.data, 1, id).ok).toBe(true)
		expect(f.data.currency.gold).toBe(2 ^ 53 - 1)
	end)

	it("bounds resolved canonical history while retaining unrelated legacy records", function()
		local f = fixture()
		local saved = assert(f.data.craftingJobs, "[CraftingJobs.spec] Expected jobs")
		saved.legacy = { status = "Completed", reservations = { equipment = 0, materials = {} } }
		local legacy = copy(saved.legacy)
		for index = 1, 35 do
			local result = f.jobs.StartToDraft(f.data, index, request())
			expect(result.ok).toBe(true)
			local values = assert(result.values, "[CraftingJobs.spec] Expected start result")
			expect(f.jobs.CancelToDraft(f.data, index, values.jobId :: string).ok).toBe(true)
		end
		local canonical = 0
		for _, job in saved do
			if job.receipt then
				canonical += 1
			end
		end
		expect(canonical).toBe(32)
		expect(saved.legacy).toEqual(legacy)
		expect(f.data.currency.gold).toBe(1_000)
		expect(f.data.materials.fire_material.total).toBe(100)
	end)
end)
