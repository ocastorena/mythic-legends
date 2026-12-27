--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Crafting/Visuals

local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local Catalog = require(Shared.EquipmentCatalog)
local Potions = require(Shared.Configurations.CraftedPotions)
local Materials = require(Shared.Configurations.Materials)
local Effects = require(Shared.Configurations.ElementalSwordEffects)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local Primitives = require(Ui.Components.Panel.Primitives)
local Equipment = require(script.Parent.Parent.Inventory.EquipmentDetails)
local PotionArt = require(script.Parent.Parent.Inventory.PotionArt)
local ElementIcon = require(Ui.Components.ElementIcon)

local Visuals = {}
local frame, label = Primitives.NewFrame, Equipment.Label
local muted = Color3.fromHex("c6cddd")
local order: { [string]: number } = { fire = 1, water = 2, earth = 3, air = 4, light = 5, dark = 6 }
export type Product = {
	key: string,
	name: string,
	short: string,
	kind: string,
	element: Types.Element?,
	rarity: string,
	known: boolean,
	item: Types.ResolvedEquipment?,
	potionId: string?,
	description: string,
	effect: string,
	shield: string?,
}
type Output = Types.CraftingRecipeView | Types.CraftingInboxItem | Types.CraftingActiveJobView

function Visuals.Product(row: Output, known: boolean): Product
	local id = row.resultDefinitionId
	local isPotion = row.resultKind == "Consumable"
	local kind = if isPotion then "Consumable" else "Weapon"
	local item = if known and not isPotion then Catalog.Resolve(id, row.resultFinishId) else nil
	local potion = if known and isPotion then Potions[id] else nil
	local element = if item
		then item.element
		elseif potion then Materials[potion.materialId].element
		else nil
	local name = if item then item.displayName elseif potion then potion.name else "Unknown " .. kind
	local effect = if item and item.effectId then Effects[item.effectId] else nil
	local shield = if item then Catalog.Component(item, "Shield") else nil
	local blocks = if shield then shield.profile.shieldCapacity else nil
	return {
		key = if known then id .. "/" .. row.resultFinishId else "?",
		name = name,
		short = string.gsub(name, " Sword & Shield$", ""),
		kind = kind,
		element = element,
		known = item ~= nil or potion ~= nil,
		item = item,
		potionId = if potion then id else nil,
		rarity = if item then item.rarity elseif potion then potion.rarity else "",
		description = if item then item.description elseif potion then potion.description else "",
		effect = if effect
			then Equipment.EffectText(effect)
			elseif potion then potion.effect
			else "",
		shield = if blocks then `Blocks {blocks} hits at full strength.` else nil,
	}
end

function Visuals.Recipes(view: Types.CraftingStationView, potions: boolean)
	local rows: { Types.CraftingRecipeView } = {}
	for _, row in view.recipes do
		if (row.resultKind == "Consumable") == potions then
			table.insert(rows, row)
		end
	end
	table.sort(rows, function(a: Types.CraftingRecipeView, b: Types.CraftingRecipeView)
		local x, y = order[a.resultFinishId] or 99, order[b.resultFinishId] or 99
		return if x == y then a.recipeId < b.recipeId else x < y
	end)
	return rows
end

function Visuals.Duration(seconds: number): string
	return if seconds % 60 == 0 then `{seconds / 60} min` else `{seconds} sec`
end
function Visuals.TimeLeft(deadline: number, now: number): string
	local seconds = math.max(0, math.ceil(deadline - now))
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end
function Visuals.Art(parent: GuiObject, product: Product)
	if parent:GetAttribute("ArtKey") == product.key then
		return
	end
	parent:SetAttribute("ArtKey", product.key)
	parent:ClearAllChildren()
	if product.item then
		Equipment.Art(parent, product.item)
	elseif product.potionId then
		local image = Instance.new("ImageLabel")
		image.Name = "Bottle"
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		Instance.new("UIAspectRatioConstraint").Parent = image
		image.Parent = parent
		PotionArt.Render(image, product.potionId)
	else
		local mark = label(parent, "Undiscovered", "?", 48, Color3.fromHex("e2e9fb"))
		mark.FontFace = Theme.font.heavy
		mark.Size = UDim2.fromScale(1, 1)
		mark.TextXAlignment = Enum.TextXAlignment.Center
		mark.TextScaled = true
		mark.TextStrokeColor3 = Color3.fromHex("14213a")
		mark.TextStrokeTransparency = 0.25
		local constraint = Instance.new("UITextSizeConstraint")
		constraint.MaxTextSize = 94
		constraint.Parent = mark
	end
end

function Visuals.Tile(parent: GuiObject)
	local card = Equipment.Button(parent, "Item", "")
	card.AutoButtonColor = false
	local ring = Theme.Ring(card, Color3.fromHex("586578"), 1.5)
	local art = frame("Artwork", card)
	local title = label(card, "Name", "", 14, nil)
	title.FontFace = Theme.font.heavy
	title.TextXAlignment = Enum.TextXAlignment.Center
	local caption = label(card, "Caption", "", 13, muted)
	caption.TextXAlignment = Enum.TextXAlignment.Center
	local icon = ElementIcon.Create(card)
	local function highlight(selected: boolean, color: Color3)
		Theme.Paint(card, if selected then Theme.surface.cellSelected else Theme.surface.cell)
		ring.Color = if selected then color else Color3.fromHex("586578")
		ring.Thickness = if selected then 2.5 else 1.5
		card:SetAttribute("Selected", selected)
	end
	local function update(product: Product, recipe: Types.CraftingRecipeView?)
		Visuals.Art(art, product)
		title.Text = if product.known then product.short else ""
		title.Visible = product.known
		if recipe then
			local material = Materials[recipe.materialId]
			ElementIcon.Set(icon, material.element)
			caption.Text = `{material.element or material.displayName} ×{recipe.materialQuantity}`
		else
			icon.Visible = false
			caption.Text = if product.item then "Sword & Shield" else product.kind
		end
	end
	local function layout(short: boolean)
		local h = if short then 16 else 19
		local bottom = if short then 3 else 8
		local inset = if icon.Visible then h else 0
		local captionY = -bottom - h
		local y = captionY - (if title.Visible then h else 0)
		art.Position = UDim2.fromOffset(4, 4)
		art.Size = UDim2.new(1, -8, 1, y - 5)
		title.Position = UDim2.new(0, 2, 1, y)
		title.Size = UDim2.new(1, -4, 0, h)
		title.TextSize = if short then 12 else 14
		caption.Position = UDim2.new(0, inset, 1, captionY)
		caption.Size = UDim2.new(1, -inset, 0, h)
		caption.TextSize = if short then 12 else 13
		icon.Position = UDim2.new(0.5, if short then -37 else -42, 1, captionY)
		icon.Size = UDim2.fromOffset(h, h)
	end
	return { Button = card, Update = update, Layout = layout, Highlight = highlight }
end

function Visuals.Hero(parent: GuiObject)
	local root = frame("Hero", parent)
	root.BackgroundTransparency = 0
	root.BackgroundColor3 = Color3.new(1, 1, 1)
	Theme.Corner(root, 12)
	local gradient = Instance.new("UIGradient")
	gradient.Parent = root
	local art = frame("Artwork", root)
	local title = label(root, "Title", "", 20, nil)
	title.FontFace = Theme.font.heavy
	title.TextWrapped = true
	local element = label(root, "Element", "", 15, nil)
	local setElement = ElementIcon.Bind(element)
	local rarity = label(root, "Rarity", "", 15, nil)
	local function show(product: Product, short: boolean, info: boolean, crafting: boolean?)
		gradient.Color = Theme.ElementGradient(product.element, Theme.tabIcon.equipment)
		Visuals.Art(art, product)
		local known = product.known
		local center = not known and not short
		local pad = if short then 9 else 14
		title.Text = if product.item then product.short .. "\nSword & Shield" else product.name
		title.TextSize = if short then 15 elseif root.AbsoluteSize.X < 300 then 17 else 20
		title.TextXAlignment = if center
			then Enum.TextXAlignment.Center
			else Enum.TextXAlignment.Left
		title.Position = if center
			then UDim2.new(0, 0, 1, -52)
			else UDim2.fromOffset(pad, if short then 1 else 7)
		title.Size = if center
			then UDim2.new(1, 0, 0, 25)
			else UDim2.new(if short then 0.59 else 0.61, -pad, 0, if short then 36 else 50)
		rarity.Text = if known
			then product.rarity
			elseif crafting then "Reveals on completion"
			else "Craft once to reveal"
		rarity.TextSize = if short then 12 else 14
		rarity.TextXAlignment = title.TextXAlignment
		rarity.TextColor3 = if known then Theme.RarityColor(product.rarity) else muted
		rarity.Position = if center
			then UDim2.new(0, 0, 1, -28)
			else UDim2.new(0, pad, 1, if short then -22 else -29)
		rarity.Size =
			UDim2.new(if center then 1 elseif short and known then 0.32 else 0.72, 0, 0, 20)
		setElement(product.element, product.element or "")
		element.Visible = known
		element.TextSize = if short then 12 else 15
		element.Position = if short then UDim2.new(0.3, 0, 1, -22) else UDim2.fromOffset(pad, 57)
		element.Size = UDim2.new(0.38, 0, 0, 20)
		art.Position = if center
			then UDim2.fromScale(0.1, 0.04)
			else UDim2.new(
				if short then 0.59 else 0.61,
				0,
				0,
				if info and not short then 27 else 3
			)
		art.Size = if center
			then UDim2.new(0.8, 0, 0.96, -57)
			else UDim2.new(
				if short then 0.41 else 0.39,
				if info and short then -44 else -4,
				1,
				if info and not short then -31 else -6
			)
	end
	return { Root = root, Show = show }
end

return table.freeze(Visuals)
