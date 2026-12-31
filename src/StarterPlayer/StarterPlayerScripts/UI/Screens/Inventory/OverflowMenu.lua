--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/OverflowMenu

local GuiService = game:GetService("GuiService")
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local ButtonUtil = require(Ui.ButtonUtil)
local Gallery = require(script.Parent.Gallery)

local OverflowMenu = {}

type Action = {
	id: string,
	label: string,
	serverAction: string?,
	run: () -> (),
}

function OverflowMenu.Bind(
	gui: ScreenGui,
	root: Frame,
	more: TextButton,
	click: (GuiButton, () -> ()) -> (),
	actions: { Action }
)
	local items = {}
	for _, action in actions do
		table.insert(items, { id = action.id, label = action.label })
	end
	local menu = Panel.CreateActionMenu({
		parent = gui,
		anchor = more,
		name = root.Name .. "Actions",
		root = Theme.Root(gui.AbsoluteSize),
		items = items,
	})
	local popup = menu.Root
	popup.SelectionGroup = true
	popup.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	popup.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	popup.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	popup.SelectionBehaviorRight = Enum.SelectionBehavior.Stop

	local function close()
		if popup.Visible then
			local selected = GuiService.SelectedObject
			if selected and selected:IsDescendantOf(popup) and more.Visible then
				GuiService.SelectedObject = more
			end
			menu.Close()
		end
	end

	local function focus()
		GuiService.SelectedObject = menu.Options[actions[1].id]
	end

	click(more, function()
		if popup.Visible then
			close()
		elseif more.Visible and more.Active and root.Visible then
			menu.Open()
			if Gallery.Gamepad() or GuiService.SelectedObject == more then
				focus()
			end
		end
	end)

	menu.Outside.Activated:Connect(close)
	local handlers: { [GuiObject]: () -> () } = {}
	for i, action in actions do
		local option = menu.Options[action.id]
		option:SetAttribute("ServerAction", action.serverAction)
		option.NextSelectionUp = if i > 1 then menu.Options[actions[i - 1].id] else option
		option.NextSelectionDown = if i < #actions then menu.Options[actions[i + 1].id] else option
		local function choose()
			if not popup.Visible or not more.Visible or not more.Active or not root.Visible then
				return
			end
			-- Restore the anchor first so any confirmation returns focus to a visible control.
			close()
			action.run()
		end
		handlers[option] = choose
		ButtonUtil.HookClick(option, choose)
	end

	-- Native gamepad input follows the selection links and Activated.
	local function handleKey(key: Enum.KeyCode)
		local current = GuiService.SelectedObject
		if not current or not handlers[current] then
			return
		end
		if key == Enum.KeyCode.Return or key == Enum.KeyCode.ButtonA then
			handlers[current]()
		elseif key == Enum.KeyCode.Up or key == Enum.KeyCode.DPadUp then
			GuiService.SelectedObject = current.NextSelectionUp
		elseif key == Enum.KeyCode.Down or key == Enum.KeyCode.DPadDown then
			GuiService.SelectedObject = current.NextSelectionDown
		end
	end

	return {
		Root = popup,
		Options = menu.Options,
		Close = close,
		Focus = focus,
		HandleKey = handleKey,
	}
end

return OverflowMenu
