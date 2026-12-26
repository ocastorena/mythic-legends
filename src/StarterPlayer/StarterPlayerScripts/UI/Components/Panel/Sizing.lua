--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Components/Panel/Sizing
-- Shared physical footprint and logical scale for Inventory and Base management.

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Theme = require(script.Parent.Parent.Parent.Theme)

local Sizing = {}
local CONTENT_SCALE = 1.15

function Sizing.ContentScale(viewport: Vector2): number
	if Theme.IsPhone(viewport) or viewport.Y < 650 then
		return 1
	end
	if
		GuiService:IsTenFootInterface()
		or UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	then
		return math.clamp(math.min(viewport.X / 1170, viewport.Y / 655), CONTENT_SCALE, 1.65)
	end
	return CONTENT_SCALE
end

function Sizing.PanelSize(viewport: Vector2): UDim2
	if Theme.IsPhone(viewport) then
		return Theme.PanelSize(viewport)
	end

	-- UIScale enlarges the complete composition. Give the card its logical dimensions
	-- here so its rendered footprint still lands at the intended responsive target.
	local scale = Sizing.ContentScale(viewport)
	local width = math.min(math.floor(viewport.X * 0.9), 1240 * scale / CONTENT_SCALE)
	local height = math.min(
		600 * scale / CONTENT_SCALE,
		Theme.UsableHeight(viewport)
			- (Theme.metric.hotbarSlot + Theme.platform.topbarEdgePadding + 12)
	)
	return UDim2.fromOffset(math.floor(width / scale), math.floor(height / scale))
end

return table.freeze(Sizing)
