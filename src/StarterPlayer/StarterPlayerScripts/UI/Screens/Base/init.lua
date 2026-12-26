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
local MenuState = require(Ui.State.MenuState)
local Toast = require(Ui.State.ToastBus)
local ManagementPanel = require(script.Parent.ManagementPanel)
local Page = require(script.Page)

local ERRORS: { [string]: string } = {
	OutOfRange = "Move closer to your Main Shrine.",
	CharacterUnavailable = "Return to your Main Shrine.",
	BuildSlotOccupied = "That slot is occupied. Choose another slot.",
	BuildSlotLocked = "Select the next locked slot to unlock it.",
	BaseFull = "No empty Shrine slots.",
	ShrineUnavailable = "The Shrine or its location is unavailable.",
	StaleRevision = "Your Base changed. Check the updated details.",
	PriceChanged = "The price changed. Check the new cost.",
	InsufficientGold = "Not enough Gold.",
	InsufficientMaterials = "Collect the required Materials first.",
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
	shrines.NextSelectionRight = shrines
	shrines.NextSelectionLeft = shrines
	local selection: Page.Selection = { slot = nil, shrineId = nil, unlock = nil }
	local pending = false
	local page: CanvasGroup? = nil
	local dismiss: (() -> boolean)? = nil
	local function focus()
		if MenuState.GetActiveName() ~= "Base" or not gui.Enabled then
			return
		end
		if Input.PreferredInput == Enum.PreferredInput.Gamepad then
			if panel.MotionRoot.Position == UDim2.new() then
				GuiService.SelectedObject = shrines.NextSelectionDown or shrines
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
	local function submit(id: string?, slot: number?): boolean
		if pending or MenuState.GetActiveName() ~= "Base" then
			return false
		end
		if id and slot then
			pending = session.Build(id, slot)
		elseif not id and not slot then
			pending = session.Expand()
		end
		return pending
	end

	local function show(snapshot: Shared.BaseView?, errorCode: string?)
		if page then
			page:Destroy()
		end
		dismiss = nil
		shrines.NextSelectionDown = shrines
		local root = Instance.new("CanvasGroup")
		root.Name = shrines.Name
		root.Size = UDim2.fromScale(1, 1)
		root.BackgroundTransparency = 1
		root.Parent = panel.Content
		page = root
		if snapshot then
			dismiss = Page.Create(root, shrines, scale, snapshot, selection, submit)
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
				if not dismiss or not dismiss() then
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
			selection.unlock = nil
			pending = false
			show(nil, nil)
			session.Open(function(snapshot, code)
				pending = false
				show(snapshot, code)
			end, function(result, slot)
				if result and result.ok then
					if slot then
						local meta = selection.shrineId and Shrines[selection.shrineId]
						MenuState.Close("Base")
						Toast.Show(
							`{if meta then meta.displayName else "Shrine"} built in slot {slot}.`
						)
					else
						Toast.Show("New Shrine slot unlocked.")
						selection.slot = selection.unlock
						selection.unlock = nil
					end
				elseif result then
					Toast.Show(
						ERRORS[result.code or ""] or "Purchase failed. Check the updated offer."
					)
				else
					Toast.Show("Purchase unconfirmed. Refreshing your Base…")
				end
			end)
		end,
		onCloseStart = function()
			session.Close()
			if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
				GuiService.SelectedObject = nil
			end
		end,
		onClosed = function()
			if page then
				page:Destroy()
				page = nil
			end
			dismiss = nil
		end,
	})
	table.insert(scope, MenuState.Register("Base", transition))
	table.insert(scope, transition.Destroy)
	return gui
end

return Base
