--!strict
-- ServerStorage/Tests/__tests__/BaseOffers.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Shared = require(ReplicatedStorage.Shared.Types)
local Bases = require(ReplicatedStorage.Shared.Configurations.Bases)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local Offers = require(StarterPlayer.StarterPlayerScripts.UI.Screens.Base.Offers)
local expect, it = JestGlobals.expect, JestGlobals.it

local function fixture(): Shared.BaseView
	local offers: { Shared.ShrineBuildOffer } = {}
	for id, shrine in Shrines do
		table.insert(offers, {
			shrineId = id,
			materialId = shrine.materialId,
			materialQuantity = shrine.buildMaterialQuantity,
			ownedQuantity = 24,
			canBuild = true,
		})
	end
	table.sort(offers, function(a: Shared.ShrineBuildOffer, b: Shared.ShrineBuildOffer)
		return a.shrineId < b.shrineId
	end)
	return {
		status = {
			usedShrineSlots = 1,
			unlockedShrineSlots = 2,
			maxShrineSlots = 2,
			craftingStation = { id = "station", craftingStationId = "basic_crafting_station" },
		},
		buildSlotUpgradeCount = 1,
		shrines = {
			{
				id = "first",
				shrineId = "fire_shrine",
				buildSlotId = 1,
				level = 1,
				stored = 0,
				workerCount = 0,
				yieldPerHour = 0,
			},
		},
		buildOffers = offers,
	}
end

it("lists all six quoted Shrines in element order without changing the server view", function()
	local view = fixture()
	local options = Offers.List(view)
	local expected = {
		"fire_shrine",
		"water_shrine",
		"earth_shrine",
		"air_shrine",
		"light_shrine",
		"dark_shrine",
	}
	expect(#options).toBe(#expected)
	for index, id in expected do
		expect(options[index].offer.shrineId).toBe(id)
		local isAvailable = id ~= "light_shrine" and id ~= "dark_shrine"
		expect(options[index].available).toBe(isAvailable)
	end
	expect(view.buildOffers[1].shrineId).toBe("air_shrine")
	expect(Offers.Selected(options, nil)).toBe(options[1].offer)
	expect(Bases.shrineTemplates.water_shrine).toBe("WaterShrineLevel1")
	local water = assert(Offers.Selected(options, "water_shrine"))
	expect(water.materialId).toBe("water_material")
	expect(water.materialQuantity).toBe(Shrines.water_shrine.buildMaterialQuantity)
	expect(Bases.shrineTemplates.earth_shrine).toBe("EarthShrineLevel1")
	local earth = assert(Offers.Selected(options, "earth_shrine"))
	expect(earth.materialId).toBe("earth_material")
	expect(earth.materialQuantity).toBe(Shrines.earth_shrine.buildMaterialQuantity)
	expect(Bases.shrineTemplates.air_shrine).toBe("AirShrineLevel1")
	local air = assert(Offers.Selected(options, "air_shrine"))
	expect(air.materialId).toBe("air_material")
	expect(air.materialQuantity).toBe(Shrines.air_shrine.buildMaterialQuantity)
end)

it("keeps model readiness distinct from price, occupancy and an existing copy", function()
	local view = fixture()
	local models = { fire_shrine = "Fire", water_shrine = "Water" }
	local fire = assert(Offers.Selected(Offers.List(view, models), "fire_shrine"))
	expect(fire.canBuild).toBe(true)
	for _, reason in { "InsufficientMaterials", "BaseFull" } do
		fire.materialQuantity = 153
		fire.canBuild = false
		fire.buildCode = reason
		local options = Offers.List(view, models)
		expect(options[1].available).toBe(true)
		local selected = assert(Offers.Selected(options, "fire_shrine"))
		expect(selected.materialQuantity).toBe(153)
		expect(selected.canBuild).toBe(false)
		expect(selected.buildCode).toBe(reason)
		expect(Offers.Selected(options, "water_shrine")).toBe(options[2].offer)
	end
end)

it("never replaces a disabled, removed or unknown selection with a different Shrine", function()
	local view = fixture()
	local models = { fire_shrine = "", water_shrine = "Water", unknown = "Unknown" }
	table.insert(view.buildOffers, {
		shrineId = "unknown",
		materialId = "unknown",
		materialQuantity = 1,
		ownedQuantity = 1,
		canBuild = true,
	})
	local options = Offers.List(view, models)
	expect(#options).toBe(6)
	expect(Offers.Selected(options, nil)).toBe(options[2].offer)
	expect(Offers.Selected(options, "fire_shrine")).toBeNil()
	expect(Offers.Selected(options, "earth_shrine")).toBeNil()
	expect(Offers.Selected(options, "unknown")).toBeNil()
	view.buildOffers = { options[1].offer }
	local refreshed = Offers.List(view, { fire_shrine = "Fire", water_shrine = "Water" })
	expect(Offers.Selected(refreshed, "water_shrine")).toBeNil()
	expect(Offers.Selected(Offers.List(view, {}), nil)).toBeNil()
end)
