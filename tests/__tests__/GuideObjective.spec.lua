--!strict
-- ServerStorage/Tests/__tests__/GuideObjective.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Types = require(ReplicatedStorage.Shared.Types)
local Materials = require(ReplicatedStorage.Shared.Configurations.Materials)
local Mythlings = require(ReplicatedStorage.Shared.Configurations.Mythlings)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local GuideObjective = require(StarterPlayer.StarterPlayerScripts.Controllers.GuideObjective)

local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
local FIRE = "mythling_0001"
local WATER = "mythling_0004"
local LIGHT = "mythling_0013"
local DARK = "mythling_0016"
local REQUIRED = Shrines.fire_shrine.buildMaterialQuantity
local PRICE = assert(Materials.fire_material.buyGold, "Fire Material needs a Shop price")

local function fresh()
	local guide: Types.GuideView = {
		buildable = { fire_shrine = true, water_shrine = true },
		stock = {
			fire_material = REQUIRED,
			water_material = Shrines.water_shrine.buildMaterialQuantity,
		},
		refreshAt = 3600,
		production = {},
	}
	return {
		guideStatus = "active",
		guide = guide,
		base = { shrines = {} :: { [string]: Types.ShrineRecord } },
		currency = { gold = REQUIRED * PRICE },
		availableMythlingForms = { [FIRE] = true, [WATER] = true, [LIGHT] = true, [DARK] = true },
		mythlings = {} :: { [string]: Types.MythlingEntry },
		mythlingShrineSlots = {} :: { [string]: number },
		materials = {} :: { [string]: Types.MaterialEntry },
		inventoryCapacity = {
			materials = { used = 0, limit = 12 } :: Types.InventoryCapacity,
			mythlings = { used = 0, limit = 24 },
		},
	}
end

type Snapshot = typeof(fresh())

local function resolve(data: Snapshot, wild: { string }?): GuideObjective.Objective?
	-- Match LocalData.Peek's heterogeneous key lookup without starting a client.
	return GuideObjective.Resolve(function(key)
		return (data :: any)[key]
	end, wild ~= nil, wild or {})
end

local function worker(formId: string): Types.MythlingEntry
	return { typeId = formId, variantId = "regular", claimedAt = 100, level = 1, xp = 0 }
end

local function build(data: Snapshot, id: string, def: string, slot: number)
	data.base.shrines[id] = { id = id, shrineId = def, buildSlotId = slot, level = 1 }
	data.guide.production[id] = { stored = 0, working = false }
end

describe("GuideObjective", function()
	it("stays hidden before synchronization and for dismissed or completed guides", function()
		expect(GuideObjective.Resolve(function()
			return nil
		end, false, {})).toBeNil()
		local data = fresh()
		for _, status in { "dismissed", "complete" } do
			data.guideStatus = status
			expect(resolve(data)).toBeNil()
		end
	end)

	it("follows capture, purchase, construction, assignment and confirmed collection", function()
		local data = fresh()
		expect(assert(resolve(data)).body).toContain("Arena")
		expect(assert(resolve(data, { FIRE })).element).toBe("Fire")
		data.mythlings.first = worker(FIRE)
		local plan = assert(resolve(data))
		expect(plan.body).toContain(`{REQUIRED} Fire`)
		expect(plan.body).toContain(`{REQUIRED * PRICE} Gold`)
		data.materials.fire_material = { total = REQUIRED }
		data.currency.gold = 0
		data.guide.stock.fire_material = 0
		expect(assert(resolve(data)).body).toContain("Manage Base")
		data.materials.fire_material = nil
		build(data, "home", "fire_shrine", 1)
		expect(assert(resolve(data)).title).toContain(Mythlings[FIRE].displayName)
		data.mythlingShrineSlots.first = 1
		data.guide.production.home = { working = true, stored = 0, readyAt = 400 }
		expect(assert(resolve(data)).readyAt).toBe(400)
		data.guide.production.home.stored = 1
		expect(assert(resolve(data)).body).toContain("Collect")
		data.guideStatus = "complete"
		expect(resolve(data)).toBeNil()
	end)

	it("keeps Light and Dark catches and redirects to an available Shrine element", function()
		for _, formId in { LIGHT, DARK } do
			local data = fresh()
			data.mythlings.first = worker(formId)
			local suggestion = assert(resolve(data, { LIGHT, DARK, WATER }))
			expect(suggestion.element).toBe("Water")
			expect(suggestion.detail).toContain(Mythlings[formId].displayName)
			expect(data.mythlings.first.typeId).toBe(formId)
		end
	end)

	it("retargets after a lost contest and never offers a missing or unreleased form", function()
		local data = fresh()
		expect(assert(resolve(data, { FIRE })).element).toBe("Fire")
		expect(assert(resolve(data, { WATER })).element).toBe("Water")
		expect(assert(resolve(data, { "mythling_0002" })).element).toBeNil()
		expect(assert(resolve(data, {})).element).toBeNil()
	end)

	it("honors a build-first player and recovers after selling the matching worker", function()
		local data = fresh()
		build(data, "home", "water_shrine", 1)
		data.mythlings.other = worker(FIRE)
		local target = assert(resolve(data, { FIRE, WATER }))
		expect(target.element).toBe("Water")
		expect(target.title).toContain(Mythlings[WATER].displayName)
		data.mythlings.match = worker(WATER)
		expect(assert(resolve(data)).body).toContain("Assign")
		data.mythlings.match = nil
		expect(assert(resolve(data, { FIRE })).element).toBe("Water")
	end)

	it("only budgets the missing Materials and the actual Gold shortfall", function()
		local data = fresh()
		data.mythlings.first = worker(FIRE)
		data.materials.fire_material = { total = REQUIRED - 3 }
		data.guide.stock.fire_material = 3
		data.currency.gold = 3 * PRICE
		local plan = assert(resolve(data))
		expect(plan.body).toContain("3 Fire")
		expect(plan.body).toContain(`{3 * PRICE} Gold`)
		data.currency.gold = 0
		local recovery = assert(resolve(data))
		expect(recovery.title).toContain(tostring(3 * PRICE))
		expect(recovery.body).toContain("Sell")
		data.currency.gold = PRICE
		expect(assert(resolve(data)).title).toContain(tostring(2 * PRICE))
	end)

	it("reports the personal restock deadline or uses an in-stock alternative", function()
		local data = fresh()
		data.guide.stock.fire_material = 0
		expect(assert(resolve(data, { FIRE, WATER })).element).toBe("Water")
		data.mythlings.first = worker(FIRE)
		expect(assert(resolve(data)).refreshAt).toBe(data.guide.refreshAt)
		data.mythlings.other = worker(WATER)
		local alternative = assert(resolve(data))
		expect(alternative.element).toBe("Water")
		expect(alternative.refreshAt).toBeNil()
	end)

	it("matches partial supplies and explains recovery before a player owns a worker", function()
		local data = fresh()
		data.materials.water_material = { total = 2 }
		local target = assert(resolve(data, { FIRE, WATER }))
		expect(target.element).toBe("Water")
		data.currency.gold = 0
		expect(assert(resolve(data)).detail).toContain("Sell")
	end)

	it("does not recommend building for an unavailable worker", function()
		local data = fresh()
		data.availableMythlingForms[FIRE] = nil
		data.materials.fire_material = { total = REQUIRED }
		expect(assert(resolve(data, { FIRE, WATER })).element).toBe("Water")
	end)

	it("prioritizes stored output over ongoing work and work over an empty slot", function()
		local data = fresh()
		build(data, "one", "fire_shrine", 1)
		build(data, "two", "water_shrine", 2)
		data.mythlings.free = worker(FIRE)
		data.mythlings.busy = worker(WATER)
		data.mythlingShrineSlots.busy = 2
		data.guide.production.two = { working = true, stored = 0, readyAt = 450 }
		expect(assert(resolve(data)).readyAt).toBe(450)
		data.guide.production.one.stored = 2
		local collect = assert(resolve(data))
		expect(collect.element).toBe("Fire")
		expect(collect.readyAt).toBeNil()
		expect(collect.body).toContain("Collect")
	end)

	it("checks room in the actual Material stack even at the slot limit", function()
		local data = fresh()
		build(data, "home", "fire_shrine", 1)
		data.guide.production.home.stored = 1
		local capacity = data.inventoryCapacity.materials
		capacity.used = capacity.limit
		capacity.roomById = { water_material = 1 }
		expect(assert(resolve(data)).title).toContain("Inventory")
		build(data, "second", "water_shrine", 2)
		data.guide.production.second.stored = 1
		expect(assert(resolve(data)).element).toBe("Water")
		capacity.roomById = { fire_material = 1 }
		expect(assert(resolve(data)).element).toBe("Fire")
	end)
end)
