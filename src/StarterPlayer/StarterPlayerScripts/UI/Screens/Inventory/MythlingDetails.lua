--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/MythlingDetails

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage.Shared.Configurations
local Types = require(ReplicatedStorage.Shared.Types)
local Forms = require(Config.MythlingForms)
local Art = require(Config.Mythlings)
local Progression = require(Config.MythlingProgression)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local ElementIcon = require(Ui.Components.ElementIcon)
local Gallery = require(script.Parent.Gallery)
local InfoToggle = require(script.Parent.InfoToggle)
local Panel = require(Ui.Components.Panel)
local Primitives = require(Ui.Components.Panel.Primitives)
local Thumbnail = require(Ui.MythlingThumbnailUtil)

local Details = {}
local frame = Primitives.NewFrame
local gold = Theme.accent.gold
local secondary = Color3.fromHex("c6cddd")

function Details.Label(parent: Instance, name: string, size: number, color: Color3?): TextLabel
	local label = Primitives.NewLabel(name, parent)
	label.TextSize = size
	label.Text = ""
	label.TextColor3 = color or Theme.textColors.strong
	label.TextTruncate = Enum.TextTruncate.AtEnd
	return label
end

function Details.Button(parent: Instance, name: string, text: string): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = text
	button.TextSize = 16
	button.TextColor3 = Theme.textColors.strong
	button.FontFace = Theme.font.extraBold
	button.BorderSizePixel = 0
	Theme.Paint(button, Theme.surface.chipStrong)
	Theme.Corner(button, 10)
	button.Parent = parent
	return button
end

function Details.Name(id: string): string
	local metadata = Art[id]
	local form = Forms[id]
	return if metadata
		then metadata.displayName
		elseif form then `{form.element} Mythling`
		else "Mythling"
end

function Details.Portrait(id: string, variantId: string?): string?
	local metadata = Art[id]
	local variant = metadata
		and (metadata.variants[variantId or "regular"] or metadata.variants.regular)
	return if variant then variant.thumbnail else nil
end

function Details.Image(entry: Types.MythlingEntry): string?
	return Details.Portrait(entry.typeId, entry.variantId)
end

-- Catalogue links can exist before the server has released the next form.
function Details.Evolution(
	entry: Types.MythlingEntry,
	available: { [string]: boolean }?
): Types.MythlingEvolutionDefinition?
	if entry.legacyPrototype or not available or available[entry.typeId] ~= true then
		return nil
	end
	local form = Forms[entry.typeId]
	local link = form and form.evolution
	return if link and available[link.targetFormId] == true then link else nil
end

function Details.Rate(id: string, level: number): string
	local form = Forms[id]
	local multiplier = 1
		+ (math.clamp(level, 1, Progression.levelCap) - 1) * Progression.yieldGainPerLevel
	return string.format("%.2f", form.baseYieldPerHour * multiplier):gsub("%.?0+$", "") .. "/hr"
end

function Details.Create(parent: GuiObject)
	local root = Gallery.DetailsRoot("MythlingInfo", parent)
	local hero = frame("Hero", root)
	hero.BackgroundTransparency = 0
	hero.BackgroundColor3 = Color3.new(1, 1, 1)
	Theme.Corner(hero, 15)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 32
	gradient.Parent = hero
	local art = Instance.new("ImageLabel")
	art.Name = "Portrait"
	art.BackgroundTransparency = 1
	art.Parent = hero
	local title = Details.Label(hero, "NameLabel", 24, nil)
	title.FontFace = Theme.font.heavy
	local element = Details.Label(hero, "Element", 17, nil)
	local setElement = ElementIcon.Bind(element)
	local rarity = Details.Label(hero, "Rarity", 15, nil)
	local info = Details.Button(hero, "InfoButton", "i")
	info.Size = UDim2.fromOffset(44, 44)
	Theme.Pill(info)
	local body = frame("Progression", root)
	local section = frame("Statistics", body)
	local information = InfoToggle.Create(info, section, gold)
	local level = Details.Label(section, "Level", 18, nil)
	local xp = Details.Label(section, "XP", 15, secondary)
	xp.TextXAlignment = Enum.TextXAlignment.Right
	level.Size = UDim2.new(0.45, 0, 0, 24)
	xp.Position = UDim2.fromScale(0.45, 0)
	xp.Size = UDim2.new(0.55, 0, 0, 24)
	local track = frame("Track", section)
	track.Position = UDim2.fromOffset(0, 30)
	track.Size = UDim2.new(1, 0, 0, 8)
	Theme.Paint(track, Theme.surface.trough)
	Theme.Pill(track)
	local fill = frame("Earned", track)
	fill.BackgroundTransparency = 0
	fill.BackgroundColor3 = gold
	Theme.Pill(fill)
	local tiles = frame("Tiles", section)
	local function stat(name: string, index: number)
		local well = frame(name, tiles)
		well.Size = UDim2.new(0.5, -4, 1, 0)
		well.Position = UDim2.new(index * 0.5, index * 4, 0, 0)
		Theme.Paint(well, Theme.surface.chip)
		Theme.Corner(well, 10)
		local caption = Details.Label(well, "Caption", 14, secondary)
		caption.Text = name
		caption.Position = UDim2.new(0, 12, 0.5, -23)
		caption.Size = UDim2.new(1, -18, 0, 20)
		local value = Details.Label(well, "Value", 18, nil)
		value.Position = UDim2.new(0, 12, 0.5, -3)
		value.Size = UDim2.new(1, -18, 0, 25)
		return value
	end
	local rate = stat("Yield", 0)
	local shrine = stat("Shrine", 1)
	local evolve = Details.Button(body, "Evolve", "Evolve")
	evolve.Position = UDim2.new(0, 0, 1, -48)
	local more = Panel.MoreButton(body)
	more.Position = UDim2.new(1, -48, 1, -48)
	more.Size = UDim2.fromOffset(48, 48)

	local function layout(phone: boolean, size: Vector2)
		local short = phone and size.Y < 225
		information.Layout(phone)
		Gallery.LayoutDetails(phone, size, root, hero, body, info, title, element, rarity, art)
		title.TextSize = if phone then 17 else 24
		local offset = if short then 30 elseif phone then 40 else 50
		tiles.Position = UDim2.fromOffset(0, offset)
		tiles.Size = UDim2.new(1, 0, 1, -offset)
		track.Position = UDim2.fromOffset(0, if short then 20 elseif phone then 25 else 30)
		track.Size = UDim2.new(1, 0, 0, if short then 5 else 8)
		level.TextSize = if short then 16 else 18
		level.Size = UDim2.new(0.45, 0, 0, if short then 19 else 24)
		xp.Size = UDim2.new(0.55, 0, 0, if short then 19 else 24)
		if not phone then
			art.Position = UDim2.new(0.16, 0, 0, 16)
			art.Size = UDim2.new(0.84, -10, 1, -24)
		end
	end

	local function show(
		instanceId: string,
		entry: Types.MythlingEntry,
		slot: number?,
		available: { [string]: boolean }?
	)
		local id = entry.typeId
		local form, metadata = Forms[id], Art[id]
		local affinity = if form then form.element else nil
		gradient.Color = Theme.ElementGradient(affinity, gold)
		title.Text = Details.Name(id)
		setElement(affinity, affinity or "")
		rarity.Text = if form then form.rarity elseif metadata then metadata.rarity else ""
		rarity.TextColor3 = Theme.RarityColor(rarity.Text)
		Thumbnail.Render(art, Details.Image(entry))
		local current = entry.level or 1
		local needed = Progression.xpPerLevel * current
		local capped = current >= Progression.levelCap
		local nextYield = if form
				and not entry.legacyPrototype
				and not capped
			then `Level {current + 1} yield  ·  {Details.Rate(id, current + 1)}`
			else nil
		local evolution = Details.Evolution(entry, available)
		local description = if metadata then metadata.description else Details.Name(id)
		if evolution then
			description = `Evolves at level {evolution.requiredLevel}.\n{description}`
		end
		information.Set(instanceId, description, nextYield)
		local earned = math.floor(entry.xp or 0)
		level.Text = if entry.level then `Level {current}` else "Legacy"
		xp.Text = if capped then "Max level" elseif entry.xp then `{earned} / {needed} XP` else ""
		fill.Size = UDim2.fromScale(if capped then 1 else math.clamp(earned / needed, 0, 1), 1)
		rate.Text = if form and not entry.legacyPrototype then Details.Rate(id, current) else "—"
		shrine.Text = if slot
			then `Slot {slot}`
			elseif entry.standId ~= nil then "Retired"
			else "Unassigned"
		local eligible = evolution ~= nil and current >= evolution.requiredLevel
		evolve.Visible = evolution ~= nil
		more.Visible = form ~= nil
			and not entry.legacyPrototype
			and slot == nil
			and entry.standId == nil
		evolve.Size = UDim2.new(1, if more.Visible then -58 else 0, 0, 48)
		Panel.SetButtonEnabled(evolve, eligible, gold)
		if not eligible then
			evolve.TextTransparency = 0
			evolve.TextColor3 = secondary
		end
	end

	return {
		Root = root,
		Info = info,
		Information = information,
		Evolve = evolve,
		More = more,
		Layout = layout,
		Show = show,
	}
end
return Details
