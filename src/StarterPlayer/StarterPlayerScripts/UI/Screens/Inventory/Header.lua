--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/Header

local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local Primitives = require(Ui.Components.Panel.Primitives)
local Gallery = require(script.Parent.Gallery)

local Header = {}

function Header.Bind(panel: Panel.Panel, scale: UIScale): () -> ()
	local actions = panel.Header:WaitForChild("Actions") :: Frame
	local tabs = panel.Header:WaitForChild("Tabs") :: Frame
	local row = assert(tabs:FindFirstChildOfClass("UIListLayout"))
	local count = 0
	for _, tab in panel.Tabs do
		count += 1
		tab.NextSelectionUp = tab
	end
	local hints = Primitives.NewLabel("Controls", actions)
	hints.Text = if count > 1 then "A Select    B Back    LB/RB Tabs" else "A Select    B Back"
	hints.TextSize = 13
	hints.TextXAlignment = Enum.TextXAlignment.Right
	hints.Size = UDim2.fromOffset(190, 28)
	hints.LayoutOrder = 1

	local function layout()
		local camera = workspace.CurrentCamera
		local phone = camera ~= nil and Theme.IsPhone(camera.ViewportSize)
		local width = panel.Card.AbsoluteSize.X / scale.Scale
			- Theme.metric.headerPadLeft
			- Theme.metric.headerPadRight
		if count == 0 then
			tabs.Visible = false
			panel.TitleLabel.Visible = true
			hints.Visible = not phone and Gallery.Gamepad()
			return
		end
		-- Preserve centered tabs where possible. Shift them before shrinking labels.
		panel.TitleLabel.Visible = not phone or width >= 680
		local left = if panel.TitleLabel.Visible
			then math.max(98, panel.TitleLabel.AbsoluteSize.X / scale.Scale) + 16
			else 0
		local available = math.max(0, width - left)
		local gap = if available >= 500 then Theme.metric.tabGap else 4
		row.Padding = UDim.new(0, gap)
		local tabWidth = math.clamp(
			math.floor((available - gap * (count - 1)) / count),
			40,
			Theme.metric.tabWidth
		)
		local span = tabWidth * count + gap * (count - 1)
		local start = math.max(left, math.min((width - span) / 2, width - span))
		tabs.Position = UDim2.new(0, math.floor(start + span / 2), 0.5, 0)
		for _, tab in panel.Tabs do
			tab.Size = UDim2.fromOffset(tabWidth, if phone then 44 else Theme.metric.tabHeight)
			local label = tab:FindFirstChild("TabLabel") :: Frame
			local icon = label:FindFirstChild("Icon") :: ImageLabel
			local title = label:FindFirstChild("Title") :: TextLabel
			icon.Visible = tabWidth >= 110 or tabWidth < 90
			title.Visible = tabWidth >= 90
		end
		hints.Visible = not phone
			and Gallery.Gamepad()
			and width - start - span >= hints.Size.X.Offset + 10
	end
	panel.Card:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	panel.TitleLabel:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	return layout
end

return Header
