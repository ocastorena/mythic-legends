--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/Mythlings

local GuiService = game:GetService("GuiService")
local Gallery = require(script.Parent.Gallery)
local DetailsModal = require(script.Parent.DetailsModal)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Config = ReplicatedStorage.Shared.Configurations
local Forms = require(Config.MythlingForms)
local Art = require(Config.Mythlings)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Theme = require(Ui.Theme)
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
	controller: Types.InventoryControllerApi,
	modal: DetailsModal.View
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
	local phone, inspecting, active = false, false, false
	local count = 0
	local slots: { [string]: number } = {}
	local list: CardList.List<Shared.MythlingEntry>
	local ordered: { GuiButton } = {}
	local function linkDetails()
		local target = list:GetSelectedCard() or tab
		local info, evolve, more = details.Info, details.Evolve, details.More
		local canEvolve = evolve.Visible and evolve.Selectable
		info.NextSelectionLeft = if inspecting then info else target
		info.NextSelectionDown = if canEvolve then evolve elseif more.Visible then more else info
		evolve.NextSelectionLeft = if inspecting then evolve else target
		evolve.NextSelectionRight = if more.Visible then more else evolve
		evolve.NextSelectionUp = info
		more.NextSelectionLeft = if canEvolve then evolve elseif inspecting then more else target
		more.NextSelectionUp = info
	end
	local function arrange()
		local size = page.AbsoluteSize / scale.Scale
		phone = Gallery.Phone(size)
		if not phone then
			inspecting = false
		end
		local split = not phone and list:GetSelectedId() ~= nil
		modal.Present(details.Root, page, inspecting, details.Info, details.More)
		details.Root.Visible = split or inspecting
		details.Layout(phone)
		local columns = gallery.Arrange(size, phone)
		if active then
			tab.NextSelectionDown = if inspecting
				then modal.Close
				else list:GetSelectedCard() or defaultDown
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
	local function inspect()
		if phone and list:GetSelectedId() then
			inspecting = true
			arrange()
			focus(modal.Close)
		end
	end
	local function back()
		details.Information.Reset()
		inspecting = false
		arrange()
		focus(list:GetSelectedCard() or tab)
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
			Gallery.BindFocus(gallery, card, function()
				if active and not inspecting and not actions.Root.Visible then
					list:Select(id)
				end
			end)
			-- CardList skips repeated selections. Opening the first card on a phone must still work.
			card.Activated:Connect(function()
				list:Select(id)
				inspect()
			end)
		end,
		onSelect = function(id, entry)
			details.Show(id, entry, slots[id])
			linkDetails()
			if active then
				tab.NextSelectionDown = list:GetSelectedCard() or tab
			end
		end,
	})
	local function refresh(reset: boolean)
		local owned: { [string]: Shared.MythlingEntry } = data.Peek("mythlings") or {}
		slots = data.Peek("mythlingShrineSlots") or {}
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
		click(control, function()
			local id = list:GetSelectedId()
			local entry = id and list:GetData(id)
			if id and entry then
				actions.Show(kind, id, entry, slots[id] ~= nil or entry.standId ~= nil)
			end
		end)
	end
	ButtonUtil.HookClick(details.Info, details.Information.Toggle)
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
			focus(modal.Close)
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
			details.Information.Reset()
			modal.Present(details.Root, page, false)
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
		HandleKey = function(key: Enum.KeyCode): boolean
			local current = GuiService.SelectedObject
			if
				count == 0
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
					inspect()
				end,
				controls
			)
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
