--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/DetailsModal

local GuiService = game:GetService("GuiService")
local Ui = script.Parent.Parent.Parent
local Panel = require(Ui.Components.Panel)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local Theme = require(Ui.Theme)

local PhoneLayout = require(script.Parent.PhoneLayout)
local DetailsModal = {}

export type View = {
	Root: Frame,
	Content: Frame,
	Close: TextButton,
	Backdrop: TextButton,
	Present: (GuiObject, GuiObject, boolean, GuiButton?, GuiButton?) -> (),
}

-- Inventory confirmations share the same compact header and footer on phones.
function DetailsModal.BindConfirmation(gui: ScreenGui, modal: Panel.Modal)
	local scale = Instance.new("UIScale")
	scale.Parent = modal.Card
	local close = modal.CloseButton
	local title = close.Parent :: Frame
	local identity = title:FindFirstChild("Identity") :: Frame
	local cancel = assert(modal.CancelButton, "Missing CancelButton")
	local confirm = assert(modal.ConfirmButton, "Missing ConfirmButton")
	local actions = cancel.Parent :: Frame
	local list =
		assert(modal.Card:FindFirstChildOfClass("UIListLayout"), "Missing confirmation layout")
	local gap = list.Padding
	local function fit()
		local size = gui.AbsoluteSize
		local camera = workspace.CurrentCamera
		local phone = Theme.IsPhone(if camera then camera.ViewportSize else size)
		local side = if phone then PhoneLayout.control else Theme.metric.closeSize
		local height = if phone then 48 else Theme.metric.buttonHeight
		title.Size = UDim2.new(1, 0, 0, side)
		identity.Size = UDim2.new(1, -side - 10, 1, 0)
		close.Size = UDim2.fromOffset(side, side)
		actions.Size = UDim2.new(1, 0, 0, height)
		cancel.Size = actions.Size
		confirm.Size = actions.Size
		list.Padding = if phone then UDim.new(0, 8) else gap
		scale.Scale =
			math.min(if GuiService:IsTenFootInterface() then 1.5 else 1, size.Y / 270, size.X / 400)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
end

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
	local function fit()
		local layout = PhoneLayout.Details(gui.AbsoluteSize)
		card.Size = layout.size
		scale.Scale = layout.scale
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	local content = frame("Content", card)
	local inset = PhoneLayout.inset
	content.Position = UDim2.fromOffset(inset, inset)
	content.Size = UDim2.new(1, -2 * inset, 1, -2 * inset)
	local close = Panel.CloseButton(content)
	close.Size = UDim2.fromOffset(PhoneLayout.control, PhoneLayout.control)
	close.Position = UDim2.new(1, -PhoneLayout.control - PhoneLayout.edge, 0, PhoneLayout.edge)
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
