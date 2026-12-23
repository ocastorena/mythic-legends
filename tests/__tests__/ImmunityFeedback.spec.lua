--!strict
-- ServerStorage/Tests/__tests__/ImmunityFeedback.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Trove = require(ReplicatedStorage.Packages.Trove)
local tuning = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).immunityFeedback
local controller = StarterPlayer.StarterPlayerScripts.Controllers.CombatController
local ImmunityFeedback = require(controller.ImmunityFeedback)
local ReactionRig = require(controller.ReactionRig)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("Knockback immunity presentation", function()
	it("fades to zero at the deadline even if the update arrives late", function()
		for _, reduced in { false, true } do
			local full = ImmunityFeedback.Opacity(tuning.fadeSeconds, reduced)
			local late = ImmunityFeedback.Opacity(tuning.fadeSeconds * 0.25, reduced)
			expect(full > late and late > 0).toBe(true)
			expect(ImmunityFeedback.Opacity(0, reduced)).toBe(0)
			expect(ImmunityFeedback.Opacity(-1, reduced)).toBe(0)
		end
	end)

	it("keeps a visible rim between pulses and holds it steady in Reduce Motion", function()
		local peak = tuning.pulseSeconds
		local trough = peak * 1.5
		local low = ImmunityFeedback.Opacity(trough, false)
		local high = ImmunityFeedback.Opacity(peak, false)
		expect(low > 0 and low < high and high <= 1).toBe(true)
		expect(ImmunityFeedback.Opacity(peak, true)).toBe(ImmunityFeedback.Opacity(trough, true))
	end)

	it("follows the visible pose and returns to the avatar if the slide ends first", function()
		local owner = Trove.new()
		local character = owner:Add(Instance.new("Model"))
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Parent = character
		Instance.new("Humanoid").Parent = character
		local rim = Instance.new("Highlight")
		rim.Name = "KnockbackImmunity"
		rim.Adornee = character
		rim.Parent = character
		local scope = owner:Extend()
		local rig = assert(ReactionRig.Create(scope, character), "Missing reaction pose")
		local pose = assert(rig.root.Parent, "Missing visible model")
		expect(rim.Adornee).toBe(pose)
		expect(pose:FindFirstChild("KnockbackImmunity")).toBeNil()
		owner:Remove(scope)
		expect(rim.Adornee).toBe(character)
		owner:Destroy()
	end)
end)
