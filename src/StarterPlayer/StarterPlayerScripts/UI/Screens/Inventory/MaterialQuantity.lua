--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/MaterialQuantity

local GuiService = game:GetService("GuiService")
local Definitions = require(game:GetService("ReplicatedStorage").Shared.Configurations.Materials)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local Toast = require(Ui.State.ToastBus)
local Gallery = require(script.Parent.Gallery)
local number = require(script.Parent.MaterialDetails).Number

local QuantityDialog = require(script.Parent.QuantityDialog)
local newRequest = require(script.Parent.InventoryRequest)
local MaterialQuantity = {}
type Quote = { id: string, owned: number, price: number?, source: GuiButton }

function MaterialQuantity.Create(
	gui: ScreenGui,
	data: Types.LocalDataApi,
	controller: Types.InventoryControllerApi,
	click: (GuiButton, () -> ()) -> (),
	restoreFocus: (GuiButton) -> ()
)
	local dialog = QuantityDialog(gui, "MaterialQuantity", {
		{ name = "Quarter", text = "25%" },
		{ name = "Half", text = "50%" },
		{ name = "Max", text = "Max" },
	})
	local blocker, card, fit = dialog.Root, dialog.Card, dialog.Fit
	local icon, title, owned = dialog.Icon, dialog.Title, dialog.Owned
	local minus, field, plus = dialog.Minus, dialog.Quantity, dialog.Plus
	local quarter, half, max = dialog.Presets[1], dialog.Presets[2], dialog.Presets[3]
	local unit, total, cancel, confirm = dialog.Unit, dialog.Total, dialog.Cancel, dialog.Confirm

	local quote: Quote? = nil
	local pending = false
	local function quantity(): number?
		local q = quote
		local value = if string.match(field.Text, "^%d+$") then tonumber(field.Text) else nil
		if not q or not value or value < 1 or value > q.owned then
			return nil
		end
		return value
	end
	local function update()
		local q = quote
		if not q then
			return
		end
		local value = quantity()
		local price = q.price
		local accent = if price then Theme.tabIcon.materials else Theme.accent.red
		unit.Text = if price
			then `Unit price   ·   {number(price)} Gold`
			else "This permanently removes the selected amount."
		total.TextColor3 = if value then accent else Theme.accent.red
		total.Text = if not value
			then `Enter a whole number from 1 to {number(q.owned)}.`
			elseif price then `You receive   ·   {number(value * price)} Gold`
			else "You receive no Gold."
		confirm.Text = if pending
			then "Working…"
			elseif price then `Sell {if value then number(value) else ""}`
			else `Discard {if value then number(value) else ""}`
		Panel.SetButtonEnabled(confirm, value ~= nil and not pending, accent)
		field.TextEditable = not pending
		if not confirm.Selectable then
			cancel.NextSelectionRight = cancel
			half.NextSelectionDown = cancel
			max.NextSelectionDown = cancel
		else
			cancel.NextSelectionRight = confirm
			half.NextSelectionDown = confirm
			max.NextSelectionDown = confirm
		end
	end
	field:GetPropertyChangedSignal("Text"):Connect(update)
	local function change(delta: number?, fraction: number?)
		local q = quote
		if not q or pending then
			return
		end
		local nextValue = if fraction
			then math.floor(q.owned * fraction)
			else (quantity() or 1) + (delta or 0)
		field.Text = tostring(math.clamp(nextValue, 1, q.owned))
	end
	click(minus, function()
		change(-1, nil)
	end)
	click(plus, function()
		change(1, nil)
	end)
	click(quarter, function()
		change(nil, 0.25)
	end)
	click(half, function()
		change(nil, 0.5)
	end)
	click(max, function()
		change(nil, 1)
	end)
	local function close()
		local q = quote
		quote = nil
		local focused = GuiService.SelectedObject
		blocker.Visible = false
		if
			q
			and gui.Enabled
			and (Gallery.Gamepad() or (focused and focused:IsDescendantOf(card)))
		then
			restoreFocus(q.source)
		end
	end
	local function dismiss()
		if not pending then
			close()
		end
	end
	click(cancel, dismiss)
	click(blocker, dismiss)
	local function open(id: string, sale: boolean, source: GuiButton)
		local meta = Definitions[id]
		local materials = data.Peek("materials")
		local entry = materials and materials[id]
		local revision = data.Peek("transactionRevision")
		if
			pending
			or quote
			or not meta
			or not meta.launchEnabled
			or (sale and not meta.sellGold)
		then
			return
		end
		if not entry or entry.total < 1 or type(revision) ~= "number" then
			Toast.Show("Waiting for inventory to sync.")
			return
		end
		quote = {
			id = id,
			owned = entry.total,
			price = if sale then meta.sellGold else nil,
			source = source,
		}
		local visual = Theme.Element(meta.element)
		icon.Image = meta.thumbnail
		title.TextColor3 = if visual then visual.tint else Theme.textColors.strong
		title.Text = `{if sale then "Sell" else "Discard"} {meta.displayName}`
		owned.Text = `{number(entry.total)} owned`
		field.Text = "1"
		update()
		fit()
		blocker.Visible = true
		if Gallery.Gamepad() or GuiService.SelectedObject == source then
			GuiService.SelectedObject = cancel
		end
	end
	click(confirm, function()
		local q, value = quote, quantity()
		if pending or not q or not value then
			return
		end
		local materials = data.Peek("materials")
		local entry = materials and materials[q.id]
		local meta = Definitions[q.id]
		local request = newRequest(data)
		if
			not request
			or not entry
			or entry.total ~= q.owned
			or not meta
			or not meta.launchEnabled
			or (q.price ~= nil and q.price ~= meta.sellGold)
		then
			close()
			Toast.Show("Inventory changed. Review the quantity again.")
			return
		end
		local action: Types.MaterialAction
		if q.price then
			action = {
				name = "SellMaterial" :: "SellMaterial",
				request = {
					requestId = request.requestId,
					expectedRevision = request.expectedRevision,
					materialId = q.id,
					quantity = value,
					expectedOwnedQuantity = q.owned,
					expectedUnitGold = q.price,
				},
			}
		else
			action = {
				name = "DiscardMaterial" :: "DiscardMaterial",
				request = {
					requestId = request.requestId,
					expectedRevision = request.expectedRevision,
					materialId = q.id,
					quantity = value,
					expectedOwnedQuantity = q.owned,
				},
			}
		end
		pending = true
		update()
		local result = controller.SubmitMaterialAction(action)
		pending = false
		if quote ~= q or not gui.Parent then
			return
		end
		close()
		local values = result and result.ok and result.values
		if
			values
			and values.materialId == q.id
			and type(values.quantity) == "number"
			and type(values.goldGranted) == "number"
		then
			local what = `{number(values.quantity)} {Definitions[q.id].displayName}`
			Toast.Show(
				if q.price
					then `Sold {what} for {number(values.goldGranted)} Gold.`
					else `Discarded {what}.`
			)
		elseif result and result.code == "RateLimited" then
			Toast.Show("Wait a moment before trying again.")
		else
			Toast.Show("Could not confirm. Review your inventory and quantity.")
		end
	end)
	return {
		Root = blocker,
		Card = card,
		Open = open,
		Close = close,
		Dismiss = dismiss,
		Focus = cancel,
	}
end
return MaterialQuantity
