--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Crafting/Page

local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local Config = require(Shared.Configurations.Crafting)
local Materials = require(Shared.Configurations.Materials)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local hook = require(Ui.ButtonUtil).HookClick
local Controls = require(script.Parent.Parent.Inventory.EquipmentDetails)
local Visuals = require(script.Parent.Visuals)
local Costs = require(script.Parent.Costs)
local Page = {}
local mint = Color3.fromHex("7de7ac")

local function inboxButton(panel: Panel.Panel)
	local actions = panel.Header:WaitForChild("Actions")
	local inbox = Controls.Button(actions, "Inbox", "")
	inbox.LayoutOrder = 2
	inbox.Size = panel.CloseButton.Size
	Theme.Pill(inbox)
	local glyph = frame("Tray", inbox)
	glyph.Size = UDim2.fromOffset(24, 24)
	glyph.AnchorPoint = Vector2.new(0.5, 0.5)
	glyph.Position = UDim2.fromScale(0.5, 0.5)
	local function line(x: number, y: number, length: number, angle: number)
		local bar = frame("Line", glyph)
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Size = UDim2.fromOffset(length, 2)
		bar.Position = UDim2.fromOffset(x, y)
		bar.Rotation = angle
		bar.BackgroundTransparency = 0
		bar.BackgroundColor3 = Theme.textColors.strong
		Theme.Pill(bar)
	end
	line(12, 7, 10, 90)
	line(9, 10, 8, 45)
	line(15, 10, 8, -45)
	line(3, 17, 8, 90)
	line(21, 17, 8, 90)
	line(12, 21, 20, 0)
	local count = Controls.Label(inbox, "ReadyCount", "", 13, Theme.ink.onGreen)
	count.Position = UDim2.new(1, -16, 0, -4)
	count.Size = UDim2.fromOffset(22, 20)
	count.BackgroundColor3 = mint
	count.BackgroundTransparency = 0
	count.FontFace = Theme.font.heavy
	count.TextXAlignment = Enum.TextXAlignment.Center
	count.Visible = false
	Theme.Pill(count)
	inbox.Selectable = false
	inbox.Active = false
	return inbox, count
end

function Page.Create(panel: Panel.Panel, scale: UIScale, pick: (number) -> (), open: (string) -> ())
	local inbox, badge = inboxButton(panel)
	local root = frame("Recipes", panel.Content)
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	local progress = Controls.Button(root, "CraftingProgress", "")
	progress.BackgroundTransparency = 1
	local name = Controls.Label(progress, "Status", "", 16, nil)
	name.Size = UDim2.new(1, -60, 0, 22)
	local count = Controls.Label(progress, "QueueCount", "", 15, Color3.fromHex("c6cddd"))
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.Position = UDim2.new(1, -60, 0, 0)
	count.Size = UDim2.fromOffset(60, 22)
	local track = frame("Track", progress)
	Theme.Paint(track, Theme.surface.trough)
	Theme.Pill(track)
	local fill = frame("Earned", track)
	fill.BackgroundTransparency = 0
	fill.BackgroundColor3 = mint
	Theme.Pill(fill)
	local gallery = Instance.new("ScrollingFrame")
	gallery.Name = "RecipeGrid"
	gallery.BackgroundTransparency = 1
	gallery.BorderSizePixel = 0
	gallery.ScrollBarThickness = 4
	gallery.ScrollingDirection = Enum.ScrollingDirection.Y
	gallery.CanvasSize = UDim2.new()
	gallery.Parent = root
	local details = frame("Details", root)
	local preview = Instance.new("ScrollingFrame")
	preview.Name = "Preview"
	preview.BackgroundTransparency = 1
	preview.BorderSizePixel = 0
	preview.ScrollingDirection = Enum.ScrollingDirection.Y
	preview.ScrollBarThickness = 3
	preview.Size = UDim2.new(1, 0, 1, -50)
	preview.Parent = details
	local hero = Visuals.Hero(preview)
	local info = Controls.Button(preview, "Info", "i")
	info.FontFace = Theme.font.heavy
	info.TextSize = 19
	info.Size = UDim2.fromOffset(36, 36)
	info.Position = UDim2.new(1, -41, 0, 5)
	info.ZIndex = 2
	Theme.Pill(info)
	local costs = Costs.Create(preview, false)
	local action = Controls.Button(details, "Craft", "")
	action.RichText = true
	action.FontFace = Theme.font.heavy
	action.Size = UDim2.new(1, 0, 0, 46)
	action.Position = UDim2.new(0, 0, 1, -46)
	for _, control in { progress, info, action, inbox } do
		hook(control, function()
			if control.Active then
				open(control.Name)
			end
		end)
	end

	local tiles: { typeof(Visuals.Tile(root)) } = {}
	local product: Visuals.Product? = nil
	local selected = 1
	local queueIndex: number? = nil
	local inProgress = false
	local rows: { Types.CraftingRecipeView } = {}
	local currentTab = panel.Tabs.Weapons
	local function layout()
		local size = root.AbsoluteSize / scale.Scale
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local small = size.Y < 320
		local top = if small then 36 else 49
		local body = size.Y - top
		local stacked = size.X < 505 and body >= 380
		local split = math.clamp(math.floor(size.X * 0.42), 260, 420)
		local height = if stacked then math.min(body * 0.54, 310) else body
		local width = if stacked then size.X else math.min(split, size.X - 110)
		progress.Size = UDim2.new(1, 0, 0, top)
		track.Position = UDim2.fromOffset(0, if small then 22 else 28)
		track.Size = UDim2.new(1, 0, 0, if small then 6 else 8)
		name.TextSize = if small then 14 else 16
		gallery.Position = UDim2.fromOffset(0, top)
		local w = if stacked then size.X else size.X - width - 12
		local h = if stacked then body - height - 10 else body
		gallery.Size = UDim2.fromOffset(w, h)
		details.Position = UDim2.fromOffset(size.X - width, size.Y - height)
		details.Size = UDim2.fromOffset(width, height)
		-- Keep the primary action pinned even when the safe area is very short.
		height = math.max(height, 182)
		preview.CanvasSize = UDim2.fromOffset(0, height - 50)
		local gap = if height < 260 then 4 else 10
		local lines = math.clamp(math.floor(height * 0.33), 66, 132)
		local artHeight = height - lines - 46 - 2 * gap
		hero.Root.Size = UDim2.new(1, 0, 0, math.max(0, artHeight))
		local item = product
		if item then
			hero.Show(item, artHeight < 108, true, inProgress)
		end
		costs.Root.Position = UDim2.fromOffset(0, artHeight + gap)
		costs.Root.Size = UDim2.new(1, 0, 0, lines)
		local columns = math.clamp(math.floor((w - 4) / 100), 1, 3)
		local n = math.max(1, math.ceil(#rows / columns))
		local cellW = math.floor((w - 12 - 9 * (columns - 1)) / columns)
		local cellH = math.clamp(math.floor((h - 10 - 9 * (n - 1)) / n), 93, 220)
		gallery.CanvasSize = UDim2.fromOffset(0, 10 + n * (cellH + 9) - 9)
		local dest = if action.Selectable then action elseif info.Visible then info else nil
		local first = tiles[1] and tiles[1].Button
		local up = if progress.Selectable then progress else currentTab
		for i = 1, #rows do
			local tile = tiles[i]
			local card = tile.Button
			local x = (i - 1) % columns
			card.Size = UDim2.fromOffset(cellW, cellH)
			card.Position = UDim2.fromOffset(
				5 + x * (cellW + 9),
				5 + math.floor((i - 1) / columns) * (cellH + 9)
			)
			tile.Layout(cellH < 130 or cellW < 118)
			card.NextSelectionLeft = if x > 0 then tiles[i - 1].Button else card
			card.NextSelectionRight = if x < columns - 1 and i < #rows
				then tiles[i + 1].Button
				else dest or card
			card.NextSelectionUp = if i > columns then tiles[i - columns].Button else up
			card.NextSelectionDown = if i + columns <= #rows
				then tiles[i + columns].Button
				else dest or card
		end
		local anchor = if tiles[selected] then tiles[selected].Button else first
		for _, tab in panel.Tabs do
			tab.NextSelectionDown = if progress.Selectable then progress else anchor
		end
		progress.NextSelectionUp = currentTab
		progress.NextSelectionDown = anchor
		progress.NextSelectionRight = if inbox.Selectable then inbox else panel.CloseButton
		local consumables: TextButton = panel.Tabs.Consumables
		local lastTab = if consumables.Visible then consumables else currentTab
		lastTab.NextSelectionRight = if inbox.Selectable then inbox else panel.CloseButton
		panel.CloseButton.NextSelectionLeft = if inbox.Selectable then inbox else lastTab
		inbox.NextSelectionLeft = lastTab
		inbox.NextSelectionRight = panel.CloseButton
		inbox.NextSelectionDown = if info.Visible then info else dest or anchor
		panel.CloseButton.NextSelectionDown = inbox.NextSelectionDown
		info.NextSelectionUp = if inbox.Selectable then inbox else panel.CloseButton
		info.NextSelectionDown = if action.Selectable then action else anchor
		info.NextSelectionLeft = anchor
		action.NextSelectionLeft = anchor
		action.NextSelectionUp = if info.Visible then info else up
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	local function update(
		view: Types.CraftingStationView,
		list: { Types.CraftingRecipeView },
		index: number,
		potions: boolean,
		position: number?
	)
		local row = list[index]
		local color = if potions then Theme.tabIcon.consumables else Theme.tabIcon.equipment
		local tab = if potions then panel.Tabs.Consumables else panel.Tabs.Weapons
		if tab ~= currentTab or selected ~= index or position ~= queueIndex then
			preview.CanvasPosition = Vector2.zero
		end
		queueIndex = position
		if tab ~= currentTab then
			gallery.CanvasPosition = Vector2.zero
		end
		currentTab = tab
		for _, btn in panel.Tabs do
			Panel.SetTabActive(btn, btn == tab, color)
		end
		selected = index
		rows = list
		for i, entry in list do
			if not tiles[i] then
				local tile = Visuals.Tile(gallery)
				tiles[i] = tile
				hook(tile.Button, function()
					pick(i)
				end)
			end
			local tile = tiles[i]
			tile.Button.Visible = true
			tile.Button.Name = `Recipe{i}`
			tile.Update(Visuals.Product(entry, entry.discovered), entry)
			tile.Highlight(position == nil and i == index, color)
		end
		for i = #list + 1, #tiles do
			tiles[i].Button.Visible = false
		end
		local inspected = if position then view.queue[position] else nil
		local item = Visuals.Product(inspected or row, row.discovered)
		product = item
		info.Visible = item.known
		inProgress = false
		for _, queued in view.queue do
			if queued.recipeId == row.recipeId then
				inProgress = true
				break
			end
		end
		if inspected and position then
			costs.Spent(inspected, position)
			action.Name = "Cancel"
			action.Text = if not inspected.canCancel
				then "Finishing…"
				elseif position == 1 then "Cancel Craft"
				else "Remove from Queue"
			Panel.SetButtonEnabled(action, inspected.canCancel, Theme.accent.red)
		else
			costs.Update(row, view.gold)
			action.Name = "Craft"
			action.Text = Costs.Action(row, view)
			Panel.SetButtonEnabled(action, row.canStart, color)
		end
		action.TextTransparency = 0
		action.TextWrapped = true
		local job = view.queue[1]
		if job and job.recipeId == "" then
			name.Text = "Crafting in progress"
		elseif job then
			local active = Visuals.Product(job, true)
			local known = false
			local material: Types.MaterialDef? = nil
			for _, recipe in view.recipes do
				if recipe.recipeId == job.recipeId then
					known = recipe.discovered
					material = Materials[recipe.materialId]
					break
				end
			end
			name.Text = "Crafting "
				.. (
					if known
						then active.name
						else (if material and material.element
							then material.element .. " · "
							else "") .. "Unknown " .. active.kind
				)
		else
			name.Text = "Ready to craft"
		end
		count.Text = `{#view.queue} / {Config.maxQueue}`
		progress.Active = job ~= nil
		progress.Selectable = job ~= nil
		fill.Visible = job ~= nil
		badge.Text = tostring(#view.inbox)
		badge.Visible = #view.inbox > 0
		inbox.Active = badge.Visible
		inbox.Selectable = badge.Visible
		Theme.Paint(inbox, if badge.Visible then Theme.surface.chipStrong else Theme.surface.chip)
		root.Visible = true
		layout()
		return tiles[index].Button
	end
	local function tick(job: Types.CraftingActiveJobView?, now: number)
		if job then
			local fraction =
				math.clamp((now - job.startedAt) / (job.completesAt - job.startedAt), 0, 1)
			fill.Size = UDim2.fromScale(fraction, 1)
			if queueIndex == 1 then
				costs.Tick(job, now)
			end
		end
	end
	return {
		Root = root,
		Update = update,
		Tick = tick,
		Action = action,
		Info = info,
		Inbox = inbox,
		Progress = progress,
	}
end
return table.freeze(Page)
