--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine/Dialog
-- Shared safe-area layout and confirmation lifecycle for assignments and upgrades.

local GuiService = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local Ui = script.Parent.Parent.Parent
local Panel = require(Ui.Components.Panel)
local Theme = require(Ui.Theme)
local ButtonUtil = require(Ui.ButtonUtil)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local Controls = require(script.Parent.Parent.Inventory.EquipmentDetails)
local Gallery = require(script.Parent.Parent.Inventory.Gallery)

local Dialog = {}
type Props = {
	name: string,
	title: string,
	confirm: string,
	pending: string,
	accent: Color3,
	submit: () -> boolean,
	clear: () -> (),
	restore: () -> (),
}

function Dialog.Create(gui: ScreenGui, props: Props)
	local root = Instance.new("TextButton")
	root.Name = props.name
	root.Text = ""
	root.AutoButtonColor = false
	root.Selectable = false
	root.Visible = false
	root.Size = UDim2.fromScale(1, 1)
	root.ZIndex = 12
	Theme.Paint(root, Theme.surface.modalScrim)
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
	local title = Controls.Label(card, "Title", props.title, 23, nil)
	title.FontFace = Theme.font.heavy
	local body = frame("Content", card)
	local rule = frame("Divider", card)
	Theme.Paint(rule, Theme.surface.divider)
	local cancel = Controls.Button(card, "Cancel", "Cancel")
	local confirm = Controls.Button(card, "Confirm", props.confirm)
	cancel.NextSelectionLeft = cancel
	cancel.NextSelectionDown = cancel
	cancel.NextSelectionUp = cancel
	confirm.NextSelectionLeft = cancel
	confirm.NextSelectionRight = confirm
	confirm.NextSelectionDown = confirm
	confirm.NextSelectionUp = confirm
	local pending = false

	local function enable(enabled: boolean)
		Panel.SetButtonEnabled(confirm, enabled and not pending, props.accent)
		confirm.Text = if pending then props.pending else props.confirm
		cancel.NextSelectionRight = if confirm.Selectable then confirm else cancel
		if not confirm.Selectable and GuiService.SelectedObject == confirm then
			GuiService.SelectedObject = cancel
		end
	end

	local function close()
		root.Visible = false
		pending = false
		card.Interactable = true
		props.clear()
	end
	local function dismiss()
		if root.Visible and not pending then
			close()
			props.restore()
		end
	end
	ButtonUtil.HookClick(root, dismiss)
	ButtonUtil.HookClick(cancel, dismiss)
	ButtonUtil.HookClick(confirm, function()
		if root.Visible and not pending and confirm.Active then
			pending = true
			enable(false)
			card.Interactable = false
			if not props.submit() then
				pending = false
				card.Interactable = true
				enable(true)
			end
		end
	end)

	local function bind(layout: (number, boolean) -> number)
		local function fit()
			local size = gui.AbsoluteSize
			local compact = size.Y < 450
			local width = math.clamp(size.X - 20, 332, 420)
			local pad = if compact then 10 else 16
			local top = if compact then 31 else 53
			local gap = if compact then 6 else 13
			local height = layout(width - 2 * pad, compact)
			local bottom = top + height + gap
			local y = bottom + gap
			local total = y + 48 + (if compact then 7 else pad)
			title.Position = UDim2.fromOffset(pad, if compact then 2 else 13)
			title.Size = UDim2.new(1, -2 * pad, 0, 26)
			title.TextSize = if compact then 20 else 23
			body.Position = UDim2.fromOffset(pad, top)
			body.Size = UDim2.new(1, -2 * pad, 0, height)
			rule.Size = UDim2.new(1, -2 * pad, 0, 1)
			rule.Position = UDim2.fromOffset(pad, bottom)
			cancel.Position = UDim2.fromOffset(pad, y)
			cancel.Size = UDim2.new(1 / 3, -pad, 0, 48)
			confirm.Position = UDim2.new(1 / 3, 10, 0, y)
			confirm.Size = UDim2.new(2 / 3, -pad - 10, 0, 48)
			card.Size = UDim2.fromOffset(width, total)
			scale.Scale = math.max(
				0.1,
				math.min(
					(size.X - 12) / width,
					(size.Y - 10) / total,
					if Gallery.Gamepad() then 1.5 else 1.1
				)
			)
		end
		root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		local changed = Input:GetPropertyChangedSignal("PreferredInput"):Connect(fit)
		root.Destroying:Once(function()
			changed:Disconnect()
		end)
		return fit
	end

	local function show(focus: GuiButton)
		root.Visible = true
		if Gallery.Gamepad() or GuiService.SelectedObject then
			GuiService.SelectedObject = focus
		end
	end
	return {
		Root = root,
		Body = body,
		Cancel = cancel,
		Confirm = confirm,
		BindLayout = bind,
		Enable = enable,
		Show = show,
		Close = close,
		Dismiss = dismiss,
	}
end

return table.freeze(Dialog)
