--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/EquipmentReplacement

local GuiService = game:GetService("GuiService")
local Shared = require(game:GetService("ReplicatedStorage").Shared.Types)
local Ui = script.Parent.Parent.Parent
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local Theme = require(Ui.Theme)
local Details = require(script.Parent.EquipmentDetails)
local Replacement = {}
type Hand = Shared.EquipmentHand
type Item = Shared.ResolvedEquipment

-- Mirrored palm silhouettes and letters keep handedness readable without relying on color.
function Replacement.Badge(parent: GuiObject, hand: Hand | "Both")
	local badge = frame("Equipped", parent)
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = Theme.tabIcon.equipment
	local width = if hand == "Both" then 79 else 45
	badge.Size = UDim2.fromOffset(width, 25)
	badge.Position = UDim2.new(1, -width - 6, 0, 6)
	Theme.Pill(badge)
	local function draw(side: Hand, x: number)
		local function segment(px: number, y: number, w: number, h: number, angle: number)
			local shape = frame("Palm", badge)
			shape.Size = UDim2.fromOffset(w, h)
			shape.Position = UDim2.fromOffset(x + (if side == "Right" then px else 18 - px - w), y)
			shape.Rotation = if side == "Right" then angle else -angle
			shape.BackgroundTransparency = 0
			shape.BackgroundColor3 = Theme.ink.onCyan
			Theme.Pill(shape)
		end
		segment(4, 10, 13, 11, 0)
		segment(2, 10, 4, 9, -34)
		for i, y in { 6, 4, 5, 8 } do
			segment(i * 3.5 + 0.5, y, 3, 14 - y, 0)
		end
		local letter = Details.Label(badge, side, string.sub(side, 1, 1), 15, Theme.ink.onCyan)
		letter.FontFace = Theme.font.heavy
		letter.Position = UDim2.fromOffset(x + 21, 0)
		letter.Size = UDim2.fromOffset(14, 25)
	end
	if hand == "Both" then
		draw("Left", 6)
		draw("Right", 42)
	else
		draw(hand, 6)
	end
	return badge
end

function Replacement.Create(gui: ScreenGui, click: (GuiButton, () -> ()) -> (), source: TextButton)
	local blocker = Instance.new("TextButton")
	blocker.Name = "EquipmentReplacement"
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.Text = ""
	blocker.AutoButtonColor = false
	blocker.Selectable = false
	blocker.Visible = false
	blocker.ZIndex = 9
	Theme.Paint(blocker, Theme.surface.modalScrim)
	blocker.Parent = gui

	local dialog = frame("Choice", blocker)
	dialog.Active = true
	dialog.AnchorPoint = Vector2.new(0.5, 0.5)
	dialog.Position = UDim2.fromScale(0.5, 0.5)
	dialog.Size = UDim2.fromOffset(496, 284)
	Theme.Paint(dialog, Theme.surface.modal)
	Theme.Corner(dialog, 18)
	Theme.Ring(dialog, Theme.tabIcon.equipment, 1).Transparency = 0.5
	dialog.SelectionGroup = true
	dialog.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	dialog.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	dialog.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	dialog.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	local scale = Instance.new("UIScale")
	scale.Parent = dialog
	local function fit()
		scale.Scale = math.min(
			if GuiService:IsTenFootInterface() then 1.55 else 1.1,
			(gui.AbsoluteSize.X - 16) / 496,
			(gui.AbsoluteSize.Y - 12) / 284
		)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local title = Details.Label(dialog, "Title", "", 23, nil)
	title.FontFace = Theme.font.heavy
	title.Position = UDim2.fromOffset(20, 12)
	title.Size = UDim2.new(1, -40, 0, 32)
	local prompt = Details.Label(dialog, "Prompt", "", 15, Theme.textColors.body)
	prompt.Position = UDim2.fromOffset(20, 44)
	prompt.Size = UDim2.new(1, -40, 0, 24)
	local cancel = Details.Button(dialog, "Cancel", "Cancel")
	cancel.Position = UDim2.fromOffset(20, 221)
	cancel.Size = UDim2.fromOffset(456, 46)
	local onChoose: ((Hand) -> ())? = nil
	local restore = false
	local function close()
		if not blocker.Visible then
			return
		end
		blocker.Visible = false
		onChoose = nil
		if restore and gui.Enabled and source.Selectable and source.Visible then
			GuiService.SelectedObject = source
		end
		restore = false
	end
	click(cancel, close)
	blocker.Activated:Connect(close)
	local function option(hand: Hand)
		local control = Details.Button(dialog, hand, "")
		local badge = Replacement.Badge(control, hand)
		badge.Position = UDim2.fromOffset(10, 9)
		local which = Details.Label(control, "Hand", hand .. " hand", 15, Theme.textColors.strong)
		which.Position = UDim2.fromOffset(63, 9)
		which.Size = UDim2.new(1, -70, 0, 25)
		local name = Details.Label(control, "Item", "", 17, nil)
		name.Size = UDim2.new(1, -10, 0, 26)
		name.Position = UDim2.new(0, 5, 1, -33)
		name.TextXAlignment = Enum.TextXAlignment.Center
		local art: ImageLabel? = nil
		control.NextSelectionDown = cancel
		click(control, function()
			local callback = onChoose
			if not callback or not control.Visible then
				return
			end
			close()
			callback(hand)
		end)
		return control,
			function(item: Item?, single: boolean)
				if art then
					art:Destroy()
					art = nil
				end
				control.Visible = item ~= nil
				if not item then
					return
				end
				control.Size = UDim2.fromOffset(if single then 456 else 222, 130)
				control.Position = UDim2.fromOffset(if hand == "Left" then 20 else 254, 78)
				Details.Background(control, item)
				local preview = Details.Art(control, item)
				preview.Position = UDim2.fromOffset(0, 33)
				preview.Size = UDim2.new(1, 0, 0, 65)
				art = preview
				name.Text = item.displayName
			end
	end
	local left, setLeft = option("Left")
	local right, setRight = option("Right")
	right.NextSelectionLeft = left
	cancel.NextSelectionUp = left
	local function open(item: Item, leftItem: Item, rightItem: Item?, callback: (Hand) -> ())
		fit()
		onChoose = callback
		title.Text = `Equip {item.displayName}?`
		prompt.Text = if not rightItem
			then "Replace your current shield? You can carry one shield."
			elseif
				item.profile.kind == "Shield"
			then "Choose a sword to put away. The other moves to your right hand."
			else "Both hands are full. Choose an item to put away."
		setLeft(leftItem, not rightItem)
		setRight(rightItem, false)
		left.NextSelectionRight = if rightItem then right else left
		restore = GuiService.SelectedObject ~= nil
		blocker.Visible = true
		if restore then
			GuiService.SelectedObject = cancel
		end
	end
	return { Root = blocker, Open = open, Close = close }
end

return Replacement
