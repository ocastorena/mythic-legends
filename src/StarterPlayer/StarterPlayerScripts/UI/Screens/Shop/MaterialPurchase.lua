--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shop/MaterialPurchase

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Materials = require(ReplicatedStorage.Shared.Configurations.Materials)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local ButtonUtil = require(Ui.ButtonUtil)
local Panel = require(Ui.Components.Panel)
local Theme = require(Ui.Theme)
local Toast = require(Ui.State.ToastBus)
local Inventory = script.Parent.Parent.Inventory
local Gallery = require(Inventory.Gallery)
local number = require(Inventory.MaterialDetails).Number
local QuantityDialog = require(Inventory.QuantityDialog)
local PurchaseHint = require(script.Parent.PurchaseHint)

local MaterialPurchase = {}
local BUY_TAP_GUARD_SECONDS = 0.35
local reasons: { [string]: string } = {
	InsufficientStock = "Restocks at the next refresh.",
	InsufficientGold = "Not enough Gold.",
	InventoryFull = "Inventory full, including crafting holds.",
	OfferExpired = "Shop refreshed. Review the new offer.",
	OfferChanged = "Offer changed. Review the new price.",
	StaleRevision = "Inventory changed. Review the offer again.",
	RateLimited = "Please wait before trying again.",
}

function MaterialPurchase.Create(
	gui: ScreenGui,
	data: Types.LocalDataApi,
	session: Types.ShopViewSession,
	restore: () -> ()
)
	local dialog = QuantityDialog(gui, "BuyMaterial", {
		{ name = "One", text = "1" },
		{ name = "Half", text = "50%" },
		{ name = "Max", text = "Max" },
	})
	local field, confirm, cancel = dialog.Quantity, dialog.Confirm, dialog.Cancel
	local quote: Shared.ShopOfferView? = nil
	local pending = false

	-- A fast refresh can expose a different offer underneath the player's second tap.
	-- Keep the guard behind the dialog and above the refreshed cards.
	local guard = Instance.new("TextButton")
	guard.Name = "BuyTapGuard"
	guard.BackgroundTransparency = 1
	guard.Text = ""
	guard.AutoButtonColor = false
	guard.Selectable = false
	guard.Visible = false
	guard.ZIndex = dialog.Root.ZIndex - 1
	guard.Parent = gui
	local guardTask: thread? = nil
	local function clearTapGuard()
		if guardTask then
			task.cancel(guardTask)
			guardTask = nil
		end
		guard.Visible = false
	end
	local function guardBuyTap()
		clearTapGuard()
		local position = confirm.AbsolutePosition - dialog.Root.AbsolutePosition
		-- UIScale can leave fractional edges, but UDim offsets are whole pixels.
		local origin = position:Floor()
		local size = (position + confirm.AbsoluteSize):Ceil() - origin
		guard.Position = UDim2.fromOffset(origin.X, origin.Y)
		guard.Size = UDim2.fromOffset(size.X, size.Y)
		guard.Visible = true
		guardTask = task.delay(BUY_TAP_GUARD_SECONDS, function()
			guardTask = nil
			guard.Visible = false
		end)
	end

	local function quantity(offer: Shared.ShopOfferView): number?
		local value = if string.match(field.Text, "^%d+$") then tonumber(field.Text) else nil
		if value and value >= 1 and value <= offer.maxPurchasable and not offer.purchaseCode then
			return value
		end
		return nil
	end

	local function hint(
		offer: Shared.ShopOfferView,
		required: number,
		cost: number
	): (GuiObject?, string?)
		if quote ~= offer or pending or not field.TextEditable then
			return nil, nil
		end
		local step = PurchaseHint.Step(offer, required, cost, quantity(offer))
		if step == "Buy" and confirm.Active then
			return confirm, nil
		elseif step == "Max" then
			return dialog.Presets[3], `{required} for {cost} Gold`
		elseif step == "Quantity" then
			return field, `Enter {required}`
		end
		return nil, nil
	end

	local function update()
		local offer = quote
		if not offer then
			return
		end
		local maximum = offer.maxPurchasable
		local editable = not pending and maximum > 0 and not offer.purchaseCode
		local value = quantity(offer)
		dialog.Unit.Text = `{number(offer.unitGold)} Gold each   ·   Max {number(maximum)}`
		dialog.Total.TextColor3 = if value then Theme.tabIcon.materials else Theme.accent.red
		dialog.Total.Text = if value
			then `Total   ·   {number(value * offer.unitGold)} Gold`
			elseif maximum == 0 or offer.purchaseCode then reasons[offer.purchaseCode or ""]
				or "Unavailable."
			else `Enter a whole number from 1 to {number(maximum)}.`
		confirm.Text = if pending then "Buying…" elseif value then `Buy {number(value)}` else "Buy"
		Panel.SetButtonEnabled(confirm, value ~= nil and not pending, Theme.tabIcon.materials)
		field.TextEditable = editable
		field.Selectable = editable
		for _, button in { dialog.Minus, dialog.Plus, table.unpack(dialog.Presets) } do
			button.Active = editable
			button.Selectable = editable
			button.TextTransparency = if editable then 0 else 0.55
		end
		cancel.NextSelectionUp = if editable then dialog.Presets[1] else cancel
		cancel.NextSelectionRight = if confirm.Selectable then confirm else cancel
		dialog.Presets[2].NextSelectionDown = cancel.NextSelectionRight
		dialog.Presets[3].NextSelectionDown = cancel.NextSelectionRight
	end
	field:GetPropertyChangedSignal("Text"):Connect(update)
	local function change(delta: number, fraction: number?)
		local offer = quote
		if pending or not offer or offer.maxPurchasable < 1 or offer.purchaseCode then
			return
		end
		local maximum = offer.maxPurchasable
		local nextValue = if fraction
			then math.floor(fraction * maximum)
			else (quantity(offer) or 1) + delta
		field.Text = tostring(math.clamp(nextValue, 1, maximum))
	end
	ButtonUtil.HookClick(dialog.Minus, function()
		change(-1, nil)
	end)
	ButtonUtil.HookClick(dialog.Plus, function()
		change(1, nil)
	end)
	for index, fraction in { 0, 0.5, 1 } do
		ButtonUtil.HookClick(dialog.Presets[index], function()
			change(0, fraction)
		end)
	end

	local function close()
		quote = nil
		pending = false
		if field:IsFocused() then
			field:ReleaseFocus()
		end
		dialog.Root.Visible = false
	end
	local function dismiss()
		if quote and not pending then
			close()
			restore()
		end
	end
	ButtonUtil.HookClick(dialog.Root, dismiss)
	ButtonUtil.HookClick(cancel, dismiss)
	local function open(offer: Shared.ShopOfferView)
		local id = offer.materialId
		if quote or not id or not Materials[id] then
			return
		end
		quote = offer
		local meta = Materials[id]
		local materials = data.Peek("materials")
		local entry = materials and materials[id]
		dialog.Icon.Image = meta.thumbnail
		dialog.Title.Text = `Buy {meta.displayName}`
		dialog.Title.TextColor3 = Color3.fromHex(meta.guiColor)
		local owned = number(if entry then entry.total else 0)
		dialog.Owned.Text = `{owned} owned  ·  Your stock remaining {number(offer.remainingStock)}`
		field.Text = if offer.maxPurchasable > 0 then "1" else "0"
		update()
		dialog.Fit()
		dialog.Root.Visible = true
		if Gallery.Gamepad() or GuiService.SelectedObject then
			GuiService.SelectedObject = cancel
		end
	end
	ButtonUtil.HookClick(confirm, function()
		local offer = quote
		local value = offer and quantity(offer)
		if not offer or not value or pending then
			return
		end
		pending = true
		update()
		if Gallery.Gamepad() then
			GuiService.SelectedObject = cancel
		end
		local accepted = session.Buy(offer, value, function(result)
			confirm.Text = "Refreshing…"
			local receipt = result and result.values
			if result and not result.ok then
				Toast.Show(
					reasons[result.code or ""] or "Purchase failed. Review the updated offer."
				)
			elseif
				receipt
				and receipt.offerId == offer.offerId
				and receipt.offerRevision == offer.offerRevision
				and receipt.materialId == offer.materialId
				and receipt.quantity == value
				and receipt.goldSpent == value * offer.unitGold
				and type(receipt.remainingStock) == "number"
			then
				local item = Materials[offer.materialId :: string].displayName
				local cost = number(value * offer.unitGold)
				Toast.Show(
					`Bought {number(value)} × {item} for {cost} Gold. {number(
						receipt.remainingStock
					)} left in stock.`
				)
			else
				Toast.Show("Purchase unconfirmed. Check Inventory before trying again.")
			end
		end)
		if not accepted then
			pending = false
			dismiss()
			Toast.Show("Shop changed. Review the refreshed offer.")
		elseif not Gallery.Gamepad() then
			-- Count time spent waiting for the server toward the double-tap window.
			guardBuyTap()
		end
	end)
	return {
		Root = dialog.Root,
		Cancel = cancel,
		Open = open,
		Close = close,
		ClearTapGuard = clearTapGuard,
		Dismiss = dismiss,
		Fit = dialog.Fit,
		Hint = hint,
	}
end

return table.freeze(MaterialPurchase)
