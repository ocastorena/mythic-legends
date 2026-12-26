--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/ShrinePrompt
-- Track permanent slot attachments independently of changing or streamed Shrine visuals.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Config = ReplicatedStorage.Shared.Configurations
local Interactions = require(Config.ShrineInteractions)
local Shrines = require(Config.Shrines)
local MenuState = require(script.Parent.Parent.UI.State.MenuState)
local ModalState = require(script.Parent.Parent.UI.State.ModalState)

local ShrinePrompt = {}

function ShrinePrompt.Bind(owner: Trove.Trove): () -> string?
	local player = Players.LocalPlayer
	local bases = workspace:WaitForChild("Runtime"):WaitForChild("Bases")
	local bindings: { [Instance]: Trove.Trove } = {}
	local selected: string? = nil

	local function close()
		selected = nil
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
		prompt.ClickablePrompt = true
		prompt.MaxActivationDistance = Interactions.interactionDistanceStuds
		local id: string? = nil
		local function refresh()
			local instanceId = slot:GetAttribute("ShrineInstanceId")
			local active = slot:GetAttribute("ShrineDefinitionId") == "fire_shrine"
				and type(instanceId) == "string"
			if id and id == selected and (not active or id ~= instanceId) then
				close()
			end
			id = if active then instanceId :: string else nil
			prompt.ObjectText = Shrines.fire_shrine.displayName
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
		return selected
	end
end

return table.freeze(ShrinePrompt)
