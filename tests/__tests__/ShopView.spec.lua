--!strict
-- ServerStorage/Tests/__tests__/ShopView.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Shared = require(ReplicatedStorage.Shared.Types)
local ShopView = require(StarterPlayer.StarterPlayerScripts.Controllers.ShopView)
local Ui = StarterPlayer.StarterPlayerScripts.UI
local Panel = require(Ui.Components.Panel)
local expect, it = JestGlobals.expect, JestGlobals.it

-- The disposable test place does not include the authored button audio.
JestGlobals.jest.mock(Ui.ButtonUtil, function()
	return { HookClick = function() end }
end)
local Header = require(Ui.Screens.Inventory.Header)
JestGlobals.afterAll(function()
	JestGlobals.jest.unmock(Ui.ButtonUtil)
end)

it("skips hidden Featured in both directions and in the bumper cycle across refreshes", function()
	local gui = Instance.new("ScreenGui")
	local panel = Panel.Create({
		parent = gui,
		title = "Shop",
		tabs = {
			{ name = "Materials", icon = "" },
			"Featured",
			{ name = "Upgrades", icon = "" },
		},
	})
	local scale = Instance.new("UIScale")
	scale.Parent = panel.Card
	local materials, featured, upgrades =
		panel.Tabs.Materials, panel.Tabs.Featured, panel.Tabs.Upgrades
	featured.Visible = false
	local layout, tabs = Header.Bind(panel, scale, "Shop")
	expect(tabs).toEqual({ materials, upgrades })
	expect(materials.NextSelectionRight).toBe(upgrades)
	expect(upgrades.NextSelectionLeft).toBe(materials)
	featured.Visible = true
	layout()
	expect(tabs).toEqual({ materials, featured, upgrades })
	expect(materials.NextSelectionRight).toBe(featured)
	expect(upgrades.NextSelectionLeft).toBe(featured)
	featured.Visible = false
	layout()
	expect(tabs).toEqual({ materials, upgrades })
	expect(materials.NextSelectionRight).toBe(upgrades)
	expect(upgrades.NextSelectionLeft).toBe(materials)
	gui:Destroy()
end)

local function quote(period: number): Shared.ShopViewResult
	return {
		ok = true,
		revision = 1,
		view = {
			periodId = period,
			startsAt = period * 3600,
			sampledAt = period * 3600,
			refreshAt = (period + 1) * 3600,
			featuredElement = if period == 0 then "Fire" else "Water",
			offers = {},
			upgrades = {},
		},
	}
end

it("advances past an expired response without displaying it", function()
	local calls = 0
	local delivered = {}
	local session = ShopView.new(function()
		calls += 1
		return quote(calls - 1)
	end, function()
		return 3600
	end)
	session.Open(function(view)
		table.insert(delivered, if view then view.periodId else -1)
	end)
	-- Flush the deferred request and its zero-delay rollover. The clock is injected.
	task.wait()
	task.wait()
	session.Destroy()
	expect(calls).toBe(2)
	expect(delivered).toEqual({ 1 })
end)

it("cancels obsolete opens and reports a failed read once", function()
	local calls = 0
	local delivered = {}
	local session = ShopView.new(function()
		calls += 1
		return { ok = false, revision = 0, code = "RateLimited" }
	end)
	local function obsolete()
		table.insert(delivered, "stale")
	end
	session.Open(obsolete)
	session.Close()
	session.Open(obsolete)
	session.Open(function(view)
		table.insert(delivered, if view then "success" else "failure")
	end)
	task.wait()
	session.Open(obsolete)
	session.Destroy()
	session.Open(obsolete)
	task.wait()
	expect(calls).toBe(1)
	expect(delivered).toEqual({ "failure" })
end)

local function materials(period: number): Shared.ShopViewResult
	local result = quote(period)
	local view = assert(result.view, "Missing fixture view")
	view.offers[1] = {
		offerId = "material:fire_material",
		offerRevision = "offer-v1",
		stockKey = "fire_material",
		kind = "Material",
		materialId = "fire_material",
		unitGold = 10,
		stockLimit = 10,
		remainingStock = 8,
		maxPurchasable = 5,
	}
	return result
end

it("submits the displayed Material quote and exact affordable quantity only once", function()
	local sent: { Shared.BuyShopOfferRequest } = {}
	local reads = 0
	local session = ShopView.new(function()
		reads += 1
		local result = materials(2)
		result.revision = 40 + reads
		return result
	end, function()
		return 7201
	end, function(request)
		table.insert(sent, request)
		return { transaction = { ok = true, revision = 42 } }
	end)
	local shown: { Shared.ShopOfferView } = {}
	session.Open(function(view)
		table.insert(shown, assert(view, "Missing Material view").offers[1])
	end)
	task.wait()
	local first = shown[1]
	local confirmed = 0
	local function done(result: Shared.TransactionResult?)
		if result and result.ok then
			confirmed += 1
		end
	end
	for _, quantity in { 0, 1.5, 6, 9 } do
		expect(session.Buy(first, quantity, done)).toBe(false)
	end
	expect(session.Buy(table.clone(first), 1, done)).toBe(false)
	expect(session.Buy(first, 5, done)).toBe(true)
	expect(session.Buy(first, 5, done)).toBe(false)
	task.wait()
	task.wait()
	expect(session.Buy(first, 5, done)).toBe(false)
	session.Destroy()
	expect(confirmed).toBe(1)
	expect(#shown).toBe(2)
	expect(#sent).toBe(1)
	expect(sent[1].expectedRevision).toBe(41)
	expect(sent[1].periodId).toBe(2)
	expect(sent[1].offerId).toBe(first.offerId)
	expect(sent[1].offerRevision).toBe(first.offerRevision)
	expect(sent[1].quantity).toBe(5)
end)

it("keeps the selected Material and quantity across profile checkpoints", function()
	local confirmed = 41
	local sent: { Shared.BuyShopOfferRequest } = {}
	local shown: { Shared.ShopOfferView } = {}
	local session = ShopView.new(function()
		local result = materials(2)
		result.revision = if #sent == 0 then 41 else 45
		return result
	end, function()
		return 7201
	end, function(request)
		table.insert(sent, request)
		return { transaction = { ok = true, revision = request.expectedRevision + 1 } }
	end, function(key)
		return if key == "transactionRevision" then confirmed else nil
	end)
	session.Open(function(view)
		table.insert(shown, assert(view, "Missing Material view").offers[1])
	end)
	task.wait()
	local first = shown[1]
	confirmed = 44
	local function done() end
	expect(session.Buy(first, 3, done)).toBe(true)
	expect(session.Buy(first, 3, done)).toBe(false)
	task.wait()
	task.wait()
	-- The next Shop read has advanced before the corresponding State update arrives.
	expect(session.Buy(shown[2], 1, done)).toBe(true)
	task.wait()
	session.Destroy()

	expect(#sent).toBe(2)
	expect(sent[1].expectedRevision).toBe(44)
	expect(string.sub(sent[1].requestId, 1, 3)).toBe("44:")
	expect(sent[1].periodId).toBe(2)
	expect(sent[1].offerId).toBe(first.offerId)
	expect(sent[1].offerRevision).toBe(first.offerRevision)
	expect(sent[1].quantity).toBe(3)
	expect(sent[2].expectedRevision).toBe(45)
	expect(string.sub(sent[2].requestId, 1, 3)).toBe("45:")
end)

it("uses the server's replacement offer without repeating a stale purchase", function()
	local reads, submitted = 0, 0
	local now = 1
	local session = ShopView.new(function()
		reads += 1
		return materials(0)
	end, function()
		return now
	end, function()
		submitted += 1
		now = 3600
		return {
			transaction = { ok = false, revision = 1, code = "OfferExpired" },
			shop = materials(1),
		}
	end)
	local shown: { Shared.ShopView } = {}
	session.Open(function(view)
		assert(view, "Missing replacement view")
		table.insert(shown, view)
	end)
	local code = ""
	local function done(result: Shared.TransactionResult?)
		code = if result then result.code or "" else "failed"
	end
	task.wait()
	expect(session.Buy(shown[1].offers[1], 1, done)).toBe(true)
	task.wait()
	task.wait()
	expect(session.Buy(shown[1].offers[1], 1, done)).toBe(false)
	now = 7200
	expect(session.Buy(shown[2].offers[1], 1, done)).toBe(false)
	session.Destroy()
	expect(code).toBe("OfferExpired")
	expect(shown[2].periodId).toBe(1)
	expect(reads).toBe(1)
	expect(submitted).toBe(1)
end)
