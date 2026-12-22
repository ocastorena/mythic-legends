--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/CapacityBadge

local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local Primitives = require(Ui.Components.Panel.Primitives)
local Gallery = require(script.Parent.Gallery)

local Info = require(script.Parent.CapacityInfo)
local CapacityPopup = require(script.Parent.CapacityPopup)
local ButtonUtil = require(Ui.ButtonUtil)
local GuiService = game:GetService("GuiService")
local CapacityBadge = {}
local warning = Color3.fromHex("ff852e")
local full = Color3.fromHex("ff6675")

function CapacityBadge.Create(
	gui: ScreenGui,
	panel: Panel.Panel,
	scale: UIScale,
	data: Types.LocalDataApi,
	assignedCount: () -> number
)
	local identity = panel.Header:WaitForChild("Identity") :: Frame
	local actions = panel.Header:WaitForChild("Actions") :: Frame
	local tabs = panel.Header:WaitForChild("Tabs") :: Frame
	local row = assert(tabs:FindFirstChildOfClass("UIListLayout"))
	local button = Instance.new("TextButton")
	button.Name = "CapacityButton"
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromOffset(76, 44)
	button.LayoutOrder = 3
	button.Parent = identity
	local badge = Primitives.NewLabel("Capacity", button)
	badge.Position = UDim2.fromOffset(0, 6)
	badge.Size = UDim2.fromOffset(76, 32)
	badge.TextXAlignment = Enum.TextXAlignment.Center
	badge.TextSize = 16
	badge.Text = ""
	badge.FontFace = Theme.font.heavy
	badge.BackgroundTransparency = 0.84
	Theme.Pill(badge)
	local border = Theme.Ring(badge, Theme.accent.gold, 1)
	border.Transparency = 0.48

	local alert = Primitives.NewLabel("Warning", button)
	alert.Size = UDim2.fromOffset(18, 18)
	alert.Text = "!"
	alert.FontFace = Theme.font.heavy
	alert.TextSize = 16
	alert.TextXAlignment = Enum.TextXAlignment.Center
	alert.BackgroundColor3 = full
	alert.BackgroundTransparency = 0
	alert.TextColor3 = Theme.ink.onGold
	alert.Visible = false
	Theme.Pill(alert)
	local padding = Instance.new("UIPadding")
	padding.Parent = badge
	alert.Position = UDim2.fromOffset(5, 13)
	local popup = CapacityPopup.Create(gui, panel, data, button, assignedCount)
	local current: TextButton? = nil
	for _, tab in panel.Tabs do
		tab.NextSelectionUp = button
	end
	local hints = Primitives.NewLabel("Controls", actions)
	hints.Text = "A Select    B Close    LB/RB Tabs"
	hints.TextSize = 13
	hints.TextXAlignment = Enum.TextXAlignment.Right
	hints.Size = UDim2.fromOffset(190, 28)
	hints.LayoutOrder = 1

	local function update(tab: TextButton?)
		if not tab then
			return
		end
		current = tab
		button.NextSelectionDown = tab
		local key = string.lower(tab.Name)
		local icon = tab:FindFirstChild("Icon", true) :: ImageLabel
		local color = icon.ImageColor3
		local atLimit = false
		if tab == panel.Tabs.Consumables then
			local count = Info.Potions(data.Peek(key))
			badge.Text = if count == 1 then "1 item" else `{count} items`
		else
			local capacities = data.Peek("inventoryCapacity")
			local usage = capacities and capacities[key]
			badge.Text = if usage then `{usage.used}/{usage.limit}` else "…"
			if usage and usage.used >= usage.limit then
				color = full
				atLimit = true
			elseif usage and usage.used * 5 >= usage.limit * 4 then
				color = warning
			end
		end
		alert.Visible = atLimit
		padding.PaddingLeft = UDim.new(0, if atLimit then 21 else 0)
		badge.TextSize = if #badge.Text > 8 then 14 else 16
		if popup.Root.Visible then
			popup.Update(tab, color)
		end
		badge.TextColor3 = color
		badge.BackgroundColor3 = color
		border.Color = color
	end

	local function layout()
		local camera = workspace.CurrentCamera
		local phone = camera ~= nil and Theme.IsPhone(camera.ViewportSize)
		local width = panel.Card.AbsoluteSize.X / scale.Scale
			- Theme.metric.headerPadLeft
			- Theme.metric.headerPadRight
		local parent = if phone then actions else identity
		if button.Parent ~= parent then
			button.Parent = parent
		end
		-- Preserve centered tabs where possible. Shift them before shrinking labels.
		panel.TitleLabel.Visible = not phone or width >= 680
		local titleWidth = if panel.TitleLabel.Visible
			then math.max(98, panel.TitleLabel.AbsoluteSize.X / scale.Scale) + 10
			else 0
		local left = titleWidth + (if phone then 0 else 76) + 6
		local right = 52 + (if phone then 86 else 0)
		local available = math.max(0, width - left - right)
		local gap = if available >= 500 then Theme.metric.tabGap else 4
		row.Padding = UDim.new(0, gap)
		local count = if panel.Tabs.Consumables.Visible then 4 else 3
		local tabWidth = math.clamp(
			math.floor((available - gap * (count - 1)) / count),
			40,
			Theme.metric.tabWidth
		)
		local span = tabWidth * count + gap * (count - 1)
		local start = math.max(left, math.min((width - span) / 2, width - right - span))
		tabs.Position = UDim2.new(0, math.floor(start + span / 2), 0.5, 0)
		for _, tab in panel.Tabs do
			tab.Size = UDim2.fromOffset(tabWidth, if phone then 44 else Theme.metric.tabHeight)
			local label = tab:FindFirstChild("TabLabel") :: Frame
			local icon = label:FindFirstChild("Icon") :: ImageLabel
			local title = label:FindFirstChild("Title") :: TextLabel
			icon.Visible = tabWidth >= 110 or tabWidth < 90
			title.Visible = tabWidth >= 90
		end
		hints.Visible = not phone and Gallery.Gamepad() and width - start - span >= 250
	end
	panel.Card:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	panel.TitleLabel:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	local function open()
		if current then
			popup.Update(current, badge.TextColor3)
			popup.Open()
		end
	end
	ButtonUtil.HookClick(button, open)
	local function handle(key: Enum.KeyCode, mapped: boolean): boolean
		if popup.Root.Visible then
			if
				key == Enum.KeyCode.ButtonB
				or key == Enum.KeyCode.Backspace
				or (mapped and (key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.Return))
			then
				popup.Close()
			end
			return true
		end
		if not mapped or not current then
			return false
		end
		local focused = GuiService.SelectedObject
		if focused == current and (key == Enum.KeyCode.DPadUp or key == Enum.KeyCode.Up) then
			GuiService.SelectedObject = button
			return true
		end
		if focused == button then
			if key == Enum.KeyCode.DPadDown or key == Enum.KeyCode.Down then
				GuiService.SelectedObject = current
				return true
			elseif key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.Return then
				open()
				return true
			end
		end
		return false
	end
	return { Update = update, Layout = layout, Popup = popup, Handle = handle }
end

return CapacityBadge
