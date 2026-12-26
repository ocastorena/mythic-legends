--!strict
-- ServerStorage/Tests/__tests__/BaseMenu.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Shared = require(ReplicatedStorage.Shared.Types)
local BaseMenu = require(StarterPlayer.StarterPlayerScripts.Controllers.BaseMenu)
local expect, it = JestGlobals.expect, JestGlobals.it

local function fixture()
	local view: Shared.BaseView = {
		status = {
			usedShrineSlots = 0,
			unlockedShrineSlots = 2,
			maxShrineSlots = 6,
			craftingStation = { id = "station", craftingStationId = "basic_crafting_station" },
		},
		buildSlotUpgradeCount = 0,
		shrines = {},
		buildOffers = { { shrineId = "fire_shrine", goldCost = 147, canBuild = true } },
		expansion = {
			expectedUpgradeCount = 0,
			goldCost = 456,
			materialQuantity = 17,
			nextUnlockedSlots = 3,
			materials = {},
			canPurchase = true,
		},
	}
	local state = {
		view = view,
		reads = 0,
		builds = {} :: { Shared.BuildShrineRequest },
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
		expandBase = function(request)
			table.insert(state.expansions, request)
			return { ok = true, revision = 12 }
		end,
	})
	local function open()
		session.Open(function(data, code)
			table.insert(state.events, if data then "view" else tostring(code))
		end, function(result, slot)
			local outcome = if result then result.code or "ok" else "failed"
			table.insert(state.events, if slot then `{outcome}-{slot}` else outcome)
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
	task.wait()
	expect(session.Build("fire_shrine", 1)).toBe(false)
	session.Destroy()
	expect(state.events).toEqual({ "view", "ok-2" })
	expect(state.reads).toBe(1)
	expect(#state.builds).toBe(1)
	local request = state.builds[1]
	expect(string.sub(request.requestId, 1, 3)).toBe("11:")
	expect(request.expectedRevision).toBe(11)
	expect(request.expectedGoldCost).toBe(147)
	expect(request.shrineId).toBe("fire_shrine")
	expect(request.buildSlotId).toBe(2)
end)

it(
	"keeps the selected slot and prices when a background checkpoint advances the revision",
	function()
		local state, session, open = fixture()
		open()
		task.wait()
		state.confirmed = 14
		expect(session.Expand()).toBe(true)
		task.wait()
		task.wait()
		local expansion = state.expansions[1]
		expect(expansion.expectedRevision).toBe(14)
		expect(string.sub(expansion.requestId, 1, 3)).toBe("14:")
		expect(expansion.expectedUpgradeCount).toBe(0)
		expect(expansion.expectedGoldCost).toBe(456)
		expect(expansion.expectedMaterialQuantity).toBe(17)
		state.confirmed = 16
		expect(session.Build("fire_shrine", 2)).toBe(true)
		task.wait()
		session.Destroy()
		local build = state.builds[1]
		expect(build.expectedRevision).toBe(16)
		expect(string.sub(build.requestId, 1, 3)).toBe("16:")
		expect(build.buildSlotId).toBe(2)
		expect(build.expectedGoldCost).toBe(147)
	end
)

it("blocks unavailable slots, missing and disabled offers, and failed reads", function()
	local state, session, open = fixture()
	state.view.shrines = { { id = "a", shrineId = "fire_shrine", buildSlotId = 2, level = 1 } }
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
	local state, session, open = fixture()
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
	expect(expansion.expectedMaterialQuantity).toBe(17)
	state.failBuild = true
	state.confirmed = 9
	expect(session.Build("fire_shrine", 1)).toBe(true)
	task.wait()
	task.wait()
	session.Destroy()
	expect(state.events).toEqual({ "view", "ok", "view", "failed-1", "view" })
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
	expect(state.events).toEqual({ "view", "BuildSlotOccupied-2", "view" })
	expect(#state.builds).toBe(1)
end)
