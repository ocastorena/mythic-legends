--!strict
-- ReplicatedStorage/Shared/SwordSight
-- Each fighter has independent blade contact. Only scenery can obstruct the sight ray.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local SwordSight = {}

function SwordSight.IsClear(attackerRoot: BasePart, targetRoot: BasePart): boolean
	local characters: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = characters
	params.IgnoreWater = true
	local origin = attackerRoot.Position + Vector3.yAxis * 1.5
	return Workspace:Raycast(origin, targetRoot.Position - attackerRoot.Position, params) == nil
end

return table.freeze(SwordSight)
