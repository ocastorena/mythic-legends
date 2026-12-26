--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Shared = require(ReplicatedStorage.Shared.Types)
local Materials = require(ReplicatedStorage.Shared.Configurations.Materials)
local Ui = script.Parent.Parent
local Types = require(Ui.Parent.Types)
local ButtonUtil = require(Ui.ButtonUtil)
local Panel = require(Ui.Components.Panel)
local Theme = require(Ui.Theme)
local Motion = require(Ui.Motion)
local MenuState = require(Ui.State.MenuState)
local Toast = require(Ui.State.ToastBus)
local ManagementPanel = require(script.Parent.ManagementPanel)
local Details = require(script.Details)
local Workers = require(script.Workers)
local Production = require(script.Production)
local Collect = require(script.Collect)

local ERRORS: { [string]: string } = {
	OutOfRange = "Move closer to your Fire Shrine.",
	CharacterUnavailable = "Return to your Fire Shrine.",
	ShrineUnavailable = "This Shrine is no longer available.",
	StaleRevision = "Your Shrine changed. Review the updated details.",
	InventoryFull = "Make room in Inventory to collect Materials.",
	QuantityChanged = "The available amount changed. Choose a new quantity.",
	NothingToCollect = "There are no whole Materials to collect yet.",
	RateLimited = "Please wait a moment and try again.",
}

local function Shrine(
	scope: Fusion.Scope<typeof(Fusion)>,
	props: { shrineMenu: Types.ShrineMenuSession, selectedShrine: () -> string? }
): ScreenGui
	local session = props.shrineMenu
	local gui, panel, scale, layout = ManagementPanel(scope, "Shrine", "Fire Shrine", {
		{ name = "Mythlings", icon = "rbxassetid://15909461117", color = Theme.tabIcon.mythlings },
		{ name = "Production", icon = "rbxassetid://15562720000", color = Theme.tabIcon.materials },
	})
	local mythlings, production = panel.Tabs.Mythlings, panel.Tabs.Production
	mythlings.NextSelectionRight = production
	production.NextSelectionLeft = mythlings
	production.NextSelectionRight = production
	mythlings.NextSelectionLeft = mythlings
	local empty = Panel.CreateEmptyState({ parent = panel.Content, root = panel.rootScale })
	local fire = Theme.Element("Fire")
	if fire then
		empty.Icon.Image = fire.image
		empty.Icon.ImageColor3 = Color3.new(1, 1, 1)
		empty.IconDisc.BackgroundColor3 = fire.core
	end
	local active = mythlings
	local pending = false
	local view: Shared.ShrineView? = nil
	local stopSlide: (() -> ())? = nil
	local function cancelSlide()
		if stopSlide then
			stopSlide()
			stopSlide = nil
		end
	end

	local function ready(): boolean
		return not pending
			and not stopSlide
			and view ~= nil
			and MenuState.GetActiveName() == "Shrine"
	end
	local function lock(sent: boolean): boolean
		if sent then
			pending = true
			panel.Content.Interactable = false
		end
		return sent
	end
	local function restore()
		panel.Card.Interactable = true
		if Input.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = active.NextSelectionDown or active
		end
	end
	local picker = Collect.Create(gui, function(amount)
		return ready() and lock(session.Collect(amount))
	end, restore)
	local details = Details.Create(panel, scale, function()
		if view and view.canCollect and active == production and ready() then
			panel.Card.Interactable = false
			picker.Open(view)
		end
	end)
	local workers = Workers.Create(
		panel,
		scale,
		details.Action,
		details.Info,
		function(slotId, workerId, remove)
			if not ready() or active ~= mythlings or picker.Root.Visible then
				return false
			end
			return lock(
				if remove
					then session.Remove(slotId, workerId)
					else session.Assign(slotId, workerId)
			)
		end
	)
	local output = Production.Create(panel, scale)

	-- Slide only the left column. Keep the Shrine and its actions in place.
	local mask = Instance.new("Frame")
	mask.Name = "Pages"
	mask.ClipsDescendants = true
	mask.BackgroundTransparency = 1
	mask.Parent = panel.Content
	local column = details.Column
	local function fitPages()
		local width = panel.Content.AbsoluteSize.X / scale.Scale
		mask.Size = UDim2.new(0, math.max(0, width - column.AbsoluteSize.X / scale.Scale), 1, 0)
		for _, page in { workers.Root, output.Root } do
			page.Size = UDim2.new(0, width, 1, 0)
		end
	end
	column:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPages)
	panel.Content:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPages)
	workers.Root.Parent = mask
	output.Root.Parent = mask
	fitPages()

	local outside = Instance.new("TextButton")
	outside.Name = "Dismiss"
	outside.Text = ""
	outside.BackgroundTransparency = 1
	outside.Selectable = false
	outside.Size = UDim2.fromScale(1, 1)
	outside.ZIndex = 0
	outside.Parent = gui
	panel.Card.Active = true
	ButtonUtil.HookClick(outside, function()
		if not picker.Root.Visible then
			MenuState.Close("Shrine")
		end
	end)
	local function focus()
		if MenuState.GetActiveName() ~= "Shrine" or not gui.Enabled then
			return
		end
		if Input.PreferredInput == Enum.PreferredInput.Gamepad then
			if panel.MotionRoot.Position == UDim2.new() then
				GuiService.SelectedObject = if picker.Root.Visible
					then picker.Focus
					else active.NextSelectionDown or active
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

	local function selectTab(tab: TextButton, animate: boolean)
		cancelSlide()
		active = tab
		details.Reset()
		details.Show(tab)
		Panel.SetTabActive(mythlings, tab == mythlings)
		Panel.SetTabActive(production, tab == production)
		local old = if tab == mythlings then output.Root else workers.Root
		local nextPage = if tab == mythlings then workers.Root else output.Root
		old.Interactable = false
		nextPage.Interactable = true
		if animate then
			stopSlide = Motion.TransitionTab(
				{ old },
				{ nextPage },
				if tab == production then 1 else -1,
				function()
					cancelSlide()
					focus()
				end
			)
		else
			old.Visible = false
			nextPage.Position = UDim2.new()
			nextPage.GroupTransparency = 0
			nextPage.Visible = view ~= nil
			focus()
		end
	end
	local function switch(tab: TextButton)
		if not ready() or picker.Root.Visible then
			return
		end
		if tab ~= active then
			selectTab(tab, true)
		else
			focus()
		end
	end
	for _, tab in { mythlings, production } do
		ButtonUtil.HookClick(tab, function()
			switch(tab)
		end)
	end
	table.insert(
		scope,
		Input.InputBegan:Connect(function(input)
			if
				MenuState.GetActiveName() ~= "Shrine"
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
				if picker.Root.Visible then
					picker.Dismiss()
				elseif not view or not details.Dismiss(active) then
					MenuState.Close("Shrine")
				end
			elseif key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1 then
				switch(if active == mythlings then production else mythlings)
			end
		end)
	)

	local function receive(snapshot: Shared.ShrineView?, code: string?)
		local first = not view
		local afterAction = pending
		pending = false
		panel.Content.Interactable = true
		view = snapshot
		empty.Root.Visible = snapshot == nil
		details.Update(snapshot)
		if not snapshot then
			picker.Close()
			panel.Card.Interactable = true
			empty.TitleLabel.Text = if code then "Shrine unavailable" else "Loading Shrine…"
			empty.BodyLabel.Text = if code
				then ERRORS[code] or "Reopen the Shrine to try again."
				else ""
			mythlings.NextSelectionDown = mythlings
			production.NextSelectionDown = production
			selectTab(mythlings, false)
			return
		end
		workers.Update(snapshot)
		output.Update(snapshot)
		details.Show(active)
		picker.Update(snapshot)
		if first then
			selectTab(if snapshot.stored > 0 then production else mythlings, false)
		elseif afterAction then
			focus()
		end
	end
	local function result(action: string, reply: Shared.TransactionResult?)
		if action == "Collect" then
			picker.Close()
			panel.Card.Interactable = true
		end
		if not reply then
			Toast.Show("Change unconfirmed. Refreshing your Shrine…")
		elseif not reply.ok then
			Toast.Show(
				ERRORS[reply.code or ""] or "Unable to make that change. Check the updated Shrine."
			)
		elseif action == "Collect" and view and reply.values then
			Toast.Show(
				`Collected {reply.values.collected} {Materials[view.materialId].displayName}. {reply.values.remaining} stored.`
			)
		else
			Toast.Show(if action == "Remove" then "Mythling removed." else "Mythling assigned.")
		end
	end
	local function reset()
		workers.Reset()
		details.Reset()
	end
	local transition = Motion.CreateMenuTransition({
		screenGui = gui,
		motionRoot = panel.MotionRoot,
		panelName = "Shrine",
		onOpen = function()
			reset()
			local id = props.selectedShrine()
			receive(nil, if id then nil else "ShrineUnavailable")
			if id then
				session.Open(id, receive, result)
			end
		end,
		onCloseStart = function()
			session.Close()
			view = nil
			picker.Close()
			cancelSlide()
			if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
				GuiService.SelectedObject = nil
			end
		end,
		onClosed = reset,
	})
	table.insert(scope, MenuState.Register("Shrine", transition))
	table.insert(scope, transition.Destroy)
	table.insert(scope, cancelSlide)
	return gui
end

return Shrine
