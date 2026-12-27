--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/ConsumableStacks
-- A retained sample record cannot grant or replace a crafted stack, even in Studio.

local Configurations = game:GetService("ReplicatedStorage").Shared.Configurations
local Crafted = require(Configurations.CraftedPotions)
local Samples = require(Configurations.StudioPotions)

export type Stack = { quantity: number }

local ConsumableStacks = {}

function ConsumableStacks.Build(
	collected: { [string]: number },
	legacy: { [string]: unknown },
	studio: boolean
): { [string]: Stack }
	local stacks: { [string]: Stack } = {}
	local function add(id: string, amount: unknown)
		if type(amount) == "number" and amount > 0 and amount % 1 == 0 then
			stacks[id] = { quantity = amount }
		end
	end
	for id in Crafted do
		add(id, collected[id])
	end
	if studio then
		for id in Samples do
			local sample = legacy[id]
			if type(sample) == "table" then
				add(id, (sample :: { [string]: unknown }).quantity)
			end
		end
	end
	return stacks
end

return table.freeze(ConsumableStacks)
