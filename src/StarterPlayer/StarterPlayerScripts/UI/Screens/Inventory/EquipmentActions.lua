--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/EquipmentActions

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Hands = require(ReplicatedStorage.Shared.EquipmentHands)
local Catalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local Replacement = require(script.Parent.EquipmentReplacement)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local Toast = require(Ui.State.ToastBus)
local Details = require(script.Parent.EquipmentDetails)
local Actions = {}

function Actions.Create(
	gui: ScreenGui,
	data: Types.LocalDataApi,
	controller: Types.InventoryControllerApi,
	details: {
		Info: TextButton,
		Primary: TextButton,
		Sell: TextButton,
		Pending: (boolean) -> (),
	},
	click: (GuiButton, () -> ()) -> ()
)
	local replacement = Replacement.Create(gui, click, details.Primary)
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
	local fit = Instance.new("UIScale")
	fit.Parent = modal.Card
	local selected: string? = nil
	local item: Shared.ResolvedEquipment? = nil
	local equipped: Shared.EquipmentSlot? = nil
	local quote: Shared.SellEquipmentRequest? = nil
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
					elseif code == "NotEquippable" then "This item cannot be equipped yet."
					else "Equipment could not be updated. Check your inventory and try again."
			)
		end
	end)
	local function close()
		replacement.Close()
		quote = nil
		modal:Close()
	end
	modal.Root:GetPropertyChangedSignal("Visible"):Connect(function()
		if not modal.Root.Visible then
			quote = nil
			if restore and selected and gui.Enabled and restore.Visible then
				GuiService.SelectedObject = restore
			end
			restore = nil
		end
	end)
	local function openDialog(gear: Shared.ResolvedEquipment, source: TextButton)
		local selling = source == details.Sell
		confirm.Visible = selling
		cancel.Text = if selling then "Cancel" else "Close"
		cancel.NextSelectionRight = if selling then confirm else cancel
		local tint = if gear.element
			then Theme.ElementColor(gear.element)
			else Theme.tabIcon.equipment
		subtitle.Text =
			`{gear.rarity}  •  {gear.profile.equipmentType}  •  {gear.element or "No element"}`
		subtitle.TextColor3 = tint
		modal.IconDisc.BackgroundColor3 = tint
		modal.IconDisc.Image = gear.thumbnail
		fit.Scale = math.min(
			if GuiService:IsTenFootInterface() then 1.5 else 1,
			gui.AbsoluteSize.Y / 270,
			gui.AbsoluteSize.X / 400
		)
		restore = if GuiService.SelectedObject then source else nil
		modal:Open()
		if restore then
			GuiService.SelectedObject = cancel
		end
	end
	click(details.Info, function()
		local gear = item
		if not gear or modal.Root.Visible then
			return
		end
		quote = nil
		modal.TitleLabel.Text = gear.displayName
		body.Text = gear.description
		if Details.IsStarter(gear) then
			body.Text ..= "\nThis starter item stays in your inventory when unequipped. It cannot be sold or discarded."
		end
		openDialog(gear, details.Info)
	end)
	local function revision(): number?
		local value = data.Peek("transactionRevision")
		if type(value) == "number" then
			return value
		end
		Toast.Show("Waiting for inventory to sync.")
		return nil
	end
	click(details.Primary, function()
		local id, gear, version = selected, item, revision()
		if not id or not gear or not version or modal.Root.Visible or replacement.Root.Visible then
			return
		end
		if equipped then
			session.Submit({
				name = "UnequipEquipment",
				request = {
					requestId = `{version}:{HttpService:GenerateGUID(false)}`,
					expectedRevision = version,
					slot = equipped,
					expectedInstanceId = id,
				},
			})
			return
		end
		local loadout: Shared.CombatLoadout = data.Peek("combatLoadout") or {}
		local owned = data.Peek("equipment")
		local function resolve(key: string?): Shared.ResolvedEquipment?
			local entry = key and owned and owned[key]
			return if entry then Catalog.Resolve(entry.definitionId, entry.finishId) else nil
		end
		local right = resolve(loadout.primaryWeaponInstanceId)
		local choice =
			Hands.Replacement(loadout, gear.profile, if right then right.profile else nil)
		if choice == "Blocked" then
			return
		end
		local function submit(hand: Shared.EquipmentHand?)
			if selected ~= id or version ~= data.Peek("transactionRevision") then
				Toast.Show("Equipment changed. Review your hands and try again.")
				return
			end
			session.Submit({
				name = "EquipEquipment",
				request = {
					requestId = `{version}:{HttpService:GenerateGUID(false)}`,
					expectedRevision = version,
					instanceId = id,
					expectedDefinitionId = gear.definitionId,
					expectedFinishId = gear.finishId,
					replaceHand = hand,
				},
			})
		end
		if choice == "Free" then
			submit(nil)
			return
		end
		local left = resolve(loadout.secondaryWeaponInstanceId or loadout.shieldInstanceId)
		if not left or (choice == "Either" and not right) then
			Toast.Show("Unable to identify equipped items. Check your inventory.")
			return
		end
		replacement.Open(gear, left, if choice == "Either" then right else nil, submit)
	end)
	click(details.Sell, function()
		local id, gear, version = selected, item, revision()
		if
			not id
			or not gear
			or not version
			or equipped
			or Details.IsStarter(gear)
			or not gear.sellGold
		then
			return
		end
		local gold = gear.sellGold
		quote = {
			requestId = `{version}:{HttpService:GenerateGUID(false)}`,
			expectedRevision = version,
			instanceId = id,
			expectedDefinitionId = gear.definitionId,
			expectedFinishId = gear.finishId,
			expectedGold = gold,
		}
		modal.TitleLabel.Text = `Sell {gear.displayName}?`
		body.Text = `Permanently remove this copy for {gold} Gold? This cannot be undone.`
		confirm.Text = `Sell for {gold} Gold`
		Panel.SetButtonEnabled(confirm, true, Theme.accent.red)
		openDialog(gear, details.Sell)
	end)
	click(cancel, close)
	click(confirm, function()
		local request = quote
		if not request or not modal.Root.Visible then
			return
		end
		close()
		if
			request.instanceId ~= selected
			or equipped
			or request.expectedRevision ~= data.Peek("transactionRevision")
		then
			Toast.Show("Inventory changed. Review this item again.")
			return
		end
		session.Submit({ name = "SellEquipment", request = request })
	end)
	return {
		Select = function(
			id: string?,
			gear: Shared.ResolvedEquipment?,
			wearing: Shared.EquipmentSlot?
		)
			if selected ~= id or equipped ~= wearing then
				restore = nil
				close()
			end
			selected, item, equipped = id, gear, wearing
			session.Select(id)
		end,
		IsOpen = function()
			return modal.Root.Visible or replacement.Root.Visible
		end,
		Close = close,
		Destroy = session.Destroy,
	}
end

return Actions
