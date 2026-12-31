--!strict
-- ServerStorage/Tests/__tests__/GuidePlacement.spec

local StarterPlayer = game:GetService("StarterPlayer")

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local GuidePlacement = require(StarterPlayer.StarterPlayerScripts.UI.Components.GuidePlacement)

local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
local SIZE = Vector2.new(400, 240)
local CENTER = Vector2.new(200, 100) -- Shifted by the top inset.
local MARKER = Vector2.new(80, 40)

local function place(target: Vector3, obstacles: { Rect }?)
	return GuidePlacement.Place(SIZE, target, CENTER, MARKER, obstacles or {})
end

describe("GuidePlacement", function()
	it("anchors a visible target without a directional arrow", function()
		local position, angle = place(Vector3.new(75, 105, 10))
		expect(position).toEqual(Vector2.new(75, 105))
		expect(angle).toBeNil()
	end)

	it("projects from the actual camera center and keeps the entire badge inside", function()
		local position, angle = place(Vector3.new(400, -100, 10))
		expect(position).toEqual(Vector2.new(280, 20))
		expect(angle).toBeCloseTo(45, 3)

		local right, east = place(Vector3.new(390, 100, 1))
		expect(right).toEqual(Vector2.new(360, 100))
		expect(east).toBeCloseTo(90, 3)
	end)

	it("corrects mirrored coordinates behind the camera and handles a blind spot", function()
		local position, angle = place(Vector3.new(240, 100, -5))
		expect(position).toEqual(Vector2.new(40, 100))
		expect(angle).toBeCloseTo(270, 3)

		for _, target in { Vector3.new(200, 100, -1), Vector3.new(math.huge, 100, 0) } do
			local bottom, down = place(target)
			expect(bottom).toEqual(Vector2.new(200, 220))
			expect(down).toBeCloseTo(180, 3)
		end
	end)

	it("moves below a covering panel and points back to the visible target", function()
		local position, angle = place(Vector3.new(200, 60, 1), { Rect.new(140, 0, 260, 80) })
		expect(position).toEqual(Vector2.new(200, 100))
		expect(angle).toBeCloseTo(0, 3)
	end)

	it("keeps the countdown visible when there is no space above the ring", function()
		local clock = Rect.new(184, 10, 216, 42)
		local position, angle = place(Vector3.new(200, -16, 1), { clock })
		expect(position).toEqual(Vector2.new(200, 62))
		expect(angle).toBeCloseTo(0, 3)
	end)

	it("points at the Mythling from the side when the clock crowds the top edge", function()
		local subject = Rect.new(180, 12, 220, 112)
		local position, angle = GuidePlacement.Place(
			SIZE,
			Vector3.new(200, -10, 1),
			CENTER,
			MARKER,
			{ subject },
			Vector2.new(200, 62)
		)
		expect(position).toEqual(Vector2.new(140, 20))
		expect(angle).toBeGreaterThan(90)
		expect(angle).toBeLessThan(180)
	end)

	it("finds the last unobstructed corner between overlapping controls", function()
		local position, angle = place(Vector3.new(200, 60, 1), {
			Rect.new(0, 0, 320, 240),
			Rect.new(0, 0, 400, 200),
		})
		expect(position).toEqual(Vector2.new(360, 220))
		expect(angle).toBeCloseTo(315, 3)
	end)

	it("hides only when there is no room for the marker", function()
		local target = Vector3.new(40, 20, 1)
		expect((place(target, { Rect.new(0, 0, 400, 240) }))).toBeNil()
		expect((GuidePlacement.Place(Vector2.zero, target, CENTER, MARKER, {}))).toBeNil()
		expect((GuidePlacement.Place(MARKER, target, CENTER, MARKER, {}))).toEqual(MARKER / 2)
	end)
end)
