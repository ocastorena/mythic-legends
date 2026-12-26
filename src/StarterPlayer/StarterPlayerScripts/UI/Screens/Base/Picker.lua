--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base/Picker

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local Ui = script.Parent.Parent.Parent
local ElementIcon = require(Ui.Components.ElementIcon)
local Theme = require(Ui.Theme)
local ButtonUtil = require(Ui.ButtonUtil)
local Primitives = require(Ui.Components.Panel.Primitives)
local Gallery = require(script.Parent.Parent.Inventory.Gallery)
local Offers = require(script.Parent.Offers)

local Picker = {}

function Picker.Create(
	parent: Frame,
	tab: TextButton,
	info: TextButton,
	options: { Offers.Option },
	selectOffer: (Shared.ShrineBuildOffer) -> ()
)
	local row = Primitives.NewFrame("Elements", parent)
	local buttons: { ImageButton } = {}
	local labels: { TextLabel } = {}
	local icons: { ImageLabel } = {}
	local rings: { UIStroke } = {}
	local previous: ImageButton? = nil
	local first: ImageButton? = nil
	for i, option in options do
		local id = option.offer.shrineId
		local element = Shrines[id].element
		local button = Instance.new("ImageButton")
		button.Name = element
		button.Image = ""
		button.AutoButtonColor = false
		button.Active = option.available
		button.Selectable = option.available
		button.Parent = row
		Theme.Corner(button, Theme.radius.cell)
		local icon = ElementIcon.Create(button)
		ElementIcon.Set(icon, element)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		local label = Primitives.NewLabel("Title", button)
		label.Text = element
		label.TextSize = 15
		labels[i], icons[i], buttons[i] = label, icon, button
		rings[i] = Theme.Ring(button, Theme.accent.gold, 2)
		if option.available then
			first = first or button
			button.NextSelectionLeft = previous or button
			if previous then
				previous.NextSelectionRight = button
			end
			button.NextSelectionRight = info
			button.NextSelectionUp = tab
			previous = button
			ButtonUtil.HookClick(button, function()
				selectOffer(option.offer)
				if Gallery.Gamepad() then
					GuiService.SelectedObject = button.NextSelectionDown
				end
			end)
		else
			icon.ImageTransparency = 0.58
			label.TextColor3 = Theme.textColors.dim
		end
	end

	local function highlight(selectedId: string?, below: GuiObject): GuiButton
		local target: GuiButton = first or tab
		for i, button in buttons do
			local chosen = button.Active and selectedId == options[i].offer.shrineId
			if chosen then
				target = button
			end
			button.NextSelectionDown = below
			rings[i].Enabled = chosen
			Theme.Paint(
				button,
				if chosen
					then Theme.surface.cellSelected
					elseif button.Active then Theme.surface.cell
					else Theme.surface.cellLocked
			)
			if button.Active then
				labels[i].TextColor3 = if chosen then Theme.accent.gold else Theme.textColors.strong
			end
		end
		return target
	end

	local function layout(width: number, phone: boolean): number
		if #buttons == 0 then
			return 0
		end
		local height = if phone then 44 else 50
		local gap = if phone then 6 else 8
		row.Position = UDim2.fromOffset(3, 3)
		row.Size = UDim2.new(1, -6, 0, height)
		local cell = (width - 6 + gap) / #buttons
		for i, button in buttons do
			button.Size = UDim2.fromOffset(cell - gap, height)
			button.Position = UDim2.fromOffset((i - 1) * cell, 0)
			local wide = cell - gap >= 80
			local icon = icons[i]
			icon.Size = UDim2.new(0, if wide then 25 else 30, 1, -10)
			icon.Position = if wide then UDim2.new(0.5, -23, 0.5, 0) else UDim2.fromScale(0.5, 0.5)
			local label = labels[i]
			label.Visible = wide
			label.Size = UDim2.fromOffset(50, height)
			label.Position = UDim2.new(0.5, -7, 0, 0)
		end
		return height + (if phone then 9 else 15)
	end

	return { Layout = layout, Highlight = highlight }
end

return table.freeze(Picker)
