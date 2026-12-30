--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Crafting

local GuiService = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Shared = require(ReplicatedStorage.Shared.Types)
local Ui = script.Parent.Parent
local Types = require(Ui.Parent.Types)
local Panel = require(Ui.Components.Panel)
local Theme = require(Ui.Theme)
local Motion = require(Ui.Motion)
local MenuState = require(Ui.State.MenuState)
local Toast = require(Ui.State.ToastBus)
local hook = require(Ui.ButtonUtil).HookClick
local ManagementPanel = require(script.Parent.ManagementPanel)
local Gallery = require(script.Parent.Inventory.Gallery)
local Visuals = require(script.Visuals)
local Page = require(script.Page)
local Inbox = require(script.Inbox)
local Dialog = require(script.Dialog)
local Review = require(script.Review)

local errors: { [string]: string } = {
	OutOfRange = "Move closer to your Crafting Station.",
	CharacterUnavailable = "Return to your Crafting Station.",
	StationChanged = "Reopen your Crafting Station.",
	StationUnavailable = "This Crafting Station is unavailable.",
	StaleRevision = "Your inventory changed. Review the updated details.",
	QueueFull = "Your crafting queue is full.",
	InboxFull = "Collect finished items from the Inbox first.",
	InboxChanged = "Your Inbox changed. Check the remaining items.",
	InvalidRecipe = "Your recipes changed. Review the updated list.",
	RecipeChanged = "This recipe changed. Review its new cost.",
	InventoryFull = "Free an Equipment slot in Inventory.",
	InsufficientGold = "You need more Gold.",
	InsufficientMaterials = "You need more Materials.",
	RateLimited = "Please wait a moment before trying again.",
}

type View = Shared.CraftingStationView
type Row = Shared.CraftingRecipeView
local function Crafting(
	scope: Fusion.Scope<typeof(Fusion)>,
	props: {
		crafting: Types.CraftingSession,
		selectedStation: () -> string?,
	}
): ScreenGui
	local session = props.crafting
	local gui, panel, scale, layout, outside =
		ManagementPanel(scope, "Crafting", "Crafting Station", {
			{
				name = "Weapons",
				icon = "rbxassetid://16181366859",
				color = Theme.tabIcon.equipment,
			},
			{
				name = "Consumables",
				icon = "rbxassetid://16181402439",
				color = Theme.tabIcon.consumables,
			},
		})
	local empty = Panel.CreateEmptyState({ parent = panel.Content, root = panel.rootScale })
	local view: View? = nil
	local rows: { Row } = {}
	local tabs = { panel.Tabs.Weapons, panel.Tabs.Consumables }
	local choice = { 1, 1 }
	local tab = 1
	local pending = false
	local mode = ""
	local jobId: string? = nil
	local showJob: (string) -> ()
	local mail: Inbox.Selection = { checked = {}, page = 1 }
	local modal: Dialog.Handle? = nil
	local panelTint = panel.MotionRoot.GroupColor3
	local scrim = Theme.surface.modalScrim
	local dimmedTint = panelTint:Lerp(scrim.color, 1 - scrim.transparency)
	local anchor: GuiButton? = nil
	local origin: GuiButton? = nil
	local function focus(button: GuiButton?)
		if not gui.Enabled or MenuState.GetActiveName() ~= "Crafting" then
			return
		end
		if Gallery.Gamepad() then
			if panel.MotionRoot.Position == UDim2.new() then
				GuiService.SelectedObject = button
			end
		elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
	end
	local function clear()
		if modal then
			modal.Root:Destroy()
		end
		modal = nil
		panel.MotionRoot.GroupColor3 = panelTint
		panel.Card.Interactable = true
	end
	local function dismiss()
		if pending then
			return
		end
		clear()
		mode = ""
		mail = { checked = {}, page = 1 }
		focus(if origin and origin.Selectable and origin.Visible then origin else anchor)
	end
	local function lock(sent: boolean)
		if sent then
			pending = true
			if modal then
				modal.Card.Interactable = false
				local title = modal.Card:FindFirstChild("Title")
				if title and title:IsA("TextLabel") then
					title.Text = if mode == "Inbox"
						then "Collecting…"
						elseif mode == "Cancel" then "Cancelling…"
						else "Starting craft…"
				end
			end
		else
			Toast.Show("Review the updated station and try again.")
			dismiss()
		end
	end
	local function redraw()
		local snapshot = view
		local recipe = rows[choice[tab]]
		if not snapshot or not recipe or mode == "" or pending then
			return
		end
		local focused = GuiService.SelectedObject
		local previous = if modal
				and focused
				and focused:IsDescendantOf(modal.Card)
			then focused:GetAttribute("JobId")
			else nil
		clear()
		local color = if tab == 1 then Theme.tabIcon.equipment else Theme.tabIcon.consumables
		local dialog: Dialog.Handle? = nil
		if mode == "Inbox" and #snapshot.inbox > 0 then
			dialog = Inbox.Create(gui, snapshot.inbox, mail, color, dismiss, function(ids)
				if not pending then
					lock(session.Collect(ids))
				end
			end, redraw)
		elseif mode == "Info" and recipe.discovered then
			dialog = Review.Info(gui, Visuals.Product(recipe, true), dismiss)
		elseif mode == "Craft" and recipe.canStart then
			dialog = Review.Craft(gui, snapshot, recipe, color, dismiss, function()
				if not pending then
					lock(session.Start(recipe))
				end
			end)
		elseif mode == "CraftingProgress" and #snapshot.queue > 0 then
			dialog = Review.Queue(gui, snapshot, dismiss, showJob)
		elseif mode == "Cancel" then
			for _, job in snapshot.queue do
				if job.canCancel and job.jobId == jobId then
					dialog = Review.Cancel(gui, snapshot, job, dismiss, function()
						if not pending then
							lock(session.Cancel(job.jobId))
						end
					end)
					break
				end
			end
		end
		if not dialog then
			dismiss()
			return
		end
		modal = dialog
		-- Tint only the rounded menu. The shared backdrop already dims the world.
		panel.MotionRoot.GroupColor3 = dimmedTint
		panel.Card.Interactable = false
		local target = dialog.Focus
		if previous then
			for _, child in dialog.Body:GetChildren() do
				if child:IsA("GuiButton") and child:GetAttribute("JobId") == previous then
					target = child
					break
				end
			end
		end
		focus(target)
	end

	local page: typeof(Page.Create(panel, scale, function() end, function() end))
	local function draw()
		local snapshot = view
		if not snapshot then
			return
		end
		rows = Visuals.Recipes(snapshot, tab == 2)
		local ready = #rows > 0
		empty.Root.Visible = not ready
		page.Root.Visible = ready
		if not ready then
			empty.TitleLabel.Text = "Recipes unavailable"
			empty.BodyLabel.Text = "Reopen the Crafting Station."
			anchor = nil
			return
		end
		choice[tab] = math.clamp(choice[tab], 1, #rows)
		local position: number? = nil
		for i, job in snapshot.queue do
			if job.jobId == jobId then
				position = i
				break
			end
		end
		if not position then
			jobId = nil
		end
		anchor = page.Update(snapshot, rows, choice[tab], tab == 2, position)
		page.Tick(snapshot.queue[1], workspace:GetServerTimeNow())
	end
	showJob = function(id: string)
		local snapshot = view
		if not snapshot or pending then
			return
		end
		for _, job in snapshot.queue do
			if job.jobId == id then
				local potions = job.resultKind == "Consumable"
				local recipes = Visuals.Recipes(snapshot, potions)
				for i, recipe in recipes do
					if recipe.recipeId == job.recipeId then
						clear()
						mode = ""
						jobId = id
						tab = if potions then 2 else 1
						choice[tab] = i
						draw()
						focus(page.Progress)
						return
					end
				end
				-- Retired recipes can still have a paid, cancellable job.
				jobId = id
				mode = "Cancel"
				redraw()
				return
			end
		end
	end
	local function pick(index: number)
		if not view or modal or not rows[index] or pending then
			return
		end
		jobId = nil
		choice[tab] = index
		draw()
		focus(
			if page.Action.Active
				then page.Action
				elseif page.Info.Visible then page.Info
				else anchor
		)
	end
	local function open(kind: string)
		if pending or modal or not view then
			return
		end
		origin = if kind == "Inbox"
			then page.Inbox
			elseif kind == "CraftingProgress" then page.Progress
			elseif kind == "Info" then page.Info
			else page.Action
		mode = kind
		redraw()
	end
	page = Page.Create(panel, scale, pick, open)
	if workspace.CurrentCamera then
		layout(workspace.CurrentCamera.ViewportSize)
	end
	local function switch(index: number)
		if pending or modal or not view or not tabs[index].Visible then
			return
		end
		jobId = nil
		tab = index
		draw()
		focus(anchor)
	end
	for i, button in tabs do
		button.Visible = false
		hook(button, function()
			switch(i)
		end)
	end
	hook(outside, function()
		if not modal then
			MenuState.Close("Crafting")
		end
	end)

	local function receive(snapshot: View?, code: string?)
		local refocus = not view or pending
		local previous = if view then rows[choice[tab]] else nil
		if view and snapshot and not pending and #snapshot.inbox > #view.inbox then
			local ready = snapshot.inbox[#snapshot.inbox]
			Toast.Show(Visuals.Product(ready, true).name .. " ready in Inbox.")
		end
		view = snapshot
		pending = false
		local visible = { false, false }
		if snapshot then
			for _, recipe in snapshot.recipes do
				visible[if recipe.resultKind == "Consumable" then 2 else 1] = true
			end
		end
		for i, button in tabs do
			button.Visible = visible[i]
		end
		if workspace.CurrentCamera then
			layout(workspace.CurrentCamera.ViewportSize)
		end
		if not snapshot then
			clear()
			mode = ""
			anchor = nil
			empty.Root.Visible = true
			empty.TitleLabel.Text = if code
				then "Crafting Station unavailable"
				else "Loading recipes…"
			empty.BodyLabel.Text = if code
				then errors[code] or "Reopen the station to try again."
				else ""
			page.Root.Visible = false
			page.Inbox.Visible = false
			focus(panel.CloseButton)
			return
		end
		if not tabs[tab].Visible then
			tab = if visible[1] then 1 else 2
			refocus = true
		end
		page.Inbox.Visible = true
		draw()
		-- A filtered recipe list must never retarget an open confirmation by index.
		local current = rows[choice[tab]]
		if
			(mode == "Craft" or mode == "Info")
			and previous
			and (not current or previous.recipeId ~= current.recipeId)
		then
			clear()
			mode = ""
			refocus = true
		end
		if mode ~= "" then
			redraw()
		elseif
			refocus or (GuiService.SelectedObject == page.Progress and not page.Progress.Selectable)
		then
			focus(anchor)
		end
	end
	local function result(action: string, reply: Shared.TransactionResult?)
		if not reply or not reply.ok then
			Toast.Show(
				if reply
					then errors[reply.code or ""] or "Unable to complete that action."
					else "Change unconfirmed. Refreshing the station…"
			)
		elseif action == "Collect" and reply.values then
			local n = reply.values.collected
			Toast.Show(if n == 1 then "Collected 1 item." else `Collected {n} items.`)
			mail.checked = {}
		elseif action == "Cancel" then
			local status = reply.values and reply.values.status
			Toast.Show(
				if status == "Cancelled"
					then "Craft cancelled and refunded."
					elseif status == "Ready" then "Craft finished. Check your Inbox."
					else "Craft complete."
			)
		elseif action == "Start" then
			Toast.Show(if view and #view.queue > 0 then "Added to queue." else "Crafting started.")
		end
		if mode ~= "Inbox" then
			mode = ""
			clear()
		end
	end
	local function refocus()
		focus(if modal then modal.Focus else anchor)
	end
	table.insert(scope, panel.MotionRoot:GetPropertyChangedSignal("Position"):Connect(refocus))
	table.insert(
		scope,
		Input:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			if workspace.CurrentCamera then
				layout(workspace.CurrentCamera.ViewportSize)
			end
			refocus()
		end)
	)
	table.insert(
		scope,
		Input.InputBegan:Connect(function(input)
			if
				MenuState.GetActiveName() ~= "Crafting"
				or GuiService.MenuIsOpen
				or Input:GetFocusedTextBox()
			then
				return
			end
			local key = input.KeyCode
			local back = key == Enum.KeyCode.ButtonB
			if key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1 then
				switch(3 - tab)
				return
			end
			if
				not back
				and key ~= Enum.KeyCode.Backspace
				and not (
					key == Enum.KeyCode.E
					and panel.MotionRoot.Position == UDim2.new()
					and panel.MotionRoot.GroupTransparency == 0
				)
			then
				return
			end
			if modal then
				dismiss()
			elseif
				back
				and (
					GuiService.SelectedObject == page.Action
					or GuiService.SelectedObject == page.Info
				)
			then
				focus(anchor)
			else
				MenuState.Close("Crafting")
			end
		end)
	)
	table.insert(
		scope,
		RunService.Heartbeat:Connect(function()
			if not view or not view.queue[1] then
				return
			end
			local now = workspace:GetServerTimeNow()
			page.Tick(view.queue[1], now)
			if modal and modal.Tick then
				modal.Tick(now)
			end
		end)
	)
	local transition = Motion.CreateMenuTransition({
		screenGui = gui,
		motionRoot = panel.MotionRoot,
		panelName = "Crafting",
		onOpen = function()
			tab = 1
			choice = { 1, 1 }
			local id = props.selectedStation()
			receive(nil, if id then nil else "StationUnavailable")
			if id then
				session.Open(id, receive, result)
			end
		end,
		onCloseStart = function()
			session.Close()
			jobId = nil
			view = nil
			origin = nil
			mode = ""
			pending = false
			mail = { checked = {}, page = 1 }
			clear()
			if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
				GuiService.SelectedObject = nil
			end
		end,
	})
	table.insert(scope, MenuState.Register("Crafting", transition))
	table.insert(scope, transition.Destroy)
	return gui
end

return Crafting
