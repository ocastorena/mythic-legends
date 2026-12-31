--!strict
-- ServerStorage/Tests/__tests__/GuideRoute.spec

local Shared = game:GetService("ReplicatedStorage").Shared
local Controllers = game:GetService("StarterPlayer").StarterPlayerScripts.Controllers
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Interactions = require(Shared.Configurations.ShrineInteractions)
local GuideNavigation = require(Controllers.GuideNavigation)
local GuideObjective = require(Controllers.GuideObjective)
local GuideRoute = require(Controllers.GuideRoute)

local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
local ARENA = Vector3.new(0, -17, 0)
local HOME = CFrame.lookAt(Vector3.new(430, 0.75, 0), Vector3.new(0, 0.75, 0))

local function waypoint(label: string, expected: Vector3, name: string?, position: Vector3?)
	expect(name).toBe(label)
	expect((assert(position, "Expected a crossing") - expected).Magnitude).toBeLessThan(0.01)
end

describe("GuideRoute.Next", function()
	it("uses the correct doors, bridge and stairs in both directions at all eight Bases", function()
		for index = 0, 7 do
			local turn = CFrame.Angles(0, index * math.pi / 4, 0)
			local home = turn * HOME
			local function point(x: number, y: number): Vector3
				return turn * Vector3.new(x, y, 0)
			end
			local function outward(at: Vector3)
				return GuideRoute.Next(at, home, ARENA, false, true, nil)
			end
			local function back(at: Vector3, inside: boolean)
				return GuideRoute.Next(at, home, ARENA, inside, false, nil)
			end
			local door = point(400, 6.75)
			local landing = point(235, 0.75)
			local stairs = point(153.5, -17)
			local approach = point(358, 0.75)
			waypoint("Front Exit", door, outward(home.Position))
			waypoint("Arena Bridge", landing, outward(door))
			waypoint("Arena", point(137.5, -17), outward(landing))
			waypoint("Arena Stairs", stairs, back(ARENA, true))
			waypoint("Your Bridge", approach, back(stairs, false))
			waypoint("Your Base", door, back(approach, false))
			expect((back(door, false))).toBeNil()
		end
	end)

	it("returns via the Arena after taking a different player's bridge", function()
		local function back(z: number, inside: boolean)
			return GuideRoute.Next(Vector3.new(0, 1, z), HOME, ARENA, inside, false, nil)
		end
		waypoint("Base Entrance", Vector3.new(0, 6.75, 468), back(532, false))
		waypoint("Arena Bridge", Vector3.new(0, 0.75, 235), back(300, false))
		waypoint("Arena", Vector3.new(0, -17, 137.5), back(200, false))
		waypoint("Arena Stairs", Vector3.new(153.5, -17, 0), back(135, true))
	end)

	it("recomputes the Shrine turn after backtracking or entering the wrong branch", function()
		local shrine = Vector3.new(532, 4, 45)
		local function nextTurn(x: number, z: number)
			return GuideRoute.Next(Vector3.new(x, 4, z), HOME, ARENA, false, false, shrine)
		end
		local junction = Vector3.new(532, 0.75, 0)
		waypoint("Rear Exit", Vector3.new(468, 6.75, 0), nextTurn(430, 0))
		waypoint("Shrine Bridge", junction, nextTurn(468, 0))
		expect((nextTurn(532, 0))).toBeNil() -- Hand off to the actual basin.
		waypoint("Shrine Bridge", junction, nextTurn(532, -45))
		waypoint("Shrine Bridge", Vector3.new(590, 0.75, 0), nextTurn(590, 45))
		waypoint("Shrine Bridge", junction, nextTurn(590, 0))
		waypoint("Shrine Bridge", junction, GuideRoute.Next(shrine, HOME, ARENA, false, true, nil))
	end)
end)

describe("GuideNavigation.Prompt", function()
	local base = Instance.new("Model")
	JestGlobals.afterEach(function()
		base:ClearAllChildren()
	end)
	JestGlobals.afterAll(function()
		base:Destroy()
	end)

	it("follows the right basin when its attachment streams out and back", function()
		local slots = Instance.new("Folder")
		slots.Name = Interactions.slotsFolderName
		slots.Parent = base
		local function addSlot(id: string, z: number): BasePart
			local slot = Instance.new("Part")
			slot.Position = Vector3.new(532, 1, z)
			slot:SetAttribute("ShrineInstanceId", id)
			slot:SetAttribute("ShrineDefinitionId", "fire_shrine")
			slot.Parent = slots
			local anchor = Instance.new("Attachment")
			anchor.Name = Interactions.promptAttachmentName
			anchor.Position = Vector3.new(0, 3, 0)
			anchor.Parent = slot
			return slot
		end
		local target: GuideObjective.Destination = { kind = "Shrine", shrineInstanceId = "right" }
		addSlot("left", -45)
		expect(GuideNavigation.Prompt(base, target)).toBeNil()
		local right = addSlot("right", 45)
		local mark = assert(GuideNavigation.Prompt(base, target))
		expect(mark.position).toEqual(Vector3.new(532, 4, 45))
		expect(mark.element).toBe("Fire")
		assert(right:FindFirstChild(Interactions.promptAttachmentName)):Destroy()
		expect(GuideNavigation.Prompt(base, target)).toBeNil()
		local replacement = Instance.new("Attachment")
		replacement.Name = Interactions.promptAttachmentName
		replacement.Position = Vector3.new(0, 3, 2)
		replacement.Parent = right
		expect(assert(GuideNavigation.Prompt(base, target)).position).toEqual(
			replacement.WorldPosition
		)
		slots:Destroy()
		expect(GuideNavigation.Prompt(base, target)).toBeNil()
	end)

	it("requires the Base Altar attachment at the authored path", function()
		local target: GuideObjective.Destination = { kind = "Base" }
		local collision = Instance.new("Folder")
		collision.Name = "Collision"
		collision.Parent = base
		local altar = Instance.new("Part")
		altar.Name = "CentralAltar"
		altar.Parent = collision
		local anchor = Instance.new("Attachment")
		anchor.Name = "BasePromptAttachment"
		local other = Instance.new("Part")
		other.Parent = base
		anchor.Parent = other
		expect(GuideNavigation.Prompt(base, target)).toBeNil()
		anchor.Parent = altar
		expect(assert(GuideNavigation.Prompt(base, target)).position).toEqual(anchor.WorldPosition)
		altar:Destroy()
		expect(GuideNavigation.Prompt(base, target)).toBeNil()
	end)
end)
