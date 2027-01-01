--!strict
-- ServerStorage/Tests/__tests__/GuideObjective.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Types = require(ReplicatedStorage.Shared.Types)
local Materials = require(ReplicatedStorage.Shared.Configurations.Materials)
local Mythlings = require(ReplicatedStorage.Shared.Configurations.Mythlings)
local Spawns = require(ReplicatedStorage.Shared.Configurations.MythlingSpawns)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local GuideObjective = require(StarterPlayer.StarterPlayerScripts.Controllers.GuideObjective)
local GuideWild = require(StarterPlayer.StarterPlayerScripts.Controllers.GuideWild)

local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
local FIRE = "mythling_0001"
local WATER = "mythling_0004"
local LIGHT = "mythling_0013"
local DARK = "mythling_0016"
local REQUIRED = Shrines.fire_shrine.buildMaterialQuantity
local PRICE = assert(Materials.fire_material.buyGold, "Fire Material needs a Shop price")
local scope = Trove.new()
JestGlobals.afterEach(function()
	scope:Clean()
end)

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

local function spawnWild(folder: Folder, id: string, x: number): Model
	local model = Instance.new("Model")
	model:SetAttribute("MythlingTypeId", id)
	model:SetAttribute("State", "SPAWNED")
	model:SetAttribute("CaptureReady", true)
	local zone = Instance.new("Part")
	zone.Name = "Zone"
	zone.Position = Vector3.new(x, 0, 0)
	zone.Size = Vector3.new(40, 0.05, 40)
	zone.Parent = model
	model.Parent = folder
	return model
end

local function fromWild(data: Snapshot, wild: { GuideWild.Candidate }?): GuideObjective.Objective?
	-- Match LocalData.Peek's heterogeneous key lookup without starting a client.
	return GuideObjective.Resolve(function(key)
		return (data :: any)[key]
	end, wild ~= nil, wild or {})
end

local function resolve(data: Snapshot, wild: { string }?): GuideObjective.Objective?
	if not wild then
		return fromWild(data, nil)
	end
	local folder = scope:Add(Instance.new("Folder"))
	for i, id in wild do
		spawnWild(folder, id, 50 * i)
	end
	return fromWild(data, GuideWild.List(folder, Vector3.zero, {}, nil))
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
		local start = assert(resolve(data))
		expect(start.body).toContain("Arena")
		expect(start.hint).toBeNil()
		expect(start.destination).toEqual({ kind = "Arena" })
		expect(assert(resolve(data, { FIRE })).element).toBe("Fire")
		data.mythlings.first = worker(FIRE)
		local plan = assert(resolve(data))
		expect(plan.destination).toBeNil()
		expect(plan.hint).toEqual({
			kind = "Buy",
			materialId = "fire_material",
			quantity = REQUIRED,
			cost = REQUIRED * PRICE,
		})
		expect(plan.body).toContain(`{REQUIRED} Fire`)
		expect(plan.body).toContain(`{REQUIRED * PRICE} Gold`)
		data.materials.fire_material = { total = REQUIRED }
		data.currency.gold = 0
		data.guide.stock.fire_material = 0
		local construction = assert(resolve(data))
		expect(construction.body).toContain("Manage Base")
		expect(construction.destination).toEqual({ kind = "Base" })
		expect(construction.hint).toEqual({
			kind = "Build",
			shrineId = "fire_shrine",
		})
		data.materials.fire_material = nil
		build(data, "home", "fire_shrine", 1)
		local assign = assert(resolve(data))
		expect(assign.title).toContain(Mythlings[FIRE].displayName)
		expect(assign.destination).toEqual({ kind = "Shrine", shrineInstanceId = "home" })
		expect(assign.hint).toEqual({
			kind = "Assign",
			shrineInstanceId = "home",
			workerId = "first",
		})
		data.mythlingShrineSlots.first = 1
		data.guide.production.home = { working = true, stored = 0, readyAt = 400 }
		local busy = assert(resolve(data))
		expect(busy.readyAt).toBe(400)
		expect(busy.destination).toBeNil()
		expect(busy.hint).toBeNil()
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
		data.availableMythlingForms.mythling_0002 = true
		local suggestion = assert(resolve(data, { "mythling_0002" }))
		expect(suggestion.element).toBe("Fire")
		expect(suggestion.title).toContain("Flarecrest")
		expect(assert(resolve(data, {})).element).toBeNil()
	end)

	it("keeps the exact suggested ring until a better or replacement contest is needed", function()
		local data = fresh()
		local folder = scope:Add(Instance.new("Folder"))
		spawnWild(folder, LIGHT, 40)
		local near = spawnWild(folder, FIRE, 100)
		local far = spawnWild(folder, FIRE, 200)
		local function target(originX: number, previous: Model?, rivals: { Vector3 }?): Model?
			local options =
				GuideWild.List(folder, Vector3.new(originX, 0, 0), rivals or {}, previous)
			local destination = assert(fromWild(data, options)).destination
			return if destination and destination.kind == "Mythling" then destination.model else nil
		end
		expect(target(0, nil, nil)).toBe(near)
		expect(target(160, near, nil)).toBe(near)
		expect(target(0, near, { Vector3.new(100, 3, 0) })).toBe(far)
		near:SetAttribute("Contested", true)
		expect(target(0, near, nil)).toBe(far)
		far:SetAttribute("State", "CLAIMED")
		expect(target(0, far, nil)).toBe(near)
		local zone = assert(near:FindFirstChild("Zone"))
		zone.Parent = nil
		expect(target(0, near, nil)).toBeNil()
		zone.Parent = near
		expect(target(0, nil, nil)).toBe(near)
		near:SetAttribute("CaptureReady", false)
		expect(target(0, near, nil)).toBeNil()
		near:Destroy()
		expect(target(0, near, nil)).toBeNil()
	end)

	it("uses the streamed ring radius and vertical jump allowance to detect occupants", function()
		local zone = scope:Add(Instance.new("Part"))
		zone.Position = Vector3.new(20, 10, -30)
		zone.Size = Vector3.new(10, 0.05, 10)
		local height = Spawns.ringVerticalAllowanceStuds
		expect(GuideWild.Contains(zone, zone.Position + Vector3.new(3, height, 4))).toBe(true)
		expect(GuideWild.Contains(zone, zone.Position + Vector3.new(4, 0, 4))).toBe(false)
		expect(GuideWild.Contains(zone, zone.Position + Vector3.new(0, height + 1, 0))).toBe(false)
	end)

	it("pauses directions in any active ring, even in overtime, and resumes on exit", function()
		local folder = scope:Add(Instance.new("Folder"))
		spawnWild(folder, FIRE, 100)
		local other = spawnWild(folder, WATER, 0)
		local standing = Vector3.new(0, 3, 0)
		expect(GuideWild.InRing(folder, standing)).toBe(true)
		expect(GuideWild.InRing(folder, standing + Vector3.zAxis * 21)).toBe(false)
		other:SetAttribute("CaptureReady", false)
		expect(GuideWild.InRing(folder, standing)).toBe(false)
		other:SetAttribute("State", "OVERTIME")
		expect(GuideWild.InRing(folder, standing)).toBe(true)
		expect((GuideWild.Ready(other))).toBeNil()
		other:SetAttribute("State", "CLAIMED")
		expect(GuideWild.InRing(folder, standing)).toBe(false)
	end)

	it("routes to the correct basin even with two Shrines of the same element", function()
		local data = fresh()
		build(data, "left", "water_shrine", 1)
		build(data, "right", "water_shrine", 2)
		data.guide.production.right.stored = 1
		expect(assert(resolve(data)).hint).toEqual({ kind = "Collect", shrineInstanceId = "right" })
		expect(assert(resolve(data)).destination).toEqual({
			kind = "Shrine",
			shrineInstanceId = "right",
		})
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
		expect(assert(resolve(data, { FIRE })).destination).toBeNil()
	end)

	it("only budgets the missing Materials and the actual Gold shortfall", function()
		local data = fresh()
		data.mythlings.first = worker(FIRE)
		data.materials.fire_material = { total = REQUIRED - 3 }
		data.guide.stock.fire_material = 3
		data.currency.gold = 3 * PRICE
		local plan = assert(resolve(data))
		expect(plan.body).toContain("3 Fire")
		expect(plan.hint).toEqual({
			kind = "Buy",
			materialId = "fire_material",
			quantity = 3,
			cost = 3 * PRICE,
		})
		expect(plan.body).toContain(`{3 * PRICE} Gold`)
		data.currency.gold = 0
		local recovery = assert(resolve(data))
		expect(recovery.hint).toBeNil()
		expect(recovery.destination).toEqual({ kind = "Arena" })
		expect(assert(resolve(data, {})).destination).toBeNil()
		local extra = assert(assert(resolve(data, { WATER })).destination, "Expected a live target")
		expect(extra.kind).toBe("Mythling")
		expect(recovery.title).toContain(tostring(3 * PRICE))
		expect(recovery.body).toContain("Sell")
		data.currency.gold = PRICE
		expect(assert(resolve(data)).title).toContain(tostring(2 * PRICE))
		data.mythlings.spare = worker(FIRE)
		expect(assert(resolve(data)).destination).toBeNil()
		data.mythlingShrineSlots.spare = 1
		expect(assert(resolve(data)).destination).toEqual({ kind = "Arena" })
		data.inventoryCapacity.mythlings.used = data.inventoryCapacity.mythlings.limit
		expect(assert(resolve(data)).destination).toBeNil()
	end)

	it(
		"only suggests selling a free spare and keeps the trained matching worker for assignment",
		function()
			local data = fresh()
			data.currency.gold -= PRICE
			data.mythlings.trained = worker(FIRE)
			data.mythlings.trained.level = 3
			data.mythlings.assigned = worker(FIRE)
			data.mythlingShrineSlots.assigned = 1
			data.mythlings.retired = worker(FIRE)
			data.mythlings.retired.standId = 1
			data.mythlings.prototype = worker(FIRE)
			data.mythlings.prototype.legacyPrototype = true
			data.mythlings.unavailable = worker(WATER)
			data.availableMythlingForms[WATER] = nil
			expect(assert(resolve(data)).hint).toBeNil()
			data.mythlings.extra = worker(FIRE)
			expect(assert(resolve(data)).hint).toEqual({
				kind = "Sell",
				workerId = "extra",
			})
			build(data, "home", "fire_shrine", 2)
			expect(assert(resolve(data)).hint).toEqual({
				kind = "Assign",
				workerId = "trained",
				shrineInstanceId = "home",
			})
		end
	)

	it("reports the personal restock deadline or uses an in-stock alternative", function()
		local data = fresh()
		data.guide.stock.fire_material = 0
		expect(assert(resolve(data, { FIRE, WATER })).element).toBe("Water")
		data.mythlings.first = worker(FIRE)
		expect(assert(resolve(data)).refreshAt).toBe(data.guide.refreshAt)
		expect(assert(resolve(data)).hint).toBeNil()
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
		expect(collect.destination).toEqual({ kind = "Shrine", shrineInstanceId = "one" })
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
