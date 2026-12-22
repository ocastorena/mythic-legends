--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/CapacityPopup
local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage").Shared
local SharedTypes = require(Shared.Types)
local Materials = require(Shared.Configurations.Materials)
local keys = require(Shared.Configurations.Inventory).upgradeMaterialIds
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local Primitives = require(Ui.Components.Panel.Primitives)
local ButtonUtil = require(Ui.ButtonUtil)
local Gallery = require(script.Parent.Gallery)
local Info = require(script.Parent.CapacityInfo)
local frame = Primitives.NewFrame

local CapacityPopup = {}

function CapacityPopup.Create(
	gui: ScreenGui,
	panel: Panel.Panel,
	data: Types.LocalDataApi,
	button: TextButton,
	assignedCount: () -> number
)
	local overlay = Instance.new("TextButton")
	overlay.Name = "CapacityPopup"
	overlay.Text = ""
	overlay.AutoButtonColor = false
	overlay.Selectable = false
	overlay.Visible = false
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.ZIndex = 12
	Theme.Paint(overlay, Theme.surface.modalScrim)
	overlay.Parent = gui

	local card = frame("Card", overlay)
	card.Active = true
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.SelectionGroup = true
	Theme.Paint(card, Theme.surface.modal)
	Theme.Corner(card, 18)
	Theme.Ring(card, Theme.textColors.strong, 1).Transparency = 0.82
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local function fit()
		local size = gui.AbsoluteSize
		scale.Scale = math.clamp(
			math.min((size.X - 20) / 360, (size.Y - 12) / card.Size.Y.Offset),
			0.1,
			if Gallery.Gamepad() then 1.6 else 1.12
		)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local close = Panel.CloseButton(card)
	close.Size = UDim2.fromOffset(44, 44)
	close.Position = UDim2.new(1, -54, 0, 10)
	close.NextSelectionUp = close
	close.NextSelectionDown = close
	close.NextSelectionLeft = close
	close.NextSelectionRight = close
	local icon = Instance.new("ImageLabel")
	icon.Name = "Category"
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromOffset(18, 17)
	icon.Size = UDim2.fromOffset(30, 30)
	icon.Parent = card
	local function label(name: string, x: number, y: number, w: number, h: number, size: number)
		local text = Primitives.NewLabel(name, card)
		text.Position = UDim2.fromOffset(x, y)
		text.Size = UDim2.fromOffset(w, h)
		text.TextSize = size
		return text
	end
	local title = label("Title", 58, 10, 244, 44, 22)
	title.FontFace = Theme.font.heavy
	local usage = label("Usage", 18, 59, 146, 30, 20)
	local status = label("Status", 164, 59, 178, 30, 16)
	status.TextXAlignment = Enum.TextXAlignment.Right
	local bar = frame("Track", card)
	bar.Size = UDim2.fromOffset(324, 8)
	bar.Position = UDim2.fromOffset(18, 96)
	Theme.Paint(bar, Theme.surface.trough)
	Theme.Pill(bar)
	local fill = frame("Fill", bar)
	fill.BackgroundTransparency = 0
	Theme.Pill(fill)
	local hint = label("Guidance", 18, 116, 324, 72, 17)
	hint.TextWrapped = true
	hint.TextYAlignment = Enum.TextYAlignment.Top
	hint.TextColor3 = Theme.textColors.body
	hint.FontFace = Theme.font.bold
	local room = frame("StackRoom", card)
	room.Position = UDim2.fromOffset(18, 165)
	room.Size = UDim2.fromOffset(324, 84)
	local amounts: { [string]: TextLabel } = {}
	for i, id in keys do
		local cell = frame(id, room)
		cell.Size = UDim2.fromOffset(104, 39)
		cell.Position = UDim2.fromOffset((i - 1) % 3 * 110, math.floor((i - 1) / 3) * 45)
		Theme.Paint(cell, Theme.surface.chip)
		Theme.Corner(cell, 9)
		local element = Materials[id].element
		local name = Primitives.NewLabel("Element", cell)
		name.Text = element or Materials[id].displayName
		name.TextSize = 14
		name.Position = UDim2.fromOffset(8, 0)
		name.Size = UDim2.new(0, 50, 1, 0)
		name.TextColor3 = Theme.ElementColor(element):Lerp(Color3.new(1, 1, 1), 0.35)
		local amount = Primitives.NewLabel("Amount", cell)
		amount.TextSize = 16
		amount.Size = UDim2.new(1, -8, 1, 0)
		amount.TextXAlignment = Enum.TextXAlignment.Right
		amounts[id] = amount
	end

	local function update(tab: TextButton, color: Color3)
		local key = string.lower(tab.Name)
		local image = tab:FindFirstChild("Icon", true) :: ImageLabel
		icon.Image = image.Image
		icon.ImageColor3 = image.ImageColor3
		title.Text = if key == "consumables"
			then "Consumables"
			elseif key == "mythlings" then "Mythling capacity"
			elseif key == "materials" then "Material capacity"
			else "Equipment capacity"
		status.TextColor3 = color
		fill.BackgroundColor3 = color
		room.Visible = false
		local capacities = data.Peek("inventoryCapacity")
		local entry: SharedTypes.InventoryCapacity? = capacities and capacities[key]
		local used, limit = 0, 1
		if key == "consumables" then
			local count = Info.Potions(data.Peek("consumables"))
			used, limit = assignedCount(), 6
			usage.Text = if count == 1 then "1 item" else `{count} items`
			status.Text = `Hotbar   {used} / {limit}`
			hint.Text = if used == limit
				then "All Hotbar slots are assigned. Move or remove a potion to change a slot. Your potions stay in Inventory."
				else "Potions have no inventory limit. Assign up to six potions to the Hotbar in Studio."
		elseif entry then
			used, limit = entry.used, entry.limit
			usage.Text = `{used} / {limit} slots`
			status.Text, hint.Text = Info.Status(key, entry)
			local available = entry.roomById
			if key == "materials" and available and used == limit then
				room.Visible = true
				for id, amount in amounts do
					amount.Text = tostring(available[id] or 0)
				end
			end
		else
			usage.Text = "…"
			status.Text = ""
			hint.Text = "Waiting for inventory to sync."
		end
		fill.Size = UDim2.fromScale(math.clamp(used / math.max(1, limit), 0, 1), 1)
		card.Size = UDim2.fromOffset(360, if room.Visible then 266 else 202)
		fit()
	end
	local function dismiss()
		if not overlay.Visible then
			return
		end
		overlay.Visible = false
		panel.MotionRoot.Interactable = true
		if GuiService.SelectedObject == close or Gallery.Gamepad() then
			GuiService.SelectedObject = button
		end
	end
	local function focus()
		GuiService.SelectedObject = close
	end
	local function open()
		if overlay.Visible or not panel.MotionRoot.Interactable then
			return
		end
		local selectClose = Gallery.Gamepad() or GuiService.SelectedObject == button
		panel.MotionRoot.Interactable = false
		overlay.Visible = true
		fit()
		if selectClose then
			focus()
		end
	end
	ButtonUtil.HookClick(overlay, dismiss)
	ButtonUtil.HookClick(close, dismiss)
	return { Root = overlay, Update = update, Open = open, Close = dismiss, Focus = focus }
end

return CapacityPopup
