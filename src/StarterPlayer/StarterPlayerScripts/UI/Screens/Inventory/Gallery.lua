--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/Gallery
-- Card geometry belongs to the viewport, never the item count or selected category.

local GuiService = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local Ui = script.Parent.Parent.Parent
local Panel = require(Ui.Components.Panel)
local Primitives = require(Ui.Components.Panel.Primitives)
local Theme = require(Ui.Theme)

local PhoneLayout = require(script.Parent.PhoneLayout)
local Gallery = {}
export type View = {
	Root: CanvasGroup,
	Template: ImageButton,
	Scroll: ScrollingFrame,
	Arrange: (Vector2, boolean) -> number,
}

function Gallery.Gamepad(): boolean
	return Input.PreferredInput == Enum.PreferredInput.Gamepad or GuiService:IsTenFootInterface()
end

function Gallery.Phone(size: Vector2): boolean
	local camera = workspace.CurrentCamera
	return size.Y < 300 or size.X < 700 or (camera ~= nil and Theme.IsPhone(camera.ViewportSize))
end

-- Mythlings and Equipment keep the same vertical composition in the side column and modal.
function Gallery.LayoutDetails(
	phone: boolean,
	root: Frame,
	hero: Frame,
	body: Frame,
	info: TextButton,
	title: TextLabel,
	element: TextLabel,
	rarity: TextLabel
)
	root.Position = if phone then UDim2.new() else UDim2.new(0.61, 8, 0, 0)
	root.Size = if phone then UDim2.fromScale(1, 1) else UDim2.new(0.39, -8, 1, 0)
	-- Stack Info below Close to keep the center of a narrow preview clear for art.
	local margin = PhoneLayout.control + PhoneLayout.edge
	info.Position = if phone then UDim2.new(1, -margin, 1, -margin) else UDim2.new(1, -52, 0, 8)
	info.TextSize = if phone then 19 else 14
	local height = 193
	if phone then
		local screen = root:FindFirstAncestorWhichIsA("ScreenGui")
		height = PhoneLayout.Details(if screen then screen.AbsoluteSize else Vector2.zero).body
	end
	hero.Size = UDim2.new(1, 0, 1, -height - (if phone then PhoneLayout.gap else 14))
	body.Position = UDim2.new(0, 0, 1, -height)
	body.Size = UDim2.new(1, 0, 0, height)
	title.Position = UDim2.fromOffset(if phone then 11 else 15, if phone then 3 else 12)
	title.Size = UDim2.new(1, if phone then -149 else -72, 0, if phone then 28 else 32)
	element.Position = UDim2.fromOffset(if phone then 12 else 16, if phone then 29 else 46)
	rarity.Position = UDim2.new(0, if phone then 12 else 16, 1, if phone then -26 else -37)
	rarity.Size = UDim2.new(0.5, 0, 0, if phone then 21 else 24)
end

-- A controller can leave the grid for an action without ever pressing A on the
-- card. Keep the preview and action target in sync for both native and mapped input.
function Gallery.BindFocus(gallery: View, card: GuiButton, selectCard: () -> ())
	local scroll = gallery.Scroll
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
			local margin = 5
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
	scroll.Size = UDim2.fromScale(1, 1)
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

	local function updateCanvas()
		scroll.CanvasSize =
			UDim2.fromOffset(0, math.ceil(layout.AbsoluteContentSize.Y / scale.Scale) + 12)
	end
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateCanvas)
	local function arrange(size: Vector2, phone: boolean): number
		grid.Size = if phone then UDim2.fromScale(1, 1) else UDim2.new(0.61, -8, 1, 0)
		local width = if phone then size.X else size.X * 0.61 - 8
		local columns = if phone
			then 5
			elseif Gallery.Gamepad() then 4
			else math.clamp(math.floor(width / 114), 4, 6)
		local side = math.max(46, math.floor((width - 18 - 10 * (columns - 1)) / columns))
		layout.FillDirectionMaxCells = columns
		layout.CellSize = UDim2.fromOffset(
			side,
			if phone then math.min(side, math.max(82, math.floor((size.Y - 22) / 2))) else side
		)
		updateCanvas()
		return columns
	end
	return {
		Root = page,
		Template = template,
		Scroll = scroll,
		Arrange = arrange,
	}
end

return Gallery
