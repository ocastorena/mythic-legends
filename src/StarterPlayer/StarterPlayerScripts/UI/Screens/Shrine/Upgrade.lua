--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine/Upgrade

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Materials = require(ReplicatedStorage.Shared.Configurations.Materials)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local ElementIcon = require(Ui.Components.ElementIcon)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local number = require(script.Parent.Parent.Inventory.MaterialDetails).Number
local label = require(script.Parent.Parent.Inventory.EquipmentDetails).Label
local ShrinePreview = require(script.Parent.Parent.ShrinePreview)
local Dialog = require(script.Parent.Dialog)

local Upgrade = {}
local GOLD_ICON = "rbxassetid://112895221053745"
local VIOLET = Theme.tabIcon.upgrades
type Offer = Shared.ShrineUpgradeOffer

local function changed(a: Offer, b: Offer): boolean
	return a.expectedLevel ~= b.expectedLevel
		or a.level ~= b.level
		or a.materialId ~= b.materialId
		or a.materialQuantity ~= b.materialQuantity
		or a.goldCost ~= b.goldCost
		or a.workerSlots ~= b.workerSlots
		or a.storageCapacity ~= b.storageCapacity
end

local function gain(parent: Frame, name: string, caption: string, row: number)
	local key = label(parent, name, caption, 15, Theme.textColors.body)
	key.Position = UDim2.new(0, 12, row / 2, 0)
	key.Size = UDim2.new(0.48, -12, 0.5, 0)
	local value = label(parent, name .. "Value", "", 16, nil)
	value.FontFace = Theme.font.heavy
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.Position = UDim2.fromScale(0.48, row / 2)
	value.Size = UDim2.new(0.52, -12, 0.5, 0)
	value.RichText = true
	return function(before: number, after: number)
		value.Text =
			`{number(before)}   →   <font color="#{VIOLET:ToHex()}">{number(after)}</font>`
	end
end

local function cost(parent: Frame, name: string, row: number)
	local key = label(parent, name, "", 15, nil)
	key.Position = UDim2.new(0, 25, row / 3, 0)
	key.Size = UDim2.new(0.48, -25, 1 / 3, 0)
	local icon = ElementIcon.Create(key)
	icon.Visible = true
	icon.Size = UDim2.fromOffset(20, 20)
	icon.Position = UDim2.new(0, -25, 0.5, -10)
	local value = label(parent, name .. "Value", "", 15, nil)
	value.Position = UDim2.fromScale(0.48, row / 3)
	value.Size = UDim2.fromScale(0.52, 1 / 3)
	value.TextXAlignment = Enum.TextXAlignment.Right
	return function(title: string, image: string, color: Color3, owned: number, required: number)
		icon.Image = image
		key.Text = title
		key.TextColor3 = color
		value.Text = `{number(owned)} / {number(required)}`
		value.TextColor3 = if owned < required then Theme.accent.red else Theme.textColors.strong
	end
end

function Upgrade.Create(gui: ScreenGui, submit: (Offer) -> boolean, restore: () -> ())
	local current: Shared.ShrineView? = nil
	local dialog = Dialog.Create(gui, {
		name = "UpgradeShrine",
		title = "Upgrade Shrine",
		confirm = "Confirm upgrade",
		pending = "Upgrading…",
		accent = VIOLET,
		restore = restore,
		clear = function()
			current = nil
		end,
		submit = function()
			local offer = current and current.upgrade
			return offer ~= nil and offer.canUpgrade and submit(offer)
		end,
	})
	local body = dialog.Body
	local hero = frame("Preview", body)
	local art = ElementIcon.Create(hero)
	art.Name = "Shrine"
	art.Visible = true
	local title = label(hero, "NameLabel", "", 19, nil)
	title.FontFace = Theme.font.heavy
	local level = label(hero, "Level", "", 15, nil)
	local changes = frame("Changes", body)
	Theme.Paint(changes, Theme.surface.chip)
	Theme.Corner(changes, Theme.radius.cell)
	local slots = gain(changes, "Slots", "Mythling slots", 0)
	local storage = gain(changes, "Storage", "Storage", 1)
	local costs = frame("Costs", body)
	local heading = label(costs, "Heading", "Upgrade cost", 16, nil)
	heading.Size = UDim2.fromScale(0.46, 1 / 3)
	heading.FontFace = Theme.font.heavy
	local owned = label(costs, "Owned", "Owned / Required", 14, Theme.textColors.body)
	owned.Position = UDim2.fromScale(0.46, 0)
	owned.Size = UDim2.fromScale(0.54, 1 / 3)
	owned.TextXAlignment = Enum.TextXAlignment.Right
	local gold = cost(costs, "Gold", 1)
	local material = cost(costs, "Material", 2)
	local missing = label(body, "Shortage", "", 14, Theme.accent.red)
	missing.TextWrapped = true
	missing.TextTruncate = Enum.TextTruncate.None

	local fit = dialog.BindLayout(function(_, compact)
		local size = if compact then 46 else 72
		local gap = if compact then 4 else 12
		hero.Size = UDim2.new(1, 0, 0, size)
		art.Size = UDim2.fromOffset(size, size)
		title.Position = UDim2.new(0, size + 10, 0.5, -22)
		title.Size = UDim2.new(1, -size - 10, 0, 23)
		level.Position = UDim2.new(0, size + 10, 0.5, 1)
		level.Size = UDim2.new(1, -size - 10, 0, 20)
		local y = size + gap
		changes.Position = UDim2.fromOffset(0, y)
		changes.Size = UDim2.new(1, 0, 0, if compact then 44 else 70)
		y += changes.Size.Y.Offset + gap
		costs.Position = UDim2.fromOffset(0, y)
		costs.Size = UDim2.new(1, 0, 0, if compact then 63 else 90)
		y += costs.Size.Y.Offset
		missing.Position = UDim2.fromOffset(0, y)
		missing.Size = UDim2.new(1, 0, 0, if compact then 21 else 35)
		return y + (if missing.Visible then missing.Size.Y.Offset else 0)
	end)

	local function update(view: Shared.ShrineView)
		local previous = current
		if not previous then
			return
		end
		local offer = view.upgrade
		-- A balance refresh can update this quote. A different purchase needs a new dialog.
		if
			not offer
			or not previous.upgrade
			or previous.shrineInstanceId ~= view.shrineInstanceId
			or previous.shrineId ~= view.shrineId
			or changed(previous.upgrade, offer)
		then
			dialog.Dismiss()
			return
		end
		current = view
		local meta = Materials[offer.materialId]
		local visual = Theme.Element(view.element)
		local tint = if visual then visual.tint else Theme.textColors.strong
		ShrinePreview(art, view.shrineId)
		title.Text = Shrines[view.shrineId].displayName
		level.Text = `Level {view.level} → Level {offer.level}`
		level.TextColor3 = tint
		slots(#view.slots, offer.workerSlots)
		storage(view.storageCapacity, offer.storageCapacity)
		gold("Gold", GOLD_ICON, Theme.accent.gold, view.gold, offer.goldCost)
		local quantity = offer.ownedMaterialQuantity
		local price = offer.materialQuantity
		local unit = meta.displayName
		material(if price == 1 then unit else unit .. "s", meta.thumbnail, tint, quantity, price)
		local needs = {}
		if view.gold < offer.goldCost then
			table.insert(needs, `{number(offer.goldCost - view.gold)} Gold`)
		end
		if quantity < price then
			local amount = price - quantity
			table.insert(needs, `{number(amount)} {unit}{if amount == 1 then "" else "s"}`)
		end
		missing.Visible = #needs > 0
		missing.Text = "Still needed  ·  " .. table.concat(needs, " and ")
		dialog.Enable(offer.canUpgrade and #needs == 0)
		fit()
	end

	local function open(view: Shared.ShrineView)
		if not current and view.upgrade then
			current = view
			update(view)
			dialog.Show(dialog.Cancel)
		end
	end
	return {
		Root = dialog.Root,
		Open = open,
		Update = update,
		Close = dialog.Close,
		Dismiss = dialog.Dismiss,
		Focus = dialog.Cancel,
	}
end

return table.freeze(Upgrade)
