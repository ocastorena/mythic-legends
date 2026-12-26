--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/QuantityDialog
-- Common quantity entry, preset row and navigation for Inventory and Shrine transfers.

local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local PhoneLayout = require(script.Parent.PhoneLayout)
local Gallery = require(script.Parent.Gallery)
local Controls = require(script.Parent.EquipmentDetails)

return function(gui: ScreenGui, dialogName: string, options: { { name: string, text: string } })
	local blocker = Instance.new("TextButton")
	blocker.Name = dialogName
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
	local presets: { TextButton } = {}
	local stride = 336 / #options
	for i, option in options do
		presets[i] = button(option.name, option.text, 16 + stride * (i - 1), 130, stride - 8)
	end
	local unit = Controls.Label(card, "UnitPrice", "", 15, Theme.textColors.body)
	unit.Position = UDim2.fromOffset(18, 184)
	unit.Size = UDim2.fromOffset(324, 22)
	local total = Controls.Label(card, "Total", "", 17, Theme.tabIcon.materials)
	total.Position = UDim2.fromOffset(18, 207)
	total.Size = UDim2.fromOffset(324, 22)
	local cancel = button("Cancel", "Cancel", 16, 238, 112)
	local confirm = button("Confirm", "Sell", 136, 238, 208)
	local presetRow: { GuiObject } = { table.unpack(presets) }
	local rows: { { GuiObject } } = { { minus, field, plus }, presetRow, { cancel, confirm } }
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
			b.NextSelectionUp = if r > 1 then rows[r - 1][i] or plus else b
			b.NextSelectionDown = if r < #rows then rows[r + 1][i] or confirm else b
		end
	end

	return {
		Root = blocker,
		Card = card,
		Title = title,
		Icon = icon,
		Owned = owned,
		Minus = minus,
		Plus = plus,
		Quantity = field,
		Presets = presets,
		Unit = unit,
		Total = total,
		Cancel = cancel,
		Confirm = confirm,
		Fit = fit,
	}
end
