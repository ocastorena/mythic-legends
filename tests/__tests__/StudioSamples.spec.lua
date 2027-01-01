--!strict
-- ServerStorage/Tests/__tests__/StudioSamples.spec

local HttpService = game:GetService("HttpService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Server = game:GetService("ServerScriptService")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Types = require(Shared.Types)
local PlayerData = require(Shared.Configurations.PlayerData)
local Catalog = require(Shared.EquipmentCatalog)
local Template = require(game:GetService("ServerStorage").Databases.PlayerDataTemplate)
local Mythlings = require(Shared.Configurations.Mythlings)
local unavailable: string? = nil
JestGlobals.jest.mock(Server.Shared.MythlingAvailability, function()
	return {
		IsAvailable = function(id: string, variant: string)
			return variant == "regular"
				and id ~= unavailable
				and Mythlings[id].launchEnabled == true
		end,
	}
end)
local ProfileSchema = require(Server.Services.DataService.ProfileSchema)
local StudioSamples = require(Server.Services.DataService.StudioSamples)
local Production = require(Server.Services.ProductionService.ProfileProduction)
local Capacity = require(Server.Shared.InventoryCapacity)

local describe, it, expect = JestGlobals.describe, JestGlobals.it, JestGlobals.expect

local function fresh(): Types.PlayerDoc
	return HttpService:JSONDecode(HttpService:JSONEncode(Template))
end

local function prepare(data: Types.PlayerDoc, enabled: boolean)
	local ok, problem = ProfileSchema.Prepare(data, function()
		return "station"
	end, 1000, enabled)
	assert(ok, problem)
end

describe("Studio sample profiles", function()
	it("skips a sample whose released form lost its binding", function()
		local data = fresh()
		unavailable = "mythling_0001"
		prepare(data, true)
		unavailable = nil
		expect(data.guideStatus).toBeNil()
		expect(data.mythlings.studio_mythling_0001).toBeNil()
		expect(Capacity.GetUsage(data, "mythlings").used).toBe(5)
		expect(data.mythlings.studio_mythling_0016.level).toBe(40)
	end)

	it("enables samples only for Studio and honors a fresh-account override", function()
		expect(StudioSamples.Enabled(true, nil)).toBe(true)
		expect(StudioSamples.Enabled(true, true)).toBe(true)
		expect(StudioSamples.Enabled(true, "true")).toBe(false)
		for _, enabled in
			{
				StudioSamples.Enabled(false, nil),
				StudioSamples.Enabled(false, true),
				StudioSamples.Enabled(true, false),
			}
		do
			local data = fresh()
			prepare(data, enabled)
			expect(data.guideStatus).toBe("active")
			expect(data.currency.gold).toBe(PlayerData.startingGold)
			expect(data.materials).toEqual({})
			expect(data.consumables).toBeNil()
			expect(data.mythlings).toEqual({})
			expect(Capacity.GetUsage(data, "equipment").used).toBe(1)
		end
	end)

	it("keeps preview potions isolated from live definitions and retained records", function()
		local a, b = fresh(), fresh()
		prepare(a, true)
		prepare(b, true)
		local first = assert(a.consumables, "First sample inventory missing")
		local second = assert(b.consumables, "Second sample inventory missing")
		local count = 0
		for id, potion in require(Shared.Configurations.StudioPotions) do
			expect(first[id]).toEqual({ quantity = potion.quantity })
			expect(require(Shared.Configurations.Consumables)[id]).toBeNil()
			count += 1
		end
		expect(count).toBe(6)
		first.studio_force = nil
		prepare(a, true)
		expect(first.studio_force).toBeNil()
		expect(second.studio_force).toBeDefined()
		local legacy = fresh()
		legacy.consumables = { old = { quantity = 7 } }
		StudioSamples.Add(legacy, 1000)
		expect(legacy.consumables).toEqual({ old = { quantity = 7 } })
	end)

	it("passes production readiness and leaves space in every category", function()
		local data = fresh()
		prepare(data, true)
		expect(Production.Settle(data, 1000, "Ready")).toEqual({ ok = true })
		expect(data.currency.gold > PlayerData.startingGold).toBe(true)
		expect(data.equipment.starter_wooden_sword.isStarterGrant).toBe(true)
		expect(data.equipment.starter_wooden_sword.definitionId).toBe(PlayerData.starterEquipmentId)
		expect(Capacity.GetUsage(data, "equipment").used).toBe(1)
		expect(data.combatLoadout.primaryWeaponInstanceId).toBe("starter_wooden_sword")
		expect(data.combatLoadout.shieldInstanceId).toBeNil()
		for _, entry in data.equipment do
			expect(Catalog.Resolve(entry.definitionId, entry.finishId) ~= nil).toBe(true)
		end
		for _, category in { "materials", "mythlings", "equipment" } do
			local usage = Capacity.GetUsage(data, category :: Capacity.Category)
			expect(
				usage.used >= (if category == "equipment" then 1 else 6)
					and usage.used < usage.limit
			).toBe(true)
		end
	end)

	it("keeps changes on repeated preparation and keeps profiles independent", function()
		local a, b = fresh(), fresh()
		prepare(a, true)
		prepare(b, true)
		a.currency.gold = 1
		a.materials.fire_material.total = 0
		a.combatLoadout.primaryWeaponInstanceId = nil
		a.mythlings.studio_mythling_0001 = nil
		prepare(a, true)
		expect(a.currency.gold).toBe(1)
		expect(a.materials.fire_material.total).toBe(0)
		expect(a.combatLoadout.primaryWeaponInstanceId).toBeNil()
		expect(a.mythlings.studio_mythling_0001).toBeNil()
		expect(b.materials.fire_material.total > 0).toBe(true)
		expect(b.combatLoadout.primaryWeaponInstanceId).toBe("starter_wooden_sword")
		expect(b.equipment.studio_elemental_sword_shield_fire).toBeNil()
		expect(b.mythlings.studio_mythling_0001.typeId).toBe("mythling_0001")
		expect(b.mythlings.studio_mythling_0001.level).toBe(30)
		expect(b.mythlings.studio_mythling_0002).toBeNil()
		expect(Template.materials).toEqual({})
	end)

	it("does not top up a retained profile or a previously fresh-mode profile", function()
		local retained, normal = fresh(), fresh()
		prepare(retained, false)
		retained.profile.userId = 123
		retained.currency.gold = 42
		prepare(normal, false)
		for _, data in { retained, normal } do
			prepare(data, true)
			expect(data.materials).toEqual({})
			expect(data.mythlings).toEqual({})
		end
		expect(retained.currency.gold).toBe(42)
	end)
end)
