--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base/Picker
-- Every quoted element can be previewed, including those the player cannot yet afford.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local Ui = script.Parent.Parent.Parent
local ElementIcon = require(Ui.Components.ElementIcon)
local Theme = require(Ui.Theme)
local ButtonUtil = require(Ui.ButtonUtil)
local Primitives = require(Ui.Components.Panel.Primitives)
local Offers = require(script.Parent.Offers)

local Picker = {}

function Picker.Create(
	parent: Frame,
	cancel: TextButton,
	confirm: TextButton,
	options: { Shared.ShrineBuildOffer },
	preferred: string?,
	onChange: (Shared.ShrineBuildOffer?) -> ()
)
	local row = Primitives.NewFrame("Elements", parent)
	local buttons: { ImageButton } = {}
	local rings: { UIStroke } = {}
	local labels: { TextLabel } = {}
	local marks: { TextLabel } = {}
	local current: GuiButton = cancel
	local function choose(selected: Shared.ShrineBuildOffer?)
		onChange(selected)
		for i, button in buttons do
			local chosen = options[i] == selected
			if chosen then
				current = button
			end
			button.NextSelectionDown = if confirm.Selectable then confirm else cancel
			rings[i].Enabled = chosen
			marks[i].Visible = chosen
			Theme.Paint(button, if chosen then Theme.surface.cellSelected else Theme.surface.cell)
			labels[i].TextColor3 = if chosen then Theme.accent.gold else Theme.textColors.strong
		end
		cancel.NextSelectionUp = current
		confirm.NextSelectionUp = current
	end

	local previous: ImageButton? = nil
	for i, offer in options do
		local element = Shrines[offer.shrineId].element
		local button = Instance.new("ImageButton")
		button.Name = element
		button.Image = ""
		button.AutoButtonColor = false
		button.Active = true
		button.Selectable = true
		button.Size = UDim2.new(1 / #options, -7, 1, 0)
		button.Position = UDim2.new((i - 1) / #options, 3, 0, 0)
		button.Parent = row
		Theme.Corner(button, Theme.radius.cell)
		local icon = ElementIcon.Create(button)
		ElementIcon.Set(icon, element)
		icon.Size = UDim2.new(1, -8, 1, -26)
		icon.Position = UDim2.fromOffset(4, 4)
		local label = Primitives.NewLabel("Title", button)
		label.Text = element
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Size = UDim2.new(1, 0, 0, 20)
		label.Position = UDim2.new(0, 0, 1, -22)
		label.TextSize = 14
		labels[i], buttons[i] = label, button
		local mark = Primitives.NewLabel("Selected", button)
		mark.Text = "✓"
		mark.FontFace = Theme.font.heavy
		mark.TextColor3 = Theme.ink.onGold
		mark.TextSize = 13
		mark.TextXAlignment = Enum.TextXAlignment.Center
		mark.BackgroundTransparency = 0
		mark.BackgroundColor3 = Theme.accent.gold
		mark.Size = UDim2.fromOffset(16, 16)
		mark.Position = UDim2.new(1, -18, 0, 2)
		Theme.Pill(mark)
		marks[i] = mark
		rings[i] = Theme.Ring(button, Theme.accent.gold, 2)
		button.NextSelectionLeft = previous or button
		button.NextSelectionUp = button
		button.NextSelectionRight = button
		if previous then
			previous.NextSelectionRight = button
		end
		previous = button
		ButtonUtil.HookClick(button, function()
			choose(offer)
		end)
	end
	-- A vanished preference leaves the quote blank. Keep the picker reachable by gamepad.
	current = buttons[1] or cancel
	choose(Offers.Selected(options, preferred))
	return row, function(): GuiButton
		return current
	end, buttons
end

return table.freeze(Picker)
