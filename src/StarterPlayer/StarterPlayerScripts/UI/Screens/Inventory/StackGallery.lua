--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/StackGallery
-- Stackable items share the same phone modal and desktop split as individual copies.

local GuiService = game:GetService("GuiService")
local Ui = script.Parent.Parent.Parent
local DetailsModal = require(script.Parent.DetailsModal)
local CardList = require(Ui.Components.CardList)
local Gallery = require(script.Parent.Gallery)

local StackGallery = {}

function StackGallery.Bind<T>(
	gallery: Gallery.View,
	scale: UIScale,
	tab: TextButton,
	details: {
		read Root: GuiObject,
		read InfoButton: TextButton?,
		read SecondaryButton: GuiButton?,
	},
	list: CardList.List<T>,
	modal: DetailsModal.View,
	toggle: () -> (),
	customLayout: ((boolean) -> ())?
)
	local defaultDown = tab.NextSelectionDown
	local page = gallery.Root
	local column = details.Root
	local inspecting = false
	local phone = false
	local ordered: { GuiButton } = {}
	local function layout()
		local size = page.AbsoluteSize / scale.Scale
		phone = Gallery.Phone(size)
		if not phone or not list:GetSelectedId() then
			inspecting = false
		end
		local columns = gallery.Arrange(size, phone)
		modal.Present(column, page, inspecting, details.InfoButton, details.SecondaryButton)
		column.Visible = not phone or inspecting
		local info = details.InfoButton
		if customLayout then
			customLayout(phone)
		else
			column.Size = if phone then UDim2.fromScale(1, 1) else UDim2.new(0.39, -12, 1, -8)
			column.Position = if phone then UDim2.new() else UDim2.new(0.61, 8, 0, 4)
			if info then
				info.Size = UDim2.fromOffset(44, 44)
				info.Position = if phone then UDim2.new(1, -8, 1, -52) else UDim2.new(1, -9, 0, 9)
			end
		end
		if info then
			info.NextSelectionLeft = if inspecting then info else list:GetSelectedCard() or tab
		end
		tab.NextSelectionDown = if not page.Visible
			then defaultDown
			elseif inspecting then modal.Close
			else list:GetSelectedCard() or defaultDown
		Gallery.Link(ordered, columns, tab, if phone then nil else info)
	end
	local function dismiss(): boolean
		if not inspecting then
			return false
		end
		inspecting = false
		layout()
		if Gallery.Gamepad() and page.Visible then
			GuiService.SelectedObject = list:GetSelectedCard()
		end
		return true
	end
	page:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	page:GetPropertyChangedSignal("Visible"):Connect(layout)
	local function activate(card: GuiButton)
		list:Select(card.Name)
		inspecting = phone
		layout()
		if inspecting and Gallery.Gamepad() then
			GuiService.SelectedObject = modal.Close
		end
	end
	local function handleKey(key: Enum.KeyCode): boolean
		local info = details.InfoButton
		if not info or not list:GetSelectedId() then
			return false
		end
		return Gallery.Navigate(key, tab, gallery, info, toggle, activate)
	end
	local function replace(values: { [string]: T })
		local previous = list:GetSelectedId()
		table.clear(ordered)
		list:Clear()
		local ids = {}
		for id in values do
			table.insert(ids, id)
		end
		table.sort(ids)
		for _, id in ids do
			local card = list:Add(id, values[id])
			if card then
				table.insert(ordered, card)
				card.LayoutOrder = #ordered
				Gallery.BindFocus(gallery, card, function()
					if not inspecting and list:GetSelectedCard() ~= card then
						list:Select(id)
						layout()
					end
				end)
				card.Activated:Connect(function()
					activate(card)
				end)
			end
		end
		if previous and list:GetCard(previous) then
			list:Select(previous)
		else
			inspecting = false
			if ordered[1] then
				list:Select(ordered[1].Name)
			end
		end
		layout()
	end
	local function focusSelection()
		if Gallery.Gamepad() then
			GuiService.SelectedObject = if inspecting
				then modal.Close
				else list:GetSelectedCard() or tab
		end
	end
	return {
		Replace = replace,
		Dismiss = dismiss,
		Layout = layout,
		HandleKey = handleKey,
		Focus = focusSelection,
	}
end

return StackGallery
