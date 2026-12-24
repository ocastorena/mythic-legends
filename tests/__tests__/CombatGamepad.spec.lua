--!strict
-- ServerStorage/Tests/__tests__/CombatGamepad.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Gamepad = require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.Gamepad)
local expect, it = JestGlobals.expect, JestGlobals.it

it("binds only the two triggers and removes them when combat stops", function()
	local owner = Trove.new()
	local context = Gamepad.Bind(owner, function() end, function() end, function() end)
	expect(context.Enabled).toBe(true)
	expect(context.Sink).toBe(false)
	expect(#context:GetChildren()).toBe(2)
	local triggers: { [string]: Enum.KeyCode } = {
		Attack = Enum.KeyCode.ButtonR2,
		Guard = Enum.KeyCode.ButtonL2,
	}
	for name, key in triggers do
		local action = context:FindFirstChild(name) :: InputAction
		expect(action.Type).toBe(Enum.InputActionType.Bool)
		expect(#action:GetChildren()).toBe(1)
		local binding = action:FindFirstChild("Trigger") :: InputBinding
		expect(binding.KeyCode).toBe(key)
		expect(binding.ReleasedThreshold > 0).toBe(true)
		expect(binding.ReleasedThreshold < binding.PressedThreshold).toBe(true)
		expect(binding.PressedThreshold < 1).toBe(true)
	end
	owner:Destroy()
	expect(context.Parent).toBeNil()
end)
