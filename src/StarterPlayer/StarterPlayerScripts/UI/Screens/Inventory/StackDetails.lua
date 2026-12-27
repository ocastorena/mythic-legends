--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/StackDetails

local Ui = script.Parent.Parent.Parent
local Panel = require(Ui.Components.Panel)
local Theme = require(Ui.Theme)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local Gallery = require(script.Parent.Gallery)
local InfoToggle = require(script.Parent.InfoToggle)
local Controls = require(script.Parent.EquipmentDetails)
local label = Controls.Label
local function stat(parent: Frame, name: string, caption: string, right: boolean)
	local tile = frame(name, parent)
	tile.Size = UDim2.new(0.5, -4, 1, 0)
	tile.Position = UDim2.new(if right then 0.5 else 0, if right then 4 else 0, 0, 0)
	Theme.Paint(tile, Theme.surface.chip)
	Theme.Corner(tile, 10)
	local key = label(tile, "Caption", caption, 14, Color3.fromHex("c6cddd"))
	key.Position = UDim2.new(0, 12, 0.5, -23)
	key.Size = UDim2.new(1, -18, 0, 20)
	local value = label(tile, "Value", "", 18, nil)
	value.Position = UDim2.new(0, 12, 0.5, -3)
	value.Size = UDim2.new(1, -18, 0, 25)
	return value, key
end

return function(
	page: GuiObject,
	name: string,
	accent: Color3,
	action: string,
	primaryCaption: string,
	first: string,
	second: string
)
	local root = Gallery.DetailsRoot(name, page)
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
	art.ScaleType = Enum.ScaleType.Fit
	art.Parent = hero
	local title = label(hero, "ItemName", "", 24, nil)
	title.FontFace = Theme.font.heavy
	local element = label(hero, "Element", "", 17, nil)
	element.Size = UDim2.new(0.5, 0, 0, 24)
	local source = label(hero, "Source", "", 15, Theme.textColors.body)
	local info = Controls.Button(hero, "InfoButton", "i")
	info.Size = UDim2.fromOffset(44, 44)
	Theme.Pill(info)
	local body = frame("ActionsAndStats", root)
	local section = frame("Statistics", body)
	local information = InfoToggle.Create(info, section, accent)
	local headline = label(section, "Owned", primaryCaption, 18, nil)
	headline.Size = UDim2.new(0.4, 0, 0, 24)
	local owned = label(section, "Count", "", 18, nil)
	owned.Position = UDim2.fromScale(0.4, 0)
	owned.Size = UDim2.new(0.6, 0, 0, 24)
	owned.TextXAlignment = Enum.TextXAlignment.Right
	local line = frame("Divider", section)
	line.Size = UDim2.new(1, 0, 0, 2)
	line.Position = UDim2.fromOffset(0, 34)
	Theme.Paint(line, Theme.surface.trough)
	local tiles = frame("Tiles", section)
	local firstStat, firstCaption = stat(tiles, "Price", first, false)
	local secondStat, secondCaption = stat(tiles, "Slots", second, true)
	local primary = Controls.Button(body, action, action)
	primary.Size = UDim2.new(1, -58, 0, 48)
	primary.Position = UDim2.new(0, 0, 1, -48)
	Panel.SetButtonEnabled(primary, true, accent)
	local more = Panel.MoreButton(body)
	more.Size = UDim2.fromOffset(48, 48)
	more.Position = UDim2.new(1, -48, 1, -48)
	primary.NextSelectionRight = more
	more.NextSelectionLeft = primary
	primary.NextSelectionUp = info
	more.NextSelectionUp = info
	local function layout(phone: boolean, size: Vector2)
		local short = phone and size.Y < 225
		information.Layout(phone)
		Gallery.LayoutDetails(phone, size, root, hero, body, info, title, element, source, art)
		title.TextSize = if phone then 17 else 24
		local offset = if short then 28 elseif phone then 38 else 50
		line.Position = UDim2.fromOffset(0, if short then 22 elseif phone then 29 else 34)
		tiles.Position = UDim2.fromOffset(0, offset)
		tiles.Size = UDim2.new(1, 0, 1, -offset)
		if not phone then
			art.Position = UDim2.new(0.25, 0, 0, 30)
			art.Size = UDim2.new(0.7, 0, 1, -56)
		end
	end
	return {
		Root = root,
		Hero = hero,
		Body = body,
		Statistics = section,
		Divider = line,
		InfoButton = info,
		SecondaryButton = more,
		Primary = primary,
		Information = information,
		Layout = layout,
		Gradient = gradient,
		Title = title,
		Subtitle = element,
		Source = source,
		Art = art,
		Caption = headline,
		Tiles = tiles,
		Value = owned,
		First = firstStat,
		FirstCaption = firstCaption,
		Second = secondStat,
		SecondCaption = secondCaption,
	}
end
