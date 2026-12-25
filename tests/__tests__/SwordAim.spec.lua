--!strict
-- ServerStorage/Tests/__tests__/SwordAim.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local CombatRuntime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local sword = require(ReplicatedStorage.Shared.Configurations.Equipment).profiles.wooden_sword
local SwingAnimation =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.SwingAnimation)
local SwordAim = require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.SwordAim)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

local markers = assert(sword.hitMarkers, "The wooden swing requires its contact markers")
local reach = assert(sword.reachStuds, "The wooden sword requires a reach")

local function weight(state: SwingAnimation.State, time: number): number
	SwingAnimation.Apply(state, {}, "Opener", time, nil, 0, false, 0)
	return SwingAnimation.AimWeight(state, time)
end

describe("Sword opener aiming", function()
	it("keeps a centered cut straight and limits the turn to either side", function()
		expect(SwordAim.Correction(Vector3.new(0, 0, -4), 0, reach)).toBe(0)
		local limit = math.rad(CombatRuntime.swordOpener.maxYawDegrees)
		for _, side in { -1, 1 } do
			local yaw = assert(SwordAim.Correction(Vector3.new(2 * side, 0, -4), 0, reach))
			expect(yaw * side < 0).toBe(true)
			expect(math.abs(yaw) <= limit).toBe(true)
		end
	end)

	it("leads a runner crossing the center of the swing in either direction", function()
		local right = assert(SwordAim.Correction(Vector3.new(-1, 0, -4), 18, reach))
		local left = assert(SwordAim.Correction(Vector3.new(1, 0, -4), -18, reach))
		expect(right < 0).toBe(true)
		expect(left > 0).toBe(true)
	end)

	it("shortens lateral prediction with the faster draw", function()
		local speed = CombatRuntime.swordPlaybackSpeed
		expect(speed).toBe(1.5)
		-- A runner moving 15 studs/s crosses two studs before contact at 1.5x.
		expect(SwordAim.Correction(Vector3.new(-2, 0, -4), 15, reach)).toBe(0)
		expect(SwordAim.Correction(Vector3.new(2, 0, -4), -15, reach)).toBe(0)
	end)

	it("ignores opponents outside the forward cone, reach or height allowance", function()
		local excluded = {
			Vector3.new(0, 0, 3),
			Vector3.new(4, 0, -1),
			Vector3.new(0, 0, -reach - 2),
			Vector3.new(0, 4, -2),
			Vector3.new(0, -4, -2),
		}
		for _, position in excluded do
			expect(SwordAim.Correction(position, 0, reach)).toBeNil()
		end
	end)

	it("blends around contact and holds the last blade sample through hit-stop", function()
		local trailStart = CombatRuntime.bladeTrail.startSeconds
		for _, endSample in { markers.endSeconds, markers.endSeconds + 1 / 24 } do
			local state: SwingAnimation.State = {}
			expect(weight(state, 0)).toBe(0)
			local draw = weight(state, trailStart / 2)
			expect(draw > 0 and draw < 1).toBe(true)
			expect(weight(state, trailStart)).toBe(1)
			expect(weight(state, markers.startSeconds)).toBe(1)
			expect(weight(state, endSample)).toBe(1)
			-- A paused track samples the same time again.
			expect(weight(state, endSample)).toBe(1)
			local recovery = weight(state, (endSample + 16 / 30) / 2)
			expect(recovery > 0 and recovery < 1).toBe(true)
			expect(weight(state, 16 / 30)).toBe(0)
		end
	end)
end)
