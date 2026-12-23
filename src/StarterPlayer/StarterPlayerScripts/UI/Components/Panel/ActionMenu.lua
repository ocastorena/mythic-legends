--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Components/Panel/ActionMenu

local ViewportUtil = require(script.Parent.Parent.Parent.ViewportUtil)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Primitives = require(script.Parent.Primitives)

local ActionMenu = {}

local metric = Theme.metric
local radius = Theme.radius
local surfaces = Theme.surface
local em = Theme.em

export type Item = {
	id: string,
	label: string,
	icon: string?,
	iconColor: Color3?,
	enabled: boolean?,
}

export type Config = {
	parent: ScreenGui,
	anchor: GuiButton,
	name: string,
	root: number,
	items: { Item },
}

function ActionMenu.Create(config: Config)
	-- Keep the menu outside the scrolling and clipped parts of the inventory.
	local layer = Primitives.NewFrame(config.name, config.parent)
	layer.Size = UDim2.fromScale(1, 1)
	layer.Visible = false
	layer.ZIndex = 10

	local outside = Instance.new("TextButton")
	outside.Name = "Dismiss"
	outside.Size = UDim2.fromScale(1, 1)
	outside.BackgroundTransparency = 1
	outside.Text = ""
	outside.Selectable = false
	outside.Parent = layer

	local popup = Primitives.NewFrame("Dropdown", layer)
	popup.AnchorPoint = Vector2.new(1, 1)
	popup.ZIndex = 2
	local shadow = Primitives.NewFrame("Shadow", popup)
	shadow.Position = UDim2.fromOffset(0, 3)
	shadow.Size = UDim2.fromScale(1, 1)
	shadow.BackgroundColor3 = surfaces.scrim.color
	shadow.BackgroundTransparency = 0.45
	Theme.Corner(shadow, radius.button)

	local card = Primitives.NewFrame("Options", popup)
	card.Active = true
	card.Size = UDim2.fromScale(1, 1)
	card.ZIndex = 2
	card.BackgroundColor3 = surfaces.modal.color
	card.BackgroundTransparency = 0
	Theme.Corner(card, radius.button)
	Theme.Ring(card, Theme.textColors.strong, 1).Transparency = 0.72
	local padding = metric.actionMenuPadding
	Theme.Padding(card, padding, padding, padding, padding)
	Primitives.NewList(card, Enum.FillDirection.Vertical, metric.actionMenuGap)

	local anchor = config.anchor
	local labels: { TextLabel } = {}
	local height = 2 * padding
		+ #config.items * metric.actionMenuItemHeight
		+ (#config.items - 1) * metric.actionMenuGap
	local function position()
		if not layer.Visible then
			return
		end
		-- Both positions are in screen pixels, including any scale on the inventory card.
		local origin = anchor.AbsolutePosition - layer.AbsolutePosition
		local edge = metric.actionMenuOffset
		local bounds = layer.AbsoluteSize
		local width = metric.actionMenuMinWidth
		for i, label in labels do
			local icon = if config.items[i].icon then metric.actionMenuIconSize + 10 else 0
			width = math.max(width, math.ceil(label.TextBounds.X) + icon + 4 * padding)
		end
		width = math.min(width, math.max(0, bounds.X - 2 * edge))
		local right =
			math.max(width + edge, math.min(origin.X + anchor.AbsoluteSize.X, bounds.X - edge))
		local bottom = math.max(height + edge, math.min(origin.Y, bounds.Y) - edge)
		popup.Size = UDim2.fromOffset(width, height)
		popup.Position = UDim2.fromOffset(right, bottom)
	end

	local options: { [string]: TextButton } = {}
	for index, item in ipairs(config.items) do
		local enabled = item.enabled ~= false
		local button = Instance.new("TextButton")
		button.Name = item.id
		button.Size = UDim2.new(1, 0, 0, metric.actionMenuItemHeight)
		button.AutoButtonColor = false
		button.Active = enabled
		button.Selectable = enabled
		button.BorderSizePixel = 0
		button.BackgroundColor3 = surfaces.chipStrong.color
		button.BackgroundTransparency = 1
		button.Text = ""
		button.LayoutOrder = index
		button.ZIndex = 21
		button.Parent = card
		Theme.Corner(button, radius.buttonSmall)

		local row = Primitives.NewFrame("Content", button)
		row.Size = UDim2.fromScale(1, 1)
		row.ZIndex = 22
		Theme.Padding(row, 0, padding, 0, padding)
		local rowLayout = Primitives.NewList(row, Enum.FillDirection.Horizontal, 10)
		rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center

		if item.icon then
			local icon = Instance.new("ImageLabel")
			icon.Name = "Icon"
			icon.Size = UDim2.fromOffset(metric.actionMenuIconSize, metric.actionMenuIconSize)
			icon.BackgroundTransparency = 1
			icon.BorderSizePixel = 0
			icon.Image = item.icon
			icon.ImageColor3 = item.iconColor or Theme.textColors.strong
			icon.ImageTransparency = if enabled then 0 else Theme.textColors.dimTransparency
			icon.ScaleType = Enum.ScaleType.Fit
			icon.LayoutOrder = 1
			icon.ZIndex = 22
			icon.Parent = row
		end

		local label = Primitives.NewLabel("Label", row)
		label.Size = UDim2.new(1, if item.icon then -(metric.actionMenuIconSize + 10) else 0, 1, 0)
		labels[index] = label
		label:GetPropertyChangedSignal("TextBounds"):Connect(position)
		if not item.icon then
			label.TextXAlignment = Enum.TextXAlignment.Center
		end
		label.FontFace = Theme.font.bold
		label.Text = item.label
		label.TextColor3 = if enabled then Theme.textColors.strong else Theme.textColors.dim
		label.TextTransparency = if enabled then 0 else Theme.textColors.dimTransparency
		label.LayoutOrder = 2
		label.ZIndex = 22
		Primitives.SetText(label, em.body, config.root)

		if enabled then
			button.MouseEnter:Connect(function()
				button.BackgroundTransparency = surfaces.chipStrong.transparency
			end)
			button.MouseLeave:Connect(function()
				button.BackgroundTransparency = 1
			end)
		end

		options[item.id] = button
	end

	anchor:GetPropertyChangedSignal("AbsolutePosition"):Connect(position)
	anchor:GetPropertyChangedSignal("AbsoluteSize"):Connect(position)
	layer:GetPropertyChangedSignal("AbsoluteSize"):Connect(position)
	ViewportUtil.Observe(layer, function(viewport)
		Primitives.RescaleText(card, Theme.Root(viewport))
	end)
	return {
		Root = layer,
		Outside = outside,
		Options = options,
		Open = function()
			layer.Visible = true
			position()
		end,
		Close = function()
			layer.Visible = false
		end,
	}
end

return ActionMenu
