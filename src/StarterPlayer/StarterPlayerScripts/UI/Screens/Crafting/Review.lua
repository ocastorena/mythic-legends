--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Crafting/Review

local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local Materials = require(Shared.Configurations.Materials)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local hook = require(Ui.ButtonUtil).HookClick
local Controls = require(script.Parent.Parent.Inventory.EquipmentDetails)
local Dialog = require(script.Parent.Dialog)
local Visuals = require(script.Parent.Visuals)
local Costs = require(script.Parent.Costs)

local Review = {}
local function hero(dialog: Dialog.Handle, item: Visuals.Product, compact: boolean)
	local preview = Visuals.Hero(dialog.Body)
	local height = if compact then 66 else 120
	preview.Root.Size = UDim2.new(1, 0, 0, height)
	preview.Show(item, compact, false)
	return height + 10
end

local function paragraph(parent: Instance, text: string, y: number, height: number)
	local message = Controls.Label(parent, "Description", text, 15, Theme.textColors.body)
	message.Position = UDim2.fromOffset(0, y)
	message.Size = UDim2.new(1, 0, 0, height)
	message.TextWrapped = true
	message.TextTruncate = Enum.TextTruncate.None
end

function Review.Info(gui: ScreenGui, item: Visuals.Product, dismiss: () -> ())
	local dialog = Dialog.New(gui, "Item Info", 422, dismiss)
	local y = hero(dialog, item, gui.AbsoluteSize.Y < 440)
	paragraph(dialog.Body, item.description, y, 60)
	y += 70
	local function effect(title: string, description: string)
		local well = frame("Effect", dialog.Body)
		well.Position = UDim2.fromOffset(0, y)
		well.Size = UDim2.new(1, 0, 0, 78)
		Theme.Paint(well, Theme.surface.cell)
		Theme.Corner(well, 10)
		Theme.Padding(well, 4, 10, 4, 10)
		local visual = Theme.Element(item.element)
		local header = Controls.Label(
			well,
			"Title",
			title,
			16,
			if visual then visual.tint else Theme.textColors.strong
		)
		header.Size = UDim2.new(1, 0, 0, 23)
		paragraph(well, description, 22, 46)
		y += 88
	end
	effect(if item.item then "Sword effect" else "Effect preview", item.effect)
	if item.shield then
		effect("Shield", item.shield)
	end
	dialog.Fit(y - 10)
	return dialog
end

function Review.Craft(
	gui: ScreenGui,
	view: Types.CraftingStationView,
	row: Types.CraftingRecipeView,
	color: Color3,
	dismiss: () -> (),
	confirm: () -> ()
)
	local item = Visuals.Product(row, row.discovered)
	local adding = #view.queue > 0
	local dialog =
		Dialog.New(gui, (if adding then "Queue " else "Craft ") .. item.kind, 420, dismiss)
	local compact = gui.AbsoluteSize.Y < 440
	local y = hero(dialog, item, compact)
	local cost = Costs.Create(dialog.Body, true)
	local h = if compact then 80 else 116
	cost.Root.Position = UDim2.fromOffset(0, y)
	cost.Root.Size = UDim2.new(1, 0, 0, h)
	cost.Update(row, view.gold)
	y += h + 5
	local reserve = if row.resultKind == "Consumable"
		then "Space is held for a Material refund."
		else "One Equipment slot and space for a Material refund are reserved."
	paragraph(dialog.Body, reserve .. " Collect the finished item from your Inbox.", y, 57)
	local _, confirmButton = Dialog.Actions(
		dialog,
		"Cancel",
		if adding then "Add to Queue" else "Start Crafting",
		dismiss,
		confirm
	)
	Panel.SetButtonEnabled(confirmButton, row.canStart, color)
	dialog.Fit(y + 125)
	return dialog
end

local function product(
	view: Types.CraftingStationView,
	job: Types.CraftingActiveJobView
): Visuals.Product?
	if job.recipeId == "" then
		return nil
	end
	for _, row in view.recipes do
		if row.recipeId == job.recipeId then
			return Visuals.Product(job, row.discovered)
		end
	end
	return Visuals.Product(job, false)
end

function Review.Queue(
	gui: ScreenGui,
	view: Types.CraftingStationView,
	dismiss: () -> (),
	choose: (string) -> ()
)
	local dialog = Dialog.New(gui, "Crafting Queue", 420, dismiss)
	local previous = dialog.Close
	for i, job in view.queue do
		local item = product(view, job)
		local button = Controls.Button(dialog.Body, `Job{i}`, "")
		button.Position = UDim2.fromOffset(0, (i - 1) * 78)
		button.Size = UDim2.new(1, 0, 0, 68)
		if item then
			local art = frame("Artwork", button)
			art.Position = UDim2.fromOffset(6, 5)
			art.Size = UDim2.fromOffset(58, 58)
			Visuals.Art(art, item)
		end
		local left = if item then 74 else 14
		local title =
			Controls.Label(button, "Title", if item then item.name else "Crafting job", 16, nil)
		title.Position = UDim2.fromOffset(left, 7)
		title.Size = UDim2.new(1, -left - 36, 0, 25)
		local status = Controls.Label(button, "Status", "", 14, Theme.textColors.body)
		status.Position = UDim2.fromOffset(left, 32)
		status.Size = UDim2.new(1, -left - 36, 0, 24)
		local arrow = Controls.Label(button, "Open", "›", 24, nil)
		arrow.Size = UDim2.new(0, 24, 1, 0)
		arrow.Position = UDim2.new(1, -26, 0, 0)
		local materialId = next(job.cancelRefundMaterials)
		local material = if materialId then Materials[materialId] else nil
		local hint = if item
				and not item.known
				and material
			then material.displayName .. " · "
			else ""
		if i == 1 then
			dialog.Focus = button
			status.TextColor3 = Theme.tabIcon.consumables
			local function update(now: number)
				local text = if job.completesAt <= now
					then "Finishing…"
					else hint .. "Crafting · " .. Visuals.TimeLeft(job.completesAt, now)
				if status.Text ~= text then
					status.Text = text
				end
			end
			dialog.Tick = update
			update(workspace:GetServerTimeNow())
		else
			status.Text = hint
				.. "Queued · "
				.. Visuals.Duration(math.round(job.completesAt - job.startedAt))
		end
		previous.NextSelectionDown = button
		button.NextSelectionUp = previous
		previous = button
		button.Active = job.canCancel
		arrow.Visible = job.canCancel
		hook(button, function()
			if job.canCancel and workspace:GetServerTimeNow() < job.completesAt then
				choose(job.jobId)
			end
		end)
	end
	dialog.Fit(#view.queue * 78 - 10)
	return dialog
end

function Review.Cancel(
	gui: ScreenGui,
	view: Types.CraftingStationView,
	job: Types.CraftingActiveJobView,
	back: () -> (),
	confirm: () -> ()
)
	local waiting = view.queue[1].jobId ~= job.jobId
	local dialog =
		Dialog.New(gui, if waiting then "Remove from Queue?" else "Cancel Craft?", 420, back)
	local item = product(view, job)
	local y = if item then hero(dialog, item, gui.AbsoluteSize.Y < 440) else 0
	local refund = { `{job.cancelRefundGold} Gold` }
	for id, n in job.cancelRefundMaterials do
		local material = Materials[id]
		table.insert(refund, `{n} {if material then material.displayName .. "s" else "Materials"}`)
	end
	paragraph(dialog.Body, "You’ll get back " .. table.concat(refund, " and ") .. ".", y, 48)
	local _, button = Dialog.Actions(
		dialog,
		if waiting then "Keep Queued" else "Keep Crafting",
		if waiting then "Remove" else "Cancel Craft",
		back,
		confirm
	)
	Panel.SetButtonEnabled(button, job.canCancel, Theme.accent.red)
	dialog.Fit(y + 119)
	return dialog
end
return table.freeze(Review)
