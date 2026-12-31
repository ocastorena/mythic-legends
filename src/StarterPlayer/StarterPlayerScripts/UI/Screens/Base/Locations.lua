--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base/Locations
-- Number pairs from the temple out along the Shrine Bridge, left to right.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local ButtonUtil = require(Ui.ButtonUtil)
local ElementIcon = require(Ui.Components.ElementIcon)
local Primitives = require(Ui.Components.Panel.Primitives)
local Gallery = require(script.Parent.Parent.Inventory.Gallery)
local ShrinePreview = require(script.Parent.Parent.ShrinePreview)
local IslandMap = require(script.Parent.IslandMap)

local Locations = {}
local NAMES = { "Near left", "Near right", "Middle left", "Middle right", "Far left", "Far right" }

function Locations.Name(id: number): string
	return NAMES[id] or `Slot {id}`
end

local function lockIcon(card: ImageButton, color: Color3)
	local lock = Primitives.NewFrame("Lock", card)
	lock.AnchorPoint = Vector2.new(0.5, 0.5)
	lock.Position = UDim2.fromScale(0.5, 0.34)
	lock.Size = UDim2.fromScale(0.42, 0.41)
	Instance.new("UIAspectRatioConstraint").Parent = lock
	local arch = Primitives.NewFrame("Shackle", lock)
	arch.Position = UDim2.fromScale(0.25, 0.1)
	arch.Size = UDim2.fromScale(0.5, 0.72)
	Theme.Pill(arch)
	Theme.Ring(arch, color, 3)
	local body = Primitives.NewFrame("Body", lock)
	body.Position = UDim2.fromScale(0.08, 0.4)
	body.Size = UDim2.fromScale(0.84, 0.6)
	body.BackgroundColor3 = color
	body.BackgroundTransparency = 0
	Theme.Corner(body, 3)
	local key = Primitives.NewFrame("Keyhole", body)
	key.Position = UDim2.fromScale(0.4, 0.22)
	key.Size = UDim2.fromScale(0.2, 0.56)
	key.BackgroundColor3 = card.BackgroundColor3
	key.BackgroundTransparency = 0
	Theme.Pill(key)
end

local function makeCard(
	parent: Frame,
	id: number,
	built: Shared.BaseShrineView?,
	locked: boolean,
	nextSlot: boolean
)
	local card = Instance.new("ImageButton")
	card.Name = `Slot{id}`
	card.AutoButtonColor = false
	card.BorderSizePixel = 0
	card.Image = ""
	card.Selectable = not locked or nextSlot
	card.Active = card.Selectable
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = Color3.fromHex("102337")
	card.Parent = parent
	local bounds = Instance.new("UISizeConstraint")
	bounds.MinSize = Vector2.new(44, 44)
	bounds.MaxSize = Vector2.new(120, 100)
	bounds.Parent = card
	Theme.Corner(card, Theme.radius.cell)

	local label = Primitives.NewLabel("Title", card)
	label.Text = `Slot {id}`
	label.FontFace = Theme.font.heavy
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextScaled = true
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	local empty = not locked and not built
	label.Size = UDim2.fromScale(0.93, if empty then 0.48 else 0.32)
	label.Position = UDim2.fromScale(0.5, if empty then 0.5 else 0.79)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = if empty then 17 else 15
	limit.Parent = label
	if locked then
		if nextSlot then
			card.BackgroundColor3 = Color3.fromHex("272340")
		end
		label.TextColor3 = if nextSlot
			then Theme.tabIcon.upgrades:Lerp(Theme.textColors.strong, 0.36)
			else Color3.fromHex("A0AFC3")
		lockIcon(card, label.TextColor3)
	elseif built then
		local definition = Shrines[built.shrineId]
		local art = ElementIcon.Create(card)
		art.Visible = true
		art.AnchorPoint = Vector2.new(0.5, 0.5)
		art.Position = UDim2.fromScale(0.5, 0.33)
		art.Size = UDim2.fromScale(0.78, 0.58)
		if definition then
			card.BackgroundColor3 =
				card.BackgroundColor3:Lerp(Theme.ElementColor(definition.element), 0.21)
			ShrinePreview(art, built.shrineId)
		end
	else
		label.TextColor3 = Theme.accent.gold
	end
	return card
end

function Locations.Bind(
	parent: Frame,
	view: Shared.BaseView,
	tab: TextButton,
	info: TextButton,
	action: TextButton,
	preferred: number?,
	selectSlot: (number) -> ()
): ((number?) -> (), ImageButton?)
	local positions, cardSize = IslandMap(parent, view.status.maxShrineSlots)
	local occupied: { [number]: Shared.BaseShrineView } = {}
	for _, shrine in view.shrines do
		occupied[shrine.buildSlotId] = shrine
	end
	local cards: { ImageButton } = {}
	local rings: { [number]: UIStroke } = {}
	local firstOpen: number? = nil
	local unlock = if view.expansion then view.expansion.nextUnlockedSlots else nil
	local function choose(preference: number?)
		local id = if preference and rings[preference] then preference else firstOpen or 1
		local target = cards[id]
		tab.NextSelectionDown = target
		info.NextSelectionLeft = target
		action.NextSelectionLeft = target
		for slot, ring in rings do
			ring.Enabled = slot == id
		end
		selectSlot(id)
		-- Right moves into the current details only from the edge of a row.
		target.NextSelectionRight = if id % 2 == 1 and rings[id + 1]
			then cards[id + 1]
			elseif info.Visible and info.Selectable then info
			elseif action.Selectable then action
			else target
	end

	for id = 1, view.status.maxShrineSlots do
		local locked = id > view.status.unlockedShrineSlots
		local card = makeCard(parent, id, occupied[id], locked, id == unlock)
		card.Position = positions[id]
		card.Size = cardSize
		cards[id] = card
		if not card.Selectable then
			continue
		end
		if not occupied[id] and not locked then
			firstOpen = firstOpen or id
		end
		rings[id] = Theme.Ring(card, Theme.accent.gold, 2.5)
		card.SelectionGained:Connect(function()
			if GuiService.SelectedObject == card and card.Parent == parent then
				choose(id)
			end
		end)
		ButtonUtil.HookClick(card, function()
			choose(id)
			if GuiService.SelectedObject == card and Gallery.Gamepad() then
				if action.Active and action.Selectable then
					GuiService.SelectedObject = action
				elseif occupied[id] and info.Visible and info.Selectable then
					GuiService.SelectedObject = info
				end
			end
		end)
	end
	for id, card in cards do
		if card.Selectable then
			card.NextSelectionLeft = if id % 2 == 0 then cards[id - 1] else card
			card.NextSelectionDown = cards[id - 2] or card
			-- A partially unlocked row contains only its leftmost slot.
			card.NextSelectionUp = if rings[id + 2]
				then cards[id + 2]
				elseif id % 2 == 0 and rings[id + 1] then cards[id + 1]
				else tab
		end
	end
	choose(preferred)
	return choose, if firstOpen then cards[firstOpen] else nil
end

return table.freeze(Locations)
