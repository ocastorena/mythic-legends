--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Crafting/Costs

local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local Materials = require(Shared.Configurations.Materials)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local frame = require(Ui.Components.Panel.Primitives).NewFrame
local ElementIcon = require(Ui.Components.ElementIcon)
local label = require(script.Parent.Parent.Inventory.EquipmentDetails).Label
local number = require(script.Parent.Parent.Inventory.MaterialDetails).Number
local Visuals = require(script.Parent.Visuals)

local Costs = {}
local muted = Color3.fromHex("c6cddd")
local danger = Color3.fromHex("ffaaa2")
local function reason(row: Types.CraftingRecipeView, gold: number): string
	local code = row.startCode
	if code == "InsufficientMaterials" then
		return `Need {row.materialQuantity - row.materialOwned} more {Materials[row.materialId].displayName}`
	elseif code == "InsufficientGold" then
		return `Need {number(row.goldCost - gold)} more Gold`
	elseif code == "InventoryFull" then
		return "Equipment Inventory full"
	elseif code == "QueueFull" then
		return "Queue Full"
	elseif code == "InboxFull" then
		return "Collect items from Inbox"
	elseif code == "MaterialCapacityTooSmall" then
		return "Free Material slots"
	end
	return "Unavailable"
end
function Costs.Action(row: Types.CraftingRecipeView, view: Types.CraftingStationView): string
	local action = if #view.queue > 0
		then "Add to Queue"
		elseif row.resultKind == "Consumable" then "Craft Consumable"
		else "Craft Weapon"
	if row.canStart then
		return action
	end
	local why = reason(row, view.gold)
	if row.startCode == "InsufficientMaterials" or row.startCode == "InsufficientGold" then
		return `{action}\n<font size="13">{why}</font>`
	end
	return why
end

function Costs.Create(parent: Instance, review: boolean)
	local root = frame("Costs", parent)
	local function line(name: string, text: string, index: number)
		local row = frame(name, root)
		row.Position = UDim2.fromScale(0, index / 4)
		row.Size = UDim2.fromScale(1, 0.25)
		local heading = index == 0
		local left =
			label(row, "Label", text, if heading then 13 else 15, if heading then muted else nil)
		left.Position = UDim2.fromOffset(if index == 1 or index == 2 then 24 else 0, 0)
		left.Size = UDim2.new(0.58, -left.Position.X.Offset, 1, 0)
		local right = label(row, "Amount", "", left.TextSize, left.TextColor3)
		right.TextXAlignment = Enum.TextXAlignment.Right
		right.Size = UDim2.fromScale(0.45, 1)
		right.Position = UDim2.fromScale(0.55, 0)
		return left, right, row
	end
	local heading, caption = line("Heading", "", 0)
	local material, count, materialRow = line("Material", "", 1)
	local _, gold, goldRow = line("Gold", "Gold", 2)
	local timing, time = line("Duration", "Craft time", 3)
	local gem = ElementIcon.Create(materialRow)
	local coin = ElementIcon.Create(goldRow)
	coin.Image = "rbxassetid://112895221053745"
	coin.Visible = true
	for _, icon in { gem, coin } do
		icon.Size = UDim2.new(0, 20, 1, 0)
	end
	local function update(row: Types.CraftingRecipeView, balance: number)
		heading.Text = if review then "Inventory" else "Recipe"
		caption.Text = if review then "Before → After" else "Owned / Needed"
		timing.Text = "Craft time"
		local meta = Materials[row.materialId]
		material.Text = meta.displayName .. "s"
		ElementIcon.Set(gem, meta.element)
		local function amount(control: TextLabel, have: number, need: number)
			control.TextColor3 = if have < need then danger else Theme.textColors.strong
			control.Text = if review
				then `{number(have)} → {number(have - need)}`
				else `{number(have)} / {number(need)}`
		end
		amount(count, row.materialOwned, row.materialQuantity)
		amount(gold, balance, row.goldCost)
		time.Text = Visuals.Duration(row.durationSeconds)
	end
	local function tick(job: Types.CraftingActiveJobView, now: number)
		local remaining = Visuals.TimeLeft(job.completesAt, now)
		if time.Text ~= remaining then
			time.Text = remaining
		end
	end
	local function spent(job: Types.CraftingActiveJobView, index: number)
		-- Use the receipt even if the recipe changed while this job was waiting.
		local id, quantity = next(job.cancelRefundMaterials)
		local meta = if id then Materials[id] else nil
		heading.Text = if index == 1 then "Crafting" else `Queue position {index}`
		caption.Text = "Spent"
		material.Text = if meta then meta.displayName .. "s" else "Materials"
		ElementIcon.Set(gem, if meta then meta.element else nil)
		count.TextColor3 = Theme.textColors.strong
		gold.TextColor3 = Theme.textColors.strong
		count.Text = if quantity then number(quantity) else "–"
		gold.Text = if job.canCancel then number(job.cancelRefundGold) else "–"
		timing.Text = if index == 1 then "Time left" else "Craft time"
		if index == 1 then
			tick(job, workspace:GetServerTimeNow())
		else
			time.Text = Visuals.Duration(math.round(job.completesAt - job.startedAt))
		end
	end
	local function fit()
		for _, part in root:GetDescendants() do
			if part:IsA("TextLabel") then
				local isHeading = part.Parent and part.Parent.Name == "Heading"
				part.TextSize = if root.AbsoluteSize.X < 295 or root.AbsoluteSize.Y < 88
					then (if isHeading then 12 else 13)
					elseif isHeading then 13
					else 15
			end
		end
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	return { Root = root, Update = update, Spent = spent, Tick = tick }
end
return table.freeze(Costs)
