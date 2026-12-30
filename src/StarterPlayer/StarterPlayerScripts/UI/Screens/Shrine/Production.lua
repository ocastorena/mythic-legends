--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine/Production
-- Reuse the same stat tiles and meters for the Shrine, basin, and individual workers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Progression = require(ReplicatedStorage.Shared.Configurations.MythlingProgression)
local ProductionConfig = require(ReplicatedStorage.Shared.Configurations.Production)
local Ui = script.Parent.Parent.Parent
local Inventory = script.Parent.Parent.Inventory
local label = require(Inventory.MythlingDetails).Label
local number = require(Inventory.MaterialDetails).Number
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local Theme = require(Ui.Theme)

local Production = {}

type Stats = {
	Statistics: Frame,
	Caption: TextLabel,
	Value: TextLabel,
	Divider: Frame,
	Tiles: Frame,
	First: TextLabel,
	FirstCaption: TextLabel,
	Second: TextLabel,
	SecondCaption: TextLabel,
}

local function estimate(seconds: number): string
	local total = math.ceil(seconds)
	return if total < 60 then `~{total}s` else `~{math.floor(total / 60)}m {total % 60}s`
end

function Production.Rate(value: number, omitUnit: boolean?): string
	local amount = string.format("%.2f", value):gsub("%.?0+$", "")
	return if omitUnit then amount else amount .. "/hr"
end

function Production.WorkerDescription(element: Shared.Element): string
	local article = if element == "Air" or element == "Earth" then "an" else "a"
	return `{article} {element} Mythling`
end

function Production.Experience(worker: Shared.ShrineWorkerView): (string, number)
	if worker.level >= Progression.levelCap then
		return "Max level", 1
	end
	local earned = math.floor(worker.xp)
	local needed = worker.level * Progression.xpPerLevel
	return `{number(earned)} / {number(needed)} XP`, math.clamp(earned / needed, 0, 1)
end

function Production.Meter(track: Frame, color: Color3)
	Theme.Paint(track, Theme.surface.trough)
	Theme.Pill(track)
	local fill = frame("Earned", track)
	fill.BackgroundTransparency = 0
	fill.BackgroundColor3 = color
	Theme.Pill(fill)
	return function(progress: number, tint: Color3?)
		fill.BackgroundColor3 = tint or color
		fill.Visible = progress > 0
		fill.Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1)
	end
end

function Production.Create(stats: Stats)
	stats.Divider.Name = "Progress"
	local main = Production.Meter(stats.Divider, Theme.accent.gold)
	local status = label(stats.Statistics, "Status", 16, Theme.textColors.body)
	local value = label(stats.Statistics, "Estimate", 16, nil)
	value.TextXAlignment = Enum.TextXAlignment.Right
	local track = frame("NextMaterial", stats.Statistics)
	local nextMaterial = Production.Meter(track, Theme.tabIcon.materials)

	local function layout(height: number)
		-- At the shortest landscape size, keep a visible line for each metric
		-- without taking height from the footer's 48-pixel action.
		local short = height < 108
		local compact = height < 130
		local bar = if short then 4 elseif compact then 5 else 7
		local row = if short then 17 elseif compact then 20 else 24
		local gap = if short then 3 elseif compact then 6 else 10
		local top = row + 2 + bar + gap
		local bottom = row + gap + (if track.Visible then bar + 1 else 0)
		stats.Caption.TextSize = if short then 15 else 18
		stats.Caption.Size = UDim2.new(0.4, 0, 0, row)
		stats.Value.TextSize = stats.Caption.TextSize
		stats.Value.Size = UDim2.new(0.6, 0, 0, row)
		stats.Divider.Position = UDim2.fromOffset(0, row + 2)
		stats.Divider.Size = UDim2.new(1, 0, 0, bar)
		stats.Tiles.Position = UDim2.fromOffset(0, top)
		stats.Tiles.Size = UDim2.new(1, 0, 1, -top - bottom)
		local line = if short then 16 elseif compact then 19 else 22
		for _, key in { stats.FirstCaption, stats.SecondCaption } do
			key.TextSize = if short then 13 else 14
			key.Position = UDim2.new(0, 12, 0.5, -line)
			key.Size = UDim2.new(1, -18, 0, line)
		end
		for _, item in { stats.First, stats.Second } do
			item.TextSize = if short then 15 else 18
			item.Position = UDim2.new(0, 12, 0.5, 0)
			item.Size = UDim2.new(1, -18, 0, line)
		end
		status.Position = UDim2.new(0, 0, 1, gap - bottom)
		status.Size = UDim2.new(1, if value.Text == "" then 0 else -90, 0, row)
		status.TextSize = if short then 13 elseif compact then 14 else 16
		value.Position = UDim2.new(1, -90, 1, gap - bottom)
		value.Size = UDim2.fromOffset(90, row)
		value.TextSize = status.TextSize
		track.Position = UDim2.new(0, 0, 1, -bar)
		track.Size = UDim2.new(1, 0, 0, bar)
	end

	local function showStorage(view: Shared.ShrineView, basin: boolean)
		stats.Caption.Text = "Storage"
		stats.Value.Text = `{number(view.stored)} / {number(view.storageCapacity)}`
		main(view.stored / view.storageCapacity)
		if basin then
			stats.FirstCaption.Text = "In Inventory"
			stats.First.Text = number(view.ownedMaterialQuantity)
			stats.SecondCaption.Text = "Room for"
			stats.Second.Text = number(view.inventoryRoom)
		else
			local count = 0
			for _, slot in view.slots do
				if slot.worker or slot.unavailableWorkerId then
					count += 1
				end
			end
			stats.FirstCaption.Text = "Mythlings"
			stats.First.Text = `{count} / {#view.slots}`
			stats.SecondCaption.Text = "Total Yield"
			stats.Second.Text = Production.Rate(view.yieldPerHour)
		end
		track.Visible = true
		nextMaterial(view.productionProgress)
		local seconds = view.estimatedSecondsToNextMaterial
		status.Text = if view.stored >= view.storageCapacity
			then "Full · Collect to resume work and XP"
			elseif view.isProducing then "Next Material"
			else `Paused · Assign {Production.WorkerDescription(view.element)}`
		value.Text = if view.isProducing and seconds then estimate(seconds) else ""
		value.TextColor3 = Theme.tabIcon.materials
	end

	local function showWorker(view: Shared.ShrineView, worker: Shared.ShrineWorkerView)
		local experience, progress = Production.Experience(worker)
		stats.Caption.Text = `Level {worker.level}`
		stats.Value.Text = experience
		main(progress, Theme.tabIcon.consumables)
		stats.FirstCaption.Text = "Yield"
		stats.First.Text = Production.Rate(worker.yieldPerHour)
		stats.SecondCaption.Text = "Work XP"
		stats.Second.Text = if worker.level >= Progression.levelCap
			then "0/sec"
			elseif view.isProducing then `{ProductionConfig.baseXpPerSecond}/sec`
			else "Paused"
		track.Visible = false
		status.Text = "Yield if unassigned"
		value.Text = Production.Rate(math.max(0, view.yieldPerHour - worker.yieldPerHour))
		value.TextColor3 = Theme.textColors.strong
	end

	return { Layout = layout, ShowStorage = showStorage, ShowWorker = showWorker }
end

return table.freeze(Production)
