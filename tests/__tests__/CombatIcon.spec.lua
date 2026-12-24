--!strict
-- ServerStorage/Tests/__tests__/CombatIcon.spec

local Client = game:GetService("StarterPlayer").StarterPlayerScripts
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local CombatIcon = require(Client.UI.Components.CombatIcon)
local guard =
	require(game:GetService("ReplicatedStorage").Shared.Configurations.CombatRuntime).guard
local expect, it = JestGlobals.expect, JestGlobals.it

it("updates pressure during a hold without making a pending guard look confirmed", function()
	local button = Instance.new("ImageButton")
	button.Size = UDim2.fromOffset(70, 70)
	local show = CombatIcon.MountShield(button)
	local pending = button:FindFirstChild("Pending") :: Frame
	local top = button:FindFirstChild("Top", true) :: ImageLabel
	local warning = button:FindFirstChild("LastBlock", true) :: TextLabel
	local gradient = button:FindFirstChild("UIGradient", true) :: UIGradient
	local function ink(): Color3
		local points = gradient.Color.Keypoints
		return points[#points].Value
	end

	show("Ready", 1)
	local rest = top.ImageRectOffset
	expect(warning.Visible).toBe(true)
	expect(ink()).toBe(guard.criticalColor)
	show("Pending", 1)
	expect(pending.Visible).toBe(true)
	expect(warning.Visible).toBe(true)
	expect(top.ImageRectOffset).toBe(rest)
	show("Guarding", 0.5)
	expect(pending.Visible).toBe(false)
	expect(top.ImageRectOffset == rest).toBe(false)
	expect(warning.Visible).toBe(false)
	expect(ink()).toBe(guard.wornColor)
	show("Guarding", 1)
	expect(warning.Visible).toBe(true)
	expect(ink()).toBe(guard.criticalColor)
	show("Unavailable", 1)
	expect(warning.Visible).toBe(false)
	show("Ready", 1)
	show("Ready", 0)
	expect(warning.Visible).toBe(false)
	expect(ink()).toBe(Color3.new(1, 1, 1))
	button:Destroy()
end)
