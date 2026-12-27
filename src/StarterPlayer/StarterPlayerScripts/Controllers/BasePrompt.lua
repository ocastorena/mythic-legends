--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/BasePrompt
-- Only the owner sees this interaction. BaseAccess independently checks every request.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Trove = require(ReplicatedStorage.Packages.Trove)
local Bases = require(ReplicatedStorage.Shared.Configurations.Bases)
local MenuState = require(script.Parent.Parent.UI.State.MenuState)
local ModalState = require(script.Parent.Parent.UI.State.ModalState)

local BasePrompt = {}

function BasePrompt.Bind(owner: Trove.Trove)
	local player = Players.LocalPlayer
	local bases = workspace:WaitForChild("Runtime"):WaitForChild("Bases")
	local path = Bases.interactionAnchorPath
	local binding = owner:Extend()
	local anchor: Attachment? = nil

	local function bindAnchor()
		local node: Instance? = bases:FindFirstChild(tostring(player.UserId))
		for _, name in path do
			node = if node then node:FindFirstChild(name) else nil
		end
		if not node or not node:IsA("Attachment") or node == anchor then
			return
		end
		binding:Clean()
		anchor = node
		local prompt = binding:Add(Instance.new("ProximityPrompt"))
		prompt.Name = "ManageBase"
		prompt.ActionText = "Manage Base"
		prompt.ObjectText = "Main Shrine"
		prompt.MaxActivationDistance = Bases.interactionDistanceStuds
		prompt.RequiresLineOfSight = false
		prompt.HoldDuration = Bases.menuPromptHoldSeconds
		prompt.ClickablePrompt = true
		local unsubscribe = ModalState.OnChanged(function(open)
			prompt.Enabled = not open
		end)
		binding:Add(function()
			unsubscribe()
		end)
		binding:Connect(prompt.Triggered, function()
			if prompt.Enabled and not ModalState.AnyOpen() then
				MenuState.Open("Base")
			end
		end)
		prompt.Parent = node
	end

	owner:Connect(bases.DescendantAdded, function(instance)
		if instance.Name == path[#path] then
			bindAnchor()
		end
	end)
	owner:Connect(bases.DescendantRemoving, function(instance)
		if instance == anchor then
			anchor = nil
			binding:Clean()
			MenuState.Close("Base")
		end
	end)
	owner:Connect(player.CharacterRemoving, function()
		MenuState.Close("Base")
	end)
	bindAnchor()
end

return table.freeze(BasePrompt)
