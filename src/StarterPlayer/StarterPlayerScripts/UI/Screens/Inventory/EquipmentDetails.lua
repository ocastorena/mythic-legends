--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/EquipmentDetails

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage.Shared.Configurations
local Equipment = require(Config.Equipment)
local Catalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local Effects = require(Config.ElementalSwordEffects)
local Starter = require(Config.PlayerData)
local Shared = require(ReplicatedStorage.Shared.Types)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local ElementIcon = require(Ui.Components.ElementIcon)
local Gallery = require(script.Parent.Gallery)
local InfoToggle = require(script.Parent.InfoToggle)
local Panel = require(Ui.Components.Panel)
local primitives = require(Ui.Components.Panel.Primitives)
local frame = primitives.NewFrame
local Preview = require(Ui.EquipmentPreviewUtil)
local blue = Theme.tabIcon.equipment
local light = Color3.fromHex("c6cddd")
local Details = {}
type Item = Shared.ResolvedEquipment

function Details.IsStarter(item: Item): boolean
	return item.definitionId == Starter.starterEquipmentId
end

function Details.Label(parent: Instance, name: string, text: string, size: number, color: Color3?)
	local label = primitives.NewLabel(name, parent)
	label.TextSize = size
	label.Text = text
	label.TextColor3 = color or Theme.textColors.strong
	label.TextTruncate = Enum.TextTruncate.AtEnd
	return label
end

function Details.Button(parent: Instance, name: string, text: string): TextButton
	local control = Instance.new("TextButton")
	control.Name = name
	control.Text = text
	control.FontFace = Theme.font.extraBold
	control.TextSize = 16
	control.TextColor3 = Theme.textColors.strong
	control.BorderSizePixel = 0
	Theme.Paint(control, Theme.surface.chipStrong)
	Theme.Corner(control, 10)
	control.Parent = parent
	return control
end

-- An element-tinted type icon is used only when the catalogue has no bound art.
local function symbol(art: GuiObject, item: Item)
	local icon = frame("TypeIcon", art)
	icon.Size = UDim2.fromScale(0.82, 0.82)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	Instance.new("UIAspectRatioConstraint").Parent = icon
	local visual = Theme.Element(item.element)
	local tint = if visual then visual.core else Theme.accent.gold
	local function part(x: number, y: number, w: number, h: number, angle: number, color: Color3)
		local piece = frame("Facet", icon)
		piece.BackgroundTransparency = 0
		piece.BackgroundColor3 = color
		piece.Size = UDim2.fromScale(w, h)
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Position = UDim2.fromScale(x, y)
		piece.Rotation = angle
	end
	local shine = if visual then visual.edge else tint:Lerp(Color3.new(1, 1, 1), 0.55)
	local shade = if visual then visual.depth else tint
	if item.profile.kind == "Shield" then
		part(0.5, 0.5, 0.52, 0.52, 45, shine)
		part(0.5, 0.34, 0.74, 0.34, 0, shine)
		part(0.5, 0.47, 0.42, 0.42, 45, shade)
		part(0.5, 0.36, 0.59, 0.25, 0, tint)
		part(0.5, 0.45, 0.18, 0.18, 45, shine)
	else
		icon.Rotation = 40
		part(0.5, 0.8, 0.08, 0.36, 0, light)
		part(0.5, 0.13, 0.15, 0.15, 45, shine)
		part(0.5, 0.4, 0.21, 0.55, 0, shine)
		part(0.55, 0.4, 0.1, 0.55, 0, shade)
		part(0.5, 0.7, 0.52, 0.09, 0, tint)
		part(0.5, 0.95, 0.12, 0.12, 45, tint)
	end
end

local function componentArt(parent: GuiObject, item: Item, starter: boolean)
	local art = Instance.new("ImageLabel")
	art.Name = item.profile.equipmentType
	art.BackgroundTransparency = 1
	art.ScaleType = Enum.ScaleType.Fit
	art.Image = item.thumbnail
	art.Parent = parent
	local modelName = item.profile.modelName
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local models = assets and assets:FindFirstChild("Equipment")
	local model = if models and modelName ~= "" then models:FindFirstChild(modelName) else nil
	local pose = if not starter
		then nil
		elseif item.profile.kind == "Shield" then CFrame.Angles(
			math.rad(-6),
			math.rad(160),
			math.rad(8)
		)
		else CFrame.Angles(0, 0, math.rad(-40)) * CFrame.Angles(0, math.rad(12), 0)
	if not Preview.Render(art, model, pose) and item.thumbnail == "" then
		symbol(art, item)
	end
	return art
end

-- Both hand models share one square preview. Keep the blade clear of the corner badges.
function Details.Art(parent: GuiObject, item: Item)
	local preview = frame("Preview", parent)
	preview.AnchorPoint = Vector2.new(0.5, 0.5)
	preview.Position = UDim2.fromScale(0.5, 0.5)
	preview.Size = UDim2.fromScale(1, 1)
	Instance.new("UIAspectRatioConstraint").Parent = preview
	local starter = Details.IsStarter(item)
	local weapon = assert(Catalog.Component(item, "PrimaryWeapon"), "Missing set sword")
	local guard = assert(Catalog.Component(item, "Shield"), "Missing set shield")
	local sword = componentArt(preview, weapon, starter)
	sword.Position = UDim2.fromScale(0.08, 0.04)
	sword.Size = UDim2.fromScale(0.9, 0.9)
	sword.Rotation = -80
	local shield = componentArt(preview, guard, starter)
	shield.Position = UDim2.fromScale(0.01, 0.20)
	shield.Size = UDim2.fromScale(0.62, 0.62)
	return preview, weapon.profile, guard.profile
end

function Details.EffectText(effect: Shared.ElementalSwordEffect): string
	if effect.kind == "Burn" then
		local amount = effect.shieldDrainPerSecond * effect.durationSeconds
		local unit = if amount == 1 then "charge" else "charges"
		return `Unblocked hits drain {amount} shield {unit} over {effect.durationSeconds}s.`
	elseif effect.kind == "Slow" then
		return `Unblocked hits slow walking by {math.round((1 - effect.walkSpeedMultiplier) * 100)}% for {effect.durationSeconds}s.`
	elseif effect.kind == "Root" then
		return `Unblocked hits stop walking and jumping for {effect.rootSeconds}s on landing.`
	elseif effect.kind == "Push" then
		return `Unblocked hits add {math.round((effect.horizontalMultiplier - 1) * 100)}% horizontal knockback.`
	elseif effect.kind == "Weaken" then
		return `Unblocked hits reduce the target’s horizontal push by {math.round(
			(1 - effect.horizontalMultiplier) * 100
		)}% for {effect.durationSeconds}s.`
	else
		return `Unblocked hits restore {math.round(effect.shieldRestore * 100)}% of one shield charge.`
	end
end

local label = Details.Label

local function statTile(parent: Frame, index: number)
	local tile = frame("Stat" .. index, parent)
	tile.Position = UDim2.new((index - 1) * 0.5, (index - 1) * 4, 0, 0)
	tile.Size = UDim2.new(0.5, -4, 1, 0)
	Theme.Paint(tile, Theme.surface.chip)
	Theme.Corner(tile, 10)
	local caption = label(tile, "Caption", "", 14, light)
	caption.TextWrapped = true
	caption.Position = UDim2.new(0, 12, 0.5, -32)
	caption.Size = UDim2.new(1, -18, 0, 34)
	caption.TextYAlignment = Enum.TextYAlignment.Bottom
	local value = label(tile, "Value", "", 18, nil)
	value.Position = UDim2.new(0, 12, 0.5, 2)
	value.Size = UDim2.new(1, -18, 0, 25)
	return caption, value
end

function Details.Create(parent: GuiObject)
	local root = Gallery.DetailsRoot("EquipmentInfo", parent)
	local hero = frame("Hero", root)
	hero.BackgroundTransparency = 0
	hero.BackgroundColor3 = Color3.new(1, 1, 1)
	Theme.Corner(hero, 15)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 32
	gradient.Parent = hero
	local portrait = frame("Portrait", hero)
	local title = label(hero, "ItemName", "", 24, nil)
	title.FontFace = Theme.font.heavy
	title.TextWrapped = true
	local element = label(hero, "Element", "", 17, nil)
	local setElement = ElementIcon.Bind(element)
	local rarity = label(hero, "Rarity", "", 15, nil)
	local info = Details.Button(hero, "InfoButton", "i")
	info.Size = UDim2.fromOffset(44, 44)
	Theme.Pill(info)
	local body = frame("ActionsAndStats", root)
	local section = frame("Statistics", body)
	local information = InfoToggle.Create(info, section, blue)
	-- The headline takes the place of the Mythling level. Equipment has no XP meter.
	local headline = frame("Stat3", section)
	headline.Size = UDim2.new(1, 0, 0, 24)
	local mainCaption = label(headline, "Caption", "", 18, nil)
	mainCaption.Size = UDim2.new(1, -76, 1, 0)
	local mainValue = label(headline, "Value", "", 15, light)
	mainValue.Size = UDim2.new(0, 76, 1, 0)
	mainValue.Position = UDim2.new(1, -76, 0, 0)
	mainValue.TextXAlignment = Enum.TextXAlignment.Right
	local divider = frame("Divider", section)
	divider.Position = UDim2.fromOffset(0, 34)
	divider.Size = UDim2.new(1, 0, 0, 2)
	Theme.Paint(divider, Theme.surface.trough)
	local description = label(section, "EffectDescription", "", 14, light)
	description.TextWrapped = true
	description.TextTruncate = Enum.TextTruncate.None
	description.Position = UDim2.fromOffset(0, 25)
	local stats = frame("Stats", section)
	local firstCaption, firstValue = statTile(stats, 1)
	local secondCaption, secondValue = statTile(stats, 2)
	mainCaption.Text = "Elemental Effect"
	local primary = Details.Button(body, "Equip", "Equip")
	primary.Position = UDim2.new(0, 0, 1, -48)
	local more = Panel.MoreButton(body)
	more.Position = UDim2.new(1, -48, 1, -48)
	more.Size = UDim2.fromOffset(48, 48)
	local art: Frame? = nil
	local current: Item? = nil
	local equipped = false
	local pending = false
	local function actions()
		local item = current
		local canSell = item ~= nil
			and not Details.IsStarter(item)
			and item.sellGold ~= nil
			and not equipped
		more.Visible = canSell
		more.Active = not pending
		more.Selectable = canSell and not pending
		primary.Size = UDim2.new(1, if canSell then -58 else 0, 0, 48)
		primary.Text = if pending then "Working…" elseif equipped then "Unequip" else "Equip"
		Panel.SetButtonEnabled(primary, not pending, blue)
		primary.NextSelectionRight = if canSell then more else primary
		more.NextSelectionLeft = primary
	end
	local function layout(phone: boolean, size: Vector2)
		information.Layout(phone)
		local note = description.Text ~= ""
		Gallery.LayoutDetails(
			phone,
			size,
			root,
			hero,
			body,
			info,
			title,
			element,
			rarity,
			portrait,
			note
		)
		local short = phone and size.Y < 225
		local compact = phone or size.X * 0.39 - 8 < 335
		-- Reserve two lines for the full name and a single row for rarity and element.
		if phone then
			title.Size = UDim2.new(title.Size.X, UDim.new(0, if short then 36 else 42))
		else
			portrait.Position = UDim2.fromOffset(160, 6)
			portrait.Size = UDim2.new(1, -214, 1, -12)
			title.Position = UDim2.fromOffset(14, 6)
			title.Size = UDim2.fromOffset(154, 50)
		end
		element.Position = rarity.Position + UDim2.fromOffset(if phone then 70 else 80, 0)
		element.Size = UDim2.new(0, 84, rarity.Size.Y.Scale, rarity.Size.Y.Offset)
		element.TextSize = rarity.TextSize
		local offset = if note
			then (if phone then 48 else 68)
			else (if short then 27 elseif phone then 34 else 50)
		divider.Position = UDim2.fromOffset(0, if short then 22 elseif phone then 27 else 34)
		description.Position = UDim2.fromOffset(0, if phone then 18 else 25)
		stats.Position = UDim2.fromOffset(0, offset)
		stats.Size = UDim2.new(1, 0, 1, -offset)
		for _, caption in { firstCaption, secondCaption } do
			caption.Position =
				UDim2.new(0, if phone then 8 else 12, 0.5, if phone then -19 else -32)
			caption.Size = UDim2.new(1, if phone then -12 else -18, 0, if phone then 18 else 34)
			caption.TextSize = if phone then 13 else 14
		end
		for _, value in { firstValue, secondValue } do
			value.Position = UDim2.new(0, if phone then 8 else 12, 0.5, if phone then -1 else 2)
			value.Size = UDim2.new(1, -18, 0, if phone then 20 else 25)
			value.TextSize = if phone then 16 else 18
		end
		divider.Visible = not note
		description.Visible = note
		description.Size = UDim2.new(1, 0, 0, if phone then 29 else 38)
		description.TextSize = if phone then 12 elseif compact then 13 else 14
		headline.Size = UDim2.new(1, 0, 0, if phone then 19 else 24)
		mainCaption.TextSize = if compact then 16 else 18
		title.TextSize = if short then 15 elseif phone then 17 else 19
	end
	local function show(instanceId: string, item: Item, isEquipped: boolean)
		current = item
		equipped = isEquipped
		gradient.Color = Theme.ElementGradient(item.element, blue)
		if art then
			art:Destroy()
		end
		local preview, sword, shield = Details.Art(portrait, item)
		art = preview
		title.Text = item.displayName
		local starter = Details.IsStarter(item)
		setElement(item.element, if starter then "Protected" else item.element or "No element")
		rarity.Text = item.rarity
		rarity.TextColor3 = Theme.RarityColor(item.rarity)
		local capacity = assert(shield.shieldCapacity, "Missing shieldCapacity")
		information.Set(
			instanceId,
			`{item.description} Each block uses one charge. Recover one charge every {Equipment.combat.shieldRechargeSeconds}s while the shield is down.`,
			if starter then "Kept when unequipped. No sale or discard." else nil
		)
		local effect = item.effectId and Effects[item.effectId]
		mainValue.Text = if not effect
			then "None"
			elseif effect.kind == "Refund" then "Restore"
			else effect.kind
		description.Text = if effect then Details.EffectText(effect) else ""
		firstCaption.Text = "Attack cooldown"
		firstValue.Text = `{sword.cooldownSeconds}s`
		secondCaption.Text = "Shield strength"
		secondValue.Text = if capacity == 1 then "1 block" else `{capacity} blocks`
		actions()
	end
	return {
		Root = root,
		Info = info,
		Information = information,
		Primary = primary,
		More = more,
		Show = show,
		Layout = layout,
		Pending = function(value: boolean)
			pending = value
			actions()
		end,
	}
end
return Details
