--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/GuideNavigation
-- Resolve local directions against streamed instances. Never request travel or gameplay actions.

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local Bases = require(Shared.Configurations.Bases)
local Interactions = require(Shared.Configurations.ShrineInteractions)
local Shrines = require(Shared.Configurations.Shrines)
local Mythlings = require(Shared.Configurations.Mythlings)
local Forms = require(Shared.Configurations.MythlingForms)
local GuideObjective = require(script.Parent.GuideObjective)
local GuideRoute = require(script.Parent.GuideRoute)
local GuideWild = require(script.Parent.GuideWild)

local GuideNavigation = {}
export type Marker = {
	name: string,
	position: Vector3,
	element: Types.Element?,
	timer: BillboardGui?,
}

function GuideNavigation.Prompt(base: Model, destination: GuideObjective.Destination): Marker?
	if destination.kind == "Base" then
		local node: Instance? = base
		for _, name in Bases.interactionAnchorPath do
			node = if node then node:FindFirstChild(name) else nil
		end
		if node and node:IsA("Attachment") then
			return { name = "Base Altar", position = node.WorldPosition }
		end
	elseif destination.kind == "Shrine" then
		local folder = base:FindFirstChild(Interactions.slotsFolderName)
		if folder then
			for _, slot in folder:GetChildren() do
				if slot:GetAttribute("ShrineInstanceId") ~= destination.shrineInstanceId then
					continue
				end
				local key = slot:GetAttribute("ShrineDefinitionId")
				local def = if type(key) == "string" then Shrines[key] else nil
				local anchor = slot:FindFirstChild(Interactions.promptAttachmentName)
				if def and anchor and anchor:IsA("Attachment") then
					return {
						name = def.displayName,
						position = anchor.WorldPosition,
						element = def.element,
					}
				end
			end
		end
	end
	return nil
end

function GuideNavigation.Resolve(
	destination: GuideObjective.Destination,
	position: Vector3,
	focused: Types.ClaimUpdate?
): Marker?
	local runtime = workspace:FindFirstChild("Runtime")
	local player = Players.LocalPlayer
	local character = player.Character
	if not runtime or not character then
		return nil
	end
	local inside = character:GetAttribute("CombatReady") == true
	local wild = runtime:FindFirstChild("Mythlings")
	local capturing = focused and (focused.mode == "Filling" or focused.mode == "Full")
	if inside and (capturing or (wild and GuideWild.InRing(wild, position))) then
		return nil
	end
	if destination.kind == "Mythling" then
		local model = destination.model
		local zone, id = GuideWild.Ready(model)
		if inside and wild and model.Parent == wild and zone and id then
			local timer = model:FindFirstChild("MythlingExpireTimer")
			return {
				name = Mythlings[id].displayName,
				position = zone.Position,
				element = Forms[id].element,
				timer = if timer and timer:IsA("BillboardGui") then timer else nil,
			}
		end
		return nil
	end

	local bases = runtime:FindFirstChild("Bases")
	local base = bases and bases:FindFirstChild(tostring(player.UserId))
	local world = workspace:FindFirstChild("World")
	local arena = world and world:FindFirstChild("Arena")
	local markers = arena and arena:FindFirstChild("Markers")
	local bounds = markers and markers:FindFirstChild("Bounds")
	if not base or not base:IsA("Model") or not bounds or not bounds:IsA("BasePart") then
		return nil
	end
	local target = GuideNavigation.Prompt(base, destination)
	if destination.kind ~= "Arena" then
		local range = if destination.kind == "Shrine"
			then Interactions.interactionDistanceStuds
			else Bases.interactionDistanceStuds
		if not target or (position - target.position).Magnitude <= range then
			return nil
		end
	end
	local name, waypoint = GuideRoute.Next(
		position,
		base:GetPivot(),
		bounds.Position + Vector3.yAxis * bounds.Size.Y / 2,
		inside,
		destination.kind == "Arena",
		if target and destination.kind == "Shrine" then target.position else nil
	)
	if waypoint and name then
		return { name = name, position = waypoint }
	end
	return target
end

return table.freeze(GuideNavigation)
