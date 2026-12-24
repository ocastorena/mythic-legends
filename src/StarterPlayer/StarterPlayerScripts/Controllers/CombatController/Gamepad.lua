--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/Gamepad
-- Bind triggers independently of the last input device. Phones can use both at once.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local tuning = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).gamepad

local Gamepad = {}

local function trigger(context: InputContext, name: string, key: Enum.KeyCode): InputAction
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	local binding = Instance.new("InputBinding")
	binding.Name = "Trigger"
	binding.KeyCode = key
	binding.ReleasedThreshold = tuning.released
	binding.PressedThreshold = tuning.pressed
	binding.Parent = action
	action.Parent = context
	return action
end

function Gamepad.Bind(
	owner: Trove.Trove,
	attack: () -> (),
	raise: () -> (),
	lower: (cancelled: boolean) -> ()
): InputContext
	local context = owner:Add(Instance.new("InputContext"))
	context.Name = "CombatGamepad"
	context.Sink = false
	local sword = trigger(context, "Attack", tuning.attack)
	local shield = trigger(context, "Guard", tuning.guard)
	owner:Connect(sword.Pressed, attack)
	owner:Connect(shield.Pressed, raise)
	owner:Connect(shield.Released, function()
		lower(false)
	end)
	owner:Connect(UserInputService.GamepadDisconnected, function()
		-- A held trigger can disconnect without a release. Cancel the hold
		-- before disabling the context sends its final release signals.
		lower(true)
		context.Enabled = false
		if #UserInputService:GetConnectedGamepads() > 0 then
			context.Enabled = true
		end
	end)
	owner:Connect(UserInputService.GamepadConnected, function()
		context.Enabled = true
	end)
	context.Enabled = true
	context.Parent = ReplicatedStorage
	return context
end

return table.freeze(Gamepad)
