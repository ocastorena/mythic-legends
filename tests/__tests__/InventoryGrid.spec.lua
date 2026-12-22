--!strict
-- ServerStorage/Tests/__tests__/InventoryGrid.spec

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Inventory = game:GetService("StarterPlayer").StarterPlayerScripts.UI.Screens.Inventory
local Grid = require(Inventory.GridLayout)
local PhoneLayout = require(Inventory.PhoneLayout)
local expect = JestGlobals.expect
local it = JestGlobals.it

it("fits two rows on short phones and three on large phones", function()
	local function measure(safeWidth: number, height: number)
		local margin = PhoneLayout.sideMargin
		local width = safeWidth - 2 * math.round(safeWidth * margin.Scale + margin.Offset)
		return Grid.Measure(Vector2.new(PhoneLayout.Split(width - 32), height), true, false, true)
	end
	local small, short = measure(705, 200)
	local standard = measure(749, 244)
	local large, tall = measure(831, 301)
	expect(small).toBe(3)
	expect(standard).toBe(4)
	expect(large).toBe(5)
	expect(2 * short.Y.Offset + Grid.gap + Grid.verticalPadding <= 200).toBe(true)
	expect(3 * tall.Y.Offset + 2 * Grid.gap + Grid.verticalPadding <= 301).toBe(true)
end)

it("reserves more room per card for controller and touch layouts", function()
	local desktop = Grid.Measure(Vector2.new(623, 447), false, false, false)
	local tablet = Grid.Measure(Vector2.new(534, 447), false, false, true)
	local console = Grid.Measure(Vector2.new(611, 447), false, true, false)
	expect(desktop).toBe(6)
	expect(tablet).toBe(5)
	expect(console).toBe(5)
end)

it(
	"keeps each row inside the scroll gutter and cells close to square throughout resizing",
	function()
		for _, mode in
			{
				{ true, false, true },
				{ false, false, true },
				{ false, true, false },
				{
					false,
					false,
					false,
				},
			}
		do
			for w = 160, 1100, 7 do
				local cols, cell =
					Grid.Measure(Vector2.new(w + 0.5, 200 + w % 250), mode[1], mode[2], mode[3])
				local x, y = cell.X.Offset, cell.Y.Offset
				expect(cols * x + (cols - 1) * Grid.gap + 2 * Grid.edge + Grid.scrollbar <= w).toBe(
					true
				)
				expect(y >= 80 and y <= x and y >= 0.875 * x).toBe(true)
				expect(cols >= 1 and cols <= (if mode[2] then 6 else 8)).toBe(true)
			end
		end
	end
)

it("accepts a zero-size gallery before the first layout pass", function()
	local columns, cell = Grid.Measure(Vector2.zero, true, false, true)
	expect(columns).toBe(1)
	expect(cell.X.Offset > 0 and cell.Y.Offset > 0).toBe(true)
end)
