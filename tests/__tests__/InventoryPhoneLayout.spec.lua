--!strict
-- ServerStorage/Tests/__tests__/InventoryPhoneLayout.spec

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Layout =
	require(game:GetService("StarterPlayer").StarterPlayerScripts.UI.Screens.Inventory.PhoneLayout)
local expect = JestGlobals.expect
local it = JestGlobals.it

it("reserves space for a readable side preview and both action targets", function()
	for _, size in { Vector2.new(638, 200), Vector2.new(680, 243), Vector2.new(757, 301) } do
		local grid, detail = Layout.Split(size.X)
		expect(grid + detail + Layout.gap).toBe(size.X)
		expect(detail >= 288).toBe(true)
		for _, effect in { false, true } do
			local height = Layout.Body(size.Y, effect)
			local gap = if size.Y < 225 then 4 else 8
			expect(size.Y - height - gap >= Layout.control + 10).toBe(true)
			expect(height - 54 >= (if effect then 86 else 74)).toBe(true)
		end
	end
end)

it("keeps the split inside narrow canvases and handles startup", function()
	for width = 0, 900, 10 do
		local grid, detail = Layout.Split(width)
		expect(grid >= 0 and detail >= 0).toBe(true)
		expect(grid + detail <= width).toBe(true)
	end
end)

it("compensates for scaled action rows without covering the next row", function()
	for _, height in { 284, 300, 306 } do
		local scale = 268 / height
		expect(Layout.PopupHeight(scale) * scale >= 44).toBe(true)
		expect(Layout.PopupHeight(scale) < 54).toBe(true)
	end
	expect(Layout.PopupHeight(1)).toBe(46)
end)
