--!strict
-- ServerStorage/Tests/__tests__/ShrineMenu.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Shared = require(ReplicatedStorage.Shared.Types)
local ShrineMenu = require(StarterPlayer.StarterPlayerScripts.Controllers.ShrineMenu)
local expect, it = JestGlobals.expect, JestGlobals.it

local function fixture()
	local changed = Instance.new("BindableEvent")
	local release = Instance.new("BindableEvent")
	local worker: Shared.ShrineWorkerView = {
		workerId = "worker-a",
		formId = "mythling_0001",
		level = 2,
		xp = 31,
		yieldPerHour = 12.12,
	}
	local view: Shared.ShrineView = {
		shrineInstanceId = "fire-a",
		shrineId = "fire_shrine",
		buildSlotId = 2,
		level = 1,
		maxLevel = 3,
		element = "Fire",
		materialId = "fire_material",
		stored = 40,
		storageCapacity = 300,
		yieldPerHour = 0,
		isProducing = false,
		productionProgress = 0.5,
		slots = { { slotId = 1 } },
		availableWorkers = { worker },
		gold = 1_500,
		ownedMaterialQuantity = 500,
		inventoryRoom = 12,
		collectable = 12,
		canCollect = true,
		canDismantle = false,
		upgrade = {
			expectedLevel = 1,
			level = 2,
			materialId = "fire_material",
			goldCost = 1_000,
			materialQuantity = 400,
			ownedMaterialQuantity = 500,
			workerSlots = 2,
			storageCapacity = 1_200,
			canUpgrade = true,
		},
	}
	local state = {
		revision = 11,
		reads = {} :: { Shared.GetShrineRequest },
		assigns = {} :: { Shared.AssignShrineWorkerRequest },
		removals = {} :: { Shared.RemoveShrineWorkerRequest },
		collections = {} :: { Shared.CollectShrineRequest },
		upgrades = {} :: { Shared.UpgradeShrineRequest },
		events = {} :: { string },
		release = release,
		code = nil :: string?,
		waitForRead = false,
		waitForWrite = false,
		failWrite = false,
		resultCode = nil :: string?,
		otherWorker = false,
		wrongPrice = false,
	}
	local function checkpoint(revision: number)
		state.revision = revision
		changed:Fire("transactionRevision", revision)
	end
	local function reply(values: Shared.TransactionValues): Shared.TransactionResult
		if state.waitForWrite then
			release.Event:Wait()
		end
		if state.failWrite then
			error("Test lost reply")
		end
		checkpoint(state.revision + 1)
		return {
			ok = state.resultCode == nil,
			code = state.resultCode,
			revision = state.revision,
			values = if state.resultCode then nil else values,
		}
	end
	local session = ShrineMenu.new({
		Peek = function(key)
			return if key == "transactionRevision" then state.revision else nil
		end,
		GetRevision = function()
			return 900
		end,
		OnStateChanged = changed.Event,
	}, {
		getShrine = function(request)
			table.insert(state.reads, request)
			local revision = state.revision
			if state.waitForRead then
				release.Event:Wait()
			end
			return { ok = state.code == nil, revision = revision, view = view, code = state.code }
		end,
		assign = function(request)
			table.insert(state.assigns, request)
			return reply({
				shrineInstanceId = request.shrineInstanceId,
				slotId = request.slotId,
				workerId = if state.otherWorker then "worker-b" else request.workerId,
			})
		end,
		remove = function(request)
			table.insert(state.removals, request)
			return reply({
				shrineInstanceId = request.shrineInstanceId,
				slotId = request.slotId,
				workerId = request.expectedWorkerId,
			})
		end,
		collect = function(request)
			table.insert(state.collections, request)
			return reply({
				shrineInstanceId = request.shrineInstanceId,
				materialId = request.expectedMaterialId,
				collected = request.quantity or 0,
				remaining = view.stored - (request.quantity or 0),
			})
		end,
		upgrade = function(request)
			table.insert(state.upgrades, request)
			return reply({
				shrineInstanceId = request.shrineInstanceId,
				previousLevel = request.expectedLevel,
				level = request.expectedLevel + 1,
				materialId = request.expectedMaterialId,
				goldSpent = if state.wrongPrice then 0 else request.expectedGoldCost,
				materialsSpent = request.expectedMaterialQuantity,
			})
		end,
	})
	local function open(id: string?)
		session.Open(id or view.shrineInstanceId, function(snapshot, code)
			local label = if snapshot then snapshot.shrineInstanceId else "none"
			table.insert(state.events, if code then `{label}:{code}` else label)
		end, function(action, result)
			local outcome = if result then result.code or "ok" else "unknown"
			table.insert(state.events, `{action}:{outcome}`)
		end)
	end
	local function cleanup()
		session.Destroy()
		changed:Destroy()
		release:Destroy()
	end
	return state, session, view, open, checkpoint, cleanup
end

it("sends only a confirmed candidate and removes only the selected occupant", function()
	local state, session, view, open, _, cleanup = fixture()
	open()
	expect(session.Assign(1, "worker-a")).toBe(false)
	task.wait()
	expect(state.reads[1]).toEqual({ shrineInstanceId = "fire-a" })
	expect(session.Assign(2, "worker-a")).toBe(false)
	expect(session.Assign(1, "worker-b")).toBe(false)
	expect(session.Remove(1, "worker-a")).toBe(false)
	expect(session.Assign(1, "worker-a")).toBe(true)
	expect(session.Assign(1, "worker-a")).toBe(false)
	expect(session.Collect(1)).toBe(false)
	view.slots[1].worker = view.availableWorkers[1]
	view.availableWorkers = {}
	task.wait()
	task.wait()
	local request = state.assigns[1]
	expect(request.workerId).toBe("worker-a")
	expect(request.slotId).toBe(1)
	expect(request.shrineInstanceId).toBe("fire-a")
	expect(request.expectedRevision).toBe(11)
	expect(request.requestId:sub(1, 3)).toBe("11:")
	expect(session.Remove(1, "worker-b")).toBe(false)
	expect(session.Remove(1, "worker-a")).toBe(true)
	expect(session.Remove(1, "worker-a")).toBe(false)
	task.wait()
	task.wait()
	cleanup()
	local removal = state.removals[1]
	expect(removal.expectedWorkerId).toBe("worker-a")
	expect(removal.expectedRevision).toBe(12)
	expect(removal.requestId:sub(1, 3)).toBe("12:")
	expect(removal.slotId).toBe(1)
	expect(removal.shrineInstanceId).toBe("fire-a")
	expect(state.events).toEqual({ "fire-a", "Assign:ok", "fire-a", "Remove:ok", "fire-a" })
end)

it("only allows exact removal from a slot with a hidden worker", function()
	local state, session, view, open, _, cleanup = fixture()
	view.slots[1].unavailableWorkerId = "saved-worker"
	open()
	task.wait()
	expect(session.Assign(1, "worker-a")).toBe(false)
	expect(session.Remove(1, "worker-a")).toBe(false)
	expect(session.Remove(1, "saved-worker")).toBe(true)
	task.wait()
	task.wait()
	cleanup()
	expect(#state.assigns).toBe(0)
	expect(#state.removals).toBe(1)
	expect(state.removals[1].expectedWorkerId).toBe("saved-worker")
end)

it("binds exact whole transfers to the server-confirmed Material and available room", function()
	local state, session, view, open, _, cleanup = fixture()
	open()
	task.wait()
	for _, quantity in { -1, 0, math.huge, 1.2, 13 } do
		expect(session.Collect(quantity)).toBe(false)
	end
	view.canCollect = false
	expect(session.Collect(2)).toBe(false)
	view.canCollect = true
	expect(session.Collect(7)).toBe(true)
	expect(session.Collect(7)).toBe(false)
	task.wait()
	task.wait()
	cleanup()
	expect(#state.collections).toBe(1)
	local request = state.collections[1]
	expect(request.expectedMaterialId).toBe("fire_material")
	expect(request.shrineInstanceId).toBe("fire-a")
	expect(request.quantity).toBe(7)
	expect(request.expectedRevision).toBe(11)
	expect(state.events).toEqual({ "fire-a", "Collect:ok", "fire-a" })
end)

it("submits only the current affordable upgrade once and refreshes its confirmed view", function()
	local state, session, view, open, _, cleanup = fixture()
	local quote = assert(view.upgrade, "Expected upgrade quote")
	open()
	expect(session.Upgrade(quote)).toBe(false)
	task.wait()
	expect(session.Upgrade(table.clone(quote))).toBe(false)
	quote.canUpgrade = false
	expect(session.Upgrade(quote)).toBe(false)
	quote.canUpgrade = true
	expect(session.Upgrade(quote)).toBe(true)
	expect(session.Upgrade(quote)).toBe(false)
	expect(session.Collect(1)).toBe(false)
	task.wait()
	task.wait()
	cleanup()
	expect(#state.upgrades).toBe(1)
	local request = state.upgrades[1]
	expect(request.requestId:sub(1, 3)).toBe("11:")
	expect(request).toEqual({
		requestId = request.requestId,
		expectedRevision = 11,
		shrineInstanceId = "fire-a",
		expectedLevel = 1,
		expectedMaterialId = "fire_material",
		expectedGoldCost = 1_000,
		expectedMaterialQuantity = 400,
	})
	expect(state.events).toEqual({ "fire-a", "Upgrade:ok", "fire-a" })
end)

it("rejects superseded upgrade quotes and refreshes stale or mismatched payments", function()
	local state, session, view, open, checkpoint, cleanup = fixture()
	open()
	task.wait()
	local previous = assert(view.upgrade, "Expected upgrade quote")
	local current = table.clone(previous)
	current.goldCost = 1_100
	view.upgrade = current
	checkpoint(12)
	task.wait()
	task.wait()
	expect(session.Upgrade(previous)).toBe(false)
	state.resultCode = "PriceChanged"
	expect(session.Upgrade(current)).toBe(true)
	task.wait()
	task.wait()
	state.resultCode = nil
	state.wrongPrice = true
	expect(session.Upgrade(current)).toBe(true)
	view.upgrade = nil
	task.wait()
	task.wait()
	expect(session.Upgrade(current)).toBe(false)
	cleanup()
	expect(#state.upgrades).toBe(2)
	expect(state.upgrades[1].expectedGoldCost).toBe(1_100)
	expect(state.events).toEqual({
		"fire-a",
		"fire-a",
		"Upgrade:PriceChanged",
		"fire-a",
		"Upgrade:unknown",
		"fire-a",
	})
end)

it("coalesces checkpoint notifications and discards a read superseded in transit", function()
	local state, _, _, open, checkpoint, cleanup = fixture()
	state.waitForRead = true
	open()
	task.wait()
	checkpoint(12)
	checkpoint(13)
	task.wait()
	expect(#state.reads).toBe(1)
	state.waitForRead = false
	state.release:Fire()
	task.wait()
	task.wait()
	expect(state.events).toEqual({ "fire-a" })
	expect(#state.reads).toBe(2)
	checkpoint(13)
	task.wait()
	task.wait()
	expect(#state.reads).toBe(2)
	checkpoint(14)
	task.wait()
	task.wait()
	cleanup()
	expect(state.events).toEqual({ "fire-a", "fire-a" })
	expect(#state.reads).toBe(3)
end)

it("accepts input during a background read and refreshes after the command", function()
	local state, session, _, open, checkpoint, cleanup = fixture()
	open()
	task.wait()
	state.waitForRead = true
	checkpoint(12)
	task.wait()
	task.wait()
	expect(#state.reads).toBe(2)
	expect(session.Collect(4)).toBe(true)
	task.wait()
	expect(state.collections[1].expectedRevision).toBe(12)
	expect(session.Collect(4)).toBe(false)
	expect(#state.reads).toBe(2)
	state.waitForRead = false
	state.release:Fire()
	task.wait()
	task.wait()
	cleanup()
	expect(state.events).toEqual({ "fire-a", "Collect:ok", "fire-a" })
	expect(#state.reads).toBe(3)
end)

it("keeps the prior view on transient refresh failure but invalidates lost access", function()
	local state, session, _, open, checkpoint, cleanup = fixture()
	open()
	task.wait()
	state.code = "RateLimited"
	checkpoint(12)
	task.wait()
	task.wait()
	state.code = "OutOfRange"
	checkpoint(13)
	task.wait()
	task.wait()
	expect(session.Assign(1, "worker-a")).toBe(false)
	state.code = nil
	open("different-shrine")
	task.wait()
	expect(session.Collect(1)).toBe(false)
	cleanup()
	expect(state.events).toEqual({
		"fire-a",
		"fire-a:RateLimited",
		"none:OutOfRange",
		"none:DataUnavailable",
	})
end)

it("refreshes after denied, lost, or mismatched replies without retrying the command", function()
	local state, session, _, open, _, cleanup = fixture()
	open()
	task.wait()
	state.resultCode = "InventoryFull"
	expect(session.Collect(1)).toBe(true)
	task.wait()
	task.wait()
	state.resultCode = nil
	state.failWrite = true
	expect(session.Collect(1)).toBe(true)
	task.wait()
	task.wait()
	state.failWrite = false
	state.otherWorker = true
	expect(session.Assign(1, "worker-a")).toBe(true)
	task.wait()
	task.wait()
	cleanup()
	expect(#state.collections).toBe(2)
	expect(#state.assigns).toBe(1)
	expect(state.events).toEqual({
		"fire-a",
		"Collect:InventoryFull",
		"fire-a",
		"Collect:unknown",
		"fire-a",
		"Assign:unknown",
		"fire-a",
	})
end)

it(
	"ignores deferred reads, mutation replies, and checkpoints after closing or replacing",
	function()
		local state, session, view, open, checkpoint, cleanup = fixture()
		open()
		view.shrineInstanceId = "fire-b"
		open()
		task.wait()
		state.waitForWrite = true
		expect(session.Collect(1)).toBe(true)
		task.wait()
		session.Close()
		state.release:Fire()
		checkpoint(15)
		task.wait()
		task.wait()
		session.Destroy()
		open()
		task.wait()
		cleanup()
		expect(state.events).toEqual({ "fire-b" })
		expect(#state.reads).toBe(1)
	end
)
