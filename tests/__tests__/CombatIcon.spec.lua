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
	local art = button:FindFirstChild("TouchArt") :: CanvasGroup
	local gradient = art:FindFirstChild("UIGradient", true) :: UIGradient
	local function ink(): Color3
		local points = gradient.Color.Keypoints
		return points[#points].Value
	end

	show("Ready", 1.5, 3)
	local rest = top.ImageRectOffset
	expect(warning.Visible).toBe(true)
	expect(ink()).toBe(guard.criticalColor)
	show("Pending", 1.5, 3)
	expect(pending.Visible).toBe(true)
	expect(warning.Visible).toBe(true)
	expect(top.ImageRectOffset).toBe(rest)
	show("Guarding", 2, 3)
	expect(pending.Visible).toBe(false)
	expect(top.ImageRectOffset == rest).toBe(false)
	expect(warning.Visible).toBe(false)
	expect(ink()).toBe(guard.wornColor)
	show("Guarding", 1, 3)
	expect(warning.Visible).toBe(true)
	expect(ink()).toBe(guard.criticalColor)
	show("Unavailable", 1, 3)
	expect(warning.Visible).toBe(false)
	show("Ready", 1, 3)
	show("Ready", 3, 3)
	expect(warning.Visible).toBe(false)
	expect(ink()).toBe(Color3.new(1, 1, 1))
	button:Destroy()
end)

it("keeps partial recovery distinct from usable blocks even when guard is unavailable", function()
	local button = Instance.new("ImageButton")
	local show = CombatIcon.MountShield(button)
	local ring = button:FindFirstChild("StrengthRing") :: Frame
	expect(ring.Size).toBe(UDim2.fromScale(1, 1))
	expect(ring.Position).toBe(UDim2.fromOffset(0, 0))
	local dividers = ring:FindFirstChild("Dividers") :: Frame
	local ready = ring:FindFirstChild("Ready") :: Frame
	local recovery = ring:FindFirstChild("Recovery") :: Frame
	local right = ready:FindFirstChild("Right") :: Frame
	local left = ready:FindFirstChild("Left") :: Frame
	local partial = recovery:FindFirstChild("Right") :: Frame
	local fill = partial:FindFirstChildWhichIsA("UIGradient", true) :: UIGradient
	local solid = right:FindFirstChildWhichIsA("UIGradient", true) :: UIGradient

	expect(ring.Visible).toBe(false)
	show("Unavailable", 0, 3)
	expect(ring.Visible).toBe(true)
	expect(#dividers:GetChildren()).toBe(3)
	expect(right.Visible).toBe(false)
	expect(partial.Visible).toBe(false)
	show("Unavailable", 0.5, 3)
	expect(partial.Visible).toBe(true)
	expect(fill.Rotation).toBe(60)
	expect(right.Visible).toBe(false)
	show("Ready", 1.25, 3)
	expect(right.Visible).toBe(true)
	expect(solid.Rotation).toBe(120)
	expect(fill.Rotation).toBe(150)
	show("Ready", 1.25, 4)
	expect(#dividers:GetChildren()).toBe(4)
	expect(solid.Rotation).toBe(90)
	expect(fill.Rotation).toBe(112.5)
	show("Guarding", 4, 4)
	expect(left.Visible).toBe(true)
	expect(solid.Enabled).toBe(false)
	show("Unavailable", 0, 0)
	expect(ring.Visible).toBe(false)
	button:Destroy()
end)
