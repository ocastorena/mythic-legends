--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/HudGamepad

local GuiService = game:GetService("GuiService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Trove = require(ReplicatedStorage.Packages.Trove)
local Types = require(script.Parent.Parent.Types)
local MenuState = require(script.Parent.Parent.UI.State.MenuState)
local ModalState = require(script.Parent.Parent.UI.State.ModalState)

local HudGamepad = {}
local SHOP_KEY = Enum.KeyCode.ButtonX

function HudGamepad.Bind(owner: Trove.Trove, cycle: (number) -> ()): Types.HudShortcuts
	local context = owner:Add(Instance.new("InputContext"))
	context.Name = "HudGamepad"
	context.Sink = false

	local function bind(name: string, key: Enum.KeyCode, pressed: () -> ()): InputAction
		local action = Instance.new("InputAction")
		action.Name = name
		action.Type = Enum.InputActionType.Bool
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
		action.Parent = context
		owner:Connect(action.Pressed, function()
			if not GuiService.MenuIsOpen and not UserInputService:GetFocusedTextBox() then
				pressed()
			end
		end)
		return action
	end

	local inventory = bind("Inventory", Enum.KeyCode.ButtonY, function()
		MenuState.Toggle("Inventory")
	end)
	local shop = bind("Shop", SHOP_KEY, function()
		MenuState.Toggle("Shop")
	end)
	bind("Back", Enum.KeyCode.ButtonB, function()
		-- Inventory handles Back itself, including nested confirmations.
		local active = MenuState.GetActiveName()
		if active == "Shop" or active == "Stand" then
			MenuState.Close(active)
		end
	end)

	-- Hide the Shop hint while a visible world prompt owns the same button.
	local prompts: { [ProximityPrompt]: boolean } = {}
	owner:Connect(ProximityPromptService.PromptShown, function(prompt)
		if prompt.GamepadKeyCode == SHOP_KEY then
			prompts[prompt] = true
			shop.Enabled = false
		end
	end)
	owner:Connect(ProximityPromptService.PromptHidden, function(prompt)
		prompts[prompt] = nil
		shop.Enabled = next(prompts) == nil
	end)

	local function step(direction: number)
		if not ModalState.AnyOpen() and not GuiService.SelectedObject then
			cycle(direction)
		end
	end
	bind("PreviousSlot", Enum.KeyCode.DPadLeft, function()
		step(-1)
	end)
	bind("NextSlot", Enum.KeyCode.DPadRight, function()
		step(1)
	end)
	owner:Connect(UserInputService.GamepadDisconnected, function()
		-- A disconnect can skip the release event for a held button.
		context.Enabled = false
		context.Enabled = true
	end)
	context.Enabled = true
	context.Parent = ReplicatedStorage
	return { inventory = inventory, shop = shop }
end

return table.freeze(HudGamepad)
