--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/DetailsModal

local Ui = script.Parent.Parent.Parent
local Panel = require(Ui.Components.Panel)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local Theme = require(Ui.Theme)

local DetailsModal = {}

export type View = {
	Root: Frame,
	Content: Frame,
	Close: TextButton,
	Backdrop: TextButton,
	Present: (GuiObject, GuiObject, boolean, GuiButton?, GuiButton?) -> (),
}

function DetailsModal.Create(gui: ScreenGui, panel: Panel.Panel): View
	-- Keep the grid mounted. Move only the selected details column out of its clipped
	-- page, below the existing hand replacement and confirmation dialogs.
	local overlay = frame("DetailsModal", gui)
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.ZIndex = 8
	overlay.Visible = false
	Theme.Paint(overlay, Theme.surface.modalScrim)

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundTransparency = 1
	backdrop.Selectable = false
	backdrop.Text = ""
	backdrop.Parent = overlay

	local card = frame("Card", overlay)
	card.Active = true
	card.ZIndex = 2
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	Theme.Paint(card, Theme.surface.modal)
	Theme.Corner(card, 20)
	Theme.Ring(card, Theme.textColors.strong, 1).Transparency = 0.83
	card.SelectionGroup = true
	card.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorUp = Enum.SelectionBehavior.Stop

	local scale = Instance.new("UIScale")
	scale.Parent = card
	local width = 336
	local function fit()
		local available = gui.AbsoluteSize - Vector2.new(20, 12)
		local height = math.clamp(available.Y, 324, 440)
		card.Size = UDim2.fromOffset(width, height)
		scale.Scale = math.clamp(math.min(available.X / width, available.Y / height), 0.1, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	local content = frame("Content", card)
	content.Position = UDim2.fromOffset(12, 12)
	content.Size = UDim2.new(1, -24, 1, -24)
	local close = Panel.CloseButton(content)
	close.Size = UDim2.fromOffset(44, 44)
	close.Position = UDim2.new(1, -52, 0, 8)
	close.ZIndex = 5

	local function present(
		column: GuiObject,
		page: GuiObject,
		inspecting: boolean,
		info: GuiButton?,
		action: GuiButton?
	)
		if info then
			info.NextSelectionRight = if inspecting then close else info
		end
		if inspecting then
			close.NextSelectionLeft = info or close
			close.NextSelectionDown = info or action or close
			column.Parent = content
			panel.MotionRoot.Interactable = false
			overlay.Visible = true
		elseif column.Parent == content then
			column.Parent = page
			overlay.Visible = false
			panel.MotionRoot.Interactable = true
		end
	end
	return {
		Root = overlay,
		Content = content,
		Close = close,
		Backdrop = backdrop,
		Present = present,
	}
end

return DetailsModal
