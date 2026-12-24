--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/Gallery
-- Card geometry belongs to the viewport, never the item count or selected category.

local GuiService = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local Ui = script.Parent.Parent.Parent
local Panel = require(Ui.Components.Panel)
local Primitives = require(Ui.Components.Panel.Primitives)
local Theme = require(Ui.Theme)

local GridLayout = require(script.Parent.GridLayout)
local PhoneLayout = require(script.Parent.PhoneLayout)
local Gallery = {}
export type View = {
	Root: CanvasGroup,
	Template: ImageButton,
	Scroll: ScrollingFrame,
	Arrange: (Vector2, boolean) -> number,
	UpdateSlots: (number) -> (),
}

function Gallery.Gamepad(): boolean
	return Input.PreferredInput == Enum.PreferredInput.Gamepad or GuiService:IsTenFootInterface()
end

function Gallery.Phone(size: Vector2): boolean
	local camera = workspace.CurrentCamera
	return size.Y < 300 or size.X < 700 or (camera ~= nil and Theme.IsPhone(camera.ViewportSize))
end

-- A short landscape viewport can scroll the details independently of the grid.
function Gallery.DetailsRoot(name: string, page: GuiObject): Frame
	local viewport = Instance.new("ScrollingFrame")
	viewport.Name = "DetailsColumn"
	viewport.Selectable = false
	viewport.CanvasSize = UDim2.new()
	viewport.BackgroundTransparency = 1
	viewport.BorderSizePixel = 0
	viewport.ScrollBarThickness = 3
	viewport.ScrollingDirection = Enum.ScrollingDirection.Y
	viewport.Parent = page
	return Primitives.NewFrame(name, viewport)
end

function Gallery.LayoutDetails(
	phone: boolean,
	size: Vector2,
	root: Frame,
	hero: Frame,
	body: Frame,
	info: TextButton,
	title: TextLabel,
	element: TextLabel,
	rarity: TextLabel,
	art: GuiObject,
	effect: boolean?
)
	local viewport = root.Parent :: ScrollingFrame
	viewport.Visible = root.Visible
	local height = 193
	local gap = 14
	if phone then
		local _, width = PhoneLayout.Split(size.X)
		viewport.Position = UDim2.new(1, -width, 0, 0)
		viewport.Size = UDim2.new(0, width, 1, 0)
		height = PhoneLayout.Body(size.Y, effect == true)
		gap = if size.Y < 225 then 4 else 8
	else
		viewport.Position = UDim2.new(0.61, 8, 0, 0)
		viewport.Size = UDim2.new(0.39, -8, 1, 0)
	end
	local overflow = phone and size.Y < PhoneLayout.minHeight
	viewport.ScrollingEnabled = overflow
	viewport.CanvasSize = if overflow
		then UDim2.fromOffset(0, PhoneLayout.minHeight)
		else UDim2.new()
	root.Size = if overflow
		then UDim2.new(1, -4, 0, PhoneLayout.minHeight)
		else UDim2.fromScale(1, 1)
	hero.Size = UDim2.new(1, 0, 1, -height - gap)
	body.Position = UDim2.new(0, 0, 1, -height)
	body.Size = UDim2.new(1, 0, 0, height)
	info.Position = if phone then UDim2.new(1, -49, 0, 5) else UDim2.new(1, -52, 0, 8)
	info.TextSize = if phone then 18 else 14
	info.NextSelectionRight = info
	local compact = phone and size.Y < 225
	local portrait = if compact then 62 else 84
	if phone then
		art.Position = UDim2.new(1, -52 - portrait, 0, 3)
		art.Size = UDim2.new(0, portrait, 1, -6)
	end
	title.Position =
		UDim2.fromOffset(if phone then 10 else 15, if compact then 1 elseif phone then 6 else 12)
	title.Size = UDim2.new(
		1,
		if phone then -62 - portrait else -72,
		0,
		if compact then 20 elseif phone then 25 else 32
	)
	element.Position =
		UDim2.fromOffset(if phone then 10 else 16, if compact then 20 elseif phone then 30 else 46)
	element.Size = UDim2.new(0.5, 0, 0, if compact then 17 else 22)
	element.TextSize = if compact then 13 elseif phone then 15 else 17
	rarity.Position = UDim2.new(
		0,
		if phone then 10 else 16,
		1,
		if compact then -19 elseif phone then -25 else -37
	)
	rarity.Size = UDim2.new(0.5, 0, 0, if compact then 17 else 21)
	rarity.TextSize = if compact then 13 elseif phone then 14 else 15
end

-- A controller can leave the grid for an action without ever pressing A on the
-- card. Keep the preview and action target in sync for both native and mapped input.
function Gallery.BindFocus(
	gallery: View,
	card: GuiButton,
	primary: GuiButton,
	info: GuiButton,
	selectCard: () -> ()
)
	local scroll = gallery.Scroll
	-- A moves into the preview. Only a separate activation on an action may run it.
	card.Activated:Connect(function(input: InputObject)
		if
			input.KeyCode == Enum.KeyCode.ButtonA
			and GuiService.SelectedObject == card
			and gallery.Root.Visible
		then
			GuiService.SelectedObject = if primary.Visible
					and primary.Selectable
					and primary.Active
				then primary
				else info
		end
	end)
	card.SelectionGained:Connect(function()
		if
			GuiService.SelectedObject ~= card
			or card.Parent ~= scroll
			or not gallery.Root.Visible
		then
			return
		end
		selectCard()
		-- Roblox scrolls to the button bounds. Leave clearance for the rounded ring
		-- after that built-in scroll, including when the last row is barely clipped.
		task.defer(function()
			if card.Parent ~= scroll or GuiService.SelectedObject ~= card then
				return
			end
			local top = card.AbsolutePosition.Y - scroll.AbsolutePosition.Y
			local bottom = top + card.AbsoluteSize.Y
			local height = scroll.AbsoluteWindowSize.Y
			local margin = GridLayout.edge
			local delta = if top < margin
				then top - margin
				else math.max(0, bottom - height + margin)
			if delta ~= 0 then
				local limit = math.max(0, scroll.AbsoluteCanvasSize.Y - height)
				local pos = scroll.CanvasPosition
				scroll.CanvasPosition = Vector2.new(pos.X, math.clamp(pos.Y + delta, 0, limit))
			end
		end)
	end)
end

function Gallery.ReturnToCard(details: GuiObject, tab: GuiButton): boolean
	local focused = GuiService.SelectedObject
	if not focused or not focused:IsDescendantOf(details) then
		return false
	end
	GuiService.SelectedObject = tab.NextSelectionDown or tab
	return true
end

function Gallery.Highlight(card: GuiButton, selected: boolean)
	local rarity = card:GetAttribute("Rarity")
	local color = card:GetAttribute(if selected then "SelectionColor" else "RingColor")
	Panel.SetCellRing(
		card,
		if type(rarity) == "string" then rarity else nil,
		selected,
		if typeof(color) == "Color3" then color else nil
	)
end

-- Keep the last partial row and the adjacent detail action reachable on a controller.
function Gallery.Link(cards: { GuiButton }, columns: number, tab: GuiButton, action: GuiButton?)
	for i, card in cards do
		card.NextSelectionLeft = if (i - 1) % columns == 0 then card else cards[i - 1]
		card.NextSelectionRight = if i % columns == 0 or i == #cards
			then action or card
			else cards[i + 1]
		card.NextSelectionUp = cards[i - columns] or tab
		card.NextSelectionDown = cards[i + columns] or card
	end
end

-- Studio and keyboard navigation can deliver controller keys as keyboard input.
-- Native gamepad events are handled by Roblox using the same links and Activated.
function Gallery.Navigate(
	key: Enum.KeyCode,
	tab: TextButton,
	gallery: View,
	info: TextButton,
	toggle: () -> (),
	activate: (GuiButton) -> (),
	controls: { [GuiButton]: () -> () }?
): boolean
	local current = GuiService.SelectedObject
	if current == tab and (key == Enum.KeyCode.Down or key == Enum.KeyCode.DPadDown) then
		GuiService.SelectedObject = tab.NextSelectionDown
		return true
	end
	if not current or not current:IsA("GuiButton") then
		return false
	end
	local handler = controls and controls[current]
	if not handler and current ~= info and current.Parent ~= gallery.Scroll then
		return false
	end
	local target: GuiObject? = nil
	if key == Enum.KeyCode.Right or key == Enum.KeyCode.DPadRight then
		target = current.NextSelectionRight
	elseif key == Enum.KeyCode.Left or key == Enum.KeyCode.DPadLeft then
		target = current.NextSelectionLeft
	elseif key == Enum.KeyCode.Up or key == Enum.KeyCode.DPadUp then
		target = current.NextSelectionUp
	elseif key == Enum.KeyCode.Down or key == Enum.KeyCode.DPadDown then
		target = current.NextSelectionDown
	elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.ButtonA then
		if handler then
			if current.Active and current.Visible then
				handler()
			end
		elseif current == info then
			toggle()
		else
			activate(current)
		end
		return true
	end
	if target and target.Visible and target.Selectable then
		GuiService.SelectedObject = target
		return true
	end
	return false
end

function Gallery.Create(panel: Panel.Panel, scale: UIScale, category: string, accent: Color3): View
	local page = Instance.new("CanvasGroup")
	page.Name = category .. "Frame"
	page.Size = UDim2.fromScale(1, 1)
	page.BackgroundTransparency = 1
	page.Visible = false
	page.Parent = panel.Content
	local grid = Primitives.NewFrame("Gallery", page)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Cells"
	scroll.Selectable = false
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = GridLayout.scrollbar
	scroll.ScrollBarImageTransparency = 0.45
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = grid
	local edge = GridLayout.edge
	Theme.Padding(scroll, edge, edge + GridLayout.scrollbar + 1, edge, edge)
	local layout = Instance.new("UIGridLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.CellPadding = UDim2.fromOffset(GridLayout.gap, GridLayout.gap)
	layout.Parent = scroll
	local mythlings = category == "Mythlings"
	local template = Panel.CreateCellTemplate({
		parent = scroll,
		root = panel.rootScale,
		level = mythlings or category == "Equipment",
		quantity = category == "Materials" or category == "Consumables",
		check = mythlings,
	})
	-- Clones share the gallery's selection image, separate from the persistent
	-- category-colored highlight shown when focus moves to the detail controls.
	local outline = Primitives.NewFrame("CardFocus", nil)
	outline.Size = UDim2.fromScale(1, 1)
	Theme.Corner(outline, Theme.radius.cell)
	Theme.Ring(outline, Theme.textColors.strong, 3)
	template.SelectionImageObject = outline
	template.Destroying:Once(function()
		outline:Destroy()
	end)
	template:SetAttribute("SelectionColor", accent)
	local badge = (
		template:FindFirstChild("LevelBadge") or template:FindFirstChild("QuantityLabel")
	) :: TextLabel
	if category == "Equipment" then
		badge.Name = "Badge"
	end
	badge:SetAttribute("Em", nil)
	badge.TextSize = 14
	badge.Size = UDim2.fromOffset(0, 21)
	badge.AnchorPoint = Vector2.new(0, 1)
	badge.Position = UDim2.new(0, 3, 1, -3)
	badge.TextColor3 = Theme.textColors.strong
	local check = template:FindFirstChild("EquippedCheck") :: TextLabel?
	if check then
		check:SetAttribute("Em", nil)
		check.TextSize = 15
		check.Size = UDim2.fromOffset(21, 21)
	end

	-- Blank slots are decoration only. Keep them out of card selection and action links.
	local slots: { Frame } = {}
	local function updateSlots(free: number)
		for i = #slots, free + 1, -1 do
			slots[i]:Destroy()
			slots[i] = nil
		end
		for i = #slots + 1, free do
			local cell = Primitives.NewFrame("EmptySlot", scroll)
			cell.LayoutOrder = 1000 + i
			cell.Selectable = false
			cell.Active = false
			cell.BackgroundColor3 = Color3.fromRGB(150, 164, 196)
			cell.BackgroundTransparency = 0.94
			Theme.Corner(cell, Theme.radius.cell)
			Theme.Ring(cell, Color3.fromRGB(199, 211, 236), 1).Transparency = 0.78
			slots[i] = cell
		end
	end

	local function updateCanvas()
		scroll.CanvasSize = UDim2.fromOffset(
			0,
			math.ceil(layout.AbsoluteContentSize.Y / scale.Scale) + GridLayout.verticalPadding
		)
	end
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateCanvas)
	local function arrange(size: Vector2, phone: boolean): number
		local width = if phone then PhoneLayout.Split(size.X) else size.X * 0.61 - 8
		grid.Size = if phone then UDim2.new(0, width, 1, 0) else UDim2.new(0.61, -8, 1, 0)
		local columns, cell = GridLayout.Measure(
			Vector2.new(width, size.Y),
			phone,
			Gallery.Gamepad(),
			Input.PreferredInput == Enum.PreferredInput.Touch
		)
		layout.FillDirectionMaxCells = columns
		layout.CellSize = cell
		updateCanvas()
		return columns
	end
	return {
		Root = page,
		Template = template,
		Scroll = scroll,
		Arrange = arrange,
		UpdateSlots = updateSlots,
	}
end

return Gallery
