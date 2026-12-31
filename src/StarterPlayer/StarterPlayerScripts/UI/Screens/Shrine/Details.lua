--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine/Details
-- One Inventory-style detail column follows the selected part of the Shrine.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Config = ReplicatedStorage.Shared.Configurations
local Shrines = require(Config.Shrines)
local Materials = require(Config.Materials)
local Forms = require(Config.MythlingForms)
local Ui = script.Parent.Parent.Parent
local Inventory = script.Parent.Parent.Inventory
local Gallery = require(Inventory.Gallery)
local PhoneLayout = require(Inventory.PhoneLayout)
local StackDetails = require(Inventory.StackDetails)
local Mythling = require(Inventory.MythlingDetails)
local number = require(Inventory.MaterialDetails).Number
local Locations = require(script.Parent.Parent.Base.Locations)
local Thumbnail = require(Ui.MythlingThumbnailUtil)
local Panel = require(Ui.Components.Panel)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local ElementIcon = require(Ui.Components.ElementIcon)
local Theme = require(Ui.Theme)
local ButtonUtil = require(Ui.ButtonUtil)
local Production = require(script.Parent.Production)

local Details = {}
export type Selection = "Shrine" | "Basin" | number

local function placeholder(parent: Frame)
	local empty = frame("EmptySlot", parent)
	empty.Size = UDim2.new(1, 0, 1, -60)
	empty.BackgroundColor3 = Color3.new(1, 1, 1)
	empty.BackgroundTransparency = 0
	Theme.Corner(empty, Theme.radius.hero)
	local gradient = Instance.new("UIGradient")
	gradient.Color = Theme.ElementGradient(nil, Theme.tabIcon.equipment)
	gradient.Rotation = 35
	gradient.Parent = empty
	local heading = Mythling.Label(empty, "Title", 30, nil)
	heading.Size = UDim2.fromScale(1, 1)
	heading.Text = "Empty"
	heading.TextXAlignment = Enum.TextXAlignment.Center
	heading.FontFace = Theme.font.heavy
	local notice = Mythling.Label(empty, "UnassignNotice", 16, nil)
	notice.Size = UDim2.new(1, -24, 0.5, 0)
	notice.Position = UDim2.new(0, 12, 0.5, 0)
	notice.TextWrapped = true
	notice.TextXAlignment = Enum.TextXAlignment.Center
	notice.TextYAlignment = Enum.TextYAlignment.Top
	notice.Text = "If removed, this Mythling can’t be reassigned yet."
	return empty,
		function(assigned: boolean)
			heading.Text = if assigned then "Assigned" else "Empty"
			heading.Size = UDim2.fromScale(1, if assigned then 0.6 else 1)
			notice.Visible = assigned
		end
end

function Details.Create(panel: Panel.Panel, scale: UIScale, onAction: () -> ())
	local gold = Theme.accent.gold
	local mint = Theme.tabIcon.consumables
	local details = StackDetails(
		panel.Content,
		"Shrine",
		gold,
		"ShrineAction",
		"Storage",
		"Mythlings",
		"Total Yield"
	)
	local column = details.Root.Parent :: ScrollingFrame
	column.ZIndex = 2
	local info, action = details.InfoButton, details.Primary
	local production = Production.Create(details)
	local subtitle = ElementIcon.Bind(details.Subtitle)
	local empty, showSlot = placeholder(details.Root)
	local rarity = Mythling.Label(details.Hero, "Rarity", 15, nil)
	local maximum = Mythling.Label(details.Body, "MaximumLevel", 16, mint)
	maximum.Text = "Maximum Shrine level"
	maximum.TextXAlignment = Enum.TextXAlignment.Center
	maximum.BackgroundColor3 = mint
	maximum.BackgroundTransparency = 0.88
	maximum.Position = action.Position
	Theme.Corner(maximum, 10)
	details.SecondaryButton.Visible = false
	details.SecondaryButton.Selectable = false
	action.Size = UDim2.new(1, 0, 0, 48)
	maximum.Size = action.Size
	action.NextSelectionDown = action
	action.NextSelectionRight = action
	info.NextSelectionUp = panel.CloseButton
	ButtonUtil.HookClick(info, details.Information.Toggle)
	ButtonUtil.HookClick(action, function()
		if action.Active and action.Visible then
			onAction()
		end
	end)

	local selection: Selection? = nil
	local function layout()
		local size = panel.Content.AbsoluteSize / scale.Scale
		local phone = Gallery.Phone(size)
		details.Layout(phone, size)
		local height = math.max(PhoneLayout.minHeight, size.Y)
		local body = math.clamp(math.round(height * 0.6), if phone then 138 else 193, 244)
		local gap = if not phone then 14 elseif height < 225 then 4 else 8
		local hero = height - body - gap
		details.Body.Position = UDim2.new(0, 0, 1, -body)
		details.Body.Size = UDim2.new(1, 0, 0, body)
		details.Hero.Size = UDim2.new(1, 0, 1, -body - gap)
		production.Layout(body + details.Statistics.Size.Y.Offset)

		local compact = hero < 108
		local short = hero < 76
		local inset = if phone then 10 else 15
		local top = if short then 1 elseif compact then 6 else 10
		local row = if short then 17 elseif compact then 20 else 23
		local heading = if short then 20 elseif compact then 24 else 30
		local width = if phone then select(2, PhoneLayout.Split(size.X)) else size.X * 0.39 - 8
		local right = if info.Visible then 52 else 6
		local portrait =
			math.min(math.floor(width * (if info.Visible then 0.25 else 0.38)), hero - 6)
		local available = width - right - portrait - inset - 4
		local textWidth = UDim2.new(1, -right - portrait - inset - 4, 0, row)
		details.Art.Position = UDim2.new(1, -right - portrait, 0, 3)
		details.Art.Size = UDim2.new(0, portrait, 1, -6)
		details.Title.Position = UDim2.fromOffset(inset, top)
		details.Title.Size = UDim2.new(textWidth.X, UDim.new(0, heading))
		details.Title.TextSize = if phone then 17 elseif available < 172 then 19 else 24
		details.Subtitle.Position = UDim2.fromOffset(inset, top + heading)
		details.Subtitle.Size = textWidth
		details.Subtitle.TextSize = if short then 13 elseif compact then 15 else 17
		rarity.Position = UDim2.fromOffset(inset, top + heading + row)
		rarity.Size = textWidth
		rarity.Visible = type(selection) == "number" and not compact
		details.Source.Position = UDim2.new(0, inset, 1, -top - row)
		details.Source.Size = textWidth
		details.Source.TextSize = if short or available < 166 then 13 elseif phone then 14 else 15
		if type(selection) == "number" then
			details.Source.Text = if compact
				then `{rarity.Text} · Slot {selection}`
				else `Mythling slot {selection}`
		end
	end
	panel.Content:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	local function update(view: Shared.ShrineView, target: Selection)
		production.StopClock()
		if target ~= selection then
			details.Information.Reset()
			column.CanvasPosition = Vector2.zero
			selection = target
		end
		details.Root.Visible = true
		local shrine = Shrines[view.shrineId]
		local slot = if type(target) == "number" then view.slots[target] else nil
		local worker = if slot then slot.worker else nil
		empty.Visible = type(target) == "number" and worker == nil
		showSlot(slot ~= nil and slot.unavailableWorkerId ~= nil)
		details.Hero.Visible = not empty.Visible
		if target ~= "Shrine" then
			details.Statistics.Visible = not empty.Visible
		end
		details.Gradient.Color = Theme.ElementGradient(view.element, gold)
		info.Visible = target == "Shrine"
		info.Selectable = info.Visible
		maximum.Visible = info.Visible and view.level >= view.maxLevel
		action.Visible = not maximum.Visible

		if target == "Shrine" then
			details.Title.Text = shrine.displayName
			subtitle(nil, `Level {view.level}`)
			local id = view.buildSlotId
			details.Source.Text = `Base slot {id} · {Locations.Name(id)}`
			ElementIcon.Set(details.Art, view.element)
			details.Information.Set(view.shrineInstanceId, shrine.lore, nil)
			production.ShowStorage(view, false)
			action.Text = "Upgrade Shrine"
			Panel.SetButtonEnabled(action, view.upgrade ~= nil, Theme.tabIcon.upgrades)
		elseif target == "Basin" then
			local material = Materials[view.materialId]
			details.Title.Text = material.displayName
			subtitle(nil, `{number(view.stored)} ready`)
			details.Source.Text = if view.collectCode == "InventoryFull"
				then "Inventory full"
				else `{shrine.displayName} · Level {view.level}`
			details.Art.Image = material.thumbnail
			production.ShowStorage(view, true)
			action.Text = "Collect Materials"
			Panel.SetButtonEnabled(action, view.canCollect, gold)
		elseif worker then
			details.Title.Text = Mythling.Name(worker.formId)
			subtitle(view.element, view.element)
			rarity.Text = Forms[worker.formId].rarity
			rarity.TextColor3 = Theme.RarityColor(rarity.Text)
			if not Thumbnail.Render(details.Art, Mythling.Portrait(worker.formId)) then
				ElementIcon.Set(details.Art, view.element)
			end
			production.ShowWorker(view, worker)
			action.Text = "Unassign Mythling"
			Panel.SetButtonEnabled(action, true, gold)
		elseif slot and slot.unavailableWorkerId then
			action.Text = "Unassign Mythling"
			Panel.SetButtonEnabled(action, true, gold)
		else
			action.Text = "Assign Mythling"
			Panel.SetButtonEnabled(action, true, mint)
		end
		action.NextSelectionUp = if info.Visible then info else panel.CloseButton
		info.NextSelectionDown = if action.Visible and action.Selectable then action else info
		layout()
	end
	local function reset()
		production.StopClock()
		selection = nil
		details.Information.Reset()
		details.Root.Visible = false
		column.Visible = false
	end
	reset()
	return {
		Column = column,
		Action = action,
		Info = info,
		Update = update,
		Reset = reset,
		StopClock = production.StopClock,
		Dismiss = details.Information.Dismiss,
	}
end

return table.freeze(Details)
