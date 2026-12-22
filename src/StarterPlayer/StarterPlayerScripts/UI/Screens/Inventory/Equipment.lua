--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/Equipment

local GuiService = game:GetService("GuiService")
local Gallery = require(script.Parent.Gallery)
local DetailsModal = require(script.Parent.DetailsModal)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Catalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local Hands = require(ReplicatedStorage.Shared.EquipmentHands)
local Replacement = require(script.Parent.EquipmentReplacement)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local hookClick = require(Ui.ButtonUtil).HookClick
local Details = require(script.Parent.EquipmentDetails)
local Actions = require(script.Parent.EquipmentActions)
local label = Details.Label
local blue = Theme.tabIcon.equipment
local Equipment = {}
type Item = Shared.ResolvedEquipment
local gamepad = Gallery.Gamepad

local function cardView(template: ImageButton, id: string, item: Item, slot: Shared.EquipmentSlot?)
	local card = template:Clone()
	card.Name = id
	card.Visible = true
	card:SetAttribute("Rarity", item.rarity)
	Gallery.Highlight(card, false)
	local preview = card:FindFirstChild("2dPreview") :: ImageLabel
	local art = Details.Art(preview, item)
	-- Angle blades away from both corner badges. Leave room for the shield label.
	if item.profile.kind == "Shield" then
		art.Position = UDim2.fromScale(0.07, 0.025)
		art.Size = UDim2.fromScale(0.86, 0.86)
	else
		art.Size = UDim2.fromScale(1, 1)
		art.Rotation = -80
	end
	local badge = card:FindFirstChild("Badge") :: TextLabel
	badge.Text = if Details.IsStarter(item) then "Starter" else item.element or ""
	badge.Visible = badge.Text ~= ""
	if slot then
		Replacement.Badge(
			card,
			if item.profile.handsRequired == 2
				then "Both"
				elseif slot == "PrimaryWeapon" then "Right"
				else "Left"
		)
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
	modal: DetailsModal.View
)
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
	local actions = Actions.Create(gui, data, controller, details, click)
	local loadout: Shared.CombatLoadout = {}
	local message = label(page, "Status", "", 17, nil)
	message.Position = scroll.Position
	message.Size = scroll.Size
	message.TextXAlignment = Enum.TextXAlignment.Center
	message.TextWrapped = true
	local items: { [string]: Item } = {}
	local cards: { GuiButton } = {}
	local selected: string? = nil
	local selectedCard: GuiButton? = nil
	local active, phone, inspecting = false, false, false
	local empty = false
	local function blocked(item: Item): boolean
		local primary = loadout.primaryWeaponInstanceId and items[loadout.primaryWeaponInstanceId]
		return Hands.Replacement(loadout, item.profile, if primary then primary.profile else nil)
			== "Blocked"
	end
	local function focus(target: GuiObject?)
		if
			active
			and gui.Enabled
			and gamepad()
			and target
			and target.Parent
			and target.Visible
			and not actions.IsOpen()
		then
			GuiService.SelectedObject = target
		end
	end
	local function arrange()
		local size = page.AbsoluteSize / scale.Scale
		phone = Gallery.Phone(size)
		if not phone or not selected then
			inspecting = false
		end
		local split = not phone and selected ~= nil
		modal.Present(details.Root, page, inspecting, details.Info, details.Primary)
		details.Root.Visible = split or inspecting
		details.Layout(phone, size)
		local columns = gallery.Arrange(size, phone)
		if active then
			tab.NextSelectionDown = if inspecting then modal.Close else selectedCard or defaultDown
		end
		local action = if details.Primary.Selectable then details.Primary else details.Info
		Gallery.Link(cards, columns, tab, if split then action else nil)
		details.Primary.NextSelectionLeft = if inspecting then modal.Close else selectedCard or tab
		details.Primary.NextSelectionUp = details.Info
		details.Sell.NextSelectionUp = details.Info
		details.Info.NextSelectionDown = details.Primary
		details.Info.NextSelectionLeft = if inspecting
			then details.Info
			else details.Primary.NextSelectionLeft
	end

	local function choose(card: GuiButton, inspect: boolean)
		if selectedCard then
			Gallery.Highlight(selectedCard, false)
		end
		local id = card.Name
		local item = items[id]
		selected = id
		selectedCard = card
		Gallery.Highlight(card, true)
		details.Show(id, item, Hands.Slot(loadout, id) ~= nil, blocked(item))
		if active then
			actions.Select(id, item, Hands.Slot(loadout, id))
		end
		if inspect and phone then
			inspecting = true
		end
		arrange()
		if inspecting and inspect then
			focus(modal.Close)
		end
	end
	local function refresh(reset: boolean)
		local owned = data.Peek("equipment")
		loadout = data.Peek("combatLoadout") or {}
		if reset then
			inspecting = false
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
		local count = 0
		local ids: { string } = {}
		for id, entry in owned or {} do
			count += 1
			local item = Catalog.Resolve(entry.definitionId, entry.finishId)
			if item then
				items[id] = item
				table.insert(ids, id)
			end
		end
		empty = owned ~= nil and count == 0
		table.sort(ids, function(a, b)
			local left, right = items[a], items[b]
			if Details.IsStarter(left) ~= Details.IsStarter(right) then
				return Details.IsStarter(left)
			end
			if left.profile.kind ~= right.profile.kind then
				return left.profile.kind == "PrimaryWeapon"
			end
			if left.displayName ~= right.displayName then
				return left.displayName < right.displayName
			end
			return a < b
		end)
		message.Visible = #ids == 0
		message.Text = if not owned then "Loading equipment…" else "Equipment unavailable."
		local target: GuiButton? = nil
		local refocus: GuiButton? = nil
		for index, id in ids do
			local card = cardView(gallery.Template, id, items[id], Hands.Slot(loadout, id))
			cards[index] = card
			card.LayoutOrder = index
			if id == previous then
				target = card
			end
			if id == focusId then
				refocus = card
			end
			Gallery.BindFocus(gallery, card, function()
				if active and selectedCard ~= card and not inspecting and not actions.IsOpen() then
					choose(card, false)
				end
			end)
			click(card, function()
				choose(card, true)
			end)
		end
		if not target then
			inspecting = false
		end
		local first = target or cards[1]
		if first then
			choose(first, false)
		else
			actions.Select(nil, nil, nil)
			arrange()
		end
		scroll.CanvasPosition = pos
		if focusId and not inspecting then
			focus(refocus or first or tab)
		end
	end
	local function back()
		details.Information.Reset()
		inspecting = false
		arrange()
		focus(selectedCard)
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
			modal.Present(details.Root, page, false)
			inspecting = false
			actions.Select(nil, nil, nil)
			actions.Close()
		else
			if selected then
				actions.Select(selected, items[selected], Hands.Slot(loadout, selected))
			end
			arrange()
			if not transitioning and gamepad() then
				task.defer(function()
					if page.Parent and page.Visible then
						focus(if inspecting then modal.Close else selectedCard or tab)
					elseif empty then
						focus(tab)
					end
				end)
			end
		end
	end
	return {
		Root = page,
		HandleKey = handleKey,
		Refresh = refresh,
		SetActive = activate,
		Destroy = actions.Destroy,
		HasPopup = function()
			return actions.IsOpen()
		end,
		IsEmpty = function()
			return empty
		end,
		Dismiss = function()
			if actions.IsOpen() then
				actions.Close()
			elseif inspecting then
				back()
			else
				return false
			end
			return true
		end,
	}
end
return Equipment
