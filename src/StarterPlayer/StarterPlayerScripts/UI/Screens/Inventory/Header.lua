--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/Header

local Ui = script.Parent.Parent.Parent
local ButtonUtil = require(Ui.ButtonUtil)
local MenuState = require(Ui.State.MenuState)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local Primitives = require(Ui.Components.Panel.Primitives)
local Gallery = require(script.Parent.Gallery)
local PhoneLayout = require(script.Parent.PhoneLayout)

local Header = {}

function Header.Bind(
	panel: Panel.Panel,
	scale: UIScale,
	menuName: string
): (() -> (), { TextButton })
	local actions = panel.Header:WaitForChild("Actions") :: Frame
	local tabs = panel.Header:WaitForChild("Tabs") :: Frame
	local row = assert(tabs:FindFirstChildOfClass("UIListLayout"))
	local close = panel.CloseButton
	ButtonUtil.HookClick(close, function()
		if MenuState.GetActiveName() == menuName then
			MenuState.Close(menuName)
		end
	end)

	local ordered: { TextButton } = {}
	for _, tab in panel.Tabs do
		ordered[tab.LayoutOrder] = tab
		tab.NextSelectionUp = tab
		tab.NextSelectionDown = tab
	end
	close.NextSelectionRight = close
	close.NextSelectionUp = close
	close.NextSelectionLeft = close
	close.NextSelectionDown = close

	local hints = Primitives.NewLabel("Controls", actions)
	hints.Text = "A Select    B Back"
	hints.TextSize = 13
	hints.TextXAlignment = Enum.TextXAlignment.Right
	hints.Size = UDim2.fromOffset(190, 28)
	hints.LayoutOrder = 1

	-- Rebuild horizontal navigation only when the visible tabs change. Normal resizes
	-- must preserve links to the current page, preview or Inbox.
	local visible: { TextButton } = {}
	local function layout()
		local changed = false
		local count = 0
		for _, tab in ordered do
			if tab.Visible then
				count += 1
				changed = changed or visible[count] ~= tab
				visible[count] = tab
			end
		end
		if changed or #visible ~= count then
			while #visible > count do
				table.remove(visible)
			end
			for index, tab in visible do
				tab.NextSelectionLeft = visible[index - 1] or tab
				tab.NextSelectionRight = visible[index + 1] or close
			end
			close.NextSelectionLeft = visible[count] or close
			close.NextSelectionDown = visible[count] or close
			hints.Text = if count > 1
				then "A Select    B Back    LB/RB Tabs"
				else "A Select    B Back"
		end
		local camera = workspace.CurrentCamera
		local phone = camera ~= nil and Theme.IsPhone(camera.ViewportSize)
		local width = panel.Card.AbsoluteSize.X / scale.Scale
			- Theme.metric.headerPadLeft
			- Theme.metric.headerPadRight
		local size = if phone then PhoneLayout.control else Theme.metric.tabHeight
		close.Size = UDim2.fromOffset(size, size)
		-- Keep the X reachable even when the tab row has to shrink to icons.
		local inbox = actions:FindFirstChild("Inbox")
		local right = width - size - PhoneLayout.gap
		local help = actions:FindFirstChild("OpenGuide")
		if help and help:IsA("TextButton") and count > 0 then
			local last = visible[count]
			last.NextSelectionRight = if help.Visible then help else close
			close.NextSelectionLeft = if help.Visible then help else last
			help.NextSelectionLeft = last
			help.NextSelectionRight = close
			help.NextSelectionDown = last
			help.Size = close.Size
			if help.Visible then
				right -= size + 10
			end
		end
		if inbox and inbox:IsA("GuiButton") then
			inbox.Size = close.Size
			right -= size + 10
		end
		local showHints = not phone and Gallery.Gamepad()
		local hintSpace = hints.Size.X.Offset + PhoneLayout.gap
		tabs.Visible = count > 0
		if count == 0 then
			panel.TitleLabel.Visible = true
			local titleWidth = panel.TitleLabel.AbsoluteSize.X / scale.Scale
			hints.Visible = showHints and right - titleWidth >= hintSpace
			return
		end
		-- Preserve centered tabs where possible. Shift them before shrinking labels.
		panel.TitleLabel.Visible = (not phone or width >= 680) and (not inbox or width >= 520)
		local left = if panel.TitleLabel.Visible
			then math.max(98, panel.TitleLabel.AbsoluteSize.X / scale.Scale) + 16
			else 0
		local available = math.max(0, right - left)
		local gap = if available >= 500 then Theme.metric.tabGap else 4
		row.Padding = UDim.new(0, gap)
		local tabWidth = math.clamp(
			math.floor((available - gap * (count - 1)) / count),
			size,
			Theme.metric.tabWidth
		)
		local span = tabWidth * count + gap * (count - 1)
		local start = math.max(left, math.min((width - span) / 2, right - span))
		tabs.Position = UDim2.new(0, math.floor(start + span / 2), 0.5, 0)
		for _, tab in visible do
			tab.Size = UDim2.fromOffset(tabWidth, size)
			local label = tab:FindFirstChild("TabLabel") :: Frame
			local icon = label:FindFirstChild("Icon") :: ImageLabel?
			local title = label:FindFirstChild("Title") :: TextLabel
			if icon then
				icon.Visible = tabWidth >= 110 or tabWidth < 90
			end
			title.Visible = not icon or tabWidth >= 90
		end
		hints.Visible = showHints and right - start - span >= hintSpace
	end
	panel.Card:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	panel.TitleLabel:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	return layout, visible
end

return Header
