--!strict
-- ServerStorage/Tests/__tests__/SwingAnimation.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local SwingAnimation =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.SwingAnimation)
local sword = require(ReplicatedStorage.Shared.Configurations.Equipment).profiles.wooden_sword
local markers = assert(sword.hitMarkers, "The wooden swing requires its contact markers")
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

local function rotation(state: SwingAnimation.State, time: number, joint: string): CFrame
	local a, b, alpha = SwingAnimation.Sample(state, time)
	return (a[joint] or CFrame.identity):Lerp(b[joint] or CFrame.identity, alpha)
end

local function expectAuthored(state: SwingAnimation.State, time: number)
	local a, b = SwingAnimation.Sample(state, time)
	expect(next(a) == nil and next(b) == nil).toBe(true)
end

describe("Sword swing accents", function()
	it("coils and follows through on opposite sides while the neck counters the turn", function()
		local state: SwingAnimation.State = {}
		local draw = rotation(state, 0.11, "Waist")
		local head = rotation(state, 0.11, "Neck")
		expectAuthored(state, markers.endSeconds)
		local finish = rotation(state, 0.4, "Waist")
		expect(draw.LookVector.X * finish.LookVector.X < 0).toBe(true)
		expect(math.abs((draw * head).LookVector.X) < math.abs(draw.LookVector.X)).toBe(true)
	end)

	it("leaves the full trail and the end-crossing sample on the original blade path", function()
		for _, rate in { 15, 24, 30, 60, 144 } do
			local state: SwingAnimation.State = {}
			for frame = math.ceil(0.2 * rate), math.ceil(markers.endSeconds * rate) do
				expectAuthored(state, frame / rate)
			end
		end
	end)

	it("holds the last sweep sample through a pause and releases only as the clip moves", function()
		local state: SwingAnimation.State = {}
		expectAuthored(state, markers.startSeconds)
		expectAuthored(state, 0.365)
		expectAuthored(state, 0.365)
		local held = rotation(state, 0.42, "RightShoulder")
		expect(held.LookVector:Dot(CFrame.new().LookVector) < 0.999).toBe(true)
		expect(rotation(state, 0.42, "RightShoulder") == held).toBe(true)
		expectAuthored(state, 16 / 30)
	end)

	it("leaves the root and lower body to locomotion and jumping", function()
		local state: SwingAnimation.State = {}
		for _, time in { 0.04, 0.12, 0.2, markers.endSeconds, 0.39, 0.47, 0.51 } do
			local a, b = SwingAnimation.Sample(state, time)
			for _, pose in { a, b } do
				for name, frame in pose do
					expect(
						name == "Root"
							or name:match("Hip$")
							or name:match("Knee$")
							or name:match("Ankle$")
					).toBeNil()
					expect(frame.Position).toBe(Vector3.zero)
				end
			end
		end
	end)
end)
