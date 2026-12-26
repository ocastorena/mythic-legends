--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine/Production

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Materials = require(ReplicatedStorage.Shared.Configurations.Materials)
local Ui = script.Parent.Parent.Parent
local Inventory = script.Parent.Parent.Inventory
local Gallery = require(Inventory.Gallery)
local PhoneLayout = require(Inventory.PhoneLayout)
local label = require(Inventory.MythlingDetails).Label
local number = require(Inventory.MaterialDetails).Number
local Panel = require(Ui.Components.Panel)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local Theme = require(Ui.Theme)
local accent = Theme.tabIcon.materials
local Production = {}

local function estimate(seconds: number): string
	local total = math.ceil(seconds)
	return if total < 60 then `~{total}s` else `~{math.floor(total / 60)}m {total % 60}s`
end

function Production.Create(panel: Panel.Panel, scale: UIScale)
	local page = Instance.new("CanvasGroup")
	page.Name = "ProductionFrame"
	page.BackgroundTransparency = 1
	page.Size = UDim2.fromScale(1, 1)
	page.Visible = false
	page.Parent = panel.Content
	local left = frame("Overview", page)
	local hero = frame("Material", left)
	hero.BackgroundTransparency = 0
	hero.BackgroundColor3 = Color3.new(1, 1, 1)
	Theme.Corner(hero, 15)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 180
	gradient.Parent = hero
	local art = Instance.new("ImageLabel")
	art.Name = "Preview"
	art.ScaleType = Enum.ScaleType.Fit
	art.BackgroundTransparency = 1
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.735, 0.5)
	art.Size = UDim2.fromScale(0.42, 0.78)
	art.Parent = hero
	local title = label(hero, "NameLabel", 24, nil)
	local location = label(hero, "Location", 17, Theme.textColors.body)
	local count = label(hero, "Count", 17, nil)
	local status = label(left, "Status", 18, nil)
	local eta = label(left, "Estimate", 17, accent)
	eta.TextXAlignment = Enum.TextXAlignment.Right
	local track = frame("Track", left)
	Theme.Paint(track, Theme.surface.trough)
	Theme.Pill(track)
	local fill = frame("Earned", track)
	fill.BackgroundTransparency = 0
	fill.BackgroundColor3 = accent
	Theme.Pill(fill)
	local hint = label(left, "Hint", 16, Theme.textColors.body)
	hint.TextWrapped = true
	hint.TextTruncate = Enum.TextTruncate.None
	hint.TextYAlignment = Enum.TextYAlignment.Top
	local function layout()
		local size = page.AbsoluteSize / scale.Scale
		local phone = Gallery.Phone(size)
		local width = if phone then PhoneLayout.Split(size.X) else math.floor(size.X * 0.61) - 8
		local foot = if phone then 86 else 124
		local margin = if phone then 12 else 22
		left.Size = UDim2.new(0, width, 1, 0)
		hero.Size = UDim2.new(1, 0, 1, -foot)
		local row = if phone then 21 else 31
		for i, text in { title, location, count } do
			text.Size = UDim2.new(0.56, -margin, 0, row)
			text.Position = UDim2.new(0, margin, 0.5, math.floor((i - 2.5) * row))
			text.TextSize = if i == 1 then (if phone then 18 else 25) elseif phone then 14 else 17
		end
		status.Size = UDim2.new(0.5, 0, 0, row)
		status.Position = UDim2.new(0, 0, 1, -foot + margin - 4)
		eta.Size = UDim2.new(0.5, 0, 0, row)
		eta.Position = UDim2.new(0.5, 0, 1, -foot + margin - 4)
		status.TextSize = if phone then 15 else 18
		eta.TextSize = status.TextSize
		track.Size = UDim2.new(1, 0, 0, 8)
		track.Position = UDim2.new(0, 0, 1, -foot + margin + row + 2)
		local offset = foot - margin - row - (if phone then 16 else 22)
		hint.Position = UDim2.new(0, 0, 1, -offset)
		hint.Size = UDim2.new(1, 0, 0, offset)
		hint.TextSize = if phone then 14 else 16
	end
	page:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	local function update(view: Shared.ShrineView)
		local meta = Materials[view.materialId]
		art.Image = meta.thumbnail
		gradient.Color = Theme.ElementGradient(view.element, accent)
		title.Text = meta.displayName
		location.Text = `Inventory room  ·  {number(view.inventoryRoom)}`
		count.Text = `{number(view.collectable)} ready to collect`
		local full = view.stored >= view.storageCapacity
		local seconds = view.estimatedSecondsToNextMaterial
		status.Text = if full
			then "Storage full"
			elseif view.isProducing then "Next Material"
			else "Production paused"
		eta.Text = if view.isProducing and seconds then estimate(seconds) else ""
		fill.Size = UDim2.fromScale(math.clamp(view.productionProgress, 0, 1), 1)
		hint.Text = if view.collectCode == "InventoryFull"
			then "Make room in Inventory to collect Materials."
			elseif full then "Collect Materials to resume production and XP."
			elseif not view.isProducing then `Assign a {view.element} Mythling to start production.`
			else "Production and XP continue offline until storage fills."
		layout()
	end
	return { Root = page, Update = update }
end

return table.freeze(Production)
