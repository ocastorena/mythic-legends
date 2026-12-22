--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/ConfirmationLayout

local GuiService = game:GetService("GuiService")
local Ui = script.Parent.Parent.Parent
local Panel = require(Ui.Components.Panel)
local Theme = require(Ui.Theme)

local PhoneLayout = require(script.Parent.PhoneLayout)
local ConfirmationLayout = {}

-- Inventory confirmations share the same compact header and footer on phones.
function ConfirmationLayout.BindConfirmation(gui: ScreenGui, modal: Panel.Modal)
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

return ConfirmationLayout
