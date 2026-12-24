--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/StackGallery
-- Stackable items share the same grid and details split as individual copies.

local GuiService = game:GetService("GuiService")
local Ui = script.Parent.Parent.Parent
local CardList = require(Ui.Components.CardList)
local Gallery = require(script.Parent.Gallery)

local StackGallery = {}

function StackGallery.Bind<T>(
	gallery: Gallery.View,
	scale: UIScale,
	tab: TextButton,
	details: {
		read Root: GuiObject,
		read InfoButton: TextButton,
	},
	primary: TextButton,
	list: CardList.List<T>,
	toggle: () -> (),
	layoutDetails: (boolean, Vector2) -> ()
)
	local defaultDown = tab.NextSelectionDown
	local page = gallery.Root
	local column = details.Root
	local ordered: { GuiButton } = {}
	local function layout()
		local size = page.AbsoluteSize / scale.Scale
		local phone = Gallery.Phone(size)
		local columns = gallery.Arrange(size, phone)
		column.Visible = list:GetSelectedId() ~= nil
		layoutDetails(phone, size)
		local info = details.InfoButton
		info.NextSelectionLeft = list:GetSelectedCard() or tab
		tab.NextSelectionDown = if page.Visible then list:GetSelectedCard() or tab else defaultDown
		Gallery.Link(ordered, columns, tab, info)
	end
	page:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	page:GetPropertyChangedSignal("Visible"):Connect(layout)
	local function activate(card: GuiButton)
		list:Select(card.Name)
		layout()
	end
	local function handleKey(key: Enum.KeyCode): boolean
		local info = details.InfoButton
		if not list:GetSelectedId() then
			return false
		end
		return Gallery.Navigate(key, tab, gallery, info, toggle, activate)
	end
	local function replace(values: { [string]: T }, fallback: string?)
		local focused = GuiService.SelectedObject
		local onGrid = focused and focused.Parent == gallery.Scroll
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
				Gallery.BindFocus(gallery, card, primary, details.InfoButton, function()
					if list:GetSelectedCard() ~= card then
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
		elseif fallback and list:GetCard(fallback) then
			list:Select(fallback)
		elseif ordered[1] then
			list:Select(ordered[1].Name)
		end
		layout()
		if
			Gallery.Gamepad()
			and (onGrid or (not column.Visible and focused and focused:IsDescendantOf(column)))
		then
			GuiService.SelectedObject = list:GetSelectedCard() or tab
		end
		return #ordered
	end
	local function focusSelection()
		if Gallery.Gamepad() then
			GuiService.SelectedObject = list:GetSelectedCard() or tab
		end
	end
	return {
		Replace = replace,
		Layout = layout,
		HandleKey = handleKey,
		Focus = focusSelection,
	}
end

return StackGallery
