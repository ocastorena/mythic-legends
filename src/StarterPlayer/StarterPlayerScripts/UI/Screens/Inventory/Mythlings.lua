--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/Mythlings

local GuiService = game:GetService("GuiService")
local Gallery = require(script.Parent.Gallery)
local OverflowMenu = require(script.Parent.OverflowMenu)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Config = ReplicatedStorage.Shared.Configurations
local Forms = require(Config.MythlingForms)
local Art = require(Config.Mythlings)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Theme = require(Ui.Theme)
local ElementIcon = require(Ui.Components.ElementIcon)
local Panel = require(Ui.Components.Panel)
local ButtonUtil = require(Ui.ButtonUtil)
local CardList = require(Ui.Components.CardList)
local Thumbnail = require(Ui.MythlingThumbnailUtil)
local Details = require(script.Parent.MythlingDetails)
local Actions = require(script.Parent.MythlingActions)

local Mythlings = {}
local gold = Theme.accent.gold
local gamepad = Gallery.Gamepad

function Mythlings.Create(
	panel: Panel.Panel,
	gui: ScreenGui,
	scale: UIScale,
	data: Types.LocalDataApi,
	controller: Types.InventoryControllerApi
)
	local tab = panel.Tabs.Mythlings
	local defaultDown = tab.NextSelectionDown
	local gallery = Gallery.Create(panel, scale, "Mythlings", gold)
	local page, scroll = gallery.Root, gallery.Scroll
	local details = Details.Create(page)
	local controls: { [GuiButton]: () -> () } = {}
	local function click(button: GuiButton, handler: () -> ())
		controls[button] = handler
		ButtonUtil.HookClick(button, handler)
	end
	local actions = Actions.Create(gui, data, controller, click)
	local active = false
	local slots: { [string]: number } = {}
	local list: CardList.List<Shared.MythlingEntry>
	local ordered: { GuiButton } = {}
	local function linkDetails()
		local target = list:GetSelectedCard() or tab
		local info, evolve, more = details.Info, details.Evolve, details.More
		local canEvolve = evolve.Visible and evolve.Selectable
		info.NextSelectionLeft = target
		info.NextSelectionDown = if canEvolve then evolve elseif more.Visible then more else info
		evolve.NextSelectionLeft = target
		evolve.NextSelectionRight = if more.Visible then more else evolve
		evolve.NextSelectionUp = info
		more.NextSelectionLeft = if canEvolve then evolve else target
		more.NextSelectionUp = info
	end
	local function arrange()
		local size = page.AbsoluteSize / scale.Scale
		local phone = Gallery.Phone(size)
		local split = list:GetSelectedId() ~= nil
		details.Root.Visible = split
		details.Layout(phone, size)
		local columns = gallery.Arrange(size, phone)
		if active then
			tab.NextSelectionDown = list:GetSelectedCard() or tab
		end
		Gallery.Link(ordered, columns, tab, if split then details.Info else nil)
		linkDetails()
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
	list = CardList.new({
		template = gallery.Template,
		parent = scroll,
		autoSelectFirst = false,
		setHighlight = Gallery.Highlight,
		decorate = function(card, id, entry: Shared.MythlingEntry)
			local form, meta = Forms[entry.typeId], Art[entry.typeId]
			local rarity = if form then form.rarity elseif meta then meta.rarity else "Common"
			card:SetAttribute("Rarity", rarity)
			Panel.SetCellRing(card, rarity, false)
			local preview = card:FindFirstChild("2dPreview") :: ImageLabel
			if form then
				preview.Size = UDim2.fromScale(0.84, 0.84)
				preview.Position = UDim2.fromScale(0.55, 0.53)
				ElementIcon.Badge(card, form.element)
			end
			if not Thumbnail.Render(preview, Details.Image(entry)) then
				local fallback = Details.Label(card, "Form", 14, Theme.RarityColor(rarity))
				fallback.Text = if form then form.element else "Mythling"
				fallback.TextXAlignment = Enum.TextXAlignment.Center
				fallback.Position = UDim2.fromOffset(0, 31)
				fallback.Size = UDim2.new(1, 0, 1, -55)
			end
			local level = card:FindFirstChild("LevelBadge") :: TextLabel
			level.Text = if entry.level then `Lv {entry.level}` else ""
			level.Visible = entry.level ~= nil
			local assigned = card:FindFirstChild("EquippedCheck") :: TextLabel
			assigned.Visible = slots[id] ~= nil
			Gallery.BindFocus(gallery, card, details.Evolve, details.Info, function()
				if active and not actions.Root.Visible then
					list:Select(id)
				end
			end)
		end,
		onSelect = function(id, entry)
			details.Show(id, entry, slots[id], data.Peek("availableMythlingForms"))
			linkDetails()
			if active then
				tab.NextSelectionDown = list:GetSelectedCard() or tab
			end
		end,
	})
	local function refresh(reset: boolean)
		local owned: { [string]: Shared.MythlingEntry } = data.Peek("mythlings") or {}
		local available: { [string]: boolean } = data.Peek("availableMythlingForms") or {}
		actions.Refresh()
		slots = data.Peek("mythlingShrineSlots") or {}
		local selected = if reset then nil else list:GetSelectedId()
		local focused = GuiService.SelectedObject
		local focusId = if focused and focused.Parent == scroll then focused.Name else nil
		if reset then
			scroll.CanvasPosition = Vector2.zero
		end
		local ids: { string } = {}
		for id, entry in owned do
			if available[entry.typeId] == true then
				table.insert(ids, id)
			end
		end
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
		end
		if selected then
			list:Select(selected)
		end
		arrange()
		scroll.CanvasPosition = position
		if not details.Root.Visible and focused and focused:IsDescendantOf(details.Root) then
			focus(tab)
		elseif focused == details.Evolve and not details.Evolve.Selectable then
			focus(details.Info)
		elseif focusId then
			focus(list:GetCard(focusId) or list:GetSelectedCard() or tab)
		end
	end

	actions.Root.SelectionGroup = true
	actions.Root.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	actions.Root.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	actions.Root.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	actions.Root.SelectionBehaviorRight = Enum.SelectionBehavior.Stop

	local function showAction(kind: "Sell" | "Evolve")
		local id = list:GetSelectedId()
		local entry = id and list:GetData(id)
		if id and entry then
			actions.Show(
				kind,
				id,
				entry,
				slots[id] ~= nil or entry.standId ~= nil,
				if kind == "Sell" then details.More else details.Evolve
			)
		end
	end
	ButtonUtil.HookClick(details.Info, details.Information.Toggle)
	click(details.Evolve, function()
		if details.Evolve.Visible and details.Evolve.Active then
			showAction("Evolve")
		end
	end)
	local overflow = OverflowMenu.Bind(gui, details.Root, details.More, click, {
		{
			id = "Sell",
			label = "Sell",
			serverAction = "SellMythling",
			run = function()
				showAction("Sell")
			end,
		},
	})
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
		if
			not page.Parent
			or actions.Root.Visible
			or overflow.Root.Visible
			or page.Position ~= UDim2.new()
		then
			return
		end
		if page.Visible then
			focus(list:GetSelectedCard() or tab)
		end
	end
	local function setActive(enabled: boolean, transitioning: boolean?)
		active = enabled
		if not enabled then
			tab.NextSelectionDown = defaultDown
			details.Information.Reset()
			actions.Close()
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
			return true
		end
		return details.Information.Dismiss() or Gallery.ReturnToCard(details.Root, tab)
	end
	local function saleHint(id: string): (GuiObject?, string?)
		local entry = list:GetData(id)
		if not active or not entry or entry.legacyPrototype or entry.standId or slots[id] then
			return nil, nil
		end
		local form = Forms[entry.typeId]
		if not form or type(data.Peek("transactionRevision")) ~= "number" then
			return nil, nil
		end
		-- Only the suggested copy's own menu can lead to Sell. Leave the final
		-- confirmation entirely to the player, including its default Cancel focus.
		if overflow.Root.Visible then
			if list:GetSelectedId() == id then
				return overflow.Options.Sell, nil
			end
			return nil, nil
		end
		if list:GetSelectedId() ~= id then
			return list:GetCard(id), nil
		end
		-- Only use the spare action space when no evolution button is occupying it.
		return details.More,
			if details.Evolve.Visible then nil else `Review sale · {form.sale.gold} Gold`
	end
	return {
		Overflow = overflow,
		SaleHint = saleHint,
		Root = page,
		UpdateSlots = gallery.UpdateSlots,
		HandleKey = function(key: Enum.KeyCode): boolean
			local current = GuiService.SelectedObject
			if
				not list:GetSelectedId()
				or (
					actions.Root.Visible
					and (not current or not current:IsDescendantOf(actions.Root))
				)
			then
				return false
			end
			return Gallery.Navigate(
				key,
				tab,
				gallery,
				details.Info,
				details.Information.Toggle,
				function(card)
					list:Select(card.Name)
				end,
				controls
			)
		end,
		Refresh = refresh,
		Layout = arrange,
		SetActive = setActive,
		Dismiss = dismiss,
		FocusPopup = actions.Focus,
		HasPopup = function()
			return actions.Root.Visible
		end,
	}
end

return Mythlings
