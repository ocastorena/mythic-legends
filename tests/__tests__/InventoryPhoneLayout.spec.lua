--!strict
-- ServerStorage/Tests/__tests__/InventoryPhoneLayout.spec

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Layout =
	require(game:GetService("StarterPlayer").StarterPlayerScripts.UI.Screens.Inventory.PhoneLayout)
local expect = JestGlobals.expect
local it = JestGlobals.it

it("keeps separate Close and Info targets on short landscape phones", function()
	for _, safe in { Vector2.new(705, 280), Vector2.new(749, 323), Vector2.new(831, 439) } do
		local layout = Layout.Details(safe)
		local hero = layout.size.Y.Offset - 2 * Layout.inset - Layout.gap - layout.body
		expect(layout.scale).toBe(1)
		expect(layout.body >= 146).toBe(true)
		expect(Layout.control >= 44).toBe(true)
		expect(hero >= 2 * Layout.control + 3 * Layout.edge).toBe(true)
	end
end)

it("keeps the card narrow and inside both safe edges when space runs out", function()
	for _, safe in { Vector2.new(300, 640), Vector2.new(640, 240), Vector2.new(900, 600) } do
		local layout = Layout.Details(safe)
		expect(layout.size.X.Offset <= 336).toBe(true)
		expect(layout.size.X.Offset * layout.scale <= safe.X - 20 + 0.01).toBe(true)
		expect(layout.size.Y.Offset * layout.scale <= safe.Y - 12 + 0.01).toBe(true)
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
