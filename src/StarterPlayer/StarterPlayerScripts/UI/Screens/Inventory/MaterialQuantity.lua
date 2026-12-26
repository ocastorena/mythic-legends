--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/MaterialQuantity

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Definitions = require(game:GetService("ReplicatedStorage").Shared.Configurations.Materials)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local PhoneLayout = require(script.Parent.PhoneLayout)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local Toast = require(Ui.State.ToastBus)
local Gallery = require(script.Parent.Gallery)
local Controls = require(script.Parent.EquipmentDetails)
local number = require(script.Parent.MaterialDetails).Number

local MaterialQuantity = {}
type Quote = { id: string, owned: number, price: number?, revision: number, source: GuiButton }

function MaterialQuantity.Create(
	gui: ScreenGui,
	data: Types.LocalDataApi,
	controller: Types.InventoryControllerApi,
	click: (GuiButton, () -> ()) -> (),
	restoreFocus: (GuiButton) -> ()
)
	local blocker = Instance.new("TextButton")
	blocker.Name = "MaterialQuantity"
	blocker.Text = ""
	blocker.AutoButtonColor = false
	blocker.Selectable = false
	blocker.Visible = false
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.ZIndex = 12
	Theme.Paint(blocker, Theme.surface.modalScrim)
	blocker.Parent = gui
	local card = frame("Card", blocker)
	card.Active = true
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(360, 300)
	card.SelectionGroup = true
	card.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	Theme.Paint(card, Theme.surface.modal)
	Theme.Corner(card, 18)
	Theme.Ring(card, Theme.textColors.strong, 1).Transparency = 0.82
	local scale = Instance.new("UIScale")
	scale.Parent = card

	local icon = Instance.new("ImageLabel")
	icon.Name = "MaterialPreview"
	icon.ScaleType = Enum.ScaleType.Fit
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromOffset(16, 14)
	icon.Size = UDim2.fromOffset(50, 50)
	icon.Parent = card
	local title = Controls.Label(card, "Title", "", 21, nil)
	title.FontFace = Theme.font.heavy
	title.Position = UDim2.fromOffset(76, 13)
	title.Size = UDim2.fromOffset(272, 28)
	local owned = Controls.Label(card, "Owned", "", 15, Theme.textColors.body)
	owned.Position = UDim2.fromOffset(76, 41)
	owned.Size = UDim2.fromOffset(272, 20)
	local function button(name: string, text: string, x: number, y: number, w: number)
		local b = Controls.Button(card, name, text)
		b.Position = UDim2.fromOffset(x, y)
		b.Size = UDim2.fromOffset(w, 46)
		return b
	end
	local minus = button("Minus", "−", 16, 76, 58)
	local plus = button("Plus", "+", 286, 76, 58)
	minus.TextSize = 24
	plus.TextSize = 24
	local field = Instance.new("TextBox")
	field.Name = "Quantity"
	field.Position = UDim2.fromOffset(82, 76)
	field.Size = UDim2.fromOffset(196, 46)
	field.TextSize = 23
	field.TextColor3 = Theme.textColors.strong
	field.FontFace = Theme.font.heavy
	field.ClearTextOnFocus = true
	field.PlaceholderText = "Quantity"
	field.Text = "1"
	field.BorderSizePixel = 0
	Theme.Paint(field, Theme.surface.trough)
	Theme.Corner(field, 10)
	field.Parent = card
	local quarter = button("Quarter", "25%", 16, 130, 104)
	local half = button("Half", "50%", 128, 130, 104)
	local max = button("Max", "Max", 240, 130, 104)
	local unit = Controls.Label(card, "UnitPrice", "", 15, Theme.textColors.body)
	unit.Position = UDim2.fromOffset(18, 184)
	unit.Size = UDim2.fromOffset(324, 22)
	local total = Controls.Label(card, "Total", "", 17, Theme.tabIcon.materials)
	total.Position = UDim2.fromOffset(18, 207)
	total.Size = UDim2.fromOffset(324, 22)
	local cancel = button("Cancel", "Cancel", 16, 238, 112)
	local confirm = button("Confirm", "Sell", 136, 238, 208)
	local rows: { { GuiObject } } =
		{ { minus, field, plus }, { quarter, half, max }, { cancel, confirm } }
	local function fit()
		scale.Scale = math.max(
			0.1,
			math.min(
				(gui.AbsoluteSize.X - 20) / 360,
				(gui.AbsoluteSize.Y - 12) / 300,
				if Gallery.Gamepad() then 1.6 else 1.12
			)
		)
		local height = PhoneLayout.PopupHeight(scale.Scale)
		for _, row in rows do
			for _, control in row do
				control.Size = UDim2.fromOffset(control.Size.X.Offset, height)
			end
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	for r, row in rows do
		for i, b in row do
			b.NextSelectionLeft = row[i - 1] or b
			b.NextSelectionRight = row[i + 1] or b
			b.NextSelectionUp = if r > 1 then rows[r - 1][i] else b
			b.NextSelectionDown = if r < #rows then rows[r + 1][i] or confirm else b
		end
	end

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
			revision = revision,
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
		if
			not entry
			or entry.total ~= q.owned
			or q.revision ~= data.Peek("transactionRevision")
		then
			close()
			Toast.Show("Inventory changed. Review the quantity again.")
			return
		end
		local requestId = `{q.revision}:{HttpService:GenerateGUID(false)}`
		local action: Types.MaterialAction
		if q.price then
			action = {
				name = "SellMaterial" :: "SellMaterial",
				request = {
					requestId = requestId,
					expectedRevision = q.revision,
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
					requestId = requestId,
					expectedRevision = q.revision,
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
