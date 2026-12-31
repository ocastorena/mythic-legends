--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Shared = require(ReplicatedStorage.Shared.Types)
local Materials = require(ReplicatedStorage.Shared.Configurations.Materials)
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
local Gallery = require(script.Parent.Inventory.Gallery)
local Map = require(script.Map)
local Details = require(script.Details)
local Workers = require(script.Workers)
local Upgrade = require(script.Upgrade)
local Collect = require(script.Collect)

type Dialog = {
	Focus: TextButton,
	Close: () -> (),
	Dismiss: () -> (),
	Update: (Shared.ShrineView) -> (),
}

local ERRORS: { [string]: string } = {
	OutOfRange = "Move closer to your Shrine.",
	CharacterUnavailable = "Return to your Shrine.",
	ShrineUnavailable = "This Shrine is no longer available.",
	ShrineNotOwned = "This Shrine is no longer in your Base.",
	StaleRevision = "Your Shrine changed. Review the updated details.",
	InventoryFull = "Make room in Inventory to collect Materials.",
	QuantityChanged = "The available amount changed. Choose a new quantity.",
	NothingToCollect = "There are no whole Materials to collect yet.",
	AssignmentChanged = "This slot changed. Check the current Mythling.",
	WorkerAlreadyAssigned = "That Mythling is already assigned.",
	WorkerNotOwned = "That Mythling is no longer in your Inventory.",
	SlotOccupied = "This slot is occupied. Choose an empty slot.",
	LevelChanged = "The Shrine level changed. Check its details again.",
	PriceChanged = "The upgrade price changed. Check the new cost.",
	MaterialChanged = "The required Material changed. Review the new offer.",
	InsufficientGold = "Not enough Gold.",
	InsufficientMaterials = "Collect the required Materials first.",
	MaxLevel = "Your Shrine is already at maximum level.",
	RateLimited = "Please wait a moment and try again.",
}

local function Shrine(
	scope: Fusion.Scope<typeof(Fusion)>,
	props: {
		localData: Types.LocalDataApi,
		shrineMenu: Types.ShrineMenuSession,
		selectedShrine: () -> (string?, string?),
	}
): ScreenGui
	local session = props.shrineMenu
	local gui, panel, scale, layout, outside = ManagementPanel(scope, "Shrine", "Manage Shrine", {})
	local empty = Panel.CreateEmptyState({ parent = panel.Content, root = panel.rootScale })
	local selection: Details.Selection = "Shrine"
	local anchor: GuiObject? = nil
	local destination: GuiObject? = nil
	local pending = false
	local view: Shared.ShrineView? = nil

	local function focus(target: GuiObject?)
		if MenuState.GetActiveName() ~= "Shrine" or not gui.Enabled then
			return
		end
		if Gallery.Gamepad() then
			if panel.MotionRoot.Position == UDim2.new() then
				GuiService.SelectedObject = target
			end
		elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
	end
	local function restore()
		panel.Card.Interactable = true
		focus(destination or anchor)
	end
	local function ready(): boolean
		return not pending and view ~= nil and MenuState.GetActiveName() == "Shrine"
	end
	local function lock(sent: boolean): boolean
		if sent then
			pending = true
			panel.Content.Interactable = false
		end
		return sent
	end
	local guidedCollection = false
	local collect = Collect.Create(gui, function(amount)
		if not ready() or selection ~= "Basin" then
			return false
		end
		-- The server may replicate guide completion before the transaction reply arrives.
		guidedCollection = props.localData.Peek("guideStatus") == "active"
		return lock(session.Collect(amount))
	end, restore)
	local workers = Workers.Create(gui, function(slotId, workerId)
		return ready() and selection == slotId and lock(session.Assign(slotId, workerId))
	end, restore)
	local upgrade = Upgrade.Create(gui, function(offer)
		return ready() and selection == "Shrine" and lock(session.Upgrade(offer))
	end, restore)
	local function modal(): Dialog?
		if workers.Root.Visible then
			return workers
		elseif upgrade.Root.Visible then
			return upgrade
		elseif collect.Root.Visible then
			return collect
		end
		return nil
	end
	local function closeDialog()
		local dialog = modal()
		if dialog then
			dialog.Close()
		end
		panel.Card.Interactable = true
	end

	local function activate()
		local snapshot = view
		if not snapshot or not ready() or modal() then
			return
		end
		if selection == "Shrine" then
			if snapshot.upgrade then
				panel.Card.Interactable = false
				upgrade.Open(snapshot)
			end
		elseif selection == "Basin" then
			if snapshot.canCollect then
				panel.Card.Interactable = false
				collect.Open(snapshot)
			end
		else
			local slot = snapshot.slots[selection]
			local occupant = if slot.worker then slot.worker.workerId else slot.unavailableWorkerId
			if occupant then
				lock(session.Remove(slot.slotId, occupant))
			else
				panel.Card.Interactable = false
				workers.Open(snapshot, slot.slotId)
			end
		end
	end
	local details = Details.Create(panel, scale, activate)
	table.insert(scope, details.StopClock)
	local action, info = details.Action, details.Info
	local map: Map.Handle
	local function draw(snapshot: Shared.ShrineView)
		details.Update(snapshot, selection)
		destination = if action.Visible and action.Selectable
			then action
			elseif info.Visible and info.Selectable then info
			else nil
		anchor = map.Update(snapshot, selection, destination)
		action.NextSelectionLeft = anchor
		info.NextSelectionLeft = anchor
		panel.CloseButton.NextSelectionLeft = anchor
		panel.CloseButton.NextSelectionDown = if info.Visible then info else destination or anchor
	end
	local function choose(nextSelection: Details.Selection, activated: boolean)
		local snapshot = view
		if not snapshot or not ready() or modal() then
			return
		end
		if type(nextSelection) == "number" and not snapshot.slots[nextSelection] then
			return
		end
		if selection ~= nextSelection then
			selection = nextSelection
			draw(snapshot)
		elseif selection == "Shrine" and activated then
			details.Dismiss()
		end
		if activated and destination and Gallery.Gamepad() then
			focus(destination)
		end
	end
	map = Map.Create(panel, scale, choose)

	GuideHints.Bind(scope, "Shrine", function(hint): (GuiObject?, string?)
		local snapshot = view
		if
			not snapshot
			or not ready()
			or not gui.Enabled
			or panel.MotionRoot.Position ~= UDim2.new()
		then
			return nil, nil
		end
		if
			hint.kind == "Collect"
			and snapshot.shrineInstanceId == hint.shrineInstanceId
			and snapshot.canCollect
		then
			if collect.Root.Visible then
				return if collect.Confirm.Active then collect.Confirm else nil, nil
			elseif not modal() then
				if selection == "Basin" then
					return action, nil
				end
				return map.Basin, "Select the basin"
			end
		elseif hint.kind == "Assign" and snapshot.shrineInstanceId == hint.shrineInstanceId then
			local workerIndex: number? = nil
			for index, worker in snapshot.availableWorkers do
				if worker.workerId == hint.workerId then
					workerIndex = index
					break
				end
			end
			if not workerIndex then
				return nil, nil
			elseif workers.Root.Visible then
				return workers.GuideTarget(workerIndex), nil
			elseif not modal() then
				local firstOpen: ImageButton? = nil
				for _, slot in snapshot.slots do
					if not slot.worker and not slot.unavailableWorkerId then
						if selection == slot.slotId then
							return action, nil
						end
						firstOpen = firstOpen or map.Slots[slot.slotId]
					end
				end
				if firstOpen then
					return firstOpen, "Choose an empty slot"
				end
			end
		end
		return nil, nil
	end)

	ButtonUtil.HookClick(outside, function()
		if not modal() then
			MenuState.Close("Shrine")
		end
	end)
	local function refocus()
		local dialog = modal()
		focus(if dialog then dialog.Focus else anchor)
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
				MenuState.GetActiveName() ~= "Shrine"
				or GuiService.MenuIsOpen
				or Input:GetFocusedTextBox()
			then
				return
			end
			local key = input.KeyCode
			-- Don't immediately close on the same E press that activated the world prompt.
			local toggle = key == Enum.KeyCode.E
				and panel.MotionRoot.Position == UDim2.new()
				and panel.MotionRoot.GroupTransparency == 0
			local back = key == Enum.KeyCode.ButtonB
			if not back and key ~= Enum.KeyCode.Backspace and not toggle then
				return
			end
			local dialog = modal()
			if dialog then
				dialog.Dismiss()
			elseif view and details.Dismiss() then
				focus(info)
			elseif
				back and (GuiService.SelectedObject == action or GuiService.SelectedObject == info)
			then
				focus(anchor)
			elseif back and selection ~= "Shrine" and ready() then
				choose("Shrine", false)
				focus(anchor)
			else
				MenuState.Close("Shrine")
			end
		end)
	)

	local function receive(snapshot: Shared.ShrineView?, code: string?)
		local restoreFocus = not view or pending
		pending = false
		panel.Content.Interactable = true
		view = snapshot
		empty.Root.Visible = snapshot == nil
		if not snapshot then
			closeDialog()
			selection = "Shrine"
			anchor, destination = nil, nil
			map.Root.Visible = false
			details.Reset()
			empty.TitleLabel.Text = if code then "Shrine unavailable" else "Loading Shrine…"
			empty.BodyLabel.Text = if code
				then ERRORS[code] or "Reopen the Shrine to try again."
				else ""
			focus(nil)
			return
		end

		-- Checkpoints refresh counts and offers without changing the inspected card or dialog.
		if type(selection) == "number" and not snapshot.slots[selection] then
			closeDialog()
			selection = "Shrine"
			restoreFocus = true
		end
		draw(snapshot)
		local dialog = modal()
		if dialog then
			dialog.Update(snapshot)
		elseif restoreFocus or (GuiService.SelectedObject == action and not action.Selectable) then
			focus(anchor)
		end
		if code then
			Toast.Show(ERRORS[code] or "Showing the last confirmed Shrine details.")
		end
	end

	local function result(actionName: string, reply: Shared.TransactionResult?)
		closeDialog()
		if not reply then
			Toast.Show("Change unconfirmed. Refreshing your Shrine…")
		elseif not reply.ok then
			Toast.Show(
				ERRORS[reply.code or ""] or "Unable to make that change. Check the updated Shrine."
			)
		elseif actionName == "Collect" and view and reply.values then
			local count = reply.values.collected
			local material = Materials[view.materialId].displayName
			Toast.Show(
				if guidedCollection
					then `Nice work! Collected {count} {material}{if count == 1 then "" else "s"}.`
					else `Collected {count} {material}. {reply.values.remaining} stored.`
			)
		elseif actionName == "Upgrade" and view and reply.values then
			Toast.Show(
				`{Shrines[view.shrineId].displayName} upgraded to Level {reply.values.level}.`
			)
		else
			Toast.Show(
				if actionName == "Remove"
					then "Mythling returned to Inventory."
					else "Mythling assigned."
			)
		end
	end

	local transition = Motion.CreateMenuTransition({
		screenGui = gui,
		motionRoot = panel.MotionRoot,
		panelName = "Shrine",
		onOpen = function()
			local id, definitionId = props.selectedShrine()
			local definition = if definitionId then Shrines[definitionId] else nil
			local visual = if definition then Theme.Element(definition.element) else nil
			empty.IconDisc.Visible = visual ~= nil
			if visual then
				empty.Icon.Image = visual.image
				empty.IconDisc.BackgroundColor3 = visual.core
			end
			receive(nil, if id then nil else "ShrineUnavailable")
			if id then
				session.Open(id, receive, result)
			end
		end,
		onCloseStart = function()
			details.StopClock()
			session.Close()
			view = nil
			closeDialog()
			if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
				GuiService.SelectedObject = nil
			end
		end,
	})
	table.insert(scope, MenuState.Register("Shrine", transition))
	table.insert(scope, transition.Destroy)
	return gui
end

return Shrine
