--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shop/PurchaseHint
-- The suggested amount must still fit the displayed quote. Never change the player's entry.

local Shared = require(game:GetService("ReplicatedStorage").Shared.Types)

local PurchaseHint = {}

function PurchaseHint.Step(
	offer: Shared.ShopOfferView,
	required: number,
	cost: number,
	selected: number?
): ("Buy" | "Max" | "Quantity")?
	if
		offer.kind ~= "Material"
		or not offer.materialId
		or offer.purchaseCode
		or required < 1
		or required % 1 ~= 0
		or required > offer.remainingStock
		or required > offer.maxPurchasable
		or required * offer.unitGold ~= cost
	then
		return nil
	end
	if selected == required then
		return "Buy"
	end
	return if required == offer.maxPurchasable then "Max" else "Quantity"
end

return table.freeze(PurchaseHint)
