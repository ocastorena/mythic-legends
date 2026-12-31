--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/GuidePanel

local Players = game:GetService("Players")
local Fusion = require(game:GetService("ReplicatedStorage").Packages.Fusion)
local Guide = require(script.Parent.Parent.Parent.Controllers.Guide)
local GuideObjective = require(script.Parent.Parent.Parent.Controllers.GuideObjective)
local GuideMarker = require(script.Parent.Parent.Components.GuideMarker)
local GuideHighlight = require(script.Parent.Parent.Components.GuideHighlight)
local Countdown = require(script.Parent.Parent.Components.Countdown)
local Theme = require(script.Parent.Parent.Theme)
local ButtonUtil = require(script.Parent.Parent.ButtonUtil)
local ViewportUtil = require(script.Parent.Parent.ViewportUtil)
local ModalState = require(script.Parent.Parent.State.ModalState)
local Primitives = require(script.Parent.Parent.Components.Panel.Primitives)
local Controls = require(script.Parent.Parent.Components.Panel.Controls)

local function GuidePanel(
	scope: Fusion.Scope<typeof(Fusion)>,
	session: Guide.Session,
	toast: CanvasGroup
): ScreenGui
	local gui = scope:New("ScreenGui")({
		Name = "GuideGui",
		Enabled = false,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		ResetOnSpawn = false,
		DisplayOrder = Theme.layer.hud,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ClipToDeviceSafeArea = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}) :: ScreenGui

	local card = Primitives.NewFrame("Objective", gui)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.Position = UDim2.fromOffset(12, 10)
	Theme.Paint(card, Theme.surface.panel)
	Theme.Corner(card, Theme.radius.card)
	local metric = Theme.metric
	local control = metric.squareButton
	local list = Primitives.NewList(card, Enum.FillDirection.Vertical, 0)
	list.VerticalAlignment = Enum.VerticalAlignment.Top
	local header = Primitives.NewFrame("Header", card)
	header.Size = UDim2.new(1, 0, 0, metric.headerPadTop + control + metric.headerPadBottom)
	Theme.Padding(
		header,
		metric.headerPadTop,
		metric.headerPadRight,
		metric.headerPadBottom,
		metric.headerPadLeft
	)
	local toggle = Instance.new("TextButton")
	toggle.Name = "ToggleGuide"
	toggle.BackgroundTransparency = 1
	toggle.Text = ""
	toggle.Size = UDim2.new(1, -control - metric.cellGap, 1, 0)
	toggle.Parent = header
	local dismiss = Controls.CloseButton(header)
	dismiss.Name = "DismissGuide"
	dismiss.Position = UDim2.new(1, -control, 0, 0)
	dismiss.Size = UDim2.fromOffset(control, control)
	toggle.NextSelectionRight = dismiss
	dismiss.NextSelectionLeft = toggle
	local symbol = Primitives.NewLabel("Indicator", toggle)
	symbol.Text = "−"
	symbol.Size = dismiss.Size
	symbol.Position = dismiss.Position
	symbol.TextSize = 23
	Theme.Paint(symbol, Theme.surface.chip)
	Theme.Pill(symbol)
	symbol.TextXAlignment = Enum.TextXAlignment.Center
	local icon = Instance.new("ImageLabel")
	icon.Name = "ObjectiveIcon"
	icon.Size = UDim2.fromOffset(metric.tabIconSize, metric.tabIconSize)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.fromScale(0, 0.5)
	icon.BackgroundTransparency = 1
	icon.Parent = toggle
	local title = Primitives.NewLabel("Title", toggle)
	local indent = metric.tabIconSize + metric.tabIconGap
	title.Position = UDim2.fromOffset(indent, 0)
	title.Size = UDim2.new(1, -indent - control - metric.tabIconGap, 1, 0)
	title.TextScaled = true
	local size = Instance.new("UITextSizeConstraint")
	size.Parent = title

	local copy = Primitives.NewFrame("Instructions", card)
	copy.LayoutOrder = 1
	copy.Size = UDim2.fromScale(1, 0)
	copy.AutomaticSize = Enum.AutomaticSize.Y
	Theme.Padding(copy, metric.bodyPadTop, metric.bodyPad, metric.bodyPad, metric.bodyPad)
	Primitives.NewList(copy, Enum.FillDirection.Vertical, 6)
	local function line(name: string, order: number): TextLabel
		local label = Primitives.NewLabel(name, copy)
		label.LayoutOrder = order
		label.Size = UDim2.fromScale(1, 0)
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.TextWrapped = true
		return label
	end
	local body = line("Action", 1)
	body.FontFace = Theme.font.bold
	body.TextColor3 = Theme.textColors.body
	local detail = line("Progress", 2)
	Theme.Paint(detail, Theme.surface.chip)
	Theme.Corner(detail, Theme.radius.cell)
	Theme.Padding(detail, 5, 10, 5, 10)

	table.insert(
		scope,
		ViewportUtil.Observe(gui, function(viewport)
			local root = Theme.Root(viewport)
			card.Size = UDim2.fromOffset(math.min(viewport.X - 30, math.round(root * 26)), 0)
			size.MaxTextSize = math.round(Theme.Text(Theme.em.panelTitleLarge, root))
			body.TextSize = Theme.Text(Theme.em.body, root) * Theme.menuTextScale
			detail.TextSize = Theme.Text(Theme.em.sectionLabel, root) * Theme.menuTextScale
		end)
	)
	ButtonUtil.HookClick(toggle, function()
		copy.Visible = not copy.Visible
		symbol.Text = if copy.Visible then "−" else "+"
	end)
	ButtonUtil.HookClick(dismiss, function()
		session.SetDismissed(true)
	end)

	local setMarker = GuideMarker.Mount(scope, gui, card)
	local setHint = GuideHighlight.Mount(scope, card)
	local current: GuideObjective.Objective? = nil
	local countdown = Countdown.new(detail)
	table.insert(scope, countdown.Stop)
	local function visibility()
		gui.Enabled = current ~= nil and not ModalState.AnyOpen() and not toast.Visible
		setMarker(if gui.Enabled and current then current.destination else nil)
		setHint(if current and not toast.Visible then current.hint else nil)
	end
	table.insert(scope, ModalState.OnChanged(visibility))
	table.insert(scope, toast:GetPropertyChangedSignal("Visible"):Connect(visibility))
	session.Bind(function(objective)
		countdown.Stop()
		current = objective
		visibility()
		if not objective then
			copy.Visible = true
			symbol.Text = "−"
			return
		end
		local visual = Theme.Element(objective.element)
		icon.Image = if visual then visual.image else "rbxassetid://15909461117"
		icon.ImageColor3 = if visual then Color3.new(1, 1, 1) else Theme.accent.gold
		title.Text = objective.title
		body.Text = objective.body
		detail.TextColor3 = if visual then visual.tint else Theme.accent.gold
		detail.Text = objective.detail or ""
		detail.Visible = objective.readyAt ~= nil
			or objective.refreshAt ~= nil
			or objective.detail ~= nil
		if objective.readyAt then
			countdown.Start(objective.readyAt, "Next Material · ", "Updating Shrine…")
		elseif objective.refreshAt then
			countdown.Start(objective.refreshAt, "Shop refresh · ", "Checking stock…")
		end
	end)
	return gui
end

return GuidePanel
