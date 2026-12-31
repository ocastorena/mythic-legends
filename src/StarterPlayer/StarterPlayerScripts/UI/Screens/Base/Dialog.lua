--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base/Dialog
-- A modal owns one immutable slot and quote. Nothing is sent until explicit confirmation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Config = ReplicatedStorage.Shared.Configurations
local Shrines = require(Config.Shrines)
local Materials = require(Config.Materials)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local Types = require(Ui.Parent.Types)
local Panel = require(Ui.Components.Panel)
local ButtonUtil = require(Ui.ButtonUtil)
local ElementIcon = require(Ui.Components.ElementIcon)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local Inventory = script.Parent.Parent.Inventory
local Controls = require(Inventory.EquipmentDetails)
local Gallery = require(Inventory.Gallery)
local number = require(Inventory.MaterialDetails).Number
local ShrinePreview = require(script.Parent.Parent.ShrinePreview)
local Locations = require(script.Parent.Locations)
local Offers = require(script.Parent.Offers)
local Picker = require(script.Parent.Picker)

local Dialog = {}

export type Handle = {
	Destroy: () -> (),
	Dismiss: () -> (),
	Focus: () -> GuiButton,
	BuildTarget: (number) -> GuiButton?,
}
type Props = {
	offers: { Shared.ShrineBuildOffer },
	expansion: Shared.BaseExpansionOffer?,
	slot: number,
	action: Types.BaseAction,
	owned: Shared.BaseShrineView?,
	preferred: string?,
	submit: (string?) -> boolean,
	restore: () -> (),
}

local function summary(card: Frame)
	local hero = frame("Preview", card)
	hero.BackgroundTransparency = 0
	hero.BackgroundColor3 = Color3.new(1, 1, 1)
	Theme.Corner(hero, Theme.radius.hero)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 180
	gradient.Parent = hero
	local art = ElementIcon.Create(hero)
	art.Name = "Shrine"
	art.Visible = true
	art.Position = UDim2.fromOffset(6, 3)
	art.Size = UDim2.new(0, 86, 1, -6)
	local title = Controls.Label(hero, "Name", "", 19, nil)
	title.FontFace = Theme.font.heavy
	local details = Controls.Label(hero, "Level", "", 14, Theme.textColors.body)
	local product = Controls.Label(hero, "Production", "", 14, nil)
	for i, label in { title, details, product } do
		label.Size = UDim2.new(1, -108, 0, 22)
		label.Position = UDim2.new(0, 98, 0.5, (i - 2) * 21 - 11)
	end
	local function display(id: string, level: number)
		local def = Shrines[id]
		local stats = def.levels[level]
		gradient.Color = Theme.ElementGradient(def.element, Theme.accent.gold)
		ShrinePreview(art, id)
		title.Text = def.displayName
		local slots = if stats.workerSlots == 1
			then "1 Mythling slot"
			else `{stats.workerSlots} Mythling slots`
		details.Text = `Level {level} · {slots} · {number(stats.capacity)} storage`
		product.Text = `Produces {Materials[def.materialId].displayName}`
		local visual = Theme.Element(def.element)
		product.TextColor3 = if visual then visual.tint else Theme.textColors.body
	end
	return hero, display
end

local function review(card: Frame)
	local rows = frame("Cost", card)
	local function line(index: number, name: string): (TextLabel, TextLabel)
		local label = Controls.Label(rows, name, name, 15, Theme.textColors.body)
		local value = Controls.Label(rows, name .. "Value", "", 15, nil)
		label.Position = UDim2.fromScale(0, (index - 1) / 3)
		label.Size = UDim2.fromScale(0.43, 1 / 3)
		value.Position = UDim2.fromScale(0.43, (index - 1) / 3)
		value.Size = UDim2.fromScale(0.57, 1 / 3)
		value.TextXAlignment = Enum.TextXAlignment.Right
		return label, value
	end
	local first, cost = line(1, "Cost")
	cost.AnchorPoint = Vector2.new(1, 0)
	cost.Position = UDim2.fromScale(1, 0)
	cost.Size = UDim2.fromScale(0, 1 / 3)
	cost.AutomaticSize = Enum.AutomaticSize.X
	local showCost = ElementIcon.Bind(cost)
	local second, owned = line(2, "Owned")
	local third, remaining = line(3, "Balance")
	local function update(price: number, have: number, unit: string, element: Shared.Element?)
		local isBuild = element ~= nil
		first.Text = if isBuild then "Build cost" else "Unlock cost"
		showCost(element, `{number(price)} {unit}`)
		second.Text = if isBuild then "In Inventory" else "Current Gold"
		owned.Text = number(have)
		third.Text = if have < price
			then "Still needed"
			elseif isBuild then "After building"
			else "After unlocking"
		remaining.Text = if have < price
			then `{number(price - have)} more`
			else number(have - price)
		remaining.TextColor3 = if have < price then Theme.accent.red else Theme.accent.green
	end
	return rows, update
end

function Dialog.Open(gui: ScreenGui, props: Props): Handle
	local blocker = Instance.new("TextButton")
	blocker.Name = "BaseConfirmation"
	blocker.Text = ""
	blocker.AutoButtonColor = false
	blocker.Selectable = false
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.ZIndex = 12
	Theme.Paint(blocker, Theme.surface.modalScrim)
	blocker.Parent = gui
	local card = frame("Card", blocker)
	card.Active = true
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.SelectionGroup = true
	card.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	Theme.Paint(card, Theme.surface.modal)
	Theme.Corner(card, Theme.radius.modal)
	Theme.Ring(card, Theme.textColors.strong, 1).Transparency = 0.82
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local title = Controls.Label(card, "Title", "", 23, nil)
	title.FontFace = Theme.font.heavy
	local subtitle = Controls.Label(card, "Subtitle", "", 15, Theme.textColors.body)
	local rule = frame("Divider", card)
	Theme.Paint(rule, Theme.surface.divider)
	local cancel = Controls.Button(card, "Cancel", "Cancel")
	local confirm = Controls.Button(card, "Confirm", "")
	cancel.NextSelectionLeft = cancel
	cancel.NextSelectionDown = cancel
	cancel.NextSelectionUp = cancel
	confirm.NextSelectionLeft = cancel
	confirm.NextSelectionRight = confirm
	confirm.NextSelectionDown = confirm
	confirm.NextSelectionUp = confirm
	local pending = false
	local selectedId: string? = nil
	local choices: { ImageButton } = {}
	local function enable(enabled: boolean, color: Color3)
		Panel.SetButtonEnabled(confirm, enabled, color)
		cancel.NextSelectionRight = if enabled then confirm else cancel
	end
	local function dismiss()
		if not pending then
			props.restore()
		end
	end
	ButtonUtil.HookClick(blocker, dismiss)
	ButtonUtil.HookClick(cancel, dismiss)
	ButtonUtil.HookClick(confirm, function()
		if not pending and confirm.Active and props.submit(selectedId) then
			pending = true
			confirm.Text = if props.action == "Build"
				then "Building…"
				elseif props.action == "Unlock" then "Unlocking…"
				else "Dismantling…"
			Panel.SetButtonEnabled(confirm, false)
			card.Interactable = false
		end
	end)

	local focus = function(): GuiButton
		return cancel
	end
	local contentLayout: (boolean) -> number
	local slot = props.slot
	if props.action == "Build" then
		title.Text = "Build Shrine"
		subtitle.Text = "Choose an element"
		confirm.Text = "Confirm build"
		local hero, display = summary(card)
		local rows, update = review(card)
		local elements, pickerFocus, buttons = Picker.Create(
			card,
			cancel,
			confirm,
			props.offers,
			props.preferred,
			function(offer)
				selectedId = if offer then offer.shrineId else nil
				hero.Visible = offer ~= nil
				rows.Visible = offer ~= nil
				if offer then
					local meta = Shrines[offer.shrineId]
					display(offer.shrineId, meta.initialLevel)
					local unit = Materials[offer.materialId].displayName
					update(
						offer.materialQuantity,
						offer.ownedQuantity,
						if offer.materialQuantity == 1 then unit else unit .. "s",
						meta.element
					)
				end
				enable(offer ~= nil and Offers.CanBuild(offer), Theme.accent.gold)
			end
		)
		focus = pickerFocus
		choices = buttons
		contentLayout = function(compact)
			local top = if compact then 48 else 82
			local height = if compact then 49 else 70
			elements.Position = UDim2.fromOffset(13, top)
			elements.Size = UDim2.new(1, -26, 0, height)
			local y = top + height + (if compact then 6 else 14)
			hero.Position = UDim2.fromOffset(16, y)
			hero.Size = UDim2.new(1, -32, 0, if compact then 64 else 102)
			y += hero.Size.Y.Offset + (if compact then 3 else 10)
			rows.Position = UDim2.fromOffset(16, y)
			rows.Size = UDim2.new(1, -32, 0, if compact then 54 else 78)
			return y + rows.Size.Y.Offset
		end
	elseif props.action == "Unlock" then
		local quote = assert(props.expansion, "Unlock requires a slot price")
		title.Text = `Unlock slot {slot}`
		subtitle.Text = `{Locations.Name(slot)} · Permanent`
		confirm.Text = if quote.canPurchase then "Confirm unlock" else "Not enough Gold"
		enable(quote.canPurchase, Theme.tabIcon.upgrades)
		local rows, update = review(card)
		update(quote.goldCost, quote.ownedGold, "Gold", nil)
		local count =
			Controls.Label(card, "Unlocked", `Unlocked slots     {slot - 1} → {slot}`, 17, nil)
		local note = Controls.Label(
			card,
			"Note",
			"This slot stays unlocked if you dismantle its Shrine.",
			15,
			Theme.textColors.body
		)
		contentLayout = function(compact)
			count.Position = UDim2.fromOffset(16, if compact then 60 else 80)
			count.Size = UDim2.new(1, -32, 0, 26)
			rows.Position = UDim2.fromOffset(16, count.Position.Y.Offset + 31)
			rows.Size = UDim2.new(1, -32, 0, 80)
			note.Position = UDim2.fromOffset(16, rows.Position.Y.Offset + 89)
			note.Size = UDim2.new(1, -32, 0, 26)
			return note.Position.Y.Offset + 26
		end
	else
		local owned = assert(props.owned, "Dismantle requires an occupied slot")
		title.Text = "Dismantle Shrine?"
		subtitle.Text = `Slot {slot} · {Locations.Name(slot)}`
		local hero, display = summary(card)
		display(owned.shrineId, owned.level)
		local clear = owned.stored == 0
		confirm.Text = "Dismantle Shrine"
		enable(clear, Theme.accent.red)
		local workers = Controls.Label(
			card,
			"Mythlings",
			"Any assigned Mythlings will return to your Inventory.",
			16,
			nil
		)
		local note = Controls.Label(
			card,
			"Warning",
			if clear
				then `Slot {slot} will stay unlocked. You’ll lose the Shrine and its upgrades without a refund.`
				else "Collect all stored Materials at this Shrine before dismantling it.",
			15,
			if clear then Theme.textColors.body else Theme.accent.red
		)
		note.TextWrapped = true
		note.TextTruncate = Enum.TextTruncate.None
		contentLayout = function(compact)
			local y = if compact then 58 else 78
			hero.Position = UDim2.fromOffset(16, y)
			hero.Size = UDim2.new(1, -32, 0, if compact then 68 else 100)
			y += hero.Size.Y.Offset + 8
			workers.Position = UDim2.fromOffset(16, y)
			workers.Size = UDim2.new(1, -32, 0, 26)
			note.Position = UDim2.fromOffset(16, y + 28)
			note.Size = UDim2.new(1, -32, 0, 46)
			return y + 74
		end
	end

	local function fit()
		local size = blocker.AbsoluteSize
		local compact = size.Y < 482
		title.Position = UDim2.fromOffset(16, if compact then 2 else 13)
		title.Size = UDim2.new(1, -32, 0, if compact then 24 else 28)
		title.TextSize = if compact then 20 else 23
		subtitle.Position = UDim2.fromOffset(16, if compact then 25 else 47)
		subtitle.Size = UDim2.new(1, -32, 0, 20)
		local bottom = contentLayout(compact) + (if compact then 4 else 12)
		rule.Size = UDim2.new(1, -32, 0, 1)
		rule.Position = UDim2.fromOffset(16, bottom)
		local y = bottom + (if compact then 6 else 13)
		local buttonHeight = if compact then 49 else 48
		local height = y + buttonHeight + (if compact then 6 else 16)
		card.Size = UDim2.fromOffset(504, height)
		scale.Scale = math.max(
			0.1,
			math.min(
				(size.X - 18) / 504,
				(size.Y - 10) / height,
				if Gallery.Gamepad() then 1.5 else 1.1
			)
		)
		for _, button in { cancel, confirm } do
			button.Size = UDim2.fromOffset(if button == cancel then 144 else 318, buttonHeight)
			button.Position = UDim2.fromOffset(if button == cancel then 16 else 170, y)
		end
	end
	blocker:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return {
		Focus = focus,
		BuildTarget = function(index: number): GuiButton?
			if pending or not choices[index] then
				return nil
			end
			if selectedId == props.offers[index].shrineId then
				return if confirm.Active then confirm else nil
			end
			return choices[index]
		end,
		Dismiss = dismiss,
		Destroy = function()
			blocker:Destroy()
		end,
	}
end

return table.freeze(Dialog)
