--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine/Details
-- This column always describes the current Shrine. Only its primary action follows the tab.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local Ui = script.Parent.Parent.Parent
local Inventory = script.Parent.Parent.Inventory
local Gallery = require(Inventory.Gallery)
local StackDetails = require(Inventory.StackDetails)
local Controls = require(Inventory.EquipmentDetails)
local number = require(Inventory.MaterialDetails).Number
local ShrinePreview = require(script.Parent.Parent.ShrinePreview)
local Panel = require(Ui.Components.Panel)
local ElementIcon = require(Ui.Components.ElementIcon)
local Theme = require(Ui.Theme)
local ButtonUtil = require(Ui.ButtonUtil)
local Details = {}

function Details.Create(panel: Panel.Panel, scale: UIScale, openPicker: () -> ())
	local accent = Theme.tabIcon.materials
	local details = StackDetails(
		panel.Content,
		"Shrine",
		accent,
		"Collect",
		"Storage",
		"Mythlings",
		"Total Yield"
	)
	local column = details.Root.Parent :: ScrollingFrame
	column.ZIndex = 2
	local info, collect = details.InfoButton, details.Primary
	local showElement = ElementIcon.Bind(details.Subtitle)
	local worker = Controls.Button(collect.Parent :: Frame, "WorkerAction", "")
	worker.Position = collect.Position
	details.SecondaryButton.Visible = false
	for _, button in { worker, collect } do
		button.Size = UDim2.new(1, 0, 0, 48)
		button.NextSelectionDown = button
		button.NextSelectionRight = button
		button.NextSelectionUp = info
	end
	collect.NextSelectionLeft = panel.Tabs.Production
	ButtonUtil.HookClick(info, details.Information.Toggle)
	ButtonUtil.HookClick(collect, function()
		if collect.Active and collect.Visible then
			openPicker()
		end
	end)

	local function layout()
		local size = panel.Content.AbsoluteSize / scale.Scale
		local phone = Gallery.Phone(size)
		details.Layout(phone, size)
		if not phone then
			details.Art.Position = UDim2.fromScale(0.4, 0.015)
			details.Art.Size = UDim2.fromScale(0.48, 0.97)
		end
	end
	panel.Content:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	local function show(tab: TextButton)
		local producing = tab == panel.Tabs.Production
		collect.Visible = producing
		worker.Visible = not producing
		info.NextSelectionUp = tab
		info.NextSelectionLeft = if producing then tab else tab.NextSelectionDown or tab
		local action = if producing then collect else worker
		info.NextSelectionDown = if action.Active then action else info
		panel.Tabs.Production.NextSelectionDown = if collect.Active then collect else info
	end

	local function update(view: Shared.ShrineView?)
		details.Root.Visible = view ~= nil
		column.Visible = view ~= nil
		if not view then
			return
		end
		if not details.Art:FindFirstChild("Model") then
			ShrinePreview(details.Art, view.shrineId)
		end
		details.Gradient.Color = Theme.ElementGradient(view.element, accent)
		details.Title.Text = Shrines[view.shrineId].displayName
		showElement(view.element, `Level {view.level}`)
		details.Source.Text = `Base slot {view.buildSlotId}`
		details.Value.Text = `{number(view.stored)} / {number(view.storageCapacity)}`
		local count = 0
		for _, slot in view.slots do
			if slot.worker then
				count += 1
			end
		end
		details.First.Text = `{count} / {#view.slots}`
		local rate = string.format("%.2f", view.yieldPerHour):gsub("%.?0+$", "")
		details.Second.Text = `{rate}/hr`
		details.Information.Set(
			view.shrineInstanceId,
			`Assigned {view.element} Mythlings earn XP and produce {view.element} Material until storage fills. Removing a Mythling preserves its XP and the Shrine's progress.`,
			`Base slot {view.buildSlotId}  ·  Level {view.level}`
		)
		collect.Text = if view.canCollect
			then "Collect"
			elseif view.collectCode == "InventoryFull" then "Inventory full"
			else "Nothing to collect"
		Panel.SetButtonEnabled(collect, view.canCollect, accent)
		layout()
	end
	return {
		Column = column,
		Action = worker,
		Info = info,
		Show = show,
		Update = update,
		Reset = details.Information.Reset,
		Dismiss = function(tab: TextButton)
			if details.Information.Dismiss() then
				return true
			end
			local current = GuiService.SelectedObject
			if current and current:IsDescendantOf(column) then
				GuiService.SelectedObject = if tab == panel.Tabs.Mythlings
					then tab.NextSelectionDown or tab
					else tab
				return true
			end
			return false
		end,
	}
end

return table.freeze(Details)
