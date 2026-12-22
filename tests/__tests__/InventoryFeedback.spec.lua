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

it("distinguishes available stack space from full stacks at the same slot count", function()
	local status, tip =
		Info.Status("materials", { used = 12, limit = 12, roomById = { fire_material = 500 } })
	expect(status).toBe("All slots used")
	expect(tip).toContain("matching stacks")
	local _, packed =
		Info.Status("materials", { used = 12, limit = 12, roomById = { fire_material = 0 } })
	expect(packed).toContain("Sell or use")
end)

it("shows the final upgrade even before it fills and preserves overflow guidance", function()
	expect((Info.Status("mythlings", { used = 26, limit = 48 }))).toBe("Maximum capacity")
	expect((Info.Status("equipment", { used = 13, limit = 12 }))).toBe("1 over limit")
	local _, hint = Info.Status("mythlings", { used = 48, limit = 48 })
	expect(hint).toContain("unassigned")
end)

it("counts visible Studio potions independently of their Hotbar assignments", function()
	expect(Info.Potions(nil)).toBe(0)
	local entries = {
		studio_guard = { quantity = 4 },
		studio_force = { quantity = 2 },
		other = { quantity = 100 },
	}
	expect(Info.Potions(entries)).toBe(6)
end)
