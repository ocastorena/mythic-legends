--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/EquipmentActions

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Catalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local Toast = require(Ui.State.ToastBus)
local MenuState = require(Ui.State.MenuState)
local ConfirmationLayout = require(script.Parent.ConfirmationLayout)
local Details = require(script.Parent.EquipmentDetails)
local newRequest = require(script.Parent.InventoryRequest)
local Actions = {}
local CHANGED = "Inventory changed. Review your equipment again."
type SaleQuote = { id: string, definitionId: string, finishId: string?, gold: number }

function Actions.Create(
	gui: ScreenGui,
	data: Types.LocalDataApi,
	controller: Types.InventoryControllerApi,
	details: {
		Primary: TextButton,
		More: TextButton,
		Pending: (boolean) -> (),
	},
	click: (GuiButton, () -> ()) -> (),
	isAvailable: (string, string?) -> boolean
)
	local modal = Panel.CreateModal({
		parent = gui,
		root = Theme.Root(gui.AbsoluteSize),
		name = "EquipmentDialog",
		subtitle = true,
		body = true,
		confirm = "Sell",
		cancel = "Cancel",
	})
	local cancel = assert(modal.CancelButton, "Missing CancelButton")
	local confirm = assert(modal.ConfirmButton, "Missing ConfirmButton")
	local subtitle = assert(modal.SubtitleLabel, "Missing SubtitleLabel")
	local body = assert(modal.BodyLabel, "Missing BodyLabel")
	cancel.NextSelectionRight = confirm
	confirm.NextSelectionLeft = cancel
	modal.Card.SelectionGroup = true
	modal.Card.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	modal.Card.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	modal.Card.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	modal.Card.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	ConfirmationLayout.BindConfirmation(gui, modal)
	local selected: string? = nil
	local item: Shared.ResolvedEquipment? = nil
	local equipped = false
	local quote: SaleQuote? = nil
	local restore: TextButton? = nil
	local returnToPrimary = false
	local session = controller.BindEquipmentView(function(pending)
		if pending then
			returnToPrimary = GuiService.SelectedObject == details.Primary
		end
		details.Pending(pending)
		if
			not pending
			and returnToPrimary
			and selected
			and gui.Enabled
			and details.Primary.Selectable
			and details.Primary:IsDescendantOf(gui)
		then
			GuiService.SelectedObject = details.Primary
			returnToPrimary = false
		end
	end, function(ok, code)
		if not ok then
			Toast.Show(
				if code == "RateLimited"
					then "Wait a moment and try again."
					elseif code == "EquipmentNotReady" or code == "NotEquippable" then CHANGED
					else "Equipment could not be updated. Check your inventory and try again."
			)
		end
	end)
	local function close()
		quote = nil
		modal:Close()
	end
	modal.Root:GetPropertyChangedSignal("Visible"):Connect(function()
		if not modal.Root.Visible then
			quote = nil
			if
				restore
				and selected
				and gui.Enabled
				and restore.Visible
				and MenuState.GetActiveName() == "Inventory"
			then
				GuiService.SelectedObject = restore
			end
			restore = nil
		end
	end)
	local function focus()
		restore = details.More
		GuiService.SelectedObject = cancel
	end
	local function openSale(gear: Shared.ResolvedEquipment)
		local visual = Theme.Element(gear.element)
		subtitle.Text =
			`{gear.rarity}  •  {gear.profile.equipmentType}  •  {gear.element or "No element"}`
		subtitle.TextColor3 = if visual then visual.tint else Theme.tabIcon.equipment
		modal.IconDisc.BackgroundTransparency = 1
		Theme.Corner(modal.IconDisc, 0)
		modal.IconDisc.Image = if visual then visual.image else gear.thumbnail
		local selectedControl = GuiService.SelectedObject
		modal:Open()
		if selectedControl then
			focus()
		end
	end
	click(details.Primary, function()
		local id, gear = selected, item
		if not id or not gear or modal.Root.Visible then
			return
		end
		if not equipped and not isAvailable(gear.definitionId, gear.finishId) then
			Toast.Show(CHANGED)
			return
		end
		local request = newRequest(data)
		if not request then
			Toast.Show("Waiting for inventory to sync.")
			return
		end
		if equipped then
			session.Submit({
				name = "UnequipEquipment",
				request = {
					requestId = request.requestId,
					expectedRevision = request.expectedRevision,
					slot = "PrimaryWeapon",
					expectedInstanceId = id,
				},
			})
			return
		end
		session.Submit({
			name = "EquipEquipment",
			request = {
				requestId = request.requestId,
				expectedRevision = request.expectedRevision,
				instanceId = id,
				expectedDefinitionId = gear.definitionId,
				expectedFinishId = gear.finishId,
			},
		})
	end)
	local function sell()
		local id, gear = selected, item
		if not id or not gear or equipped or Details.IsStarter(gear) or not gear.sellGold then
			return
		end
		if not isAvailable(gear.definitionId, gear.finishId) then
			Toast.Show(CHANGED)
			return
		end
		if type(data.Peek("transactionRevision")) ~= "number" then
			Toast.Show("Waiting for inventory to sync.")
			return
		end
		local gold = gear.sellGold
		quote = {
			id = id,
			definitionId = gear.definitionId,
			finishId = gear.finishId,
			gold = gold,
		}
		modal.TitleLabel.Text = "Sell equipment?"
		body.Text = `Sell {gear.displayName} for {gold} Gold? This cannot be undone.`
		confirm.Text = `Sell for {gold} Gold`
		Panel.SetButtonEnabled(confirm, true, Theme.accent.red)
		openSale(gear)
	end
	click(cancel, close)
	click(confirm, function()
		local sale = quote
		if not sale or not modal.Root.Visible then
			return
		end
		close()
		local owned = data.Peek("equipment")
		local entry = owned and owned[sale.id]
		local gear = entry and Catalog.Resolve(entry.definitionId, entry.finishId)
		local loadout: Shared.CombatLoadout? = data.Peek("combatLoadout")
		local request = newRequest(data)
		if
			not request
			or sale.id ~= selected
			or not gear
			or not isAvailable(gear.definitionId, gear.finishId)
			or Details.IsStarter(gear)
			or gear.definitionId ~= sale.definitionId
			or gear.finishId ~= sale.finishId
			or gear.sellGold ~= sale.gold
			or equipped
			or not loadout
			or loadout.primaryWeaponInstanceId == sale.id
			or loadout.secondaryWeaponInstanceId == sale.id
			or loadout.shieldInstanceId == sale.id
		then
			Toast.Show("Inventory changed. Review this item again.")
			return
		end
		session.Submit({
			name = "SellEquipment",
			request = {
				requestId = request.requestId,
				expectedRevision = request.expectedRevision,
				instanceId = sale.id,
				expectedDefinitionId = sale.definitionId,
				expectedFinishId = sale.finishId,
				expectedGold = sale.gold,
			},
		})
	end)
	return {
		Sell = sell,
		Select = function(id: string?, gear: Shared.ResolvedEquipment?, wearing: boolean)
			if selected ~= id or equipped ~= wearing then
				restore = nil
				close()
			end
			selected, item, equipped = id, gear, wearing
			session.Select(id)
		end,
		IsOpen = function()
			return modal.Root.Visible
		end,
		Close = close,
		Focus = focus,
		Destroy = session.Destroy,
	}
end

return Actions
