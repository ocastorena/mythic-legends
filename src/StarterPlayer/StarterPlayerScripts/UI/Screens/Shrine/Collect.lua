--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine/Collect

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Materials = require(ReplicatedStorage.Shared.Configurations.Materials)
local Ui = script.Parent.Parent.Parent
local ButtonUtil = require(Ui.ButtonUtil)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local Inventory = script.Parent.Parent.Inventory
local Gallery = require(Inventory.Gallery)
local number = require(Inventory.MaterialDetails).Number
local QuantityDialog = require(Inventory.QuantityDialog)

local Collect = {}
local PRESETS = { 100, 500, 1000 }

local function secondary(button: TextButton, enabled: boolean)
	button.Active = enabled
	button.Selectable = enabled
	button.AutoButtonColor = enabled
	Theme.Paint(button, if enabled then Theme.surface.chipStrong else Theme.surface.chip)
	button.TextColor3 = if enabled then Theme.textColors.strong else Theme.textColors.dim
	button.TextTransparency = if enabled then 0 else 0.6
end

function Collect.Create(gui: ScreenGui, submit: (number) -> boolean, restore: () -> ())
	local options = {}
	for _, amount in PRESETS do
		table.insert(options, { name = `Preset{amount}`, text = number(amount) })
	end
	table.insert(options, { name = "Max", text = "Max" })
	local dialog = QuantityDialog(gui, "CollectQuantity", options)
	local minus, field, plus = dialog.Minus, dialog.Quantity, dialog.Plus
	local cancel, confirm = dialog.Cancel, dialog.Confirm
	local maximum = dialog.Presets[#dialog.Presets]
	local accent = Theme.accent.gold
	local current: Shared.ShrineView? = nil
	local pending = false

	local function quantity(view: Shared.ShrineView): number?
		local value = if string.match(field.Text, "^%d+$") then tonumber(field.Text) else nil
		return if view.canCollect
				and value
				and value >= 1
				and value <= view.collectable
			then value
			else nil
	end

	local function refresh()
		local view = current
		if not view then
			return
		end
		local selected = GuiService.SelectedObject
		local value = quantity(view)
		local limit = view.collectable
		local editable = view.canCollect and not pending
		dialog.Owned.Text =
			`{number(view.stored)} stored  ·  Room for {number(view.inventoryRoom)}`
		dialog.Unit.Text = if value
			then `Inventory after collection   ·   {number(view.ownedMaterialQuantity + value)}`
			else `In Inventory   ·   {number(view.ownedMaterialQuantity)}`
		dialog.Total.TextColor3 = if value then accent else Theme.accent.red
		dialog.Total.Text = if view.stored == 0
			then "No Materials ready to collect."
			elseif limit == 0 then "Make room in Materials Inventory."
			elseif not value then `Enter a whole number from 1 to {number(limit)}.`
			else `Left in Shrine after collection   ·   {number(view.stored - value)}`
		confirm.Text = if pending
			then "Collecting…"
			elseif value then `Collect {number(value)}`
			else "Collect"
		Panel.SetButtonEnabled(confirm, editable and value ~= nil, accent)
		field.TextEditable = editable
		field.Selectable = editable
		secondary(minus, editable and value ~= nil and value > 1)
		secondary(plus, editable and value ~= nil and value < limit)
		cancel.Active = not pending
		cancel.TextTransparency = if pending then 0.6 else 0

		-- Only link controls reachable at the current storage and Inventory limits.
		local first: TextButton? = nil
		local previous: TextButton? = nil
		for i, preset in dialog.Presets do
			secondary(preset, editable and (preset == maximum or PRESETS[i] <= limit))
			if preset.Selectable then
				first = first or preset
				preset.NextSelectionLeft = previous or preset
				preset.NextSelectionRight = preset
				if previous then
					previous.NextSelectionRight = preset
				end
				preset.NextSelectionUp = if preset == maximum and plus.Selectable
					then plus
					elseif i == 1 and minus.Selectable then minus
					else field
				preset.NextSelectionDown = if i == 1 or not confirm.Selectable
					then cancel
					else confirm
				previous = preset
			end
		end
		minus.NextSelectionDown = first or cancel
		field.NextSelectionLeft = if minus.Selectable then minus else field
		field.NextSelectionRight = if plus.Selectable then plus else field
		field.NextSelectionDown = first or cancel
		plus.NextSelectionDown = maximum
		cancel.NextSelectionUp = first or cancel
		cancel.NextSelectionRight = if confirm.Selectable then confirm else cancel
		confirm.NextSelectionUp = maximum
		if selected and selected:IsDescendantOf(dialog.Card) and not selected.Selectable then
			GuiService.SelectedObject = if editable then field else cancel
		end
	end

	local function close()
		current = nil
		pending = false
		if field:IsFocused() then
			field:ReleaseFocus()
		end
		dialog.Root.Visible = false
	end
	local function dismiss()
		if current and not pending then
			close()
			restore()
		end
	end
	local function open(view: Shared.ShrineView)
		if current then
			return
		end
		current = view
		local meta = Materials[view.materialId]
		local visual = Theme.Element(view.element)
		dialog.Icon.Image = meta.thumbnail
		dialog.Title.Text = `Collect {meta.displayName}`
		dialog.Title.TextColor3 = if visual then visual.tint else Theme.textColors.strong
		field.Text = tostring(view.collectable)
		refresh()
		dialog.Fit()
		dialog.Root.Visible = true
		if Gallery.Gamepad() or GuiService.SelectedObject then
			GuiService.SelectedObject = cancel
		end
	end
	local function update(view: Shared.ShrineView)
		if current and view.shrineInstanceId == current.shrineInstanceId then
			current = view
			pending = false
			refresh()
		end
	end

	field:GetPropertyChangedSignal("Text"):Connect(refresh)
	for i, preset in dialog.Presets do
		ButtonUtil.HookClick(preset, function()
			local view = current
			if view and not pending and preset.Active then
				field.Text = tostring(PRESETS[i] or view.collectable)
			end
		end)
	end
	local function step(delta: number)
		local view = current
		local value = if view then quantity(view) else nil
		if view and value and not pending then
			field.Text = tostring(math.clamp(value + delta, 1, view.collectable))
		end
	end
	ButtonUtil.HookClick(minus, function()
		step(-1)
	end)
	ButtonUtil.HookClick(plus, function()
		step(1)
	end)
	ButtonUtil.HookClick(cancel, dismiss)
	ButtonUtil.HookClick(dialog.Root, dismiss)
	ButtonUtil.HookClick(confirm, function()
		local view = current
		local value = if view then quantity(view) else nil
		if value and not pending then
			pending = true
			refresh()
			if not submit(value) then
				pending = false
				refresh()
			end
		end
	end)
	return {
		Root = dialog.Root,
		Confirm = confirm,
		Open = open,
		Update = update,
		Close = close,
		Dismiss = dismiss,
		Focus = cancel,
	}
end

return Collect
