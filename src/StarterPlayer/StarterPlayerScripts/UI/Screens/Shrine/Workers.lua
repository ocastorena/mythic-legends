--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine/Workers
-- Opening this picker fixes the empty slot. A separate confirmation assigns the chosen copy.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Forms = require(ReplicatedStorage.Shared.Configurations.MythlingForms)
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
local Production = require(script.Parent.Production)
local Dialog = require(script.Parent.Dialog)

local Workers = {}
local COLUMNS = 3
local MINT = Theme.tabIcon.consumables
type Worker = Shared.ShrineWorkerView

local function preview(parent: Frame)
	local stats = frame("SelectedWorker", parent)
	stats.AnchorPoint = Vector2.new(0, 1)
	stats.Position = UDim2.fromScale(0, 1)
	local form = Details.Label(stats, "Form", 14, nil)
	form.Size = UDim2.fromScale(0.46, 0.43)
	local showForm = ElementIcon.Bind(form)
	local rate = Details.Label(stats, "Yield", 14, nil)
	rate.Position = UDim2.fromScale(0.46, 0)
	rate.Size = UDim2.fromScale(0.54, 0.43)
	rate.TextXAlignment = Enum.TextXAlignment.Right
	rate.RichText = true
	local level = Details.Label(stats, "Level", 14, Theme.textColors.body)
	level.Position = UDim2.fromScale(0, 0.43)
	level.Size = UDim2.fromScale(0.4, 0.4)
	local xp = Details.Label(stats, "XP", 14, Theme.textColors.body)
	xp.TextXAlignment = Enum.TextXAlignment.Right
	xp.Position = UDim2.fromScale(0.4, 0.43)
	xp.Size = UDim2.fromScale(0.6, 0.4)
	local track = frame("Track", stats)
	track.AnchorPoint = Vector2.new(0, 1)
	track.Position = UDim2.fromScale(0, 1)
	track.Size = UDim2.new(1, 0, 0, 6)
	local fill = Production.Meter(track, MINT)
	local function show(worker: Worker, total: number)
		local definition = Forms[worker.formId]
		showForm(definition.element, `{definition.element} · {definition.rarity}`)
		local before = Production.Rate(total, true)
		local after = Production.Rate(total + worker.yieldPerHour)
		rate.Text = `Yield  {before} → <font color="#{MINT:ToHex()}">{after}</font>`
		level.Text = `Level {worker.level}`
		local text, progress = Production.Experience(worker)
		xp.Text = text
		fill(progress)
	end
	return stats, show
end

local function workerCard(parent: ScrollingFrame, worker: Worker, index: number)
	local form = Forms[worker.formId]
	local card = Panel.CreateCellTemplate({ parent = parent, check = true, root = 15 })
	card.Name = `Mythling{index}`
	card.LayoutOrder = index
	card:SetAttribute("WorkerId", worker.workerId)
	card:SetAttribute("Rarity", form.rarity)
	card:SetAttribute("SelectionColor", Theme.accent.gold)
	local image = card:FindFirstChild("2dPreview") :: ImageLabel
	image.Size = UDim2.new(0.86, 0, 1, -42)
	image.Position = UDim2.new(0.5, 0, 0.5, -16)
	if not Thumbnail.Render(image, Details.Portrait(worker.formId)) then
		ElementIcon.Set(image, form.element)
	end
	ElementIcon.Badge(card, form.element)
	local title = Details.Label(card, "NameLabel", 14, nil)
	title.Text = Details.Name(worker.formId)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Position = UDim2.new(0, 2, 1, -38)
	title.Size = UDim2.new(1, -4, 0, 18)
	local level = Details.Label(card, "Level", 13, Theme.textColors.body)
	level.Text = `Level {worker.level}`
	level.TextXAlignment = Enum.TextXAlignment.Center
	level.Position = UDim2.new(0, 2, 1, -20)
	level.Size = UDim2.new(1, -4, 0, 16)
	local check = card:FindFirstChild("EquippedCheck") :: TextLabel
	check.BackgroundColor3 = Theme.accent.gold
	check.TextColor3 = Theme.ink.onGold
	check.TextSize = 13
	check.Size = UDim2.fromOffset(17, 17)
	card.Visible = true
	return card
end

function Workers.Create(gui: ScreenGui, submit: (number, string) -> boolean, restore: () -> ())
	local current: Shared.ShrineView? = nil
	local target = 0
	local selected: Worker? = nil
	local cards: { GuiButton } = {}
	local dialog = Dialog.Create(gui, {
		name = "AssignMythling",
		title = "Assign Mythling",
		confirm = "Confirm",
		pending = "Assigning…",
		accent = MINT,
		restore = restore,
		clear = function()
			current = nil
			selected = nil
			for _, card in cards do
				card:Destroy()
			end
			table.clear(cards)
		end,
		submit = function()
			local worker = selected
			return worker ~= nil and submit(target, worker.workerId)
		end,
	})
	local body, cancel, confirm = dialog.Body, dialog.Cancel, dialog.Confirm
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Mythlings"
	scroll.Selectable = false
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = GridLayout.scrollbar
	scroll.ScrollBarImageTransparency = 0.45
	scroll.Parent = body
	local edge = GridLayout.edge
	Theme.Padding(scroll, edge, edge + GridLayout.scrollbar + 1, edge, edge)
	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.FillDirectionMaxCells = COLUMNS
	grid.CellPadding = UDim2.fromOffset(GridLayout.gap, GridLayout.gap)
	grid.Parent = scroll
	local stats, show = preview(body)
	local hint = Details.Label(body, "Hint", 15, Theme.textColors.body)
	hint.TextWrapped = true
	hint.TextTruncate = Enum.TextTruncate.None
	hint.TextXAlignment = Enum.TextXAlignment.Center
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.fromScale(0, 1)

	local fit = dialog.BindLayout(function(width, compact)
		local rows = math.ceil(#cards / COLUMNS)
		local visible = math.min(rows, if not compact and gui.AbsoluteSize.Y >= 530 then 2 else 1)
		local gap = GridLayout.gap
		local usable = width - GridLayout.verticalPadding - GridLayout.scrollbar - 1
		local cell = math.floor((usable + gap) / COLUMNS) - gap
		local height = if compact then math.min(cell, 101) else cell
		grid.CellSize = UDim2.fromOffset(cell, height)
		local space = GridLayout.verticalPadding - gap
		local listHeight = visible * (height + gap) + space
		scroll.Size = UDim2.new(1, 0, 0, listHeight)
		scroll.CanvasSize = UDim2.fromOffset(0, rows * (height + gap) + space)
		local footer = if rows == 0 then 84 elseif compact then 50 else 61
		stats.Size = UDim2.new(1, 0, 0, footer)
		hint.Size = stats.Size
		return listHeight + footer + (if compact then 3 else 9)
	end)

	local function choose(view: Shared.ShrineView, worker: Worker?)
		selected = worker
		hint.Visible = not worker
		stats.Visible = worker ~= nil
		if worker then
			show(worker, view.yieldPerHour)
		end
		dialog.Enable(worker ~= nil)
		local origin = cards[1] or cancel
		for i, card in cards do
			local chosen = worker ~= nil and view.availableWorkers[i].workerId == worker.workerId
			Gallery.Highlight(card, chosen)
			local check = card:FindFirstChild("EquippedCheck") :: TextLabel
			check.Visible = chosen
			local name = card:FindFirstChild("NameLabel") :: TextLabel
			name.TextColor3 = if chosen then Theme.accent.gold else Theme.textColors.strong
			if chosen then
				origin = card
			end
			card.NextSelectionDown = cards[i + COLUMNS] or (if worker then confirm else cancel)
		end
		cancel.NextSelectionUp = origin
		confirm.NextSelectionUp = origin
	end

	local function add(worker: Worker, i: number)
		local card = workerCard(scroll, worker, i)
		cards[i] = card
		ButtonUtil.HookClick(card, function()
			local view = current
			if view and cards[i] == card then
				choose(view, view.availableWorkers[i])
				if Gallery.Gamepad() then
					GuiService.SelectedObject = confirm
				end
			end
		end)
	end

	local function update(view: Shared.ShrineView)
		local previous = current
		if not previous then
			return
		end
		local slot = view.slots[target]
		if
			previous.shrineInstanceId ~= view.shrineInstanceId
			or not slot
			or slot.slotId ~= target
			or slot.worker
			or slot.unavailableWorkerId
		then
			dialog.Dismiss()
			return
		end
		current = view
		local focused = GuiService.SelectedObject
		local options = view.availableWorkers
		local choice = selected
		local retained: Worker? = nil
		local lostFocus = false
		-- Normal production refreshes leave the grid and scroll position intact.
		for i = #cards, #options + 1, -1 do
			lostFocus = lostFocus or focused == cards[i]
			cards[i]:Destroy()
			cards[i] = nil
		end
		for i, worker in options do
			local old = previous.availableWorkers[i]
			if
				not cards[i]
				or not old
				or old.workerId ~= worker.workerId
				or old.formId ~= worker.formId
				or old.level ~= worker.level
			then
				if cards[i] then
					lostFocus = lostFocus or focused == cards[i]
					cards[i]:Destroy()
				end
				add(worker, i)
			end
			if choice and choice.workerId == worker.workerId and choice.formId == worker.formId then
				retained = worker
			end
		end
		scroll.Visible = #cards > 0
		local workerDescription = Production.WorkerDescription(view.element)
		hint.Text = if scroll.Visible
			then `Select {workerDescription} for slot {target}.`
			else `Catch {workerDescription} in the Arena or unassign one from another Shrine.`
		Gallery.Link(cards, COLUMNS, cancel, nil)
		choose(view, retained)
		fit()
		if lostFocus then
			GuiService.SelectedObject = cancel.NextSelectionUp
		end
	end
	local function open(view: Shared.ShrineView, slotId: number)
		local slot = view.slots[slotId]
		if current or not slot or slot.worker or slot.unavailableWorkerId then
			return
		end
		target = slotId
		current = view
		scroll.CanvasPosition = Vector2.zero
		update(view)
		dialog.Show(cards[1] or cancel)
	end
	return {
		Root = dialog.Root,
		GuideTarget = function(index: number): GuiButton?
			if selected then
				return if confirm.Active then confirm else nil
			end
			return cards[index]
		end,
		Open = open,
		Update = update,
		Close = dialog.Close,
		Dismiss = dialog.Dismiss,
		Focus = cancel,
	}
end

return table.freeze(Workers)
