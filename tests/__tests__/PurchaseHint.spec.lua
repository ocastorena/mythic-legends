--!strict
-- ServerStorage/Tests/__tests__/PurchaseHint.spec

local Client = game:GetService("StarterPlayer").StarterPlayerScripts
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Shared = require(game:GetService("ReplicatedStorage").Shared.Types)
local PurchaseHint = require(Client.UI.Screens.Shop.PurchaseHint)
local expect, it = JestGlobals.expect, JestGlobals.it

local function quote(): Shared.ShopOfferView
	return {
		offerId = "material:water_material",
		offerRevision = "offer-v1",
		stockKey = "water_material",
		kind = "Material",
		materialId = "water_material",
		unitGold = 10,
		stockLimit = 10,
		remainingStock = 8,
		maxPurchasable = 5,
	}
end

it("points to Max only when it buys exactly the missing amount", function()
	local offer = quote()
	expect(PurchaseHint.Step(offer, 5, 50, 1)).toBe("Max")
	expect(PurchaseHint.Step(offer, 5, 50, 5)).toBe("Buy")
	offer.maxPurchasable = 8
	expect(PurchaseHint.Step(offer, 5, 50, 1)).toBe("Quantity")
end)

it("suggests Buy only after the entered quantity matches", function()
	local offer = quote()
	expect(PurchaseHint.Step(offer, 3, 30, nil)).toBe("Quantity")
	expect(PurchaseHint.Step(offer, 3, 30, 5)).toBe("Quantity")
	expect(PurchaseHint.Step(offer, 3, 30, 3)).toBe("Buy")
end)

it("hides the hint if stock, affordability or the quoted price changes", function()
	local offer = quote()
	expect(PurchaseHint.Step(offer, 6, 60, 6)).toBeNil()
	offer.remainingStock = 4
	expect(PurchaseHint.Step(offer, 5, 50, 5)).toBeNil()
	offer.unitGold = 12
	expect(PurchaseHint.Step(offer, 3, 30, 3)).toBeNil()
end)

it("skips blocked, unidentified and unrelated offers", function()
	local offer = quote()
	offer.purchaseCode = "InventoryFull"
	expect(PurchaseHint.Step(offer, 1, 10, 1)).toBeNil()
	offer = quote()
	offer.materialId = nil
	expect(PurchaseHint.Step(offer, 1, 10, 1)).toBeNil()
	offer = quote()
	offer.kind = "Equipment"
	expect(PurchaseHint.Step(offer, 1, 10, 1)).toBeNil()
end)

it("rejects nonpositive and fractional requirements even at the quoted unit price", function()
	local offer = quote()
	for _, quantity in { -1, 0, 1.5 } do
		expect(PurchaseHint.Step(offer, quantity, quantity * offer.unitGold, quantity)).toBeNil()
	end
end)
