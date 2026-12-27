--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Crafting/Dialog

local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local hook = require(Ui.ButtonUtil).HookClick
local Controls = require(script.Parent.Parent.Inventory.EquipmentDetails)
local Gallery = require(script.Parent.Parent.Inventory.Gallery)

local Dialog = {}
export type Handle = {
	Root: TextButton,
	Card: Frame,
	Body: Frame,
	Close: TextButton,
	Focus: GuiButton,
	Fit: (height: number) -> (),
	Tick: ((number) -> ())?,
}

function Dialog.New(gui: ScreenGui, title: string, width: number, dismiss: () -> ()): Handle
	local root = Instance.new("TextButton")
	root.Name = "CraftingDialog"
	root.Text = ""
	root.AutoButtonColor = false
	root.Selectable = false
	root.Size = UDim2.fromScale(1, 1)
	root.ZIndex = 12
	-- This hit target only covers the safe area. Painting it leaves a visible rectangle.
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = gui
	local card = frame("Card", root)
	card.Active = true
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.SelectionGroup = true
	card.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	Theme.Paint(card, Theme.surface.modal)
	Theme.Corner(card, Theme.radius.modal)
	Theme.Ring(card, Theme.textColors.strong, 1).Transparency = 0.82
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local heading = Controls.Label(card, "Title", title, 23, nil)
	heading.FontFace = Theme.font.heavy
	heading.Position = UDim2.fromOffset(16, 8)
	heading.Size = UDim2.new(1, -74, 0, 40)
	local close = Panel.CloseButton(card)
	close.Size = UDim2.fromOffset(40, 40)
	close.Position = UDim2.new(1, -52, 0, 8)
	hook(close, dismiss)
	hook(root, dismiss)
	local body = frame("Content", card)
	body.Position = UDim2.fromOffset(16, 58)
	body.Size = UDim2.new(1, -32, 1, -74)
	local function resize()
		local size = gui.AbsoluteSize
		scale.Scale = math.max(
			0.1,
			math.min(
				(size.X - 14) / width,
				(size.Y - 12) / card.Size.Y.Offset,
				if Gallery.Gamepad() then 1.45 else 1.1
			)
		)
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	local function fit(height: number)
		card.Size = UDim2.fromOffset(width, height + 74)
		resize()
	end
	return { Root = root, Card = card, Body = body, Close = close, Focus = close, Fit = fit }
end

function Dialog.Actions(
	dialog: Handle,
	leftText: string,
	rightText: string,
	left: () -> (),
	right: () -> ()
)
	local body = dialog.Body
	local divider = frame("Divider", body)
	Theme.Paint(divider, Theme.surface.divider)
	divider.Size = UDim2.new(1, 0, 0, 1)
	divider.Position = UDim2.new(0, 0, 1, -60)
	local secondary = Controls.Button(body, "Secondary", leftText)
	local primary = Controls.Button(body, "Primary", rightText)
	secondary.Size = UDim2.new(0.42, -5, 0, 48)
	primary.Size = UDim2.new(0.58, -5, 0, 48)
	secondary.Position = UDim2.new(0, 0, 1, -48)
	primary.Position = UDim2.new(0.42, 5, 1, -48)
	secondary.NextSelectionRight = primary
	primary.NextSelectionLeft = secondary
	secondary.NextSelectionUp = dialog.Close
	primary.NextSelectionUp = dialog.Close
	dialog.Close.NextSelectionDown = primary
	hook(secondary, left)
	hook(primary, function()
		if primary.Active then
			right()
		end
	end)
	dialog.Focus = secondary
	return secondary, primary
end

return table.freeze(Dialog)
