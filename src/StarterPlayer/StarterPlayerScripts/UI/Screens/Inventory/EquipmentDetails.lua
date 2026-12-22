--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/EquipmentDetails

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage.Shared.Configurations
local Equipment = require(Config.Equipment)
local Effects = require(Config.ElementalSwordEffects)
local Starter = require(Config.PlayerData)
local Shared = require(ReplicatedStorage.Shared.Types)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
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
	return item.definitionId == Starter.starterSwordId
		or item.definitionId == Starter.starterShieldId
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

function Details.Background(parent: GuiObject, item: Item)
	local color = if item.element then Theme.ElementColor(item.element) else blue
	parent.BackgroundColor3 = Color3.new(1, 1, 1)
	parent.BackgroundTransparency = 0
	local gradient = parent:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
	gradient.Rotation = 42
	gradient.Color =
		ColorSequence.new(Color3.fromHex("222e46"):Lerp(color, 0.32), Color3.fromHex("1e2638"))
	gradient.Parent = parent
end

-- An element-tinted type icon is used only when the catalogue has no bound art.
local function symbol(art: GuiObject, item: Item)
	local icon = frame("TypeIcon", art)
	icon.Size = UDim2.fromScale(0.82, 0.82)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	Instance.new("UIAspectRatioConstraint").Parent = icon
	local tint = Theme.ElementColor(item.element)
	local function part(x: number, y: number, w: number, h: number, angle: number, color: Color3)
		local piece = frame("Facet", icon)
		piece.BackgroundTransparency = 0
		piece.BackgroundColor3 = color
		piece.Size = UDim2.fromScale(w, h)
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Position = UDim2.fromScale(x, y)
		piece.Rotation = angle
	end
	local shine = tint:Lerp(Color3.new(1, 1, 1), 0.55)
	if item.profile.kind == "Shield" then
		part(0.5, 0.5, 0.52, 0.52, 45, shine)
		part(0.5, 0.34, 0.74, 0.34, 0, shine)
		part(0.5, 0.47, 0.42, 0.42, 45, tint)
		part(0.5, 0.36, 0.59, 0.25, 0, tint)
		part(0.5, 0.45, 0.18, 0.18, 45, shine)
	else
		icon.Rotation = 40
		part(0.5, 0.8, 0.08, 0.36, 0, light)
		part(0.5, 0.13, 0.15, 0.15, 45, shine)
		part(0.5, 0.4, 0.21, 0.55, 0, shine)
		part(0.55, 0.4, 0.1, 0.55, 0, tint)
		part(0.5, 0.7, 0.52, 0.09, 0, tint)
		part(0.5, 0.95, 0.12, 0.12, 45, tint)
	end
end

function Details.Art(parent: GuiObject, item: Item)
	local art = Instance.new("ImageLabel")
	art.Name = "Preview"
	art.BackgroundTransparency = 1
	art.ScaleType = Enum.ScaleType.Fit
	art.Image = item.thumbnail
	art.Parent = parent
	local modelName = item.profile.modelName
	local model = if modelName ~= ""
		then ReplicatedStorage.Assets.Equipment:FindFirstChild(modelName)
		else nil
	local pose = if not Details.IsStarter(item)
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

local function effectText(effect: Shared.ElementalSwordEffect): string
	if effect.kind == "Burn" then
		return `Unblocked hits drain {effect.staminaPerSecond} Stamina per second for {effect.durationSeconds}s.`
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
		return `Unblocked hits restore {effect.stamina} Stamina, up to your maximum.`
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
	local element = label(hero, "Element", "", 17, nil)
	local rarity = label(hero, "Rarity", "", 15, nil)
	local protected = label(hero, "Protected", "Protected", 14, Theme.accent.gold)
	protected.Size = UDim2.fromOffset(94, 24)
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
	local captions = { firstCaption, secondCaption, mainCaption }
	local values = { firstValue, secondValue, mainValue }
	local primary = Details.Button(body, "Equip", "Equip")
	primary.Position = UDim2.new(0, 0, 1, -48)
	local sell = Panel.MoreButton(body)
	sell.Position = UDim2.new(1, -48, 1, -48)
	sell.Size = UDim2.fromOffset(48, 48)
	local art: ImageLabel? = nil
	local current: Item? = nil
	local equipped = false
	local blocked = false
	local pending = false
	local function actions()
		local item = current
		local canSell = item ~= nil
			and not Details.IsStarter(item)
			and item.sellGold ~= nil
			and not equipped
		sell.Visible = canSell
		sell.Active = not pending
		sell.Selectable = canSell and not pending
		primary.Size = UDim2.new(1, if canSell then -58 else 0, 0, 48)
		primary.Text = if pending
			then "Working…"
			elseif equipped then "Unequip"
			elseif blocked then "Requires a free hand"
			elseif item and item.profile.handsRequired == 2 then "Equip • Uses both hands"
			else "Equip"
		Panel.SetButtonEnabled(primary, not pending and not blocked, blue)
		primary.NextSelectionRight = if canSell then sell else primary
		sell.NextSelectionLeft = primary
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
		if not phone then
			portrait.Position = UDim2.new(0.29, 0, 0, 22)
			portrait.Size = UDim2.new(0.71, -10, 1, -31)
			element.Size = UDim2.new(1, -20, 0, 24)
			element.TextSize = if compact then 15 else 17
		else
			element.Size = UDim2.new(1, -110, 0, if short then 17 else 21)
		end
		protected.Position = if phone
			then UDim2.new(0, 83, 1, if short then -19 else -25)
			else UDim2.new(0, 16, 1, -59)
		protected.Size = UDim2.fromOffset(94, if short then 17 elseif phone then 21 else 24)
		protected.TextSize = if short then 13 else 14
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
		title.TextSize = if phone then 17 elseif compact then 21 else 24
		if current and current.profile.kind == "Shield" then
			firstCaption.Text = if phone then "Block Cost" else "Stamina per Block"
			secondCaption.Text = if phone then "Guard Minimum" else "Minimum Guard Stamina"
		end
	end
	local function show(instanceId: string, item: Item, isEquipped: boolean, incompatible: boolean)
		current = item
		equipped = isEquipped
		blocked = incompatible
		local tint = if item.element then Theme.ElementColor(item.element) else blue
		local base = Color3.fromHex("161d2c")
		gradient.Color = ColorSequence.new(base, base:Lerp(tint, 0.49))
		if art then
			art:Destroy()
		end
		local preview = Details.Art(portrait, item)
		preview.Size = UDim2.fromScale(1, 1)
		art = preview
		title.Text = item.displayName
		element.Text = `{item.profile.equipmentType} • {item.element or "No element"}`
		element.TextColor3 = tint:Lerp(Color3.new(1, 1, 1), 0.38)
		rarity.Text = item.rarity
		rarity.TextColor3 = Theme.RarityColor(item.rarity)
		protected.Visible = Details.IsStarter(item)
		information.Set(
			instanceId,
			item.description,
			if protected.Visible then "Kept when unequipped. No sale or discard." else nil
		)
		local profile = item.profile
		description.Text = if profile.handsRequired == 2
			then "Equipping this weapon puts both held items away."
			elseif blocked then "Unequip your two-handed weapon to use a shield."
			else ""
		if profile.kind == "Shield" then
			local cost = assert(profile.impactStaminaCost, "Missing impactStaminaCost")
			local minimum = assert(profile.minimumGuardStamina, "Missing minimumGuardStamina")
			local blocks =
				math.max(0, 1 + math.floor((Equipment.combat.staminaMaximum - minimum) / cost))
			captions[1].Text = "Stamina per Block"
			captions[2].Text = "Minimum Guard Stamina"
			captions[3].Text = "Blocks at Full Stamina"
			values[1].Text = tostring(cost)
			values[2].Text = tostring(minimum)
			values[3].Text = tostring(blocks)
		else
			local effect = item.effectId and Effects[item.effectId]
			captions[1].Text = "Stamina Cost"
			captions[2].Text = "Attack Interval"
			captions[3].Text = "Elemental Effect"
			values[1].Text = tostring(profile.staminaCost)
			values[2].Text = `{profile.cooldownSeconds}s`
			values[3].Text = if effect then effect.kind else "None"
			if effect then
				description.Text = effectText(effect)
			end
		end
		actions()
	end
	return {
		Root = root,
		Info = info,
		Information = information,
		Primary = primary,
		Sell = sell,
		Show = show,
		Layout = layout,
		Pending = function(value: boolean)
			pending = value
			actions()
		end,
	}
end
return Details
