--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base/Payment
-- Replace the two build stats with the six owned / required Material amounts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared.Types)
local Materials = require(ReplicatedStorage.Shared.Configurations.Materials)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local ElementIcon = require(Ui.Components.ElementIcon)
local Primitives = require(Ui.Components.Panel.Primitives)
local number = require(script.Parent.Parent.Inventory.MaterialDetails).Number

return function(parent: Frame, expansion: Shared.BaseExpansionOffer)
	local costs = Primitives.NewFrame("Materials", parent)
	costs.Size = UDim2.fromScale(1, 1)
	costs.Visible = false
	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.FillDirectionMaxCells = 3
	grid.CellPadding = UDim2.fromOffset(4, 4)
	grid.CellSize = UDim2.new(1 / 3, -3, 0.5, -2)
	grid.Parent = costs
	local lines = {}
	for i, cost in expansion.materials do
		local meta = Materials[cost.materialId]
		local tile = Primitives.NewFrame(cost.materialId, costs)
		tile.LayoutOrder = i
		Theme.Paint(tile, Theme.surface.chip)
		Theme.Corner(tile, 8)
		local gem = ElementIcon.Create(tile)
		ElementIcon.Set(gem, meta.element)
		gem.Position = UDim2.fromOffset(4, 2)
		gem.Size = UDim2.new(0.24, 0, 1, -4)
		local amount = Primitives.NewLabel("Amount", tile)
		amount.Position = UDim2.new(0.24, 6, 0, 1)
		amount.Size = UDim2.new(0.76, -10, 1, -2)
		amount.Text = `{number(cost.ownedQuantity)} / {number(cost.quantity)}`
		amount.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 16
		limit.Parent = amount
		if cost.ownedQuantity < cost.quantity then
			amount.TextColor3 = Theme.accent.red
		end
		table.insert(lines, `{meta.displayName}   {amount.Text}`)
	end
	return costs, table.concat(lines, "\n")
end
