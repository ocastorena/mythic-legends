--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shop/Offers
-- Keep the original Material quote attached to its card for purchase review.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Materials = require(ReplicatedStorage.Shared.Configurations.Materials)
local Effects = require(ReplicatedStorage.Shared.Configurations.ElementalSwordEffects)
local Catalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local EquipmentReadiness = require(ReplicatedStorage.Shared.EquipmentReadiness)
local Inventory = script.Parent.Parent.Inventory
local EquipmentDetails = require(Inventory.EquipmentDetails)
local number = require(Inventory.MaterialDetails).Number
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local ElementIcon = require(Ui.Components.ElementIcon)
local Primitives = require(Ui.Components.Panel.Primitives)
local Types = require(Ui.Parent.Types)

local Offers = {}

export type Entry = {
	id: string,
	title: string,
	caption: string,
	price: string,
	detail: string,
	color: Color3,
	element: Shared.Element?,
	equipment: boolean?,
	material: Shared.ShopOfferView?,
	upgrade: Shared.ShopUpgradeView?,
	art: (ImageLabel) -> (),
}

local categories = {
	materials = {
		title = "Materials",
		icon = "rbxassetid://15562720000",
		color = Theme.tabIcon.materials,
	},
	mythlings = {
		title = "Mythlings",
		icon = "rbxassetid://15909461117",
		color = Theme.tabIcon.mythlings,
	},
	equipment = {
		title = "Equipment",
		icon = "rbxassetid://16181366859",
		color = Theme.tabIcon.equipment,
	},
}

local function upgradeEntry(quote: Shared.ShopUpgradeView): Entry
	local category = categories[quote.category]
	local nextCapacity = quote.nextCapacity
	return {
		id = quote.category,
		title = category.title,
		caption = if nextCapacity
			then `{quote.capacity} → {nextCapacity} slots`
			else `{quote.capacity} slots`,
		price = if quote.goldCost then `{number(quote.goldCost)} Gold` else "Maximum capacity",
		detail = if nextCapacity
			then "Materials owned / required"
			else "All available slots unlocked.",
		upgrade = if nextCapacity then quote else nil,
		color = category.color,
		art = function(image)
			image.Image = category.icon
			image.ImageColor3 = category.color
		end,
	}
end

function Offers.List(tab: string, view: Shared.ShopView, data: Types.LocalDataApi): { Entry }
	local entries: { Entry } = {}
	if tab == "Upgrades" then
		for _, quote in view.upgrades do
			table.insert(entries, upgradeEntry(quote))
		end
		return entries
	end

	local owned: { [string]: Shared.MaterialEntry } = data.Peek("materials") or {}
	for _, offer in view.offers do
		local stock = if offer.remainingStock == 0
			then "Sold out for you"
			else `{offer.remainingStock} in stock`
		local price = `{number(offer.unitGold)} Gold`
		local id = offer.materialId
		if tab == "Materials" and id and Materials[id] then
			local meta = Materials[id]
			local quantity = if owned[id] then owned[id].total else 0
			table.insert(entries, {
				id = offer.offerId,
				material = offer,
				title = meta.displayName,
				caption = stock,
				price = price .. " each",
				detail = `{meta.description}\nYou own {number(quantity)}.`,
				color = Color3.fromHex(meta.guiColor),
				element = meta.element,
				art = function(image: ImageLabel)
					image.Image = meta.thumbnail
				end,
			})
		elseif
			tab == "Featured"
			and offer.kind == "Equipment"
			and offer.definitionId
			and EquipmentReadiness.IsAvailable(offer.definitionId, offer.finishId)
		then
			local item = Catalog.Resolve(offer.definitionId, offer.finishId)
			if not item then
				continue
			end
			local sword = assert(Catalog.Component(item, "PrimaryWeapon")).profile
			local shield = assert(Catalog.Component(item, "Shield")).profile
			local effect = item.effectId and Effects[item.effectId]
			local stats =
				`{sword.cooldownSeconds}s attack cooldown   ·   {shield.shieldCapacity} blocks`
			table.insert(entries, {
				id = offer.offerId,
				title = item.displayName,
				caption = `{item.element}   ·   {item.rarity}   ·   {stock}`,
				price = price,
				detail = if effect
					then stats .. "\n" .. EquipmentDetails.EffectText(effect)
					else stats,
				color = Theme.ElementColor(item.element),
				element = item.element,
				equipment = true,
				art = function(image: ImageLabel)
					EquipmentDetails.Art(image, item)
				end,
			})
		end
	end
	return entries
end

local function line(
	parent: Instance,
	name: string,
	text: string,
	y: number,
	height: number,
	size: number,
	color: Color3
)
	local label = Primitives.NewLabel(name, parent)
	label.Text = text
	label.TextColor3 = color
	label.Position = UDim2.fromScale(0, y)
	label.Size = UDim2.fromScale(1, height)
	label.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = label
	return label
end

-- Keep each server-quoted quantity beside its name, including when the icon is loading.
local function drawCosts(parent: Frame, title: string, quote: Shared.ShopUpgradeView)
	local costs = quote.materials
	line(parent, "Description", title, 0.64, 0.1, 15, Theme.textColors.body)
	local rows = math.max(1, math.ceil(#costs / 3))
	for index, cost in costs do
		local meta = Materials[cost.materialId]
		local visual = Theme.Element(meta.element)
		local row = Primitives.NewFrame("Cost", parent)
		row.Position =
			UDim2.fromScale((index - 1) % 3 / 3, 0.75 + math.floor((index - 1) / 3) * 0.25 / rows)
		row.Size = UDim2.new(1 / 3, -4, 0.25 / rows, 0)
		local icon = ElementIcon.Create(row)
		icon.Size = UDim2.new(0, 20, 1, -2)
		ElementIcon.Set(icon, meta.element)
		local text = `{meta.element or meta.displayName} {number(cost.ownedQuantity)}/{number(
			cost.quantity
		)}`
		local label = line(
			row,
			"Amount",
			text,
			0,
			1,
			16,
			if visual then visual.tint else Theme.textColors.body
		)
		label.Position = UDim2.fromOffset(25, 0)
		label.Size = UDim2.new(1, -25, 1, 0)
	end
end

-- Share the offer identity, art and price between the card and its inspection view.
function Offers.Draw(parent: GuiObject, entry: Entry, large: boolean, preview: boolean)
	Theme.Paint(parent, Theme.surface.cell)
	Theme.Corner(parent, Theme.radius.cell)
	local gradient = Instance.new("UIGradient")
	local visual = Theme.Element(entry.element)
	if visual then
		parent.BackgroundColor3 = Theme.textColors.strong
		parent.BackgroundTransparency = 0
		gradient.Color = Theme.ElementGradient(entry.element, entry.color)
		gradient.Rotation = 180
	else
		gradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(0.64, 0.69, 0.8))
	end
	gradient.Parent = parent
	local art = Instance.new("ImageLabel")
	art.Name = "Art"
	art.BackgroundTransparency = 1
	art.ScaleType = Enum.ScaleType.Fit
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = if preview then UDim2.new(0.17, 0, 0.5, -28) else UDim2.fromScale(0.17, 0.5)
	art.Size = if preview then UDim2.new(0.28, 0, 1, -76) else UDim2.fromScale(0.28, 0.8)
	Instance.new("UIAspectRatioConstraint").Parent = art
	art.Parent = parent
	entry.art(art)
	local labels = Primitives.NewFrame("Labels", parent)
	labels.Position = UDim2.fromScale(0.34, 0.08)
	labels.Size = UDim2.fromScale(0.61, 0.84)
	local color = if visual then visual.tint else entry.color:Lerp(Theme.textColors.strong, 0.36)
	line(
		labels,
		"Title",
		entry.title,
		0,
		0.25,
		if large then 28 else 19,
		if visual and not entry.equipment then color else Theme.textColors.strong
	)
	local caption = line(
		labels,
		"Availability",
		entry.caption,
		0.25,
		0.2,
		if large then 19 else 15,
		if entry.equipment or not visual then color else Theme.textColors.body
	)
	if entry.equipment and visual then
		local icon = ElementIcon.Create(labels)
		icon.Position = UDim2.fromScale(0, 0.25)
		icon.Size = UDim2.new(0, 24, 0.2, 0)
		ElementIcon.Set(icon, entry.element)
		caption.Position = UDim2.new(0, 30, 0.25, 0)
		caption.Size = UDim2.new(1, -30, 0.2, 0)
	end
	line(
		labels,
		"Price",
		entry.price,
		if preview then 0.45 else 0.53,
		0.21,
		if large then 22 else 16,
		Theme.accent.gold
	)
	if preview and entry.upgrade then
		drawCosts(labels, entry.detail, entry.upgrade)
	elseif preview then
		line(labels, "Description", entry.detail, 0.68, 0.32, 17, Theme.textColors.body).FontFace =
			Theme.font.bold
	elseif large then
		line(labels, "Inspect", "View details  ›", 0.79, 0.17, 17, Theme.textColors.body)
	end
end

return table.freeze(Offers)
