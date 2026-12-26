--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine/Workers
-- Selecting a card previews the exact owned copy. Only the detail action changes a slot.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Forms = require(ReplicatedStorage.Shared.Configurations.MythlingForms)
local Progression = require(ReplicatedStorage.Shared.Configurations.MythlingProgression)
local Ui = script.Parent.Parent.Parent
local Inventory = script.Parent.Parent.Inventory
local Gallery = require(Inventory.Gallery)
local GridLayout = require(Inventory.GridLayout)
local Details = require(Inventory.MythlingDetails)
local Panel = require(Ui.Components.Panel)
local Theme = require(Ui.Theme)
local ElementIcon = require(Ui.Components.ElementIcon)
local Thumbnail = require(Ui.MythlingThumbnailUtil)
local ButtonUtil = require(Ui.ButtonUtil)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local gold = Theme.accent.gold
local Workers = {}

local function portrait(image: ImageLabel, worker: Shared.ShrineWorkerView)
	if not Thumbnail.Render(image, Details.Portrait(worker.formId)) then
		ElementIcon.Set(image, Forms[worker.formId].element)
	end
end

function Workers.Create(
	panel: Panel.Panel,
	scale: UIScale,
	action: TextButton,
	info: TextButton,
	change: (number, string, boolean) -> boolean
)
	local tab = panel.Tabs.Mythlings
	local gallery = Gallery.Create(panel, scale, "Mythlings", gold)
	local page, scroll = gallery.Root, gallery.Scroll
	local grid = assert(scroll:FindFirstChildOfClass("UIGridLayout"))
	local left = scroll.Parent :: Frame
	info.NextSelectionUp = tab
	info.NextSelectionRight = info
	action.NextSelectionRight = action
	action.NextSelectionDown = action
	action.NextSelectionUp = info

	local header = Details.Label(left, "Heading", 18, nil)
	local count = Details.Label(left, "Assigned", 16, Theme.textColors.body)
	count.TextXAlignment = Enum.TextXAlignment.Right
	local strip = frame("Assignments", left)
	local available = Details.Label(left, "Available", 18, nil)
	local hint = Details.Label(left, "Hint", 16, Theme.textColors.body)
	hint.TextWrapped = true
	hint.TextYAlignment = Enum.TextYAlignment.Top
	hint.TextTruncate = Enum.TextTruncate.None

	local stats = frame("SelectedWorker", left)
	stats.AnchorPoint = Vector2.new(0, 1)
	stats.Position = UDim2.fromScale(0, 1)
	local name = Details.Label(stats, "NameLabel", 17, nil)
	local rate = Details.Label(stats, "Yield", 16, gold)
	local rarity = Details.Label(stats, "Rarity", 15, nil)
	local xp = Details.Label(stats, "XP", 15, Theme.textColors.body)
	rate.TextXAlignment = Enum.TextXAlignment.Right
	xp.TextXAlignment = Enum.TextXAlignment.Right
	local track = frame("Track", stats)
	track.AnchorPoint = Vector2.new(0, 1)
	track.Position = UDim2.fromScale(0, 1)
	Theme.Paint(track, Theme.surface.trough)
	Theme.Pill(track)
	local fill = frame("Earned", track)
	fill.BackgroundColor3 = gold
	fill.BackgroundTransparency = 0
	Theme.Pill(fill)

	local function showStats(worker: Shared.ShrineWorkerView)
		name.Text = `{Details.Name(worker.formId)}  ·  Lv {worker.level}`
		local yield = string.format("%.2f", worker.yieldPerHour):gsub("%.?0+$", "")
		rate.Text = `Yield  {yield}/hr`
		rarity.Text = Forms[worker.formId].rarity
		rarity.TextColor3 = Theme.RarityColor(rarity.Text)
		local capped = worker.level >= Progression.levelCap
		local needed = worker.level * Progression.xpPerLevel
		local earned = math.floor(worker.xp)
		xp.Text = if capped then "Max level" else `{earned} / {needed} XP`
		fill.Size = UDim2.fromScale(if capped then 1 else math.clamp(earned / needed, 0, 1), 1)
	end

	local slots: { GuiButton } = {}
	local cards: { GuiButton } = {}
	local connections: { [number]: (Shared.ShrineSlotView, boolean) -> () } = {}
	local view: Shared.ShrineView? = nil
	local target = 1
	local selected: string? = nil
	local removing = false
	local columns = 1

	local function link()
		Gallery.Link(cards, columns, tab, info)
		local active = tab.NextSelectionDown
		local choice = if active and active.Parent == scroll then active else cards[1]
		for i, button in slots do
			button.NextSelectionLeft = slots[i - 1] or button
			button.NextSelectionRight = slots[i + 1] or info
			button.NextSelectionUp = tab
			button.NextSelectionDown = choice or button
		end
		for i = 1, math.min(columns, #cards) do
			cards[i].NextSelectionUp = slots[target] or tab
		end
	end

	local function layout()
		local size = page.AbsoluteSize / scale.Scale
		local phone = Gallery.Phone(size)
		local short = size.Y < 255
		local top = if short then 22 elseif phone then 25 else 36
		local height = if short
			then 44
			elseif phone then 50
			else math.clamp(math.floor(size.Y * 0.2), 58, 90)
		local offset = top + height + (if phone then 5 else 12)
		local start = if short then offset else offset + top
		local footer = if short then 49 elseif phone then 56 else 72
		local row = if short then 18 elseif phone then 20 else 25
		stats.Size = UDim2.new(1, -6, 0, footer - 4)
		name.Size = UDim2.new(0.6, 0, 0, row)
		rate.Position = UDim2.fromScale(0.6, 0)
		rate.Size = UDim2.new(0.4, 0, 0, row)
		rarity.Position = UDim2.fromOffset(0, row)
		rarity.Size = UDim2.new(0.46, 0, 0, row)
		xp.Position = UDim2.new(0.46, 0, 0, row)
		xp.Size = UDim2.new(0.54, 0, 0, row)
		track.Size = UDim2.new(1, 0, 0, if phone then 5 else 8)
		name.TextSize = if phone then 15 else 17
		rate.TextSize = if phone then 14 else 16
		rarity.TextSize = if phone then 14 else 15
		xp.TextSize = rarity.TextSize
		header.Size = UDim2.new(0.55, 0, 0, top - 4)
		count.Position = UDim2.fromScale(0.55, 0)
		count.Size = UDim2.new(0.45, 0, 0, top - 4)
		strip.Position = UDim2.fromOffset(4, top)
		strip.Size = UDim2.new(1, -12, 0, height)
		available.Position = UDim2.fromOffset(0, offset)
		available.Size = UDim2.new(1, 0, 0, top - 3)
		available.Visible = not short
		header.TextSize = if phone then 15 else 18
		count.TextSize = if phone then 14 else 16
		available.TextSize = header.TextSize
		scroll.Position = UDim2.fromOffset(0, start)
		scroll.Size = UDim2.new(1, 0, 1, -start - footer)
		hint.Position = UDim2.fromOffset(0, start + 4)
		hint.Size = UDim2.new(1, -10, 1, -start - footer - 4)
		hint.TextSize = if phone then 14 else 16
		local gridSize = Vector2.new(size.X, math.max(1, size.Y - start - footer))
		columns = gallery.Arrange(gridSize, phone)
		-- Leave the complete first row and its focus outline visible on short landscape phones.
		local room = math.max(64, math.floor(gridSize.Y) - GridLayout.verticalPadding)
		if grid.CellSize.Y.Offset > room then
			grid.CellSize = UDim2.fromOffset(grid.CellSize.X.Offset, room)
		end
		link()
	end
	page:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	local function selectWorker(slotId: number, candidate: string?)
		local data = view
		if not data or not data.slots[slotId] then
			return
		end
		local worker = data.slots[slotId].worker
		removing = worker ~= nil and not candidate
		target = slotId
		if not removing then
			if worker then
				for _, other in data.slots do
					if not other.worker then
						target = other.slotId
						break
					end
				end
			end
			worker = if candidate then nil else data.availableWorkers[1]
			for _, option in data.availableWorkers do
				if option.workerId == candidate then
					worker = option
					break
				end
			end
		end
		local focus: GuiButton = slots[target]
		local occupied = data.slots[target].worker ~= nil
		for i, update in connections do
			update(data.slots[i], i == target and (removing or not occupied))
		end
		for i, card in cards do
			local match = not removing
				and worker ~= nil
				and data.availableWorkers[i].workerId == worker.workerId
			Gallery.Highlight(card, match)
			if match then
				focus = card
			end
		end
		selected = if worker then worker.workerId else nil
		stats.Visible = worker ~= nil
		if worker then
			showStats(worker)
		end
		tab.NextSelectionDown = focus
		link()
		info.NextSelectionLeft = focus
		action.NextSelectionLeft = focus
		local enabled = worker ~= nil and (removing or not occupied)
		info.NextSelectionDown = if enabled then action else info
		Panel.SetButtonEnabled(action, enabled, gold)
		action.Text = if not worker
			then "No available Mythlings"
			elseif removing then "Remove Mythling"
			elseif not enabled then "No empty slots"
			else `Assign to slot {target}`
	end

	local function createSlot(index: number)
		local button = Details.Button(strip, `Slot{index}`, "")
		button.AutoButtonColor = false
		slots[index] = button
		local ring = Theme.Ring(button, gold, 2)
		local icon = ElementIcon.Create(button)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, 6, 0.5, 0)
		local title = Details.Label(button, "NameLabel", 17, nil)
		local caption = Details.Label(button, "Status", 15, Theme.textColors.body)
		local function fit()
			local w = button.AbsoluteSize.X / scale.Scale
			local compact = w < 142
			local iconWidth = if compact then 0 else math.min(75, math.floor(w * 0.28))
			icon.Size = UDim2.new(0, iconWidth, 1, -6)
			local x = iconWidth + 10
			title.Size = UDim2.new(1, -x - 4, 0.45, 0)
			title.Position = UDim2.new(0, x, 0.06, 0)
			title.TextSize = if compact then 14 else 17
			caption.Position = UDim2.new(0, x, 0.5, 0)
			caption.Size = UDim2.new(1, -x - 4, 0.4, 0)
			caption.TextSize = if compact then 13 else 15
		end
		button:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		fit()
		connections[index] = function(slot: Shared.ShrineSlotView, active: boolean)
			local worker = slot.worker
			Theme.Paint(button, if active then Theme.surface.cellSelected else Theme.surface.cell)
			ring.Enabled = active
			title.Text = if worker then Details.Name(worker.formId) else `Slot {index}`
			caption.Text = if worker then `Slot {index} · Lv {worker.level}` else "Empty"
			caption.TextColor3 = if active then gold else Theme.textColors.body
			if worker then
				portrait(icon, worker)
			else
				ElementIcon.Set(icon, "Fire")
			end
			icon.Visible = true
			icon.ImageTransparency = if worker then 0 else 0.35
		end
		local function choose()
			local data = view
			if not data or not data.slots[index] then
				return
			end
			local retain = not data.slots[index].worker and not removing
			selectWorker(index, if retain then selected else nil)
		end
		button.SelectionGained:Connect(choose)
		ButtonUtil.HookClick(button, function()
			choose()
			if Gallery.Gamepad() then
				GuiService.SelectedObject = if removing
					then action
					elseif selected then tab.NextSelectionDown
					else info
			end
		end)
	end

	local function addCard(worker: Shared.ShrineWorkerView, i: number)
		local card = gallery.Template:Clone()
		card.Name = `Mythling{i}`
		card.LayoutOrder = i
		card:SetAttribute("WorkerId", worker.workerId)
		card:SetAttribute("Level", worker.level)
		card:SetAttribute("Form", worker.formId)
		card:SetAttribute("Rarity", Forms[worker.formId].rarity)
		local image = card:FindFirstChild("2dPreview") :: ImageLabel
		image.Size = UDim2.fromScale(0.84, 0.84)
		image.Position = UDim2.fromScale(0.55, 0.53)
		portrait(image, worker)
		ElementIcon.Badge(card, Forms[worker.formId].element)
		local badge = card:FindFirstChild("LevelBadge") :: TextLabel
		badge.Visible = true
		badge.Text = `Lv {worker.level}`
		card.Visible = true
		card.Parent = scroll
		local function choose()
			selectWorker(target, worker.workerId)
		end
		ButtonUtil.HookClick(card, choose)
		Gallery.BindFocus(gallery, card, action, info, choose)
		table.insert(cards, card)
	end

	local function update(data: Shared.ShrineView)
		local opening = not view
		view = data
		local assigned = 0
		for i, slot in data.slots do
			if slot.worker then
				assigned += 1
			end
			if not slots[i] then
				createSlot(i)
			end
			local width = 1 / #data.slots
			slots[i].Size = UDim2.new(width, -8 + 8 * width, 1, 0)
			slots[i].Position = UDim2.new((i - 1) * width, (i - 1) * 8 * width, 0, 0)
		end
		for i = #slots, #data.slots + 1, -1 do
			slots[i]:Destroy()
			slots[i] = nil
			connections[i] = nil
		end
		local options = data.availableWorkers
		header.Text = "Mythling slots"
		count.Text = `{assigned} / {#slots} assigned`
		available.Text = `Available {data.element} Mythlings  ·  {#options}`
		hint.Visible = #options == 0
		hint.Text = if assigned == #slots
			then "All slots are full. Remove a Mythling to free its slot."
			else `Catch a {data.element} Mythling in the Arena or remove one from another Shrine.`
		scroll.Visible = #options > 0
		local rebuild = #cards ~= #options
		for i, option in options do
			if
				not cards[i]
				or cards[i]:GetAttribute("WorkerId") ~= option.workerId
				or cards[i]:GetAttribute("Level") ~= option.level
				or cards[i]:GetAttribute("Form") ~= option.formId
			then
				rebuild = true
				break
			end
		end
		if rebuild then
			for _, card in cards do
				card:Destroy()
			end
			table.clear(cards)
			for i, option in options do
				addCard(option, i)
			end
		end
		if not data.slots[target] then
			target = 1
		end
		local candidate: string? = nil
		for _, option in options do
			if option.workerId == selected then
				candidate = selected
			end
		end
		if opening and not data.slots[target].worker and #options == 0 then
			for i, slot in data.slots do
				if slot.worker then
					target = i
					break
				end
			end
		end
		selectWorker(target, candidate)
		layout()
	end

	ButtonUtil.HookClick(action, function()
		if
			selected
			and action.Active
			and page.Interactable
			and change(target, selected, removing)
		then
			action.Text = if removing then "Removing…" else "Assigning…"
			Panel.SetButtonEnabled(action, false)
			info.NextSelectionDown = info
		end
	end)
	return {
		Root = page,
		Update = update,
		Reset = function()
			selected = nil
			view = nil
			target = 1
			removing = false
			stats.Visible = false
			Panel.SetButtonEnabled(action, false)
			tab.NextSelectionDown = tab
			info.NextSelectionLeft = tab
			info.NextSelectionDown = info
			scroll.CanvasPosition = Vector2.zero
		end,
	}
end

return table.freeze(Workers)
