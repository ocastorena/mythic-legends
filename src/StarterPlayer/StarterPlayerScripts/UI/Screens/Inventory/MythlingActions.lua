--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/MythlingActions

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local Config = ReplicatedStorage.Shared.Configurations
local Shared = require(ReplicatedStorage.Shared.Types)
local Forms = require(Config.MythlingForms)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Toast = require(Ui.State.ToastBus)
local MenuState = require(Ui.State.MenuState)
local Gallery = require(script.Parent.Gallery)
local Theme = require(Ui.Theme)
local ElementIcon = require(Ui.Components.ElementIcon)
local Panel = require(Ui.Components.Panel)
local ConfirmationLayout = require(script.Parent.ConfirmationLayout)
local Details = require(script.Parent.MythlingDetails)
local newRequest = require(script.Parent.InventoryRequest)

local Actions = {}
type Quote =
	{ kind: "Sell", id: string, formId: string, gold: number }
	| { kind: "Evolve", id: string, formId: string, target: string }

local function evolutionPreview(entry: Shared.MythlingEntry, target: string): string
	local level, xp = entry.level or 1, math.floor(entry.xp or 0)
	local from, to = Forms[entry.typeId], Forms[target]
	local currentRate, nextRate = Details.Rate(entry.typeId, level), Details.Rate(target, level)
	return `Yield   {currentRate} → {nextRate}\nSale value   {from.sale.gold} → {to.sale.gold} Gold\nKeep level {level} and {xp} XP.`
end

local function quotedEntry(data: Types.LocalDataApi, quote: Quote): Shared.MythlingEntry?
	local owned = data.Peek("mythlings")
	local entry: Shared.MythlingEntry? = owned and owned[quote.id]
	local form = Forms[quote.formId]
	if not entry or entry.legacyPrototype or entry.typeId ~= quote.formId or not form then
		return nil
	end
	local available = data.Peek("availableMythlingForms")
	if quote.kind == "Sell" then
		local slots = data.Peek("mythlingShrineSlots")
		if
			not available
			or available[quote.formId] ~= true
			or not slots
			or slots[quote.id]
			or entry.standId
			or form.sale.gold ~= quote.gold
		then
			return nil
		end
	else
		local evolution = Details.Evolution(entry, available)
		if
			not evolution
			or evolution.targetFormId ~= quote.target
			or (entry.level or 1) < evolution.requiredLevel
		then
			return nil
		end
	end
	return entry
end

local function confirmedAction(data: Types.LocalDataApi, quote: Quote): Types.MythlingAction?
	if not quotedEntry(data, quote) then
		return nil
	end
	local request = newRequest(data)
	if not request then
		return nil
	end
	if quote.kind == "Sell" then
		return {
			name = "SellMythling",
			request = {
				requestId = request.requestId,
				expectedRevision = request.expectedRevision,
				workerId = quote.id,
				expectedFormId = quote.formId,
				expectedGoldValue = quote.gold,
			},
		}
	end
	return {
		name = "EvolveMythling",
		request = {
			requestId = request.requestId,
			expectedRevision = request.expectedRevision,
			workerId = quote.id,
			expectedFormId = quote.formId,
			expectedTargetFormId = quote.target,
		},
	}
end

function Actions.Create(
	gui: ScreenGui,
	data: Types.LocalDataApi,
	controller: Types.InventoryControllerApi,
	click: (GuiButton, () -> ()) -> ()
)
	local modal = Panel.CreateModal({
		parent = gui,
		root = Theme.Root(
			if workspace.CurrentCamera
				then workspace.CurrentCamera.ViewportSize
				else Vector2.new(1280, 720)
		),
		name = "MythlingDialog",
		subtitle = true,
		body = true,
		confirm = "Confirm",
		cancel = "Cancel",
	})
	local confirm = assert(modal.ConfirmButton, "Missing ConfirmButton")
	local cancel = assert(modal.CancelButton, "Missing CancelButton")
	local subtitle = assert(modal.SubtitleLabel, "Missing SubtitleLabel")
	local setSubtitle = ElementIcon.Bind(subtitle)
	local body = assert(modal.BodyLabel, "Missing BodyLabel")
	modal.Card.SelectionGroup = true
	confirm.NextSelectionLeft = cancel
	local block = modal.Root:FindFirstChild("Blocker") :: TextButton
	block.Selectable = false
	ConfirmationLayout.BindConfirmation(gui, modal)
	local quote: Quote? = nil
	local pending = false
	local focusRequested = false
	local returnFocus: GuiObject? = nil
	local function close()
		modal:Close()
		quote = nil
	end
	click(cancel, close)
	modal.Root:GetPropertyChangedSignal("Visible"):Connect(function()
		if not modal.Root.Visible then
			quote = nil
			if
				returnFocus
				and returnFocus.Parent
				and gui.Enabled
				and MenuState.GetActiveName() == "Inventory"
				and focusRequested
				and returnFocus.Visible
				and returnFocus.Selectable
			then
				GuiService.SelectedObject = returnFocus
			end
			returnFocus = nil
			focusRequested = false
		end
	end)
	local function focus()
		focusRequested = true
		GuiService.SelectedObject = cancel
	end
	local function refresh()
		local selected = quote
		if not selected then
			return
		end
		local entry = quotedEntry(data, selected)
		if not entry then
			close()
		elseif selected.kind == "Evolve" then
			body.Text = evolutionPreview(entry, selected.target)
		end
	end
	local function show(
		kind: "Sell" | "Evolve",
		id: string,
		entry: Shared.MythlingEntry,
		assigned: boolean,
		source: GuiButton
	)
		local available = data.Peek("availableMythlingForms")
		local form = Forms[entry.typeId]
		if
			pending
			or not form
			or entry.legacyPrototype
			or not available
			or available[entry.typeId] ~= true
		then
			return
		end
		local name = Details.Name(entry.typeId)
		local level = entry.level or 1
		local evolution = Details.Evolution(entry, available)
		if kind == "Evolve" and (not evolution or level < evolution.requiredLevel) then
			return
		end
		local revision = data.Peek("transactionRevision")
		quote = nil
		modal.TitleLabel.Text = name
		modal.IconDisc.Image = Details.Image(entry) or ""
		modal.IconDisc.BackgroundColor3 = Theme.surface.cell.color
		setSubtitle(form.element, `{form.element}  •  {form.rarity}  •  Level {level}`)
		confirm.Visible = false
		cancel.Text = "Close"
		if type(revision) ~= "number" then
			body.Text = "Waiting for inventory to sync."
		elseif kind == "Sell" then
			local gold = form.sale.gold
			modal.TitleLabel.Text = `Sell {name}?`
			body.Text = if assigned
				then "Unassign this Mythling before selling it."
				else `Permanently remove this copy for {gold} Gold? This cannot be undone.`
			if not assigned then
				quote = { kind = "Sell", id = id, formId = entry.typeId, gold = gold }
				confirm.Text = `Sell for {gold} Gold`
				Panel.SetButtonEnabled(confirm, true, Theme.accent.red)
			end
		elseif evolution then
			local target = evolution.targetFormId
			local nextForm = Forms[target]
			modal.TitleLabel.Text = `Evolve {name}?`
			setSubtitle(
				nextForm.element,
				`{Details.Name(target)}  •  {nextForm.rarity}  •  Level {evolution.requiredLevel} required`
			)
			body.Text = evolutionPreview(entry, target)
			quote = { kind = "Evolve", id = id, formId = entry.typeId, target = target }
			confirm.Text = "Evolve"
			Panel.SetButtonEnabled(confirm, true, Theme.accent.gold)
		end
		if quote then
			confirm.Visible = true
			cancel.Text = "Cancel"
		end
		cancel.NextSelectionRight = if confirm.Visible then confirm else cancel
		local selected = GuiService.SelectedObject
		returnFocus = source
		modal:Open()
		if Gallery.Gamepad() or (selected and selected:IsDescendantOf(gui)) then
			focus()
		end
	end

	click(confirm, function()
		local selected = quote
		if pending or not selected or not modal.Root.Visible then
			return
		end
		local action = confirmedAction(data, selected)
		if not action then
			close()
			Toast.Show("Inventory changed. Review this Mythling again.")
			return
		end
		pending = true
		quote = nil
		confirm.Text = "Working…"
		Panel.SetButtonEnabled(confirm, false)
		local ok, code = controller.SubmitMythlingAction(action)
		pending = false
		if not gui.Parent then
			return
		end
		close()
		if ok then
			Toast.Show(
				if selected.kind == "Sell"
					then `Sold for {selected.gold} Gold.`
					else "Mythling evolved."
			)
		elseif code == "WorkerAlreadyAssigned" then
			Toast.Show("Unassign this Mythling first.")
		else
			Toast.Show("Could not confirm. Check your inventory and try again.")
		end
	end)
	return {
		Show = show,
		Refresh = refresh,
		Close = close,
		Root = modal.Root,
		Focus = focus,
	}
end
return Actions
