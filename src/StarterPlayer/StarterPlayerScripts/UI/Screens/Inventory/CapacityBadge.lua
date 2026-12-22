--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/CapacityBadge

local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local Primitives = require(Ui.Components.Panel.Primitives)
local Gallery = require(script.Parent.Gallery)

local CapacityBadge = {}
local warning = Color3.fromHex("ff852e")
local full = Color3.fromHex("ff6675")

function CapacityBadge.Create(panel: Panel.Panel, scale: UIScale, data: Types.LocalDataApi)
	local identity = panel.Header:WaitForChild("Identity") :: Frame
	local actions = panel.Header:WaitForChild("Actions") :: Frame
	local tabs = panel.Header:WaitForChild("Tabs") :: Frame
	local row = assert(tabs:FindFirstChildOfClass("UIListLayout"))
	local badge = Primitives.NewLabel("Capacity", identity)
	badge.LayoutOrder = 3
	badge.Size = UDim2.fromOffset(68, 28)
	badge.TextXAlignment = Enum.TextXAlignment.Center
	badge.TextSize = 16
	badge.Text = ""
	badge.FontFace = Theme.font.heavy
	badge.BackgroundTransparency = 0.84
	Theme.Pill(badge)
	local border = Theme.Ring(badge, Theme.accent.gold, 1)
	border.Transparency = 0.48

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
		local key = string.lower(tab.Name)
		local icon = tab:FindFirstChild("Icon", true) :: ImageLabel
		local color = icon.ImageColor3
		if tab == panel.Tabs.Consumables then
			-- Retained consumables have quantities but no configured capacity.
			local count = 0
			for _, item in data.Peek(key) or {} do
				if type(item) == "table" then
					local quantity = item.quantity or item.total
					count += if type(quantity) == "number" then quantity else 1
				end
			end
			badge.Text = if count == 1 then "1 item" else `{count} items`
		else
			local capacities = data.Peek("inventoryCapacity")
			local usage = capacities and capacities[key]
			badge.Text = if usage then `{usage.used}/{usage.limit}` else "…"
			if usage and usage.used >= usage.limit then
				color = full
			elseif usage and usage.used * 5 >= usage.limit * 4 then
				color = warning
			end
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
		if badge.Parent ~= parent then
			badge.Parent = parent
		end
		-- Preserve centered tabs where possible. Shift them before shrinking labels.
		panel.TitleLabel.Visible = not phone or width >= 680
		local titleWidth = if panel.TitleLabel.Visible
			then math.max(98, panel.TitleLabel.AbsoluteSize.X / scale.Scale) + 10
			else 0
		local left = titleWidth + (if phone then 0 else 68) + 6
		local right = 52 + (if phone then 78 else 0)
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
	return { Update = update, Layout = layout }
end

return CapacityBadge
