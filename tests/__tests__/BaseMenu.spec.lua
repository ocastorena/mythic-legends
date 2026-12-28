--!strict
-- ServerStorage/Tests/__tests__/BaseMenu.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Shared = require(ReplicatedStorage.Shared.Types)
local BaseMenu = require(StarterPlayer.StarterPlayerScripts.Controllers.BaseMenu)
local expect, it = JestGlobals.expect, JestGlobals.it

local function fixture(locked: boolean?)
	local view: Shared.BaseView = {
		status = {
			usedShrineSlots = 0,
			unlockedShrineSlots = if locked then 1 else 2,
			maxShrineSlots = 2,
			craftingStation = { id = "station", craftingStationId = "basic_crafting_station" },
		},
		buildSlotUpgradeCount = if locked then 0 else 1,
		shrines = {},
		buildOffers = {
			{
				shrineId = "fire_shrine",
				materialId = "fire_material",
				materialQuantity = 14,
				ownedQuantity = 17,
				canBuild = true,
			},
		},
		expansion = if locked
			then {
				expectedUpgradeCount = 0,
				goldCost = 456,
				ownedGold = 500,
				nextUnlockedSlots = 2,
				canPurchase = true,
			}
			else nil,
	}
	local state = {
		view = view,
		reads = 0,
		builds = {} :: { Shared.BuildShrineRequest },
		removals = {} :: { Shared.DismantleShrineRequest },
		expansions = {} :: { Shared.ExpandBaseRequest },
		events = {} :: { string },
		failRead = false,
		failBuild = false,
		buildCode = nil :: string?,
		yieldBuild = false,
		confirmed = nil :: number?,
	}
	local session = BaseMenu.new(function(key)
		return if key == "transactionRevision" then state.confirmed else nil
	end, {
		getBase = function()
			state.reads += 1
			if state.failRead then
				return { ok = false, revision = 0, code = "OutOfRange" }
			end
			return { ok = true, revision = 10 + state.reads, view = view }
		end,
		buildShrine = function(request)
			table.insert(state.builds, request)
			if state.yieldBuild then
				task.wait()
			end
			if state.failBuild then
				error("simulated network loss")
			end
			return { ok = state.buildCode == nil, code = state.buildCode, revision = 12 }
		end,
		dismantleShrine = function(request)
			table.insert(state.removals, request)
			return { ok = true, revision = 12 }
		end,
		expandBase = function(request)
			table.insert(state.expansions, request)
			view.status.unlockedShrineSlots = 2
			view.buildSlotUpgradeCount = 1
			view.expansion = nil
			return { ok = true, revision = 12 }
		end,
	})
	local function open()
		session.Open(function(data, code)
			table.insert(state.events, if data then "view" else tostring(code))
		end, function(result, action, slot)
			local outcome = if result then result.code or "ok" else "failed"
			table.insert(state.events, `{action}-{outcome}-{slot}`)
		end)
	end
	return state, session, open
end

it("submits one exact build quote and never reuses it after success", function()
	local state, session, open = fixture()
	open()
	expect(session.Build("fire_shrine", 2)).toBe(false)
	task.wait()
	expect(session.Build("fire_shrine", 2)).toBe(true)
	expect(session.Build("fire_shrine", 1)).toBe(false)
	expect(session.Expand()).toBe(false)
	-- The next read reflects the debit. It must replace the consumed offer.
	state.view.buildOffers[1] = {
		shrineId = "fire_shrine",
		materialId = "fire_material",
		materialQuantity = 14,
		ownedQuantity = 3,
		canBuild = false,
		buildCode = "InsufficientMaterials",
	}
	task.wait()
	task.wait()
	expect(session.Build("fire_shrine", 1)).toBe(false)
	session.Destroy()
	expect(state.events).toEqual({ "view", "Build-ok-2", "view" })
	expect(state.reads).toBe(2)
	expect(#state.builds).toBe(1)
	local request = state.builds[1]
	expect(string.sub(request.requestId, 1, 3)).toBe("11:")
	expect(request.expectedRevision).toBe(11)
	expect(request.expectedMaterialId).toBe("fire_material")
	expect(request.expectedMaterialQuantity).toBe(14)
	expect(request.shrineId).toBe("fire_shrine")
	expect(request.buildSlotId).toBe(2)
end)

it(
	"keeps the selected slot and prices when a background checkpoint advances the revision",
	function()
		local state, session, open = fixture(true)
		open()
		task.wait()
		expect(session.Build("fire_shrine", 2)).toBe(false)
		state.confirmed = 14
		expect(session.Expand()).toBe(true)
		expect(session.Build("fire_shrine", 2)).toBe(false)
		task.wait()
		task.wait()
		local expansion = state.expansions[1]
		expect(string.sub(expansion.requestId, 1, 3)).toBe("14:")
		expect(expansion).toEqual({
			requestId = expansion.requestId,
			expectedRevision = 14,
			expectedUpgradeCount = 0,
			expectedGoldCost = 456,
		})
		expect(session.Expand()).toBe(false)
		expect(session.Build("fire_shrine", 3)).toBe(false)
		state.confirmed = 16
		expect(session.Build("fire_shrine", 2)).toBe(true)
		task.wait()
		session.Destroy()
		local build = state.builds[1]
		expect(build.expectedRevision).toBe(16)
		expect(string.sub(build.requestId, 1, 3)).toBe("16:")
		expect(build.buildSlotId).toBe(2)
		expect(build.expectedMaterialId).toBe("fire_material")
		expect(build.expectedMaterialQuantity).toBe(14)
	end
)

it("blocks unavailable slots, missing and disabled offers, and failed reads", function()
	local state, session, open = fixture()
	state.view.shrines = {
		{
			id = "a",
			shrineId = "fire_shrine",
			buildSlotId = 2,
			level = 1,
			stored = 0,
			workerCount = 0,
			yieldPerHour = 0,
		},
	}
	state.view.status.usedShrineSlots = 1
	state.view.expansion = nil
	open()
	task.wait()
	for _, slot in { 0, 1.5, 2, 3 } do
		expect(session.Build("fire_shrine", slot)).toBe(false)
	end
	expect(session.Build("unknown", 1)).toBe(false)
	expect(session.Expand()).toBe(false)
	state.view.buildOffers[1].canBuild = false
	expect(session.Build("fire_shrine", 1)).toBe(false)
	state.failRead = true
	open()
	task.wait()
	session.Destroy()
	expect(state.events).toEqual({ "view", "OutOfRange" })
end)

it("refreshes the quote after expansion or lost replies without resubmitting", function()
	local state, session, open = fixture(true)
	open()
	task.wait()
	expect(session.Expand()).toBe(true)
	expect(session.Expand()).toBe(false)
	task.wait()
	task.wait()
	local expansion = state.expansions[1]
	expect(string.sub(expansion.requestId, 1, 3)).toBe("11:")
	expect(expansion.expectedRevision).toBe(11)
	expect(expansion.expectedUpgradeCount).toBe(0)
	expect(expansion.expectedGoldCost).toBe(456)
	state.failBuild = true
	state.confirmed = 9
	expect(session.Build("fire_shrine", 1)).toBe(true)
	task.wait()
	task.wait()
	session.Destroy()
	expect(state.events).toEqual({ "view", "Unlock-ok-2", "view", "Build-failed-1", "view" })
	expect(state.builds[1].expectedRevision).toBe(12)
	expect(#state.builds).toBe(1)
	expect(#state.expansions).toBe(1)
end)

it("ignores obsolete reads and purchases after closing or replacing the menu", function()
	local state, session, open = fixture()
	open()
	open()
	task.wait()
	state.yieldBuild = true
	expect(session.Build("fire_shrine", 2)).toBe(true)
	task.wait()
	session.Close()
	expect(session.Expand()).toBe(false)
	open()
	task.wait()
	session.Destroy()
	open()
	task.wait()
	expect(state.reads).toBe(2)
	expect(state.events).toEqual({ "view", "view" })
end)

it("refreshes occupied slot denials without buying in a different location", function()
	local state, session, open = fixture()
	state.buildCode = "BuildSlotOccupied"
	open()
	task.wait()
	expect(session.Build("fire_shrine", 2)).toBe(true)
	task.wait()
	task.wait()
	session.Destroy()
	expect(state.events).toEqual({ "view", "Build-BuildSlotOccupied-2", "view" })
	expect(#state.builds).toBe(1)
end)

it("binds dismantling to the occupied slot and refuses stored output", function()
	local state, session, open = fixture()
	local owned = {
		id = "exact_shrine",
		shrineId = "fire_shrine",
		buildSlotId = 2,
		level = 2,
		stored = 1,
		workerCount = 2,
		yieldPerHour = 24,
	}
	state.view.shrines = { owned }
	state.view.status.usedShrineSlots = 1
	open()
	task.wait()
	expect(session.Dismantle(1)).toBe(false)
	expect(session.Dismantle(2)).toBe(false)
	owned.stored = 0
	state.confirmed = 13
	expect(session.Dismantle(2)).toBe(true)
	expect(session.Dismantle(2)).toBe(false)
	expect(session.Expand()).toBe(false)
	task.wait()
	task.wait()
	session.Destroy()
	expect(#state.removals).toBe(1)
	local request = state.removals[1]
	expect(request.expectedRevision).toBe(13)
	expect(request.shrineInstanceId).toBe("exact_shrine")
	expect(request.expectedBuildSlotId).toBe(2)
	expect(request.expectedLevel).toBe(2)
	expect(state.events).toEqual({ "view", "Dismantle-ok-2", "view" })
end)
