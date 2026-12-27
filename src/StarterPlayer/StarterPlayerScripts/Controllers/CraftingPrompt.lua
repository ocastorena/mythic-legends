--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CraftingPrompt

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Config = ReplicatedStorage.Shared.Configurations
local Bases = require(Config.Bases)
local Stations = require(Config.CraftingStations)
local MenuState = require(script.Parent.Parent.UI.State.MenuState)
local ModalState = require(script.Parent.Parent.UI.State.ModalState)

local Prompt = {}
local definition = Stations[Bases.craftingStationId]
local path = definition.interactionAnchorPath

-- The server resolves the same attachment independently for every read and mutation.
function Prompt.Station(anchor: Instance, bases: Instance, ownerId: number): Model?
	if not anchor:IsA("Attachment") or not anchor.Parent or not anchor.Parent:IsA("BasePart") then
		return nil
	end
	local node: Instance? = anchor
	for i = #path, 1, -1 do
		if not node or node.Name ~= path[i] then
			return nil
		end
		node = node.Parent
	end
	if not node or not node:IsA("Model") or node.Name ~= definition.modelName then
		return nil
	end
	local base = node.Parent
	if base and base.Parent == bases and base.Name == tostring(ownerId) then
		return node
	end
	return nil
end

function Prompt.Bind(owner: Trove.Trove): () -> string?
	local player = Players.LocalPlayer
	local bases = workspace:WaitForChild("Runtime"):WaitForChild("Bases")
	local bindings: { [Instance]: Trove.Trove } = {}
	local selected: Instance? = nil
	local id: string? = nil
	local function close()
		selected, id = nil, nil
		MenuState.Close("Crafting")
	end
	local function bind(anchor: Instance)
		if anchor.Name ~= path[#path] or bindings[anchor] then
			return
		end
		local station = Prompt.Station(anchor, bases, player.UserId)
		if not station then
			return
		end
		local binding = owner:Extend()
		bindings[anchor] = binding
		local prompt = binding:Add(Instance.new("ProximityPrompt"))
		prompt.Name = "OpenCraftingStation"
		prompt.ActionText = "Craft"
		prompt.ObjectText = definition.displayName
		prompt.RequiresLineOfSight = false
		prompt.HoldDuration = Bases.menuPromptHoldSeconds
		prompt.ClickablePrompt = true
		prompt.MaxActivationDistance = definition.interactionDistanceStuds
		local stationId: string? = nil
		local function refresh()
			local key = station:GetAttribute("StationInstanceId")
			stationId = if type(key) == "string"
					and key ~= ""
					and station:GetAttribute("StationDefinitionId") == Bases.craftingStationId
					and station:GetAttribute("OwnerId") == player.UserId
				then key
				else nil
			if selected == anchor and stationId ~= id then
				close()
			end
			prompt.Enabled = stationId ~= nil and not ModalState.AnyOpen()
		end
		for _, attribute in { "StationInstanceId", "StationDefinitionId", "OwnerId" } do
			binding:Connect(station:GetAttributeChangedSignal(attribute), refresh)
		end
		local unsubscribe = ModalState.OnChanged(refresh)
		binding:Add(function()
			unsubscribe()
			if selected == anchor then
				close()
			end
		end)
		binding:Connect(prompt.Triggered, function()
			if prompt.Enabled and stationId and not ModalState.AnyOpen() then
				selected, id = anchor, stationId
				MenuState.Open("Crafting")
			end
		end)
		prompt.Parent = anchor
	end
	owner:Connect(bases.DescendantAdded, bind)
	owner:Connect(bases.DescendantRemoving, function(instance)
		local binding = bindings[instance]
		if binding then
			bindings[instance] = nil
			owner:Remove(binding)
		end
	end)
	owner:Connect(player.CharacterRemoving, close)
	local base = bases:FindFirstChild(tostring(player.UserId))
	if base then
		for _, child in base:GetDescendants() do
			bind(child)
		end
	end
	return function()
		return id
	end
end

return table.freeze(Prompt)
