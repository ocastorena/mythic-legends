--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/MaterialStacks
-- Stack keys are local to the gallery. Commands always use the underlying Material ID.

local Shared = game:GetService("ReplicatedStorage").Shared
local Definitions = require(Shared.Configurations.Materials)
local Types = require(Shared.Types)
local MaterialStacks = {}

export type Stack = { id: string, total: number, amount: number }

function MaterialStacks.Build(entries: { [string]: Types.MaterialEntry }): { [string]: Stack }
	local stacks: { [string]: Stack } = {}
	for id, entry in entries do
		local definition = Definitions[id]
		if definition and entry.total > 0 then
			local limit = definition.stackLimit or entry.total
			-- Bound UI work for corrupt totals. Even a full legacy bag fits in 360 cards.
			local count = math.min(360, math.ceil(entry.total / limit))
			for index = 1, count do
				local key = if index == 1 then id else string.format("%s:%03d", id, index)
				stacks[key] = {
					id = id,
					total = entry.total,
					amount = math.min(limit, entry.total - (index - 1) * limit),
				}
			end
		end
	end
	return stacks
end

return table.freeze(MaterialStacks)
