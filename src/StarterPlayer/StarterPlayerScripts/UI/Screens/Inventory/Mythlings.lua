--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/Mythlings

local GuiService = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Config = ReplicatedStorage.Shared.Configurations
local Forms = require(Config.MythlingForms)
local Art = require(Config.Mythlings)
local Inventory = require(Config.Inventory)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local Primitives = require(Ui.Components.Panel.Primitives)
local ButtonUtil = require(Ui.ButtonUtil)
local CardList = require(Ui.Components.CardList)
local Thumbnail = require(Ui.MythlingThumbnailUtil)
local Details = require(script.Parent.MythlingDetails)
local Actions = require(script.Parent.MythlingActions)

local Mythlings = {}
local frame = Primitives.NewFrame
local gold = Theme.accent.gold
local function gamepad(): boolean
	return Input.PreferredInput == Enum.PreferredInput.Gamepad or GuiService:IsTenFootInterface()
end

function Mythlings.Create(
	panel: Panel.Panel,
	gui: ScreenGui,
	scale: UIScale,
	data: Types.LocalDataApi,
	controller: Types.InventoryControllerApi
)
	local tab = panel.Tabs.Mythlings
	local defaultDown = tab.NextSelectionDown
	local page = Instance.new("CanvasGroup")
	page.Name = "MythlingsFrame"
	page.Size = UDim2.fromScale(1, 1)
	page.BackgroundTransparency = 1
	page.Visible = false
	page.Parent = panel.Content
	local grid = frame("Gallery", page)
	local capacity = Details.Label(grid, "Capacity", 17, gold)
	capacity.Size = UDim2.fromOffset(105, 32)
	capacity.Position = UDim2.fromOffset(5, 0)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Cells"
	scroll.Position = UDim2.fromOffset(0, 36)
	scroll.Size = UDim2.new(1, 0, 1, -36)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageTransparency = 0.45
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = grid
	Theme.Padding(scroll, 5, 11, 5, 5)
	local layout = Instance.new("UIGridLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.Parent = scroll
	local template = Panel.CreateCellTemplate({
		parent = scroll,
		root = panel.rootScale,
		level = true,
		check = true,
	})
	local badge = template:FindFirstChild("LevelBadge") :: TextLabel
	badge:SetAttribute("Em", nil)
	badge.TextSize = 14
	badge.Size = UDim2.fromOffset(0, 21)
	local check = template:FindFirstChild("EquippedCheck") :: TextLabel
	check:SetAttribute("Em", nil)
	check.TextSize = 15
	check.Size = UDim2.fromOffset(21, 21)
	local details = Details.Create(page)
	local actions = Actions.Create(gui, data, controller)
	local hints = Details.Label(grid, "Controls", 14, Theme.textColors.strong)
	hints.Size = UDim2.new(1, -116, 0, 32)
	hints.TextXAlignment = Enum.TextXAlignment.Right
	hints.Position = UDim2.fromOffset(112, 0)
	hints.Text = "A  Select     B  Close     LB / RB  Tabs"
	local phone, inspecting, active = false, false, false
	local count = 0
	local slots: { [string]: number } = {}
	local list: CardList.List<Shared.MythlingEntry>
	local ordered: { GuiButton } = {}
	local function arrange()
		local size = page.AbsoluteSize / scale.Scale
		phone = size.Y < 300
			or size.X < 700
			or (
				workspace.CurrentCamera ~= nil
				and Theme.IsPhone(workspace.CurrentCamera.ViewportSize)
			)
		if not phone then
			inspecting = false
		end
		local split = not phone and list:GetSelectedId() ~= nil
		grid.Size = UDim2.fromScale(if split then 0.61 else 1, 1)
			- UDim2.fromOffset(if split then 8 else 0, 0)
		grid.Visible = not inspecting
		details.Root.Visible = split or inspecting
		details.Layout(phone)
		local width = if split then size.X * 0.61 - 8 else size.X
		local columns = if phone
			then 5
			elseif gamepad() then 4
			else math.clamp(math.floor(width / 114), 4, 6)
		local side = math.max(46, math.floor((width - 18 - 10 * (columns - 1)) / columns))
		layout.FillDirectionMaxCells = columns
		layout.CellSize = UDim2.fromOffset(
			side,
			if phone then math.min(side, math.max(82, math.floor((size.Y - 58) / 2))) else side
		)
		capacity.TextSize = if width < 440 then 15 else 17
		hints.Visible = gamepad() and width > 380
		-- Link the actual sorted cards, including the short last row.
		if active then
			tab.NextSelectionDown = if inspecting then details.Back else ordered[1] or defaultDown
		end
		for i, card in ordered do
			card.NextSelectionLeft = if (i - 1) % columns == 0 then card else ordered[i - 1]
			card.NextSelectionRight = if i % columns == 0 or i == #ordered
				then (if split then details.Info else card)
				else ordered[i + 1]
			card.NextSelectionUp = ordered[i - columns] or tab
			card.NextSelectionDown = ordered[i + columns] or card
		end
	end
	local function focus(target: GuiObject?)
		if
			active
			and gui.Enabled
			and gamepad()
			and target
			and target.Parent
			and target.Visible
			and panel.MotionRoot.Position == UDim2.new()
		then
			GuiService.SelectedObject = target
		end
	end
	local function updateCanvas()
		scroll.CanvasSize =
			UDim2.fromOffset(0, math.ceil(layout.AbsoluteContentSize.Y / scale.Scale) + 12)
	end
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateCanvas)
	local function inspect()
		if phone and list:GetSelectedId() then
			inspecting = true
			arrange()
			focus(details.Back)
		end
	end
	local function back()
		inspecting = false
		arrange()
		focus(list:GetSelectedCard() or tab)
	end
	ButtonUtil.HookClick(details.Back, back)
	list = CardList.new({
		template = template,
		parent = scroll,
		autoSelectFirst = false,
		setHighlight = function(card, selected)
			Panel.SetCellRing(
				card,
				card:GetAttribute("Rarity") :: string?,
				selected,
				if selected then gold else nil
			)
		end,
		decorate = function(card, id, entry: Shared.MythlingEntry)
			local form, meta = Forms[entry.typeId], Art[entry.typeId]
			local rarity = if form then form.rarity elseif meta then meta.rarity else "Common"
			card:SetAttribute("Rarity", rarity)
			Panel.SetCellRing(card, rarity, false)
			local preview = card:FindFirstChild("2dPreview") :: ImageLabel
			if not Thumbnail.Render(preview, Details.Image(entry)) then
				local fallback = Details.Label(card, "Form", 14, Theme.RarityColor(rarity))
				fallback.Text = if form then `{form.element}\n{rarity}` else "Mythling"
				fallback.TextXAlignment = Enum.TextXAlignment.Center
				fallback.Size = UDim2.new(1, 0, 1, -16)
			end
			local level = card:FindFirstChild("LevelBadge") :: TextLabel
			level.Text = if entry.level then `Lv {entry.level}` else ""
			level.Visible = entry.level ~= nil
			local assigned = card:FindFirstChild("EquippedCheck") :: TextLabel
			assigned.Visible = slots[id] ~= nil or entry.standId ~= nil
			-- CardList skips repeated selections. Opening the first card on a phone must still work.
			card.Activated:Connect(function()
				list:Select(id)
				inspect()
			end)
		end,
		onSelect = function(id, entry)
			details.Show(entry, slots[id])
		end,
	})
	local function refresh(reset: boolean)
		local owned: { [string]: Shared.MythlingEntry } = data.Peek("mythlings") or {}
		slots = data.Peek("mythlingShrineSlots") or {}
		local upgrades = data.Peek("inventoryUpgrades")
		local caps = Inventory.capacityByCategory.mythlings
		local limit = caps[math.clamp((upgrades and upgrades.mythlings or 0) + 1, 1, #caps)]
		local selected = if reset then nil else list:GetSelectedId()
		local focused = GuiService.SelectedObject
		local focusId = if focused and focused.Parent == scroll then focused.Name else nil
		if reset then
			inspecting = false
			scroll.CanvasPosition = Vector2.zero
		end
		local ids: { string } = {}
		for id in owned do
			table.insert(ids, id)
		end
		count = #ids
		capacity.Text = `{count} / {limit} slots`
		table.sort(ids, function(a, b)
			local first, second = owned[a], owned[b]
			if first.claimedAt ~= second.claimedAt then
				return (first.claimedAt or 0) > (second.claimedAt or 0)
			end
			return a < b
		end)
		local position = scroll.CanvasPosition
		table.clear(ordered)
		list:Clear()
		for index, id in ids do
			local card = list:Add(id, owned[id])
			if card then
				card.LayoutOrder = index
				ordered[index] = card
			end
		end
		if not selected or not list:GetCard(selected) then
			selected = ids[1]
			inspecting = false
		end
		if selected then
			list:Select(selected)
		end
		arrange()
		updateCanvas()
		scroll.CanvasPosition = position
		if focusId then
			focus(list:GetCard(focusId) or list:GetSelectedCard() or tab)
		end
	end

	actions.Root.SelectionGroup = true
	actions.Root.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	actions.Root.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	actions.Root.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	actions.Root.SelectionBehaviorRight = Enum.SelectionBehavior.Stop

	local function bind(control: GuiButton, kind: string)
		ButtonUtil.HookClick(control, function()
			local id = list:GetSelectedId()
			local entry = id and list:GetData(id)
			if id and entry then
				actions.Show(kind, id, entry, slots[id] ~= nil or entry.standId ~= nil)
			end
		end)
	end
	bind(details.Info, "Info")
	bind(details.More, "Sell")
	bind(details.Evolve, "Evolve")
	page:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrange)
	local function focusSelection()
		if
			not active
			or not gamepad()
			or panel.MotionRoot.Position ~= UDim2.new()
			or page.Position ~= UDim2.new()
		then
			return
		end
		-- Wait for the newly visible page and scroll viewport to finish layout.
		game:GetService("RunService").RenderStepped:Wait()
		if not page.Parent or actions.Root.Visible or page.Position ~= UDim2.new() then
			return
		end
		if inspecting then
			focus(details.Back)
		elseif count == 0 then
			focus(tab)
		elseif page.Visible then
			focus(list:GetSelectedCard() or tab)
		end
	end
	local function setActive(enabled: boolean, transitioning: boolean?)
		active = enabled
		if not enabled then
			tab.NextSelectionDown = defaultDown
			actions.Close()
			inspecting = false
		else
			arrange()
			if not transitioning then
				task.defer(focusSelection)
			end
		end
	end
	panel.MotionRoot:GetPropertyChangedSignal("Position"):Connect(focusSelection)

	local function dismiss(): boolean
		if actions.Root.Visible then
			actions.Close()
		elseif inspecting then
			back()
		else
			return false
		end
		return true
	end
	return {
		Root = page,
		-- Native gamepad navigation follows NextSelection. Keyboard events use the same links.
		HandleKey = function(key: Enum.KeyCode): boolean
			if actions.Root.Visible or inspecting then
				return false
			end
			local current = GuiService.SelectedObject
			if current == tab and key == Enum.KeyCode.Down and ordered[1] then
				GuiService.SelectedObject = ordered[1]
				return true
			end
			if not current or current.Parent ~= scroll then
				return false
			end
			if key == Enum.KeyCode.Right or key == Enum.KeyCode.DPadRight then
				GuiService.SelectedObject = current.NextSelectionRight
			elseif key == Enum.KeyCode.Left or key == Enum.KeyCode.DPadLeft then
				GuiService.SelectedObject = current.NextSelectionLeft
			elseif key == Enum.KeyCode.Up or key == Enum.KeyCode.DPadUp then
				GuiService.SelectedObject = current.NextSelectionUp
			elseif key == Enum.KeyCode.Down or key == Enum.KeyCode.DPadDown then
				GuiService.SelectedObject = current.NextSelectionDown
			elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.ButtonA then
				list:Select(current.Name)
				inspect()
			else
				return false
			end
			return true
		end,
		Refresh = refresh,
		SetActive = setActive,
		Dismiss = dismiss,
		IsEmpty = function()
			return count == 0
		end,
		HasPopup = function()
			return actions.Root.Visible
		end,
	}
end

return Mythlings
