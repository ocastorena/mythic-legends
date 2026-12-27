--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/ShrinePrompt
-- Track permanent slot attachments independently of changing or streamed Shrine visuals.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Config = ReplicatedStorage.Shared.Configurations
local Bases = require(Config.Bases)
local Interactions = require(Config.ShrineInteractions)
local Shrines = require(Config.Shrines)
local MenuState = require(script.Parent.Parent.UI.State.MenuState)
local ModalState = require(script.Parent.Parent.UI.State.ModalState)

local ShrinePrompt = {}

function ShrinePrompt.Bind(owner: Trove.Trove): () -> (string?, string?)
	local player = Players.LocalPlayer
	local bases = workspace:WaitForChild("Runtime"):WaitForChild("Bases")
	local bindings: { [Instance]: Trove.Trove } = {}
	local selected: string? = nil
	local selectedDefinition: string? = nil

	local function close()
		selected = nil
		selectedDefinition = nil
		MenuState.Close("Shrine")
	end
	local function bind(anchor: Instance)
		if
			anchor.Name ~= Interactions.promptAttachmentName
			or not anchor:IsA("Attachment")
			or bindings[anchor]
		then
			return
		end
		local slot = anchor.Parent
		local folder = slot and slot.Parent
		local base = folder and folder.Parent
		if
			not slot
			or not slot:IsA("BasePart")
			or not folder
			or folder.Name ~= Interactions.slotsFolderName
			or not base
			or base.Parent ~= bases
			or base.Name ~= tostring(player.UserId)
		then
			return
		end
		local binding = owner:Extend()
		bindings[anchor] = binding
		local prompt = binding:Add(Instance.new("ProximityPrompt"))
		prompt.Name = "ManageShrine"
		prompt.ActionText = "Manage Shrine"
		prompt.RequiresLineOfSight = false
		prompt.HoldDuration = Bases.menuPromptHoldSeconds
		prompt.ClickablePrompt = true
		prompt.MaxActivationDistance = Interactions.interactionDistanceStuds
		local id: string? = nil
		local definitionId: string? = nil
		local function refresh()
			local instanceId = slot:GetAttribute("ShrineInstanceId")
			local key = slot:GetAttribute("ShrineDefinitionId")
			definitionId = if type(key) == "string" then key else nil
			local template = if definitionId then Bases.shrineTemplates[definitionId] else nil
			local definition = if definitionId
					and template
					and template ~= ""
				then Shrines[definitionId]
				else nil
			local nextId = if definition and type(instanceId) == "string" then instanceId else nil
			if id and id == selected and (id ~= nextId or definitionId ~= selectedDefinition) then
				close()
			end
			id = nextId
			prompt.ObjectText = if definition then definition.displayName else ""
			prompt.Enabled = id ~= nil and not ModalState.AnyOpen()
		end
		binding:Connect(slot:GetAttributeChangedSignal("ShrineInstanceId"), refresh)
		binding:Connect(slot:GetAttributeChangedSignal("ShrineDefinitionId"), refresh)
		local unsubscribe = ModalState.OnChanged(refresh)
		binding:Add(function()
			unsubscribe()
			if id and id == selected then
				close()
			end
		end)
		binding:Connect(prompt.Triggered, function()
			if id and prompt.Enabled and not ModalState.AnyOpen() then
				selected = id
				selectedDefinition = definitionId
				MenuState.Open("Shrine")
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
	local current = bases:FindFirstChild(tostring(player.UserId))
	if current then
		for _, item in current:GetDescendants() do
			bind(item)
		end
	end
	return function()
		return selected, selectedDefinition
	end
end

return table.freeze(ShrinePrompt)
