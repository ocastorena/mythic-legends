--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/HotbarAssignment
-- Slot selection is local to the Studio inventory. No Tool or gameplay Hotbar is modified.

local GuiService = game:GetService("GuiService")
local Potions = require(game:GetService("ReplicatedStorage").Shared.Configurations.StudioPotions)
local Ui = script.Parent.Parent.Parent
local Controls = require(script.Parent.EquipmentDetails)
local PhoneLayout = require(script.Parent.PhoneLayout)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local Gallery = require(script.Parent.Gallery)
local Art = require(script.Parent.PotionArt)
local green = Theme.tabIcon.consumables
local HotbarAssignment = {}

function HotbarAssignment.Create(
	gui: ScreenGui,
	slots: { [number]: string },
	click: (GuiButton, () -> ()) -> (),
	apply: (number) -> (),
	restore: () -> ()
)
	local overlay = Instance.new("TextButton")
	overlay.Name = "HotbarAssignment"
	overlay.Text = ""
	overlay.AutoButtonColor = false
	overlay.Selectable = false
	overlay.Visible = false
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.ZIndex = 12
	Theme.Paint(overlay, Theme.surface.modalScrim)
	overlay.Parent = gui
	local card = frame("Card", overlay)
	card.Active = true
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(336, 306)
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
	local function icon(parent: GuiObject, x: number, y: number, side: number)
		local art = Instance.new("ImageLabel")
		art.Name = "Portrait"
		art.BackgroundTransparency = 1
		art.Position = UDim2.fromOffset(x, y)
		art.Size = UDim2.fromOffset(side, side)
		art.Parent = parent
		return art
	end
	local title = Controls.Label(card, "Title", "", 21, nil)
	title.Position = UDim2.fromOffset(16, 11)
	title.Size = UDim2.fromOffset(304, 28)
	title.FontFace = Theme.font.heavy
	local hint = Controls.Label(card, "Hint", "", 15, Theme.textColors.body)
	hint.Position = UDim2.fromOffset(16, 39)
	hint.Size = UDim2.fromOffset(304, 22)
	local cancel = Controls.Button(card, "Cancel", "Cancel")
	cancel.Position = UDim2.fromOffset(16, 244)
	local confirm = Controls.Button(card, "Replace", "Replace")
	confirm.Position = UDim2.fromOffset(142, 244)
	confirm.Size = UDim2.fromOffset(178, 46)
	local function fit()
		scale.Scale = math.clamp(
			math.min((gui.AbsoluteSize.X - 20) / 336, (gui.AbsoluteSize.Y - 12) / 306),
			0.1,
			if Gallery.Gamepad() then 1.6 else 1.12
		)
		local height = PhoneLayout.PopupHeight(scale.Scale)
		cancel.Size = UDim2.fromOffset(cancel.Size.X.Offset, height)
		confirm.Size = UDim2.fromOffset(178, height)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	Panel.SetButtonEnabled(confirm, true, green)
	local preview = frame("Comparison", card)
	preview.Position = UDim2.fromOffset(16, 68)
	preview.Size = UDim2.fromOffset(304, 164)
	Theme.Corner(preview, 12)
	Theme.Paint(preview, Theme.surface.chip)
	local function comparison(x: number)
		local art = icon(preview, x + 22, 16, 100)
		local name = Controls.Label(preview, "Name", "", 14, nil)
		name.Position = UDim2.fromOffset(x, 119)
		name.Size = UDim2.fromOffset(144, 30)
		name.TextXAlignment = Enum.TextXAlignment.Center
		return art, name
	end
	local before, oldName = comparison(0)
	local after, newName = comparison(160)
	local arrow = Controls.Label(preview, "Arrow", "→", 25, green)
	arrow.Position = UDim2.fromOffset(133, 47)
	arrow.Size = UDim2.fromOffset(38, 36)
	arrow.TextXAlignment = Enum.TextXAlignment.Center
	local buttons: { TextButton } = {}
	local portraits: { ImageLabel } = {}
	local selected = ""
	local currentSlot: number? = nil
	local destination: number? = nil
	local function focus()
		local selectedControl = GuiService.SelectedObject
		if
			overlay.Visible
			and (Gallery.Gamepad() or (selectedControl and selectedControl:IsDescendantOf(gui)))
		then
			GuiService.SelectedObject = cancel
		end
	end
	local function close()
		local focused = GuiService.SelectedObject
		overlay.Visible = false
		destination = nil
		if Gallery.Gamepad() or (focused and focused:IsDescendantOf(card)) then
			restore()
		end
	end
	local function choose(index: number)
		if not overlay.Visible or destination then
			return
		end
		local previous = slots[index]
		if not previous or previous == selected then
			if not previous then
				apply(index)
			end
			close()
			return
		end
		destination = index
		title.Text = `Replace slot {index}?`
		hint.Text = "Both potions stay in your inventory."
		oldName.Text = Potions[previous].name
		newName.Text = Potions[selected].name
		Art.Render(before, previous)
		Art.Render(after, selected)
		preview.Visible = true
		confirm.Visible = true
		cancel.Size = UDim2.fromOffset(116, cancel.Size.Y.Offset)
		cancel.NextSelectionRight = confirm
		cancel.NextSelectionUp = cancel
		confirm.NextSelectionLeft = cancel
		focus()
		for _, button in buttons do
			button.Visible = false
		end
	end
	for i = 1, 6 do
		local button = Controls.Button(card, `Slot{i}`, "+")
		button.Size = UDim2.fromOffset(96, 78)
		button.Position =
			UDim2.fromOffset(16 + 104 * ((i - 1) % 3), 68 + 86 * math.floor((i - 1) / 3))
		button.TextColor3 = Theme.textColors.body
		button.TextSize = 28
		local number = Controls.Label(button, "Index", tostring(i), 14, nil)
		number.Position = UDim2.fromOffset(7, 4)
		number.Size = UDim2.fromOffset(16, 18)
		buttons[i] = button
		portraits[i] = icon(button, 20, 9, 60)
		click(button, function()
			choose(i)
		end)
	end
	for i, b in buttons do
		b.NextSelectionLeft = if i % 3 == 1 then b else buttons[i - 1]
		b.NextSelectionRight = if i % 3 == 0 then b else buttons[i + 1]
		b.NextSelectionUp = buttons[i - 3] or b
		b.NextSelectionDown = buttons[i + 3] or cancel
	end
	local function open(id: string, current: number?)
		selected = id
		currentSlot = current
		destination = nil
		title.Text = if current then "Move to another slot" else "Add to Hotbar"
		hint.Text = `{Potions[id].name}  ·  Choose a slot`
		for i, button in buttons do
			button.Visible = true
			local previous = slots[i]
			Art.Render(portraits[i], previous)
			button.Text = if previous then "" else "+"
			Theme.Paint(button, Theme.surface.chipStrong)
			if i == current then
				button.BackgroundColor3 = green
				button.BackgroundTransparency = 0.6
			end
		end
		preview.Visible = false
		confirm.Visible = false
		cancel.Size = UDim2.fromOffset(304, 46)
		cancel.NextSelectionRight = cancel
		cancel.NextSelectionUp = buttons[4]
		fit()
		overlay.Visible = true
		focus()
	end
	local function dismiss()
		local index = destination
		if not index then
			close()
			return
		end
		open(selected, currentSlot)
		if Gallery.Gamepad() then
			GuiService.SelectedObject = buttons[index]
		end
	end
	click(cancel, close)
	click(overlay, close)
	click(confirm, function()
		if destination and overlay.Visible then
			apply(destination)
			close()
		end
	end)
	return {
		Root = overlay,
		Card = card,
		Open = open,
		Close = close,
		Dismiss = dismiss,
		Focus = focus,
	}
end

return HotbarAssignment
