--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/Equipment

local GuiService = game:GetService("GuiService")
local Gallery = require(script.Parent.Gallery)
local OverflowMenu = require(script.Parent.OverflowMenu)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Catalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local EquipmentReadiness = require(ReplicatedStorage.Shared.EquipmentReadiness)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Theme = require(Ui.Theme)
local ElementIcon = require(Ui.Components.ElementIcon)
local Panel = require(Ui.Components.Panel)
local hookClick = require(Ui.ButtonUtil).HookClick
local Details = require(script.Parent.EquipmentDetails)
local Actions = require(script.Parent.EquipmentActions)
local label = Details.Label
local blue = Theme.tabIcon.equipment
local Equipment = {}
type Item = Shared.ResolvedEquipment
local gamepad = Gallery.Gamepad

local function cardView(template: ImageButton, id: string, item: Item, equipped: boolean)
	local card = template:Clone()
	card.Name = id
	card.Visible = true
	card:SetAttribute("Rarity", item.rarity)
	Gallery.Highlight(card, false)
	local preview = card:FindFirstChild("2dPreview") :: ImageLabel
	Details.Art(preview, item)
	local badge = card:FindFirstChild("Badge") :: TextLabel
	if item.element then
		badge.BackgroundColor3 = Theme.surface.scrim.color
		badge.BackgroundTransparency = 0
		local setElement = ElementIcon.Bind(badge)
		setElement(item.element, item.element)
	else
		badge.Text = if Details.IsStarter(item) then "Starter" else ""
	end
	badge.Visible = badge.Text ~= ""
	if equipped then
		local check = label(card, "Equipped", "✓", 16, Theme.ink.onGreen)
		check.FontFace = Theme.font.heavy
		check.TextXAlignment = Enum.TextXAlignment.Center
		check.BackgroundTransparency = 0
		check.BackgroundColor3 = Theme.accent.green
		check.Size = UDim2.fromOffset(22, 22)
		check.AnchorPoint = Vector2.new(1, 0)
		check.Position = UDim2.new(1, -5, 0, 5)
		Theme.Pill(check)
	end
	card.Parent = template.Parent
	return card
end

function Equipment.Create(
	panel: Panel.Panel,
	gui: ScreenGui,
	scale: UIScale,
	data: Types.LocalDataApi,
	controller: Types.InventoryControllerApi,
	availability: ((string, string?) -> boolean)?
)
	local isAvailable = availability or EquipmentReadiness.IsAvailable
	local tab = panel.Tabs.Equipment
	local defaultDown = tab.NextSelectionDown
	local gallery = Gallery.Create(panel, scale, "Equipment", blue)
	local page, scroll = gallery.Root, gallery.Scroll
	local details = Details.Create(page)
	-- Keyboard navigation shares the same focus links and activation handlers as gamepads.
	local handlers: { [GuiButton]: () -> () } = {}
	local function click(control: GuiButton, callback: () -> ())
		handlers[control] = callback
		hookClick(control, callback)
	end
	click(details.Info, details.Information.Toggle)
	local actions = Actions.Create(gui, data, controller, details, click, isAvailable)
	local overflow = OverflowMenu.Bind(gui, details.Root, details.More, click, {
		{ id = "Sell", label = "Sell", serverAction = "SellEquipment", run = actions.Sell },
	})
	local loadout: Shared.CombatLoadout = {}
	local message = label(page, "Status", "Loading equipment…", 17, nil)
	message.Position = scroll.Position
	message.Size = scroll.Size
	message.TextXAlignment = Enum.TextXAlignment.Center
	message.TextWrapped = true
	local items: { [string]: Item } = {}
	local cards: { GuiButton } = {}
	local selected: string? = nil
	local selectedCard: GuiButton? = nil
	local active = false
	local function focus(target: GuiObject?)
		if
			active
			and gui.Enabled
			and gamepad()
			and target
			and target.Parent
			and target.Visible
			and not actions.IsOpen()
			and not overflow.Root.Visible
		then
			GuiService.SelectedObject = target
		end
	end
	local function arrange()
		local size = page.AbsoluteSize / scale.Scale
		local phone = Gallery.Phone(size)
		local split = selected ~= nil
		details.Root.Visible = split
		details.Layout(phone, size)
		local columns = gallery.Arrange(size, phone)
		if active then
			tab.NextSelectionDown = selectedCard or tab
		end
		local action = if details.Primary.Selectable then details.Primary else details.Info
		Gallery.Link(cards, columns, tab, if split then action else nil)
		details.Primary.NextSelectionLeft = selectedCard or tab
		details.Primary.NextSelectionUp = details.Info
		details.More.NextSelectionUp = details.Info
		details.Info.NextSelectionDown = details.Primary
		details.Info.NextSelectionLeft = details.Primary.NextSelectionLeft
	end

	local function choose(card: GuiButton)
		if selectedCard then
			Gallery.Highlight(selectedCard, false)
		end
		local id = card.Name
		local item = items[id]
		selected = id
		selectedCard = card
		Gallery.Highlight(card, true)
		local equipped = loadout.primaryWeaponInstanceId == id
		details.Show(id, item, equipped)
		if active then
			actions.Select(id, item, equipped)
		end
		arrange()
	end
	local function refresh(reset: boolean)
		local owned = data.Peek("equipment")
		loadout = data.Peek("combatLoadout") or {}
		if reset then
			selected = nil
		end
		local previous = selected
		local focused = GuiService.SelectedObject
		local focusId = if focused and focused.Parent == scroll then focused.Name else nil
		local pos = if reset then Vector2.zero else scroll.CanvasPosition
		selected = nil
		selectedCard = nil
		for _, card in cards do
			handlers[card] = nil
			card:Destroy()
		end
		table.clear(cards)
		table.clear(items)
		local ids: { string } = {}
		for id, entry in owned or {} do
			if not isAvailable(entry.definitionId, entry.finishId) then
				continue
			end
			local item = Catalog.Resolve(entry.definitionId, entry.finishId)
			if item and item.profile.components then
				items[id] = item
				table.insert(ids, id)
			end
		end
		table.sort(ids, function(a, b)
			local left, right = items[a], items[b]
			if Details.IsStarter(left) ~= Details.IsStarter(right) then
				return Details.IsStarter(left)
			end
			if left.displayName ~= right.displayName then
				return left.displayName < right.displayName
			end
			return a < b
		end)
		message.Visible = not owned
		local target: GuiButton? = nil
		local refocus: GuiButton? = nil
		for index, id in ids do
			local card =
				cardView(gallery.Template, id, items[id], loadout.primaryWeaponInstanceId == id)
			cards[index] = card
			card.LayoutOrder = index
			if id == previous then
				target = card
			end
			if id == focusId then
				refocus = card
			end
			Gallery.BindFocus(gallery, card, details.Primary, details.Info, function()
				if
					active
					and selectedCard ~= card
					and not actions.IsOpen()
					and not overflow.Root.Visible
				then
					choose(card)
				end
			end)
			click(card, function()
				choose(card)
			end)
		end
		local first = target or cards[1]
		if first then
			choose(first)
		else
			actions.Select(nil, nil, false)
			arrange()
		end
		scroll.CanvasPosition = pos
		if not details.Root.Visible and focused and focused:IsDescendantOf(details.Root) then
			focus(tab)
		elseif focusId then
			focus(refocus or first or tab)
		end
	end
	page:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrange)
	local function handleKey(key: Enum.KeyCode): boolean
		local current = GuiService.SelectedObject
		if
			not actions.IsOpen()
			and current == tab
			and (key == Enum.KeyCode.Down or key == Enum.KeyCode.DPadDown)
			and selectedCard
		then
			GuiService.SelectedObject = selectedCard
			return true
		end
		if
			not current
			or not current:IsA("GuiButton")
			or not handlers[current]
			or (actions.IsOpen() and current:IsDescendantOf(page))
		then
			return false
		end
		local nextControl: GuiObject? = nil
		if key == Enum.KeyCode.Right or key == Enum.KeyCode.DPadRight then
			nextControl = current.NextSelectionRight
		elseif key == Enum.KeyCode.Left or key == Enum.KeyCode.DPadLeft then
			nextControl = current.NextSelectionLeft
		elseif key == Enum.KeyCode.Down or key == Enum.KeyCode.DPadDown then
			nextControl = current.NextSelectionDown
		elseif key == Enum.KeyCode.Up or key == Enum.KeyCode.DPadUp then
			nextControl = current.NextSelectionUp
		elseif key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.Return then
			if current.Active and current.Visible then
				handlers[current]()
			end
			return true
		else
			return false
		end
		if nextControl and nextControl.Selectable and nextControl.Visible then
			GuiService.SelectedObject = nextControl
		end
		return true
	end
	local function activate(enabled: boolean, transitioning: boolean?)
		active = enabled
		if not enabled then
			tab.NextSelectionDown = defaultDown
			details.Information.Reset()
			actions.Select(nil, nil, false)
			actions.Close()
		else
			if selected then
				actions.Select(
					selected,
					items[selected],
					loadout.primaryWeaponInstanceId == selected
				)
			end
			arrange()
			if not transitioning and gamepad() then
				task.defer(function()
					if page.Parent and page.Visible then
						focus(selectedCard or tab)
					end
				end)
			end
		end
	end
	return {
		Overflow = overflow,
		Root = page,
		UpdateSlots = gallery.UpdateSlots,
		HandleKey = handleKey,
		Refresh = refresh,
		Layout = arrange,
		SetActive = activate,
		Destroy = actions.Destroy,
		HasPopup = function()
			return actions.IsOpen()
		end,
		FocusPopup = actions.Focus,
		Dismiss = function()
			if actions.IsOpen() then
				actions.Close()
				return true
			end
			return details.Information.Dismiss() or Gallery.ReturnToCard(details.Root, tab)
		end,
	}
end
return Equipment
