--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/Equipment

local GuiService = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Catalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local Hands = require(ReplicatedStorage.Shared.EquipmentHands)
local Replacement = require(script.Parent.EquipmentReplacement)
local Inventory = require(ReplicatedStorage.Shared.Configurations.Inventory)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local hookClick = require(Ui.ButtonUtil).HookClick
local Details = require(script.Parent.EquipmentDetails)
local Actions = require(script.Parent.EquipmentActions)
local button = Details.Button
local label = Details.Label
local blue = Theme.tabIcon.equipment
local Equipment = {}
type Item = Shared.ResolvedEquipment
local function gamepad()
	return GuiService:IsTenFootInterface() or Input.PreferredInput == Enum.PreferredInput.Gamepad
end

local function cardView(parent: ScrollingFrame, id: string, item: Item, slot: Shared.EquipmentSlot?)
	local card = button(parent, id, "")
	Details.Background(card, item)
	local accent = if item.element
		then Theme.ElementColor(item.element)
		else Theme.RarityColor(item.rarity)
	Theme.Ring(card, accent, 1).Transparency = 0.66
	local badge = label(
		card,
		"Badge",
		if Details.IsStarter(item) then "Starter" else item.element or "",
		14,
		if Details.IsStarter(item) then Theme.accent.gold else accent
	)
	badge.Position = UDim2.fromOffset(10, 4)
	badge.Size = UDim2.new(1, if slot then -62 else -16, 0, 21)
	if slot then
		Replacement.Badge(
			card,
			if item.profile.handsRequired == 2
				then "Both"
				elseif slot == "PrimaryWeapon" then "Right"
				else "Left"
		)
	end
	local art = Details.Art(card, item)
	art.Position = UDim2.fromOffset(0, 17)
	art.Size = UDim2.new(1, 0, 1, -59)
	local name = label(card, "ItemName", item.displayName, 16, nil)
	name.FontFace = Theme.font.heavy
	name.Size = UDim2.new(1, -6, 0, 22)
	name.Position = UDim2.new(0, 3, 1, -44)
	name.TextXAlignment = Enum.TextXAlignment.Center
	local rarity = label(card, "Rarity", item.rarity, 14, Theme.RarityColor(item.rarity))
	rarity.Position = UDim2.new(0, 0, 1, -24)
	rarity.Size = UDim2.new(1, 0, 0, 19)
	rarity.TextXAlignment = Enum.TextXAlignment.Center
	return card
end

function Equipment.Create(
	panel: Panel.Panel,
	gui: ScreenGui,
	scale: UIScale,
	data: Types.LocalDataApi,
	controller: Types.InventoryControllerApi
)
	local tab = panel.Tabs.Equipment
	local defaultDown = tab.NextSelectionDown
	local page = Instance.new("CanvasGroup")
	page.Name = "EquipmentFrame"
	page.Size = UDim2.fromScale(1, 1)
	page.BackgroundTransparency = 1
	page.Visible = false
	page.Parent = panel.Content
	local gallery = frame("Gallery", page)
	local details = Details.Create(page)
	-- Keyboard navigation shares the same focus links and activation handlers as gamepads.
	local handlers: { [GuiButton]: () -> () } = {}
	local function click(control: GuiButton, callback: () -> ())
		handlers[control] = callback
		hookClick(control, callback)
	end
	local actions = Actions.Create(gui, data, controller, details, click)
	local capacity = label(gallery, "Capacity", "", 16, blue)
	local hints = label(gallery, "Controls", "A  Select    B  Close    LB / RB  Tabs", 14, nil)
	local loadout: Shared.CombatLoadout = {}
	capacity.Position = UDim2.fromOffset(4, 0)
	capacity.Size = UDim2.fromOffset(105, 32)
	hints.Position = UDim2.fromOffset(112, 0)
	hints.Size = UDim2.new(1, -116, 0, 32)
	hints.TextXAlignment = Enum.TextXAlignment.Right
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Cells"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageTransparency = 0.35
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = gallery
	Theme.Padding(scroll, 4, 10, 4, 4)
	local layout = Instance.new("UIGridLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.Parent = scroll
	local message = label(gallery, "Status", "", 17, nil)
	message.TextXAlignment = Enum.TextXAlignment.Center
	message.TextWrapped = true
	local items: { [string]: Item } = {}
	local cards: { TextButton } = {}
	local selected: string? = nil
	local selectedCard: TextButton? = nil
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
		phone = size.Y < 310
			or size.X < 730
			or (
				workspace.CurrentCamera ~= nil
				and Theme.IsPhone(workspace.CurrentCamera.ViewportSize)
			)
		if not phone or not selected then
			inspecting = false
		end
		local split = not phone and selected ~= nil
		gallery.Visible = not inspecting
		gallery.Size = if split then UDim2.new(0.61, -8, 1, 0) else UDim2.fromScale(1, 1)
		details.Root.Visible = split or inspecting
		details.Layout(phone, size)
		local width = if split then size.X * 0.61 - 8 else size.X
		local offset = 36
		hints.Visible = gamepad() and width > 380
		scroll.Position = UDim2.fromOffset(0, offset)
		scroll.Size = UDim2.new(1, 0, 1, -offset)
		message.Position = scroll.Position
		message.Size = scroll.Size
		local columns = math.clamp(math.floor(width / 150), 2, if phone then 5 else 4)
		if #cards <= 2 then
			columns = 2
		end
		local cellWidth = math.max(100, math.floor((width - 18 - (columns - 1) * 10) / columns))
		local height = if #cards <= 2
			then math.clamp(size.Y - offset - 10, 110, math.max(160, cellWidth * 1.18))
			else math.clamp(math.floor(cellWidth * 1.08), 132, 188)
		layout.FillDirectionMaxCells = columns
		layout.CellSize = UDim2.fromOffset(cellWidth, height)
		scroll.CanvasSize = UDim2.fromOffset(0, math.ceil(#cards / columns) * (height + 10))
		if active then
			tab.NextSelectionDown = if inspecting then details.Back else cards[1] or defaultDown
		end
		for i, card in cards do
			card.NextSelectionLeft = if (i - 1) % columns == 0 then card else cards[i - 1]
			card.NextSelectionRight = if i % columns == 0 or i == #cards
				then (if split
					then (if details.Primary.Selectable then details.Primary else details.Info)
					else card)
				else cards[i + 1]
			card.NextSelectionUp = cards[i - columns] or tab
			card.NextSelectionDown = cards[i + columns] or card
		end
		details.Primary.NextSelectionLeft = if inspecting then details.Back else selectedCard or tab
		details.Primary.NextSelectionUp = details.Info
		details.Sell.NextSelectionUp = details.Info
		details.Info.NextSelectionDown = details.Primary
		details.Info.NextSelectionLeft = details.Primary.NextSelectionLeft
		details.Back.NextSelectionRight = details.Info
		details.Back.NextSelectionDown = details.Primary
	end

	local function choose(card: TextButton, inspect: boolean)
		if selectedCard then
			local stroke = selectedCard:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Thickness = 1
				stroke.Transparency = 0.66
				local previous = items[selectedCard.Name]
				stroke.Color = if previous.element
					then Theme.ElementColor(previous.element)
					else Theme.RarityColor(previous.rarity)
			end
		end
		local id = card.Name
		local item = items[id]
		selected = id
		selectedCard = card
		Theme.Ring(card, blue, 3).Transparency = 0
		details.Show(item, Hands.Slot(loadout, id) ~= nil, blocked(item))
		if active then
			actions.Select(id, item, Hands.Slot(loadout, id))
		end
		if inspect and phone then
			inspecting = true
		end
		arrange()
		if inspecting and inspect then
			focus(details.Back)
		end
	end
	local function refresh(reset: boolean)
		local owned = data.Peek("equipment")
		loadout = data.Peek("combatLoadout") or {}
		local upgrades = data.Peek("inventoryUpgrades")
		local limits = Inventory.capacityByCategory.equipment
		local limit = limits[math.clamp((upgrades and upgrades.equipment or 0) + 1, 1, #limits)]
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
		capacity.Text = if owned then `{count} / {limit} slots` else "Syncing…"
		message.Visible = #ids == 0
		message.Text = if not owned then "Loading equipment…" else "Equipment unavailable."
		local target: TextButton? = nil
		local refocus: TextButton? = nil
		for index, id in ids do
			local card = cardView(scroll, id, items[id], Hands.Slot(loadout, id))
			cards[index] = card
			card.LayoutOrder = index
			if id == previous then
				target = card
			end
			if id == focusId then
				refocus = card
			end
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
		inspecting = false
		arrange()
		focus(selectedCard)
	end
	click(details.Back, back)
	page:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrange)
	local function handleKey(key: Enum.KeyCode): boolean
		local current = GuiService.SelectedObject
		if not actions.IsOpen() and current == tab and key == Enum.KeyCode.Down and cards[1] then
			GuiService.SelectedObject = cards[1]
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
						focus(if inspecting then details.Back else selectedCard or tab)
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
