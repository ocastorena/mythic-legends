--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/Materials

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local Definitions = require(ReplicatedStorage.Shared.Configurations.Materials)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local ButtonUtil = require(Ui.ButtonUtil)
local CardList = require(Ui.Components.CardList)
local Panel = require(Ui.Components.Panel)
local Theme = require(Ui.Theme)
local Gallery = require(script.Parent.Gallery)
local StackGallery = require(script.Parent.StackGallery)
local Art = require(script.Parent.MaterialArt)
local Details = require(script.Parent.MaterialDetails)
local Quantity = require(script.Parent.MaterialQuantity)
local MaterialStacks = require(script.Parent.MaterialStacks)
local Materials = {}

function Materials.Create(
	panel: Panel.Panel,
	gui: ScreenGui,
	scale: UIScale,
	data: Types.LocalDataApi,
	controller: Types.InventoryControllerApi
)
	local tab = panel.Tabs.Materials
	local gallery = Gallery.Create(panel, scale, "Materials", Theme.tabIcon.materials)
	local details = Details.Create(gallery.Root)
	local info, sell, more = details.InfoButton, details.Sell, details.SecondaryButton
	local handlers: { [GuiButton]: () -> () } = {}
	local function click(button: GuiButton, handler: () -> ())
		handlers[button] = handler
		ButtonUtil.HookClick(button, handler)
	end
	local menu = Panel.CreateActionMenu({
		parent = details.Root,
		root = panel.rootScale,
		items = { { id = "Discard", label = "Discard" } },
	})
	local discard = menu.Options.Discard
	discard:SetAttribute("ServerAction", "DiscardMaterial")
	menu.Root.Position = UDim2.new(1, 0, 1, -54)
	local function closeMenu()
		if menu.Root.Visible then
			menu.Close()
			if Gallery.Gamepad() then
				GuiService.SelectedObject = more
			end
		end
	end
	local function toggle()
		closeMenu()
		details.Information.Toggle()
	end
	click(info, toggle)
	local list = CardList.new({
		template = gallery.Template,
		parent = gallery.Scroll,
		autoSelectFirst = false,
		setHighlight = Gallery.Highlight,
		decorate = function(card, _key, entry: MaterialStacks.Stack)
			local meta = Definitions[entry.id]
			local preview = card:FindFirstChild("2dPreview") :: ImageLabel
			preview.Size = UDim2.fromScale(0.8, 0.78)
			preview.Position = UDim2.fromScale(0.5, 0.46)
			Art.Render(preview, meta.element, meta.thumbnail)
			local badge = card:FindFirstChild("QuantityLabel") :: TextLabel
			badge.Text = `×{Details.Number(entry.amount)}`
			card:SetAttribute(
				"RingColor",
				if meta.element
					then Theme.ElementColor(meta.element)
					else Color3.fromHex(meta.guiColor)
			)
			Gallery.Highlight(card, false)
		end,
		onSelect = function(_key, entry)
			closeMenu()
			details.Show(entry.id, Definitions[entry.id], entry.total)
		end,
	})
	local view = StackGallery.Bind(gallery, scale, tab, details, list, toggle, function(phone, size)
		details.Layout(phone, size)
		sell.NextSelectionLeft = list:GetSelectedCard() or tab
	end)
	local quantity = Quantity.Create(gui, data, controller, click, function(source)
		GuiService.SelectedObject = if details.Root.Visible
				and list:GetSelectedId()
				and source.Visible
			then source
			else list:GetSelectedCard() or tab
	end)
	local function open(sale: boolean)
		closeMenu()
		local key = list:GetSelectedId()
		local stack = if key then list:GetData(key) else nil
		if stack then
			quantity.Open(stack.id, sale, if sale then sell else more)
		end
	end
	click(sell, function()
		open(true)
	end)
	click(more, function()
		menu.Toggle(more)
		if Gallery.Gamepad() then
			GuiService.SelectedObject = if menu.Root.Visible then discard else more
		end
	end)
	click(discard, function()
		open(false)
	end)
	local function dismiss(): boolean
		if quantity.Root.Visible then
			quantity.Dismiss()
			return true
		elseif menu.Root.Visible then
			closeMenu()
			return true
		end
		return false
	end
	local function handleKey(key: Enum.KeyCode): boolean
		local focused = GuiService.SelectedObject
		if not quantity.Root.Visible and not menu.Root.Visible and view.HandleKey(key) then
			return true
		end
		if not focused or not focused:IsA("GuiObject") then
			return false
		end
		if quantity.Root.Visible and not focused:IsDescendantOf(quantity.Card) then
			return false
		end
		if menu.Root.Visible and focused ~= discard then
			return false
		end
		if
			focused ~= sell
			and focused ~= more
			and focused ~= discard
			and not focused:IsDescendantOf(quantity.Card)
		then
			return false
		end
		local nextControl: GuiObject? = nil
		if key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.Return then
			if
				focused:IsA("GuiButton")
				and handlers[focused]
				and focused.Active
				and focused.Visible
			then
				handlers[focused]()
			elseif focused:IsA("TextBox") then
				focused:CaptureFocus()
			end
			return true
		elseif key == Enum.KeyCode.DPadLeft or key == Enum.KeyCode.Left then
			nextControl = focused.NextSelectionLeft
		elseif key == Enum.KeyCode.DPadRight or key == Enum.KeyCode.Right then
			nextControl = focused.NextSelectionRight
		elseif key == Enum.KeyCode.DPadUp or key == Enum.KeyCode.Up then
			nextControl = focused.NextSelectionUp
		elseif key == Enum.KeyCode.DPadDown or key == Enum.KeyCode.Down then
			nextControl = focused.NextSelectionDown
		end
		if nextControl and nextControl.Selectable and nextControl.Visible then
			GuiService.SelectedObject = nextControl
			return true
		end
		return false
	end
	local function replace(entries: { [string]: SharedTypes.MaterialEntry })
		local focused = GuiService.SelectedObject
		local onGrid = focused and focused.Parent == gallery.Scroll
		local key = list:GetSelectedId()
		local previous = if key then list:GetData(key) else nil
		view.Replace(MaterialStacks.Build(entries), if previous then previous.id else nil)
		if
			Gallery.Gamepad()
			and (
				onGrid
				or (not list:GetSelectedId() and focused and focused:IsDescendantOf(details.Root))
			)
		then
			GuiService.SelectedObject = list:GetSelectedCard() or tab
		end
	end
	return {
		Root = gallery.Root,
		UpdateSlots = gallery.UpdateSlots,
		IsEmpty = function()
			return list:GetSelectedId() == nil
		end,
		Layout = view.Layout,
		Focus = view.Focus,
		Replace = replace,
		Dismiss = dismiss,
		HandleKey = handleKey,
		HasPopup = function()
			return quantity.Root.Visible or menu.Root.Visible
		end,
		FocusPopup = function()
			GuiService.SelectedObject = if quantity.Root.Visible then quantity.Focus else discard
		end,
		Reset = function()
			closeMenu()
			details.Information.Reset()
		end,
		Close = function()
			quantity.Close()
			closeMenu()
			details.Information.Reset()
		end,
	}
end
return Materials
