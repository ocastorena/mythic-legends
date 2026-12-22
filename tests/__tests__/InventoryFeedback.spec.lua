--!strict
-- ServerStorage/Tests/__tests__/InventoryFeedback.spec

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Info =
	require(game:GetService("StarterPlayer").StarterPlayerScripts.UI.Screens.Inventory.CapacityInfo)
local expect = JestGlobals.expect
local it = JestGlobals.it

it("announces only the crossing into full, including simultaneous limits", function()
	local near = { mythlings = { used = 23, limit = 24 }, materials = { used = 11, limit = 12 } }
	local full = { mythlings = { used = 24, limit = 24 }, materials = { used = 12, limit = 12 } }
	expect(Info.Notice(nil, full)).toBeNil()
	expect(Info.Notice(near, full)).toBe("Mythling and Material slots full")
	expect(Info.Notice(full, full)).toBeNil()
	expect(Info.Notice(full, near)).toBeNil()
	expect(Info.Notice(near, full)).toBe("Mythling and Material slots full")
end)

it("shows only unreserved free slots in the grid", function()
	expect(Info.FreeSlots(nil)).toBe(0)
	expect(Info.FreeSlots({ used = 8, limit = 12 })).toBe(4)
	expect(Info.FreeSlots({ used = 8, limit = 24 })).toBe(16)
end)

it("keeps partial stack room distinct from free slots", function()
	expect(Info.FreeSlots({ used = 12, limit = 12, roomById = { fire_material = 65 } })).toBe(0)
end)

it("never creates empty slots for retained over-limit holdings", function()
	expect(Info.FreeSlots({ used = 13, limit = 12 })).toBe(0)
end)
