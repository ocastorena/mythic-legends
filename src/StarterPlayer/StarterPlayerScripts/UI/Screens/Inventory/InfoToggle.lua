--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/InfoToggle

local Ui = script.Parent.Parent.Parent
local Primitives = require(Ui.Components.Panel.Primitives)
local Theme = require(Ui.Theme)

local InfoToggle = {}

-- Only the middle of the details column changes. The preview and footer keep their
-- size, focus targets and action handlers on every screen.
function InfoToggle.Create(button: TextButton, stats: GuiObject, accent: Color3)
	local panel = Primitives.NewFrame("Information", stats.Parent)
	panel.Size = stats.Size
	panel.LayoutOrder = stats.LayoutOrder
	if stats:FindFirstChildOfClass("UIFlexItem") then
		Primitives.FlexFill(panel)
	end
	Theme.Paint(panel, Theme.surface.chip)
	Theme.Corner(panel, 10)
	panel.Visible = false

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Description"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = accent
	scroll.Parent = panel

	local text = Primitives.NewLabel("Body", scroll)
	-- AutomaticSize can measure just the visible lines in a short scrolling frame.
	-- Give the wrapped label room to lay out, then scroll only the rendered text.
	text.AnchorPoint = Vector2.new(0, 0.5)
	text.Position = UDim2.fromScale(0, 0.5)
	text.Size = UDim2.new(1, -8, 0, 512)
	text:GetPropertyChangedSignal("TextBounds"):Connect(function()
		scroll.CanvasSize = UDim2.fromOffset(0, math.ceil(text.TextBounds.Y))
	end)
	text.TextWrapped = true
	text.FontFace = Theme.font.bold
	text.TextSize = 16
	text.TextColor3 = Theme.textColors.body
	local note = Primitives.NewLabel("Note", panel)
	note.Size = UDim2.new(1, -24, 0, 22)
	note.TextSize = 15
	note.TextColor3 = accent

	button.BackgroundColor3 = Color3.fromHex("707070")
	local compact = false
	local function layoutDescription()
		local inset = if compact then 4 else 8
		local footer = if compact then 24 else 29
		scroll.Position = UDim2.fromOffset(12, inset)
		scroll.Size = UDim2.new(1, -16, 1, -inset - (if note.Visible then footer + 1 else inset))
		note.Position = UDim2.new(0, 12, 1, -footer)
	end
	local current: string? = nil
	local function display(showInfo: boolean)
		stats.Visible = not showInfo
		panel.Visible = showInfo
		scroll.CanvasPosition = Vector2.zero
		button.BackgroundTransparency = if showInfo then 0.05 else 0.6
	end
	-- Use the same tappable control in both states, including on a gamepad.
	button:SetAttribute("Em", nil)
	button.TextSize = 14
	display(false)
	return {
		Layout = function(phone: boolean)
			compact = phone
			layoutDescription()
			text.TextSize = if phone then 14 else 16
			note.TextSize = if phone then 13 else 15
			local size = UDim2.new(1, 0, 1, if phone then -54 else -62)
			stats.Size = size
			panel.Size = size
		end,
		Set = function(id: string, description: string, detail: string?)
			if current ~= id then
				current = id
				display(false)
			end
			text.Text = description
			note.Text = detail or ""
			note.Visible = detail ~= nil
			layoutDescription()
		end,
		Toggle = function()
			display(not panel.Visible)
		end,
		Dismiss = function(): boolean
			if not panel.Visible then
				return false
			end
			display(false)
			return true
		end,
		Reset = function()
			display(false)
		end,
	}
end

return InfoToggle
