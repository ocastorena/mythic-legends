--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/GuideWild
-- Rank visible opportunities for the guide. The server still owns all capture decisions.

local Configurations = game:GetService("ReplicatedStorage").Shared.Configurations
local Forms = require(Configurations.MythlingForms)
local Spawns = require(Configurations.MythlingSpawns)

local GuideWild = {}

export type Candidate = {
	id: string,
	model: Model,
	rivals: number,
	distance: number,
}

function GuideWild.Contains(zone: BasePart, position: Vector3): boolean
	local delta = position - zone.Position
	local radius = zone.Size.X / 2
	return math.abs(delta.Y) <= Spawns.ringVerticalAllowanceStuds
		and delta.X * delta.X + delta.Z * delta.Z <= radius * radius
end

function GuideWild.Ready(model: Model): (BasePart?, string?)
	local id = model:GetAttribute("MythlingTypeId")
	local zone = model:FindFirstChild("Zone")
	if
		type(id) == "string"
		and Forms[id]
		and model:GetAttribute("State") == "SPAWNED"
		and model:GetAttribute("CaptureReady") == true
		and zone
		and zone:IsA("BasePart")
	then
		return zone, id
	end
	return nil, nil
end

-- Yield immediately, even for another ring or before the first claim packet.
-- Overtime can keep an existing capture going, but is never a new destination.
function GuideWild.InRing(folder: Instance, position: Vector3): boolean
	for _, model in folder:GetChildren() do
		local zone = model:FindFirstChild("Zone")
		local state = model:GetAttribute("State")
		local active = state == "OVERTIME"
			or (state == "SPAWNED" and model:GetAttribute("CaptureReady") == true)
		if active and zone and zone:IsA("BasePart") and GuideWild.Contains(zone, position) then
			return true
		end
	end
	return false
end

function GuideWild.List(
	folder: Instance,
	origin: Vector3,
	others: { Vector3 },
	previous: Model?
): { Candidate }
	local options: { Candidate } = {}
	for _, model in folder:GetChildren() do
		if not model:IsA("Model") then
			continue
		end
		local zone, id = GuideWild.Ready(model)
		if not zone or not id then
			continue
		end

		-- Contested requires two eligible occupants. A single visible rival still
		-- makes a ring a harder first capture than a nearby empty one.
		local rivals = 0
		for _, position in others do
			if GuideWild.Contains(zone, position) then
				rivals += 1
			end
		end
		if model:GetAttribute("Contested") == true then
			rivals = math.max(rivals, 2)
		end
		table.insert(options, {
			id = id,
			model = model,
			rivals = rivals,
			distance = (zone.Position - origin).Magnitude,
		})
	end
	table.sort(options, function(a: Candidate, b: Candidate)
		local commonA = Forms[a.id].rarity == "Common"
		local commonB = Forms[b.id].rarity == "Common"
		if commonA ~= commonB then
			return commonA
		elseif a.rivals ~= b.rivals then
			return a.rivals < b.rivals
		elseif a.model == previous or b.model == previous then
			-- Avoid switching targets on movement and unrelated state packets.
			return a.model == previous and b.model ~= previous
		end
		return a.distance < b.distance
	end)
	return options
end

return table.freeze(GuideWild)
