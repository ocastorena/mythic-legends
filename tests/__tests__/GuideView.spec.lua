--!strict
-- ServerStorage/Tests/__tests__/GuideView.spec

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Types = require(ReplicatedStorage.Shared.Types)
local ServerTypes = require(ServerScriptService.Shared.Types)
local GuideView = require(ServerScriptService.Services.DataService.GuideView)
local ProfileSchema = require(ServerScriptService.Services.DataService.ProfileSchema)
local Projection = require(ServerScriptService.Services.DataService.Projection)
local ShopCommands = require(ServerScriptService.Services.ShopService.ShopCommands)
local PlayerDataTemplate = require(ServerStorage.Databases.PlayerDataTemplate)

local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
-- Supply just the read-only operations used by the projection, without starting services.
local services = (
	{
		BaseService = {
			IsShrineAvailable = function(id: string)
				return id == "fire_shrine"
			end,
		},
		ShopService = { ReadMaterialStock = ShopCommands.ReadMaterialStock },
	} :: unknown
) :: ServerTypes.Services

local function copy(data: Types.PlayerDoc): Types.PlayerDoc
	return HttpService:JSONDecode(HttpService:JSONEncode(data))
end

local function fresh(): Types.PlayerDoc
	local data = copy(PlayerDataTemplate)
	assert(ProfileSchema.Prepare(data, function()
		return "station"
	end, 100, false))
	return data
end

describe("GuideView", function()
	it(
		"returns buildable definitions and personal stock without leaking or resetting usage",
		function()
			local data = fresh()
			data.shop = { periodId = 0, purchased = { fire_material = 6, hidden = 1 } }
			local before = copy(data)
			local view = assert(GuideView.Build(data, services, 200))
			expect(view.buildable).toEqual({ fire_shrine = true })
			expect(view.stock.fire_material).toBe(4)
			expect(view.stock.hidden).toBeNil()
			expect(view.refreshAt).toBe(3_600)
			local refreshed = assert(GuideView.Build(data, services, view.refreshAt))
			expect(refreshed.stock.fire_material).toBe(10)
			expect(data).toEqual(before)
		end
	)

	it("anchors the estimate to confirmed production and never accrues from viewing", function()
		local data = fresh()
		data.mythlings.worker = {
			typeId = "mythling_0001",
			variantId = "regular",
			claimedAt = 100,
			level = 1,
			xp = 0,
			pendingXp = 0,
		}
		data.base.shrines = {
			owned = {
				id = "owned",
				shrineId = "fire_shrine",
				buildSlotId = 1,
				level = 1,
				workerIdsBySlot = { ["1"] = "worker" },
				stored = 0,
				progress = 0.5,
				newWork = 0,
			},
		}
		local before = copy(data)
		for _, now in { 100, 120, 260 } do
			local view = assert(GuideView.Build(data, services, now))
			expect(view.production.owned).toEqual({ stored = 0, working = true, readyAt = 250 })
		end
		expect(data).toEqual(before)
		local owned = assert(data.base.shrines).owned
		owned.workerIdsBySlot = {}
		owned.stored = 1
		local idle = assert(GuideView.Build(data, services, 280))
		expect(idle.production.owned).toEqual({ stored = 1, working = false })
	end)

	it("omits the guide after dismissal or completion and on pre-guide profiles", function()
		local data = fresh()
		for _, status in { "complete", "dismissed" } do
			data.guideStatus = status
			local packet = Projection.Build(data, nil, nil, services)
			expect(packet.guideStatus).toBe(status)
			expect(packet.guide).toBeNil()
		end
		data.guideStatus = nil
		local legacy = Projection.Build(data, nil, nil, services)
		expect(legacy.guideStatus).toBe("dismissed")
		expect(legacy.guide).toBeNil()
	end)
end)
