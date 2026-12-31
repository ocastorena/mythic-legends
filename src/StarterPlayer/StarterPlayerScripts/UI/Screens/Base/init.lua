--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Shared = require(ReplicatedStorage.Shared.Types)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local Ui = script.Parent.Parent
local Types = require(Ui.Parent.Types)
local ButtonUtil = require(Ui.ButtonUtil)
local Panel = require(Ui.Components.Panel)
local Theme = require(Ui.Theme)
local Motion = require(Ui.Motion)
local GuideHints = require(Ui.State.GuideHints)
local MenuState = require(Ui.State.MenuState)
local Toast = require(Ui.State.ToastBus)
local ManagementPanel = require(script.Parent.ManagementPanel)
local Page = require(script.Page)

local ERRORS: { [string]: string } = {
	OutOfRange = "Move closer to your Base Altar.",
	CharacterUnavailable = "Return to your Base Altar.",
	BuildSlotOccupied = "That slot is occupied. Choose another slot.",
	BuildSlotLocked = "Select the next locked slot to unlock it.",
	BaseFull = "No empty Shrine slots.",
	ShrineUnavailable = "The Shrine or its location is unavailable.",
	StaleRevision = "Your Base changed. Check the updated details.",
	PriceChanged = "The price changed. Check the new cost.",
	InsufficientGold = "Not enough Gold.",
	InsufficientMaterials = "Collect the required Materials first.",
	MaterialChanged = "The required Material changed. Review the new offer.",
	MaterialsStored = "Collect the stored Materials at this Shrine first.",
	BuildSlotChanged = "The Shrine moved. Review the updated slot.",
	ShrineNotOwned = "That Shrine is no longer in your Base.",
	LevelChanged = "The Shrine level changed. Check its details again.",
	RateLimited = "Please wait a moment and try again.",
}

local function Base(
	scope: Fusion.Scope<typeof(Fusion)>,
	props: { baseMenu: Types.BaseMenuSession }
): ScreenGui
	local session = props.baseMenu
	local gui, panel, scale, layout, outside = ManagementPanel(scope, "Base", "Manage Base", {
		{ name = "Shrines", icon = "rbxassetid://15562720000", color = Theme.accent.gold },
	})
	ButtonUtil.HookClick(outside, function()
		MenuState.Close("Base")
	end)
	local shrines = panel.Tabs.Shrines
	Panel.SetTabActive(shrines, true)
	local selection: Page.Selection = { slot = nil, shrineId = nil }
	local pending = false
	local page: CanvasGroup? = nil
	local handle: Page.Handle? = nil
	GuideHints.Bind(scope, "Base", function(hint): (GuiObject?, string?)
		local current = handle
		if
			hint.kind ~= "Build"
			or not current
			or pending
			or not gui.Enabled
			or panel.MotionRoot.Position ~= UDim2.new()
		then
			return nil, nil
		end
		return current.BuildTarget(hint.shrineId)
	end)
	local function focus()
		if MenuState.GetActiveName() ~= "Base" or not gui.Enabled then
			return
		end
		if Input.PreferredInput == Enum.PreferredInput.Gamepad then
			if panel.MotionRoot.Position == UDim2.new() then
				GuiService.SelectedObject = (handle and handle.ModalFocus())
					or shrines.NextSelectionDown
					or shrines
			end
		elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
	end
	table.insert(scope, panel.MotionRoot:GetPropertyChangedSignal("Position"):Connect(focus))
	table.insert(
		scope,
		Input:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			if workspace.CurrentCamera then
				layout(workspace.CurrentCamera.ViewportSize)
			end
			focus()
		end)
	)
	local function submit(action: Types.BaseAction, slot: number, id: string?): boolean
		if pending or MenuState.GetActiveName() ~= "Base" then
			return false
		end
		if action == "Build" and id then
			pending = session.Build(id, slot)
		elseif action == "Unlock" then
			pending = session.Expand()
		elseif action == "Dismantle" then
			pending = session.Dismantle(slot)
		end
		return pending
	end

	local function show(snapshot: Shared.BaseView?, errorCode: string?)
		if handle then
			handle.CloseDialog()
			handle = nil
		end
		if page then
			page:Destroy()
		end
		shrines.NextSelectionDown = shrines
		local root = Instance.new("CanvasGroup")
		root.Name = shrines.Name
		root.Size = UDim2.fromScale(1, 1)
		root.BackgroundTransparency = 1
		root.Parent = panel.Content
		page = root
		if snapshot then
			handle = Page.Create(gui, root, shrines, scale, snapshot, selection, submit)
		else
			local empty = Panel.CreateEmptyState({ parent = root, root = panel.rootScale })
			empty.Root.Visible = true
			local icon = shrines:FindFirstChild("Icon", true) :: ImageLabel
			empty.Icon.Image = icon.Image
			empty.Icon.ImageColor3 = icon.ImageColor3
			empty.IconDisc.BackgroundColor3 = icon.ImageColor3
			empty.TitleLabel.Text = if errorCode then "Base unavailable" else "Loading Base…"
			empty.BodyLabel.Text = if errorCode
				then ERRORS[errorCode] or "Reopen Manage Base to try again."
				else ""
		end
		focus()
	end
	ButtonUtil.HookClick(shrines, focus)
	table.insert(
		scope,
		Input.InputBegan:Connect(function(input)
			if
				MenuState.GetActiveName() ~= "Base"
				or GuiService.MenuIsOpen
				or Input:GetFocusedTextBox()
			then
				return
			end
			local key = input.KeyCode
			-- The prompt can open this panel before InputBegan sees that same E press.
			local toggle = key == Enum.KeyCode.E
				and panel.MotionRoot.Position == UDim2.new()
				and panel.MotionRoot.GroupTransparency == 0
			if key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.Backspace or toggle then
				if not handle or not handle.Dismiss() then
					MenuState.Close("Base")
				end
			end
		end)
	)

	local transition = Motion.CreateMenuTransition({
		screenGui = gui,
		motionRoot = panel.MotionRoot,
		panelName = "Base",
		onOpen = function()
			selection.slot = nil
			selection.shrineId = nil
			pending = false
			show(nil, nil)
			session.Open(function(snapshot, code)
				pending = false
				show(snapshot, code)
			end, function(result, action, slot)
				if result and result.ok then
					selection.slot = slot
					if action == "Build" then
						local meta = selection.shrineId and Shrines[selection.shrineId]
						Toast.Show(
							`{if meta then meta.displayName else "Shrine"} built in slot {slot}.`
						)
					elseif action == "Dismantle" then
						Toast.Show(`Shrine dismantled. Slot {slot} is now empty.`)
					else
						Toast.Show("New Shrine slot unlocked.")
					end
				elseif result then
					Toast.Show(
						ERRORS[result.code or ""] or "Action failed. Check the updated details."
					)
				else
					Toast.Show("Action unconfirmed. Refreshing your Base…")
				end
			end)
		end,
		onCloseStart = function()
			session.Close()
			if handle then
				handle.CloseDialog()
				handle = nil
			end
			if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
				GuiService.SelectedObject = nil
			end
		end,
		onClosed = function()
			if page then
				page:Destroy()
				page = nil
			end
		end,
	})
	table.insert(scope, MenuState.Register("Base", transition))
	table.insert(scope, transition.Destroy)
	return gui
end

return Base
