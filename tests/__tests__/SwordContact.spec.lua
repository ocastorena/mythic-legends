--!strict
-- ServerStorage/Tests/__tests__/SwordContact.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local SwordContact = require(ReplicatedStorage.Shared.SwordContact)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("Sword contact presentation", function()
	it(
		"preserves a sample between frames through translation, rotation and a scale change",
		function()
			local part = Instance.new("Part")
			part.Size = Vector3.new(1, 2, 0.5)
			local sampled = CFrame.new(7, 4, -1) * CFrame.Angles(0, 1.4, -0.9)
			local point = sampled * Vector3.new(-0.25, 0.4, 0.25)
			local hit = SwordContact.Sample(part, sampled, point)
			part.Size = Vector3.new(2, 1, 1)
			part.CFrame = CFrame.new(-12, 10, 0) * CFrame.Angles(-1, 0, 2)
			local expected = part.CFrame * Vector3.new(-0.5, 0.2, 0.5)
			expect((SwordContact.Position(hit) - expected).Magnitude).toBeCloseTo(0, 4)
			part:Destroy()
		end
	)

	it("keeps a padded tip hit on the contacted box", function()
		local part = Instance.new("Part")
		part.Size = Vector3.new(1, 2, 3)
		local sample = SwordContact.Sample(part, CFrame.identity, Vector3.new(0.57, -1.17, 0.75))
		expect(sample.offset).toBe(Vector3.new(1, -1, 0.5))
		part:Destroy()
	end)

	it("only uses a bubble while the same guard is present and the server ruled a block", function()
		local target = Instance.new("Model")
		local part = Instance.new("Part")
		part.Name = "ShieldBubble"
		part.Shape = Enum.PartType.Ball
		part.Parent = target
		local sample = SwordContact.Sample(part, CFrame.identity, Vector3.new(0, 3, 0), 2.5)
		expect(sample.offset).toBe(Vector3.yAxis)
		expect(assert(SwordContact.Validate(target, sample, true)).part).toBe(part)
		expect(SwordContact.Validate(target, sample, false)).toBeNil()
		expect(SwordContact.Validate(target, { part = part, offset = Vector3.one }, true)).toBeNil()
		part:Destroy()
		expect(SwordContact.Validate(target, sample, true)).toBeNil()
		target:Destroy()
	end)

	it("relays only a bounded offset on the target's actual R15 limb", function()
		local target = Instance.new("Model")
		Instance.new("Humanoid").Parent = target
		local part = Instance.new("Part")
		part.Name = "LeftLowerArm"
		part.Parent = target
		local raw = { part = part, offset = Vector3.one, extra = "discard" }
		local clean = assert(SwordContact.Validate(target, raw))
		expect(SwordContact.Validate(target, raw, true)).toBeNil()
		expect(clean.part).toBe(part)
		expect(clean.offset).toBe(Vector3.one)
		expect((clean :: unknown) == raw).toBe(false)
		expect(SwordContact.Validate(target, nil)).toBeNil()
		expect(SwordContact.Validate(target, { part = part, offset = "bad" })).toBeNil()
		for _, x in { 1.01, -2, math.huge, 0 / 0 } do
			expect(SwordContact.Validate(target, { part = part, offset = Vector3.new(0, x, 0) })).toBeNil()
		end
		for _, name in { "HumanoidRootPart", "ShieldBubble", "Handle" } do
			part.Name = name
			expect(SwordContact.Validate(target, raw)).toBeNil()
		end
		part.Name = "LeftLowerArm"
		local replacement = Instance.new("Model")
		Instance.new("Humanoid").Parent = replacement
		expect(SwordContact.Validate(replacement, raw)).toBeNil()
		local accessory = Instance.new("Accessory")
		accessory.Parent = target
		part.Parent = accessory
		expect(SwordContact.Validate(target, raw)).toBeNil()
		target:Destroy()
		replacement:Destroy()
	end)
end)
