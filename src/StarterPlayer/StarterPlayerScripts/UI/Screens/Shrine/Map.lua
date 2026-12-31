--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine/Map
-- Keep the hit targets in the same coordinate space as the authored Shrine preview.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Ui = script.Parent.Parent.Parent
local Inventory = script.Parent.Parent.Inventory
local Gallery = require(Inventory.Gallery)
local PhoneLayout = require(Inventory.PhoneLayout)
local MythlingDetails = require(Inventory.MythlingDetails)
local number = require(Inventory.MaterialDetails).Number
local Panel = require(Ui.Components.Panel)
local Primitives = require(Ui.Components.Panel.Primitives)
local ElementIcon = require(Ui.Components.ElementIcon)
local ButtonUtil = require(Ui.ButtonUtil)
local Thumbnail = require(Ui.MythlingThumbnailUtil)
local Theme = require(Ui.Theme)
local ShrinePreview = require(script.Parent.Parent.ShrinePreview)
local Details = require(script.Parent.Details)

local Map = {}
export type Handle = {
	Root: Frame,
	Basin: ImageButton,
	Slots: { ImageButton },
	Update: (Shared.ShrineView, Details.Selection, GuiObject?) -> ImageButton,
}
local POSITIONS = {
	Vector2.new(0.23, 0.31),
	Vector2.new(0.79, 0.31),
	Vector2.new(0.51, 0.19),
}
local gold = Theme.accent.gold

local function label(parent: GuiObject, name: string, maximum: number)
	local text = Primitives.NewLabel(name, parent)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.FontFace = Theme.font.heavy
	text.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maximum
	limit.Parent = text
	return text
end

local function slot(parent: Frame, id: number, root: number)
	local card =
		Panel.CreateCellTemplate({ parent = parent, root = root, level = true, check = true })
	card.Name = `MythlingSlot{id}`
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	local portrait = card:FindFirstChild("2dPreview") :: ImageLabel
	portrait.Position = UDim2.fromScale(0.5, 0.39)
	portrait.Size = UDim2.fromScale(0.9, 0.72)
	local check = card:FindFirstChild("EquippedCheck") :: TextLabel
	check.Position = UDim2.new(1, 3, 0, -3)
	check.BackgroundColor3 = Theme.tabIcon.consumables
	local level = card:FindFirstChild("LevelBadge") :: TextLabel
	level.AutomaticSize = Enum.AutomaticSize.None
	level.BackgroundTransparency = 1
	level.Position = UDim2.new(0, 0, 1, -2)
	level.Size = UDim2.fromScale(1, 0.24)
	level.TextScaled = true
	level.FontFace = Theme.font.heavy
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 16
	limit.Parent = level
	local plus = Primitives.NewFrame("Add", card)
	plus.Size = UDim2.fromScale(1, 1)
	for _, rotation in { 0, 90 } do
		local bar = Primitives.NewFrame("Bar", plus)
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.fromScale(0.4, 0.064)
		bar.Rotation = rotation
		bar.BackgroundColor3 = gold
		bar.BackgroundTransparency = 0
		Theme.Pill(bar)
	end

	local assigned = label(card, "Assignment", 15)
	assigned.Text = "Assigned"
	assigned.Size = UDim2.fromScale(0.9, 1)
	assigned.Position = UDim2.fromScale(0.05, 0)
	local shownForm: string? = nil
	return card,
		function(data: Shared.ShrineSlotView, element: Shared.Element)
			local worker = data.worker
			assigned.Visible = data.unavailableWorkerId ~= nil
			plus.Visible = not worker and not assigned.Visible
			portrait.Visible = worker ~= nil
			check.Visible = not plus.Visible
			level.Visible = worker ~= nil
			if worker then
				level.Text = `Lv. {worker.level}`
				if worker.formId ~= shownForm then
					shownForm = worker.formId
					if not Thumbnail.Render(portrait, MythlingDetails.Portrait(worker.formId)) then
						ElementIcon.Set(portrait, element)
					end
				end
			end
		end
end

local function basin(parent: Frame)
	local card = Instance.new("ImageButton")
	card.Name = "Basin"
	card.Image = ""
	card.AutoButtonColor = false
	card.BorderSizePixel = 0
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Parent = parent
	Theme.Corner(card, Theme.radius.button)
	local icon = ElementIcon.Create(card)
	icon.Size = UDim2.fromScale(0.30, 0.7)
	icon.Position = UDim2.fromScale(0.08, 0.15)
	local count = label(card, "Stored", 18)
	count.TextColor3 = gold
	count.Size = UDim2.fromScale(0.55, 0.4)
	count.Position = UDim2.fromScale(0.37, 0.10)
	local ready = label(card, "Status", 14)
	ready.Text = "ready"
	ready.Size = UDim2.fromScale(0.55, 0.32)
	ready.Position = UDim2.fromScale(0.37, 0.51)
	return card,
		function(view: Shared.ShrineView)
			ElementIcon.Set(icon, view.element)
			count.Text = number(view.stored)
		end
end

local function highlight(card: ImageButton, selected: boolean, normal: Color3)
	Theme.Paint(card, if selected then Theme.surface.cellSelected else Theme.surface.cell)
	Theme.Ring(card, if selected then gold else normal, if selected then 3 else 1.5)
end

function Map.Create(
	panel: Panel.Panel,
	scale: UIScale,
	choose: (Details.Selection, boolean) -> ()
): Handle
	local content = panel.Content
	local map = Primitives.NewFrame("ShrineMap", content)
	map.Visible = false
	map.BackgroundTransparency = 0
	map.BackgroundColor3 = Color3.new(1, 1, 1)
	Theme.Corner(map, Theme.radius.hero)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Parent = map

	local art = ElementIcon.Create(map)
	art.Name = "ShrinePreview"
	art.Visible = true
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.465)

	-- A separate surface above the non-interactive viewport also catches taps on the model.
	local surface = Instance.new("ImageButton")
	surface.Name = "ShowShrine"
	surface.Image = ""
	surface.AutoButtonColor = false
	surface.BackgroundTransparency = 1
	surface.Size = UDim2.fromScale(1, 1)
	surface.ZIndex = 2
	surface.Parent = map
	local markers = Primitives.NewFrame("Cards", map)
	markers.AnchorPoint = Vector2.new(0.5, 0.5)
	markers.Position = UDim2.fromScale(0.5, 0.5)
	markers.ZIndex = 3

	local function bind(button: ImageButton, target: Details.Selection)
		button.SelectionGained:Connect(function()
			if GuiService.SelectedObject == button and Gallery.Gamepad() then
				choose(target, false)
			end
		end)
		ButtonUtil.HookClick(button, function()
			choose(target, true)
		end)
	end
	bind(surface, "Shrine")
	local output, showOutput = basin(markers)
	bind(output, "Basin")
	local cards: { ImageButton } = {}
	local draw: { (Shared.ShrineSlotView, Shared.Element) -> () } = {}
	for id in POSITIONS do
		local card, show = slot(markers, id, panel.rootScale)
		cards[id] = card
		draw[id] = show
		bind(card, id)
	end

	local function layout()
		local size = content.AbsoluteSize / scale.Scale
		local width = if Gallery.Phone(size)
			then PhoneLayout.Split(size.X)
			else math.floor(size.X * 0.61) - 8
		map.Size = UDim2.new(0, width, 1, 0)
		local edge = math.max(0, math.min(width, size.Y))
		local side = math.clamp(math.round(edge * 0.21), 44, 96)
		local span = math.min(width, math.max(edge, side * 4))
		markers.Size = UDim2.fromOffset(span, edge)
		-- The preview camera leaves space around the mesh for angled thumbnails.
		art.Size = UDim2.fromOffset(edge * 1.13, edge * 1.13)
		local narrow = span < 166
		for id, card in cards do
			local point = POSITIONS[id]
			local x = if narrow and id ~= 3 then (if id == 1 then 0.26 else 0.74) else point.X
			local y = if narrow and id == 3 then 0.15 elseif narrow then 0.48 else point.Y
			card.Size = UDim2.fromOffset(side, side)
			card.Position = UDim2.fromScale(x, y)
		end
		output.Size =
			UDim2.fromOffset(math.clamp(edge * 0.36, 96, 142), math.clamp(edge * 0.145, 44, 60))
		output.Position = UDim2.fromScale(0.48, if narrow then 0.82 else 0.63)
	end
	content:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	scale:GetPropertyChangedSignal("Scale"):Connect(layout)
	layout()

	local function update(
		view: Shared.ShrineView,
		selection: Details.Selection,
		destination: GuiObject?
	)
		ShrinePreview(art, view.shrineId)
		local night = Theme.surface.scrim.color
		local visual = Theme.Element(view.element)
		gradient.Color =
			ColorSequence.new(night:Lerp(if visual then visual.shadow else gold, 0.38), night)
		showOutput(view)
		highlight(output, selection == "Basin", gold:Lerp(night, 0.42))
		for id, card in cards do
			local data = view.slots[id]
			card.Visible = data ~= nil
			if data then
				draw[id](data, view.element)
				highlight(
					card,
					selection == id,
					if data.worker or data.unavailableWorkerId
						then Theme.tabIcon.consumables
						else Theme.textColors.dim
				)
			end
		end
		local left = cards[1]
		local right = if cards[2].Visible then cards[2] else nil
		local top = if cards[3].Visible then cards[3] else nil
		surface.NextSelectionLeft = left
		surface.NextSelectionDown = left
		surface.NextSelectionUp = top or panel.CloseButton
		surface.NextSelectionRight = destination or surface
		left.NextSelectionLeft = surface
		left.NextSelectionRight = right or destination or left
		left.NextSelectionUp = top or surface
		left.NextSelectionDown = output
		if right then
			right.NextSelectionLeft = left
			right.NextSelectionRight = destination or right
			right.NextSelectionUp = top or surface
			right.NextSelectionDown = output
		end
		if top then
			top.NextSelectionUp = panel.CloseButton
			top.NextSelectionDown = output
			top.NextSelectionLeft = left
			top.NextSelectionRight = right or top
		end
		output.NextSelectionLeft = surface
		output.NextSelectionRight = destination or output
		output.NextSelectionUp = left
		output.NextSelectionDown = output
		map.Visible = true
		return if type(selection) == "number"
			then cards[selection]
			elseif selection == "Basin" then output
			else surface
	end
	return { Root = map, Basin = output, Slots = cards, Update = update }
end

return table.freeze(Map)
