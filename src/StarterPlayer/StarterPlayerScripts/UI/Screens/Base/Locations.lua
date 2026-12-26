--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base/Locations
-- Order rows as seen when approaching the temple from the Arena bridge.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")

local Shared = require(ReplicatedStorage.Shared.Types)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local ElementIcon = require(Ui.Components.ElementIcon)
local Primitives = require(Ui.Components.Panel.Primitives)
local ButtonUtil = require(Ui.ButtonUtil)
local Gallery = require(script.Parent.Parent.Inventory.Gallery)

local Locations = {}
local NAMES = { "Front left", "Front right", "Left side", "Right side", "Rear left", "Rear right" }

-- Shared two-line style for the six locations and the six expansion ingredients.
function Locations.Card(parent: Frame, index: number, title: string)
	local card = Instance.new("ImageButton")
	card.Name = `Slot{index}`
	card.AutoButtonColor = false
	card.BorderSizePixel = 0
	card.Image = ""
	card.Selectable = false
	card.Active = false
	card.LayoutOrder = index
	card.Parent = parent
	Theme.Paint(card, Theme.surface.cell)
	Theme.Corner(card, Theme.radius.cell)

	local icon = ElementIcon.Create(card)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.17, 0.5)
	icon.Size = UDim2.fromScale(0.24, 0.68)
	local function label(name: string, top: number, size: number)
		local line = Primitives.NewLabel(name, card)
		line.Position = UDim2.fromScale(0.33, top)
		line.Size = UDim2.fromScale(0.64, 0.36)
		line.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = size
		limit.Parent = line
		return line
	end
	local heading = label("Title", 0.14, 19)
	heading.Text = title
	local caption = label("Status", 0.51, 16)
	caption.FontFace = Theme.font.bold
	caption.TextColor3 = Theme.textColors.body
	return card, icon, heading, caption
end

function Locations.Bind(
	parent: Frame,
	view: Shared.BaseView,
	tab: TextButton,
	info: TextButton,
	action: TextButton,
	preferred: number?,
	selectSlot: (number) -> ()
)
	local status = view.status
	local occupied: { [number]: Shared.BaseShrineView } = {}
	for _, shrine in view.shrines do
		occupied[shrine.buildSlotId] = shrine
	end

	local choices: { GuiButton } = {}
	local selectedId = 0
	local selectedButton: GuiButton? = nil
	local highlights: { (number) -> () } = {}
	local function choose(id: number, button: GuiButton)
		tab.NextSelectionDown = button
		info.NextSelectionLeft = button
		action.NextSelectionLeft = button
		for _, update in highlights do
			update(id)
		end
		selectSlot(id)
	end

	for id = 1, status.maxShrineSlots do
		local location = NAMES[id] or `Slot {id}`
		local card, icon, title, state = Locations.Card(parent, id, location)
		-- LayoutOrder counts from the back of the island towards the bridge.
		card.LayoutOrder = -math.floor((id - 1) / 2) * 2 + (id - 1) % 2
		local badge = Primitives.NewLabel("Number", card)
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = icon.Position
		badge.Size = UDim2.fromScale(0.23, 0.62)
		badge.Text = tostring(id)
		badge.TextScaled = true
		badge.TextXAlignment = Enum.TextXAlignment.Center
		badge.FontFace = Theme.font.heavy
		Theme.Paint(badge, Theme.surface.chip)
		Theme.Corner(badge, Theme.radius.badge)
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 24
		limit.Parent = badge
		local built = occupied[id]
		if built then
			local definition = Shrines[built.shrineId]
			title.Text = `{id} · {location}`
			state.Text = if definition
				then `{definition.displayName} · Lv. {built.level}`
				else "Occupied"
			if definition then
				badge.Visible = false
				ElementIcon.Set(icon, definition.element)
			end
		elseif id > status.unlockedShrineSlots then
			Theme.Paint(card, Theme.surface.cellLocked)
			state.Text = "Locked"
			state.TextTransparency = 0.32
			title.TextTransparency = 0.38
			badge.TextTransparency = 0.38
		else
			card.Active = true
			card.Selectable = true
			if not selectedButton or id == preferred then
				selectedId = id
				selectedButton = card
			end
			table.insert(choices, card)
			local ring = Theme.Ring(card, Theme.accent.gold, 2)
			table.insert(highlights, function(selected)
				local active = selected == id
				ring.Enabled = active
				Theme.Paint(card, if active then Theme.surface.cellSelected else Theme.surface.cell)
				badge.BackgroundColor3 = if active
					then Theme.accent.gold
					else Theme.surface.chipStrong.color
				badge.BackgroundTransparency = if active
					then 0
					else Theme.surface.chipStrong.transparency
				badge.TextColor3 = if active then Theme.ink.onGold else Theme.textColors.strong
				state.Text = if active then "Selected" else "Available"
				state.TextColor3 = if active then Theme.accent.gold else Theme.textColors.body
			end)
			card.SelectionGained:Connect(function()
				if card:IsDescendantOf(parent) then
					choose(id, card)
				end
			end)
			ButtonUtil.HookClick(card, function()
				choose(id, card)
				if GuiService.SelectedObject == card and Gallery.Gamepad() then
					GuiService.SelectedObject = if action.Selectable then action else info
				end
			end)
		end
	end
	if not selectedButton then
		tab.NextSelectionDown = info
		info.NextSelectionLeft = tab
		return
	end
	choose(selectedId, selectedButton)
	for _, button in choices do
		local order = button.LayoutOrder
		local row = math.floor(order / 2)
		local above, below = math.huge, math.huge
		button.NextSelectionUp = tab
		button.NextSelectionDown = button
		button.NextSelectionLeft = button
		button.NextSelectionRight = info
		for _, other in choices do
			local delta = other.LayoutOrder - order
			if delta == -1 and order % 2 == 1 then
				button.NextSelectionLeft = other
			elseif delta == 1 and order % 2 == 0 then
				button.NextSelectionRight = other
			else
				-- Empty slots may be diagonal after building or dismantling.
				local rows = math.floor(other.LayoutOrder / 2) - row
				local distance = math.abs(rows) * 2 + delta % 2
				if rows < 0 and distance < above then
					above = distance
					button.NextSelectionUp = other
				elseif rows > 0 and distance < below then
					below = distance
					button.NextSelectionDown = other
				end
			end
		end
	end
end

return table.freeze(Locations)
