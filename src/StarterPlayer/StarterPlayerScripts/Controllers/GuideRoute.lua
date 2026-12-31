--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/GuideRoute

local Config = game:GetService("ReplicatedStorage").Shared.Configurations
local Map = require(Config.GuideNavigation)
local Journey = require(Config.MythlingJourney)

local GuideRoute = {}
local flat = Vector3.new(1, 0, 1)
local arrival = Map.arrivalStuds

-- Recompute the next crossing from position alone. Backtracking, respawns and
-- picking a different bridge must never require visiting a skipped checkpoint.
function GuideRoute.Next(
	position: Vector3,
	home: CFrame,
	arenaFloor: Vector3,
	inside: boolean,
	toArena: boolean,
	shrine: Vector3?
): (string?, Vector3?)
	local relative = home:PointToObjectSpace(position)
	local center = home:PointToObjectSpace(arenaFloor)
	local lane = home
	local returning = not toArena
	if not inside then
		-- Bases face the Arena. Outside the Arena, return by the nearest
		-- radial walkway before trying to cross to a different island.
		local delta = (relative - center) * flat
		local spacing = 2 * math.pi / Journey.entrances
		local turn = math.round(math.atan2(delta.X, delta.Z) / spacing) * spacing
		if turn ~= 0 then
			lane = home * CFrame.new(center) * CFrame.Angles(0, turn, 0) * CFrame.new(-center)
			relative = lane:PointToObjectSpace(position)
			returning = false
		end
	end
	local function point(z: number): Vector3
		return lane * Vector3.new(0, 0, z)
	end
	local function stairs(inset: number): Vector3
		return lane * (center + Vector3.zAxis * (Journey.portalDistanceStuds - inset))
	end

	local z = relative.Z
	local away = math.abs(relative.X) > Map.bridgeHalfWidth
	local branch = if shrine and returning then home:PointToObjectSpace(shrine) else nil
	if z > Map.rearDoor.Z + arrival and away then
		-- A side platform only connects to the central walkway at its own pair.
		if
			not branch
			or math.abs(branch.Z - z) > Map.bridgeHalfWidth
			or branch.X * relative.X < 0
		then
			return "Shrine Bridge", point(z)
		end
	end
	if not returning then
		if z > Map.rearDoor.Z + arrival then
			return "Base Entrance", lane * Map.rearDoor
		elseif z > Map.frontDoor.Z + arrival then
			return "Front Exit", lane * Map.frontDoor
		elseif z > Map.bridgeEndZ + arrival then
			return "Arena Bridge", point(Map.bridgeEndZ)
		end
		return "Arena", stairs(Map.arenaInsetStuds)
	end

	if z < center.Z + Journey.portalDistanceStuds - arrival or (inside and away) then
		return "Arena Stairs", stairs(0)
	elseif z < Map.bridgeStartZ - arrival then
		return "Your Bridge", point(Map.bridgeStartZ)
	elseif z < Map.frontDoor.Z - arrival then
		return "Your Base", home * Map.frontDoor
	end
	if branch then
		if z < Map.rearDoor.Z - arrival then
			return "Rear Exit", home * Map.rearDoor
		elseif math.abs(z - branch.Z) > arrival and not away then
			return "Shrine Bridge", point(branch.Z)
		end
	elseif z > Map.rearDoor.Z + arrival then
		return "Your Base", home * Map.rearDoor
	end
	return nil, nil
end

return table.freeze(GuideRoute)
