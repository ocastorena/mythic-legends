--!strict
-- ServerStorage/Tests/__tests__/HudGamepad.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Trove = require(ReplicatedStorage.Packages.Trove)
local HudGamepad = require(StarterPlayer.StarterPlayerScripts.Controllers.HudGamepad)
local expect, it = JestGlobals.expect, JestGlobals.it

it("binds the menu and slot shortcuts without consuming menu navigation or jump", function()
	local owner = Trove.new()
	local shortcuts = HudGamepad.Bind(owner, function() end)
	local context = shortcuts.inventory.Parent :: InputContext
	expect(context.Enabled).toBe(true)
	expect(context.Sink).toBe(false)
	expect(context:FindFirstChild("Inventory")).toBe(shortcuts.inventory)
	expect(context:FindFirstChild("Shop")).toBe(shortcuts.shop)
	local keys: { [string]: Enum.KeyCode } = {
		Inventory = Enum.KeyCode.ButtonY,
		Shop = Enum.KeyCode.ButtonX,
		Back = Enum.KeyCode.ButtonB,
		PreviousSlot = Enum.KeyCode.DPadLeft,
		NextSlot = Enum.KeyCode.DPadRight,
	}
	expect(#context:GetChildren()).toBe(5)
	for name, key in keys do
		local action = context:FindFirstChild(name) :: InputAction
		expect(action.Type).toBe(Enum.InputActionType.Bool)
		expect(#action:GetChildren()).toBe(1)
		local binding = action:FindFirstChildOfClass("InputBinding") :: InputBinding
		expect(binding.KeyCode).toBe(key)
	end
	owner:Destroy()
	expect(context.Parent).toBeNil()
end)
