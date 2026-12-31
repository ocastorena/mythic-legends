--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base/Page
-- A slot selection changes the details column. Only its modal may submit a command.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Inventory = script.Parent.Parent.Inventory
local Gallery = require(Inventory.Gallery)
local PhoneLayout = require(Inventory.PhoneLayout)
local number = require(Inventory.MaterialDetails).Number
local StackDetails = require(Inventory.StackDetails)
local ShrinePreview = require(script.Parent.Parent.ShrinePreview)
local Panel = require(Ui.Components.Panel)
local ElementIcon = require(Ui.Components.ElementIcon)
local Primitives = require(Ui.Components.Panel.Primitives)
local ButtonUtil = require(Ui.ButtonUtil)
local Theme = require(Ui.Theme)
local Locations = require(script.Parent.Locations)
local Offers = require(script.Parent.Offers)
local Dialog = require(script.Parent.Dialog)

local Page = {}
export type Selection = { slot: number?, shrineId: string? }
export type Handle = {
	Dismiss: () -> boolean,
	CloseDialog: () -> (),
	ModalFocus: () -> GuiButton?,
	BuildTarget: (string) -> (GuiObject?, string?),
}

local function placeholder(parent: Frame)
	local box = Primitives.NewFrame("SlotDetails", parent)
	box.Size = UDim2.new(1, 0, 1, -60)
	box.BackgroundColor3 = Color3.new(1, 1, 1)
	box.BackgroundTransparency = 0
	Theme.Corner(box, Theme.radius.hero)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 35
	gradient.Parent = box
	local heading = Primitives.NewLabel("Title", box)
	heading.FontFace = Theme.font.heavy
	heading.TextXAlignment = Enum.TextXAlignment.Center
	heading.AnchorPoint = Vector2.new(0.5, 0.5)
	heading.Size = UDim2.new(1, 0, 0, 38)
	local price = Primitives.NewFrame("Gold", box)
	price.Position = UDim2.new(0, 0, 0.5, -2)
	price.Size = UDim2.new(1, 0, 0, 40)
	local layout = Primitives.NewList(price, Enum.FillDirection.Horizontal, 7)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local coin = Instance.new("ImageLabel")
	coin.Name = "Icon"
	coin.BackgroundTransparency = 1
	coin.Image = "rbxassetid://112895221053745"
	coin.Size = UDim2.fromOffset(27, 27)
	coin.Parent = price
	local value = Primitives.NewLabel("Amount", price)
	value.AutomaticSize = Enum.AutomaticSize.X
	value.Size = UDim2.fromScale(0, 1)
	value.TextColor3 = Theme.accent.gold
	value.TextSize = 26
	value.FontFace = Theme.font.heavy
	value.LayoutOrder = 1
	return function(slot: number, built: boolean, offer: Shared.BaseExpansionOffer?)
		box.Visible = not built
		price.Visible = offer ~= nil
		heading.Text = if offer then "Unlock cost" else `Slot {slot}`
		heading.TextSize = if offer then 18 else 30
		heading.Position = UDim2.new(0.5, 0, 0.5, if offer then -19 else 0)
		value.Text = if offer then `{number(offer.goldCost)} Gold` else ""
		gradient.Color = Theme.ElementGradient(
			nil,
			if offer then Theme.tabIcon.upgrades else Theme.tabIcon.equipment
		)
	end
end

function Page.Create(
	gui: ScreenGui,
	root: CanvasGroup,
	tab: TextButton,
	scale: UIScale,
	view: Shared.BaseView,
	selection: Selection,
	submit: (Types.BaseAction, number, string?) -> boolean
): Handle
	local map = Primitives.NewFrame("Island", root)
	local details = StackDetails(
		root,
		"Shrine",
		Theme.accent.gold,
		"SlotAction",
		"Storage",
		"Mythlings",
		"Total Yield"
	)
	local info, action = details.InfoButton, details.Primary
	local showElement = ElementIcon.Bind(details.Subtitle)
	local showSlot = placeholder(details.Root)
	details.SecondaryButton.Visible = false
	details.SecondaryButton.Selectable = false
	action.Size = UDim2.new(1, 0, 0, 48)
	action.NextSelectionRight = action
	action.NextSelectionDown = action
	info.NextSelectionUp = tab
	info.NextSelectionDown = action
	ButtonUtil.HookClick(info, details.Information.Toggle)

	local dialog: Dialog.Handle? = nil
	local function closeDialog()
		if dialog then
			dialog.Destroy()
			dialog = nil
			tab.Interactable = true
			root.Interactable = true
		end
	end
	local function restore()
		closeDialog()
		if Gallery.Gamepad() and gui.Enabled then
			GuiService.SelectedObject = action
		end
	end
	local occupied: { [number]: Shared.BaseShrineView } = {}
	local offers = Offers.List(view)
	local buildable: { [string]: number } = {}
	for index, offer in offers do
		if Offers.CanBuild(offer) then
			buildable[offer.shrineId] = index
		end
	end
	for _, shrine in view.shrines do
		occupied[shrine.buildSlotId] = shrine
	end
	local mode: Types.BaseAction = "Build"
	local function selectSlot(slot: number)
		local owned = occupied[slot]
		local expansion = if view.expansion and view.expansion.nextUnlockedSlots == slot
			then view.expansion
			else nil
		if selection.slot ~= slot then
			details.Information.Reset()
			local column = details.Root.Parent :: ScrollingFrame
			column.CanvasPosition = Vector2.zero
		end
		selection.slot = slot
		showSlot(slot, owned ~= nil, expansion)
		details.Hero.Visible = owned ~= nil
		info.Visible = owned ~= nil
		info.Selectable = owned ~= nil
		action.Visible = owned ~= nil or expansion ~= nil or #offers > 0
		action.NextSelectionUp = if owned then info else tab
		if owned then
			mode = "Dismantle"
			local meta = Shrines[owned.shrineId]
			local level = meta.levels[owned.level]
			ShrinePreview(details.Art, owned.shrineId)
			details.Gradient.Color = Theme.ElementGradient(meta.element, Theme.accent.gold)
			details.Title.Text = meta.displayName
			showElement(meta.element, `Level {owned.level}`)
			details.Source.Text = `Slot {slot} · {Locations.Name(slot)}`
			details.Value.Text = `{number(owned.stored)} / {number(level.capacity)}`
			details.First.Text = `{owned.workerCount} / {level.workerSlots}`
			local rate = string.format("%.2f", owned.yieldPerHour):gsub("%.?0+$", "")
			details.Second.Text = `{rate}/hr`
			details.Information.Set(owned.id, meta.lore, nil)
			action.Text = "Dismantle Shrine"
			Panel.SetButtonEnabled(action, true, Theme.accent.red)
		else
			details.Information.Reset()
			details.Statistics.Visible = false
			mode = if expansion then "Unlock" else "Build"
			action.Text = if expansion then `Unlock slot {slot}` else "Build Shrine"
			Panel.SetButtonEnabled(
				action,
				action.Visible,
				if expansion then Theme.tabIcon.upgrades else Theme.accent.gold
			)
		end
	end
	local _, firstOpen = Locations.Bind(map, view, tab, info, action, selection.slot, selectSlot)
	ButtonUtil.HookClick(action, function()
		local slot = selection.slot
		if not slot or dialog or not action.Active or not root.Interactable or not gui.Enabled then
			return
		end
		local command = mode
		root.Interactable = false
		tab.Interactable = false
		local modal = Dialog.Open(gui, {
			offers = offers,
			expansion = view.expansion,
			slot = slot,
			action = command,
			owned = occupied[slot],
			preferred = selection.shrineId,
			restore = restore,
			submit = function(id)
				if command == "Build" then
					selection.shrineId = id
				end
				return submit(command, slot, id)
			end,
		})
		dialog = modal
		if Gallery.Gamepad() or GuiService.SelectedObject then
			GuiService.SelectedObject = modal.Focus()
		end
	end)
	local function layout()
		local size = root.AbsoluteSize / scale.Scale
		local phone = Gallery.Phone(size)
		details.Layout(phone, size)
		if not phone then
			details.Art.Position = UDim2.fromScale(0.4, 0.015)
			details.Art.Size = UDim2.fromScale(0.48, 0.97)
		end
		local width = if phone then PhoneLayout.Split(size.X) else math.floor(size.X * 0.61) - 8
		map.Size = UDim2.new(0, width, 1, 0)
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	return {
		CloseDialog = closeDialog,
		BuildTarget = function(shrineId: string): (GuiObject?, string?)
			local index = buildable[shrineId]
			if not firstOpen or not index then
				return nil, nil
			elseif dialog then
				return dialog.BuildTarget(index), nil
			elseif mode == "Build" then
				return action, nil
			end
			return firstOpen, "Choose an empty slot"
		end,
		ModalFocus = function()
			return if dialog then dialog.Focus() else nil
		end,
		Dismiss = function()
			if dialog then
				dialog.Dismiss()
				return true
			end
			if details.Information.Dismiss() then
				return true
			end
			local focused = GuiService.SelectedObject
			if focused and focused:IsDescendantOf(details.Root) then
				GuiService.SelectedObject = tab.NextSelectionDown or tab
				return true
			end
			return false
		end,
	}
end

return table.freeze(Page)
