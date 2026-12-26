--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Shared = require(ReplicatedStorage.Shared.Types)
local Ui = script.Parent.Parent
local Types = require(Ui.Parent.Types)
local ButtonUtil = require(Ui.ButtonUtil)
local Panel = require(Ui.Components.Panel)
local Sizing = require(Ui.Components.Panel.Sizing)
local Theme = require(Ui.Theme)
local Motion = require(Ui.Motion)
local MenuState = require(Ui.State.MenuState)
local Toast = require(Ui.State.ToastBus)
local ViewportUtil = require(Ui.ViewportUtil)
local Header = require(script.Parent.Inventory.Header)
local PhoneLayout = require(script.Parent.Inventory.PhoneLayout)
local Page = require(script.Page)

local ERRORS: { [string]: string } = {
	OutOfRange = "Move closer to your Main Shrine.",
	CharacterUnavailable = "Return to your Main Shrine.",
	BuildSlotOccupied = "That slot is occupied. Choose another slot.",
	BuildSlotLocked = "Unlock that slot in Expand first.",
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
	local gui = scope:New("ScreenGui")({
		Name = "BaseGui",
		Enabled = false,
		DisplayOrder = Theme.layer.panel,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ClipToDeviceSafeArea = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	}) :: ScreenGui
	local panel = Panel.Create({
		parent = gui,
		title = "Manage Base",
		titleTextEm = Theme.em.panelTitleLarge,
		tabs = {
			{ name = "Shrines", icon = "rbxassetid://15562720000", color = Theme.accent.gold },
			{ name = "Expand", icon = "rbxassetid://12338897538", color = Theme.tabIcon.upgrades },
		},
		size = Sizing.PanelSize,
	})
	panel.Columns.Visible = false
	panel.Card.SelectionGroup = true
	panel.Card.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	panel.Card.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	panel.Card.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	panel.Card.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	local scale = Instance.new("UIScale")
	scale.Name = "ResponsiveContentScale"
	scale.Parent = panel.Card
	local margins = Instance.new("UIPadding")
	margins.Parent = panel.MotionRoot
	local close = Panel.CloseButton(panel.Header:WaitForChild("Actions"))
	close.LayoutOrder = 2
	close.Size = UDim2.fromOffset(44, 44)
	ButtonUtil.HookClick(close, function()
		MenuState.Close("Base")
	end)
	local layoutHeader = Header.Bind(panel, scale, 54)
	local function layout(viewport: Vector2)
		local side = if Theme.IsPhone(viewport) then PhoneLayout.sideMargin else UDim.new()
		margins.PaddingLeft = side
		margins.PaddingRight = side
		scale.Scale = Sizing.ContentScale(viewport)
		panel.Card.Size = Sizing.PanelSize(viewport)
		layoutHeader()
	end
	table.insert(scope, ViewportUtil.Observe(gui, layout))
	Panel.ApplyTextScale(gui, panel.rootScale, Theme.menuTextScale)

	local shrines, expand = panel.Tabs.Shrines, panel.Tabs.Expand
	shrines.NextSelectionRight = expand
	expand.NextSelectionLeft = shrines
	expand.NextSelectionRight = close
	close.NextSelectionLeft = expand
	local active = shrines
	local selection: { slot: number? } = { slot = nil }
	local view: Shared.BaseView? = nil
	local pending = false
	local page: CanvasGroup? = nil
	local stopSlide: (() -> ())? = nil
	local dismiss: (() -> boolean)? = nil
	local function focus()
		if MenuState.GetActiveName() ~= "Base" or not gui.Enabled then
			return
		end
		if Input.PreferredInput == Enum.PreferredInput.Gamepad then
			if panel.MotionRoot.Position == UDim2.new() then
				GuiService.SelectedObject = active.NextSelectionDown or active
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
	local function cancelSlide()
		if stopSlide then
			stopSlide()
			stopSlide = nil
		end
	end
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

	local function show(tab: TextButton, animate: boolean, errorCode: string?)
		cancelSlide()
		local old = page
		local snapshot = view
		active = tab
		Panel.SetTabActive(shrines, tab == shrines)
		Panel.SetTabActive(expand, tab == expand)
		dismiss = nil
		shrines.NextSelectionDown = shrines
		expand.NextSelectionDown = expand
		local root = Instance.new("CanvasGroup")
		root.Name = tab.Name
		root.Size = UDim2.fromScale(1, 1)
		root.BackgroundTransparency = 1
		root.Parent = panel.Content
		page = root
		if snapshot and (tab == shrines or snapshot.expansion) then
			dismiss = Page.Create(root, tab, scale, snapshot, selection, submit)
		else
			local empty = Panel.CreateEmptyState({ parent = root, root = panel.rootScale })
			empty.Root.Visible = true
			local icon = tab:FindFirstChild("Icon", true) :: ImageLabel
			empty.Icon.Image = icon.Image
			empty.Icon.ImageColor3 = icon.ImageColor3
			empty.IconDisc.BackgroundColor3 = icon.ImageColor3
			empty.TitleLabel.Text = if snapshot
				then "Maximum build slots unlocked"
				elseif errorCode then "Base unavailable"
				else "Loading Base…"
			empty.BodyLabel.Text = if errorCode
				then ERRORS[errorCode] or "Reopen Manage Base to try again."
				else ""
		end
		if old and animate then
			old.Interactable = false
			local cancel = Motion.TransitionTab(
				{ old },
				{ root },
				if tab == expand then 1 else -1,
				function()
					old:Destroy()
					stopSlide = nil
					focus()
				end
			)
			stopSlide = function()
				cancel()
				old:Destroy()
			end
		elseif old then
			old:Destroy()
		end
		focus()
	end
	local function switch(tab: TextButton)
		if pending or not view or MenuState.GetActiveName() ~= "Base" then
			return
		end
		if tab ~= active then
			show(tab, true, nil)
		else
			focus()
		end
	end
	for _, tab in { shrines, expand } do
		ButtonUtil.HookClick(tab, function()
			switch(tab)
		end)
	end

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
			if key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.Backspace then
				if not dismiss or not dismiss() then
					MenuState.Close("Base")
				end
			elseif key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1 then
				switch(if active == shrines then expand else shrines)
			end
		end)
	)

	local transition = Motion.CreateMenuTransition({
		screenGui = gui,
		motionRoot = panel.MotionRoot,
		panelName = "Base",
		onOpen = function()
			view = nil
			selection.slot = nil
			pending = false
			show(shrines, false, nil)
			session.Open(function(snapshot, code)
				view = snapshot
				pending = false
				show(active, false, code)
			end, function(result, slot)
				if result and result.ok then
					if slot then
						MenuState.Close("Base")
						Toast.Show(`Fire Shrine built in slot {slot}.`)
					else
						Toast.Show("New Shrine slot unlocked.")
						active = shrines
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
			view = nil
			cancelSlide()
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
	table.insert(scope, cancelSlide)
	return gui
end

return Base
