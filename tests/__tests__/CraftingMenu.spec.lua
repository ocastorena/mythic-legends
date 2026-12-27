--!strict
-- ServerStorage/Tests/__tests__/CraftingMenu.spec

local Shared = require(game:GetService("ReplicatedStorage").Shared.Types)
local Menu = require(game:GetService("StarterPlayer").StarterPlayerScripts.Controllers.CraftingMenu)
local Jest = require(script.Parent.Parent.DevPackages.JestGlobals)
local expect, it = Jest.expect, Jest.it

local cleanups: { () -> () } = {}
Jest.afterEach(function()
	for _, cleanup in cleanups do
		cleanup()
	end
	table.clear(cleanups)
end)

local function fixture()
	local changed = Instance.new("BindableEvent")
	local release = Instance.new("BindableEvent")
	local recipe: Shared.CraftingRecipeView = {
		recipeId = "ember_tonic",
		resultKind = "Consumable",
		resultDefinitionId = "ember_tonic",
		resultFinishId = "fire",
		quantity = 1,
		durationSeconds = 30,
		materialId = "fire_material",
		materialQuantity = 3,
		materialOwned = 9,
		goldCost = 20,
		canStart = true,
		discovered = true,
	}
	local function finished(id: string): Shared.CraftingInboxItem
		return {
			jobId = id,
			recipeId = recipe.recipeId,
			resultKind = recipe.resultKind,
			resultDefinitionId = recipe.resultDefinitionId,
			resultFinishId = recipe.resultFinishId,
			quantity = 1,
			completedAt = 90,
		}
	end
	local function queued(id: string, start: number): Shared.CraftingActiveJobView
		return {
			jobId = id,
			recipeId = recipe.recipeId,
			resultKind = recipe.resultKind,
			resultDefinitionId = recipe.resultDefinitionId,
			resultFinishId = recipe.resultFinishId,
			stationInstanceId = "station",
			quantity = 1,
			status = "Active",
			startedAt = start,
			completesAt = start + 30,
			remainingSeconds = start + 30 - 100,
			completionPending = false,
			canCancel = true,
			cancelRefundGold = 20,
			cancelRefundMaterials = { fire_material = 3 },
		}
	end
	local active = queued("active", 95)
	local view: Shared.CraftingStationView = {
		sampledAt = 100,
		stationInstanceId = "station",
		craftingStationId = "basic_crafting_station",
		busy = true,
		gold = 200,
		recipes = { recipe },
		activeJob = active,
		queue = { active, queued("waiting", 125) },
		inbox = { finished("copy-a"), finished("copy-b") },
	}
	local state = {
		revision = 11,
		reads = {} :: { string },
		starts = {} :: { Shared.StartCraftingRequest },
		cancels = {} :: { Shared.CancelCraftingRequest },
		collections = {} :: { Shared.CollectCraftingRequest },
		events = {} :: { string },
		release = release,
		holdRead = false,
		holdWrite = false,
		wrongCount = false,
	}
	local function checkpoint(revision: number)
		state.revision = revision
		changed:Fire("transactionRevision", revision)
	end
	local function reply(values: Shared.TransactionValues): Shared.TransactionResult
		if state.holdWrite then
			release.Event:Wait()
		end
		checkpoint(state.revision + 1)
		return { ok = true, revision = state.revision, values = values }
	end
	local session = Menu.new({
		OnStateChanged = changed.Event,
		Peek = function(key)
			return if key == "transactionRevision" then state.revision else nil
		end,
		GetRevision = function()
			return 700
		end,
	}, {
		read = function(request)
			table.insert(state.reads, request.stationInstanceId)
			local revision = state.revision
			if state.holdRead then
				release.Event:Wait()
			end
			return { ok = true, revision = revision, view = view }
		end,
		start = function(request)
			table.insert(state.starts, request)
			return reply({
				stationInstanceId = request.stationInstanceId,
				jobId = "new",
				resultDefinitionId = request.expectedDefinitionId,
				resultFinishId = request.expectedFinishId,
			})
		end,
		cancel = function(request)
			table.insert(state.cancels, request)
			return reply({ jobId = request.jobId })
		end,
		collect = function(request)
			table.insert(state.collections, request)
			return reply({
				stationInstanceId = request.stationInstanceId,
				collected = if state.wrongCount then 0 else #request.jobIds,
			})
		end,
	})
	table.insert(cleanups, function()
		session.Destroy()
		changed:Destroy()
		release:Destroy()
	end)
	local function open(station: string?)
		session.Open(station or "station", function(snapshot, code)
			table.insert(
				state.events,
				if snapshot then snapshot.stationInstanceId else code or "none"
			)
		end, function(action, result)
			local outcome = if result then result.code or "ok" else "unknown"
			table.insert(state.events, `{action}:{outcome}`)
		end)
	end
	return state, session, view, open, checkpoint
end

it("submits a current affordable recipe once with the full server quote", function()
	local state, session, view, open = fixture()
	local row = view.recipes[1]
	open()
	expect(session.Start(row)).toBe(false)
	task.wait()
	expect(session.Start(table.clone(row))).toBe(false)
	row.canStart = false
	expect(session.Start(row)).toBe(false)
	row.canStart = true
	expect(session.Start(row)).toBe(true)
	expect(session.Start(row)).toBe(false)
	expect(session.Cancel("active")).toBe(false)
	expect(session.Collect({ "copy-a" })).toBe(false)
	task.wait()
	task.wait()
	expect(#state.starts).toBe(1)
	local request = state.starts[1]
	expect(request.requestId:sub(1, 3)).toBe("11:")
	expect(request).toEqual({
		requestId = request.requestId,
		expectedRevision = 11,
		stationInstanceId = "station",
		recipeId = "ember_tonic",
		expectedGoldCost = 20,
		expectedMaterialId = "fire_material",
		expectedMaterialQuantity = 3,
		expectedDefinitionId = "ember_tonic",
		expectedFinishId = "fire",
		expectedQuantity = 1,
		expectedDurationSeconds = 30,
	})
	expect(state.events).toEqual({ "station", "Start:ok", "station" })
end)

it("cancels only the selected cancellable queue entry, even for duplicate recipes", function()
	local state, session, view, open = fixture()
	view.queue[1].canCancel = false
	open()
	task.wait()
	expect(session.Cancel("active")).toBe(false)
	expect(session.Cancel("copy-a")).toBe(false)
	expect(session.Cancel("missing")).toBe(false)
	expect(session.Cancel("waiting")).toBe(true)
	expect(session.Cancel("waiting")).toBe(false)
	task.wait()
	task.wait()
	expect(#state.cancels).toBe(1)
	expect(state.cancels[1].jobId).toBe("waiting")
	expect(state.cancels[1].expectedRevision).toBe(11)
	expect(state.events).toEqual({ "station", "Cancel:ok", "station" })
end)

it("snapshots exact selected Inbox copies and rejects duplicate, pending or stale IDs", function()
	local state, session, view, open = fixture()
	open()
	task.wait()
	expect(session.Collect({})).toBe(false)
	expect(session.Collect({ "copy-a", "copy-a" })).toBe(false)
	expect(session.Collect({ "copy-a", "waiting" })).toBe(false)
	local checked = { "copy-b" }
	expect(session.Collect(checked)).toBe(true)
	checked[1] = "copy-a"
	expect(session.Collect(checked)).toBe(false)
	table.remove(view.inbox, 2)
	task.wait()
	task.wait()
	expect(#state.collections).toBe(1)
	local request = state.collections[1]
	expect(request.expectedRevision).toBe(11)
	expect(request.stationInstanceId).toBe("station")
	expect(request.jobIds).toEqual({ "copy-b" })
	expect(session.Collect({ "copy-b" })).toBe(false)
	expect(state.events).toEqual({ "station", "Collect:ok", "station" })
end)

it("refreshes after an unconfirmed Collect All without granting or retrying it", function()
	local state, session, _, open = fixture()
	state.wrongCount = true
	open()
	task.wait()
	expect(session.Collect({ "copy-a", "copy-b" })).toBe(true)
	task.wait()
	task.wait()
	expect(state.collections[1].jobIds).toEqual({ "copy-a", "copy-b" })
	expect(#state.collections).toBe(1)
	expect(state.events).toEqual({ "station", "Collect:unknown", "station" })
end)

it("discards a different station and re-reads a view overtaken by a checkpoint", function()
	local state, session, view, open, checkpoint = fixture()
	open("wrong")
	task.wait()
	expect(session.Start(view.recipes[1])).toBe(false)
	state.holdRead = true
	open()
	task.wait()
	checkpoint(15)
	task.wait()
	state.holdRead = false
	state.release:Fire()
	task.wait()
	task.wait()
	expect(state.reads).toEqual({ "wrong", "station", "station" })
	expect(state.events).toEqual({ "DataUnavailable", "station" })
	expect(session.Collect({ "copy-a" })).toBe(true)
	task.wait()
	expect(state.collections[1].expectedRevision).toBe(15)
end)

it("ignores late reads, writes and checkpoints after session replacement or closing", function()
	local state, session, _, open, checkpoint = fixture()
	state.holdRead = true
	open("old")
	task.wait()
	state.holdRead = false
	open()
	state.release:Fire()
	task.wait()
	state.holdWrite = true
	expect(session.Collect({ "copy-a" })).toBe(true)
	task.wait()
	expect(#state.collections).toBe(1)
	session.Close()
	state.release:Fire()
	checkpoint(18)
	task.wait()
	session.Destroy()
	open()
	task.wait()
	expect(state.reads).toEqual({ "old", "station" })
	expect(state.events).toEqual({ "station" })
end)
