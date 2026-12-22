--!strict
-- ServerStorage/Tests/__tests__/MaterialStacks.spec

local Jest = require(script.Parent.Parent.DevPackages.JestGlobals)
local Stacks = require(
	game:GetService("StarterPlayer").StarterPlayerScripts.UI.Screens.Inventory.MaterialStacks
)
local expect = Jest.expect
local it = Jest.it

it("keeps numeric stack order and the original ID and total for sale and discard", function()
	local stacks =
		Stacks.Build({ fire_material = { total = 235 }, water_material = { total = 100 } })
	local keys = {}
	for key in stacks do
		table.insert(keys, key)
	end
	table.sort(keys)
	expect(#keys).toBe(4)
	for i, amount in { 100, 100, 35 } do
		expect(stacks[keys[i]]).toEqual({ id = "fire_material", total = 235, amount = amount })
	end
	expect(stacks[keys[4]]).toEqual({ id = "water_material", total = 100, amount = 100 })
end)

it("rebuilds at boundaries without empty cards and keeps over-limit holdings", function()
	for _, total in { 0, 1, 99, 100, 101, 200, 1200, 3600, 36000 } do
		local count, sum = 0, 0
		for _, stack in Stacks.Build({ fire_material = { total = total } }) do
			count += 1
			sum += stack.amount
			expect(stack.amount >= 1 and stack.amount <= 100).toBe(true)
		end
		expect(count).toBe(math.ceil(total / 100))
		expect(sum).toBe(total)
	end
end)
