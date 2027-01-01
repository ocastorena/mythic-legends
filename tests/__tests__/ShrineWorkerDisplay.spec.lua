--!strict
-- ServerStorage/Tests/__tests__/ShrineWorkerDisplay.spec

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Types = require(ReplicatedStorage.Shared.Types)
local Bases = require(ReplicatedStorage.Shared.Configurations.Bases)
local Layouts = require(ReplicatedStorage.Shared.Configurations.ShrineWorkerPads)
local Mythlings = require(ReplicatedStorage.Shared.Configurations.Mythlings)
local PlayerDataTemplate = require(ServerStorage.Databases.PlayerDataTemplate)

-- Use simple pad-placement models in the disposable place without authored meshes or clips.
local availability = ServerScriptService.Shared.MythlingAvailability
JestGlobals.jest.mock(availability, function()
	return {
		GetTemplate = function(formId: string, assets: Instance?, variantId: string?): Model?
			local form = Mythlings[formId]
			if not assets or not form or variantId ~= "regular" then
				return nil
			end
			local template = assets:FindFirstChild(form.variants.regular.model)
			return if template and template:IsA("Model") then template else nil
		end,
	}
end)
local Display = require(ServerScriptService.Services.BaseService.ShrineWorkerDisplay)
JestGlobals.afterAll(function()
	JestGlobals.jest.unmock(availability)
end)

local afterEach = JestGlobals.afterEach
local expect = JestGlobals.expect
local it = JestGlobals.it
local roots: { Instance } = {}

local function model(parent: Instance, name: string): Model
	local visual = Instance.new("Model")
	visual.Name = name
	local body = Instance.new("Part")
	body.Name = name .. "_Skin"
	body.Anchored = true
	body.Size = Vector3.new(2, 3, 2)
	body.PivotOffset = CFrame.new(0, -body.Size.Y / 2, 0)
	body.Parent = visual
	visual.PrimaryPart = body
	visual.Parent = parent
	return visual
end

local function fixture(shrineId: string, form: string, level: number)
	local assets = Instance.new("Folder")
	local base = Instance.new("Model")
	table.insert(roots, assets)
	table.insert(roots, base)
	local slots = Instance.new("Folder")
	slots.Name = "ShrineSlots"
	slots.Parent = base
	local marker = Instance.new("Part")
	marker.Name = "Slot2"
	marker.Anchored = true
	marker.CFrame = CFrame.new(34, 12, -80) * CFrame.Angles(0, math.rad(110), 0)
	marker:SetAttribute("ShrineInstanceId", "owned")
	marker:SetAttribute("ShrineDefinitionId", shrineId)
	marker:SetAttribute("ShrineLevel", level)
	marker.Parent = slots
	local anchor = Instance.new("Attachment")
	anchor.Name = "ShrinePromptAttachment"
	anchor.Parent = marker
	local shrine = model(marker, "Shrine")
	shrine:ScaleTo(Bases.shrinePadReferenceScale * 1.5)
	shrine:PivotTo(marker.CFrame * CFrame.new(0, Bases.foundationHeightStuds, 0))
	base.Parent = workspace

	local workers: { [string]: string } = { ["1"] = "first" }
	local data: Types.PlayerDoc = table.clone(PlayerDataTemplate)
	data.mythlings = {
		first = { typeId = form, variantId = "regular", claimedAt = 1 },
		second = { typeId = form, variantId = "regular", claimedAt = 2 },
	}
	data.base = {
		stands = {},
		shrines = {
			owned = {
				id = "owned",
				shrineId = shrineId,
				buildSlotId = 2,
				level = level,
				workerIdsBySlot = workers,
				stored = 15,
				progress = 0.25,
			},
		},
	}
	return base, shrine, data, workers, assets
end

afterEach(function()
	for _, root in roots do
		root:Destroy()
	end
	table.clear(roots)
end)

it("restores duplicate Fire Mythlings in their saved slots on a rotated Shrine", function()
	local base, shrine, data, workers, assets = fixture("fire_shrine", "mythling_0001", 3)
	local template = model(assets, "Sparcub")
	workers["3"] = "second"
	local saved = HttpService:JSONDecode(HttpService:JSONEncode(data))
	Display.Refresh(base, data, assets)
	local first = shrine:FindFirstChild("Worker1")
	local third = shrine:FindFirstChild("Worker3")
	assert(first and first:IsA("Model"), "Missing first restored worker")
	assert(third and third:IsA("Model"), "Missing third restored worker")
	expect(shrine:FindFirstChild("Worker2")).toBeNil()
	local pose = shrine:GetPivot():ToObjectSpace(first:GetPivot())
	local expected = Layouts.fire_shrine.pads[1].pose
	expect((pose.Position - expected.Position * 1.5).Magnitude).toBeLessThan(0.001)
	expect(pose.LookVector:Dot(expected.LookVector)).toBeCloseTo(1, 4)
	expect(first:GetScale()).toBe(template:GetScale())
	expect(pose.Position.X).toBeGreaterThan(0)
	expect(pose.Position.Y).toBeGreaterThan(0)
	expect(pose.LookVector.Z).toBeLessThan(0)
	expect((first:GetPivot().Position - third:GetPivot().Position).Magnitude).toBeGreaterThan(1)
	local body = assert(first.PrimaryPart, "Worker lost its ground pivot")
	expect(body.Anchored).toBe(true)
	expect(body.CanCollide).toBe(false)
	expect(body.CanTouch).toBe(false)
	expect(body.CanQuery).toBe(false)
	expect(assert(template.PrimaryPart, "Missing template part").CanCollide).toBe(true)
	expect(data).toEqual(saved)

	Display.Refresh(base, data, assets)
	expect(shrine:FindFirstChild("Worker1")).toBe(first)
	workers["1"] = nil
	Display.Refresh(base, data, assets)
	expect(first.Parent).toBeNil()
	expect(shrine:FindFirstChild("Worker1")).toBeNil()
	expect(shrine:FindFirstChild("Worker3")).toBe(third)
end)

it("replaces Sparcub with Flarecrest on the same perch after evolution", function()
	local base, shrine, data, workers, assets = fixture("fire_shrine", "mythling_0001", 1)
	model(assets, "Sparcub")
	model(assets, "Flarecrest")
	data.mythlings.first.level = 30
	Display.Refresh(base, data, assets)
	local sparcub = shrine:FindFirstChild("Worker1")
	assert(sparcub and sparcub:IsA("Model"), "Missing Sparcub before evolution")
	local pose = sparcub:GetPivot()

	data.mythlings.first.typeId = "mythling_0002"
	Display.Refresh(base, data, assets)
	local flarecrest = shrine:FindFirstChild("Worker1")
	assert(flarecrest and flarecrest:IsA("Model"), "Missing Flarecrest after evolution")
	expect(sparcub.Parent).toBeNil()
	expect(flarecrest:GetAttribute("Rig")).toBe("Flarecrest")
	expect(flarecrest:FindFirstChild("Flarecrest_Skin")).toBeDefined()
	expect((flarecrest:GetPivot().Position - pose.Position).Magnitude).toBeLessThan(0.001)
	expect(flarecrest:GetPivot().LookVector:Dot(pose.LookVector)).toBeCloseTo(1, 4)
	expect(workers["1"]).toBe("first")
end)

it("adds perches on upgrade and clears Sparcub when Flarecrest is missing", function()
	local base, shrine, data, workers, assets = fixture("fire_shrine", "mythling_0001", 1)
	model(assets, "Sparcub")
	Display.Refresh(base, data, assets)
	local first = assert(shrine:FindFirstChild("Worker1"))
	expect(shrine:FindFirstChild("WorkerPad2")).toBeNil()

	local record = assert(data.base.shrines).owned
	record.level = 2
	workers["2"] = "second"
	Display.Refresh(base, data, assets)
	expect(shrine:FindFirstChild("Worker1")).toBe(first)
	local pad = assert(shrine:FindFirstChild("WorkerPad2"))
	local surface = pad:FindFirstChild("Surface")
	local second = shrine:FindFirstChild("Worker2")
	assert(surface and surface:IsA("Part"), "Missing second platform surface")
	assert(second and second:IsA("Model"), "Missing worker on upgraded platform")
	expect(surface.Size.Y).toBeCloseTo(2.82 * 1.5, 4)
	local stone = assert(pad:FindFirstChild("Stone"))
	assert(stone:IsA("Part"))
	local bottom = shrine:GetPivot():PointToObjectSpace(stone.Position).Y - stone.Size.X / 2
	local baseY = assert(Layouts.fire_shrine.pads[2].supportBaseY, "Missing Fire support height")
	expect(bottom).toBeCloseTo(baseY * 1.5, 4)
	expect(second:GetPivot().Position.Y).toBeCloseTo(surface.Position.Y + surface.Size.X / 2, 4)
	expect(surface.CanCollide).toBe(false)
	expect(shrine:FindFirstChild("WorkerPad3")).toBeNil()

	data.mythlings.second.typeId = "mythling_0002"
	Display.Refresh(base, data, assets)
	expect(shrine:FindFirstChild("Worker2")).toBeNil()
	expect(shrine:FindFirstChild("Worker1")).toBe(first)
	expect(workers["2"]).toBe("second")
	expect(data.mythlings.second.typeId).toBe("mythling_0002")
	workers["2"] = nil
	Display.Refresh(base, data, assets)
	expect(shrine:FindFirstChild("Worker2")).toBeNil()
	expect(shrine:FindFirstChild("WorkerPad2")).toBe(pad)
end)

local function checkUpgradedPads(shrineId: string, form: string, rig: string)
	local base, shrine, data, workers, assets = fixture(shrineId, form, 1)
	model(assets, rig)
	Display.Refresh(base, data, assets)
	local first = shrine:FindFirstChild("Worker1")
	assert(first and first:IsA("Model"), "Missing first worker")
	expect(first:FindFirstChild(rig .. "_Skin") ~= nil).toBe(true)
	local pivot = shrine:GetPivot()
	local pose = pivot:ToObjectSpace(first:GetPivot())
	expect(pose.X).toBeGreaterThan(0)
	local expected = Layouts[shrineId].pads[1].pose.Position * 1.5
	expect((pose.Position - expected).Magnitude).toBeLessThan(0.001)
	expect(shrine:FindFirstChild("WorkerPad1")).toBeNil()
	expect(shrine:FindFirstChild("WorkerPad2")).toBeNil()

	local record = assert(data.base.shrines).owned
	record.level = 2
	Display.Refresh(base, data, assets)
	local right = assert(shrine:FindFirstChild("WorkerPad2")):FindFirstChild("Surface")
	assert(right and right:IsA("Part"), "Missing right platform")
	expect(pivot:PointToObjectSpace(right.Position).X).toBeLessThan(0)
	expect(right.CanCollide).toBe(false)
	expect(shrine:FindFirstChild("WorkerPad3")).toBeNil()

	record.level = 3
	workers["3"] = "second"
	Display.Refresh(base, data, assets)
	local upper = assert(shrine:FindFirstChild("WorkerPad3")):FindFirstChild("Surface")
	local third = shrine:FindFirstChild("Worker3")
	assert(upper and upper:IsA("Part"), "Missing upper platform")
	assert(third and third:IsA("Model"), "Missing upper worker")
	expect(upper.Position.Y).toBeGreaterThan(right.Position.Y)
	expect(third:GetPivot().Y).toBeCloseTo(upper.Position.Y + upper.Size.X / 2, 4)
	expect(shrine:FindFirstChild("Worker1")).toBe(first)
end

it("keeps Spriglet on the built-in left pad as Earth unlocks right and upper pads", function()
	checkUpgradedPads("earth_shrine", "mythling_0007", "Spriglet")
end)

it("keeps Fiffi on the built-in left pad as Air unlocks right and upper pads", function()
	checkUpgradedPads("air_shrine", "mythling_0010", "Fiffi")
end)

it("keeps a Water assignment while its model is unavailable and shows it when restored", function()
	local base, shrine, data, workers, assets = fixture("water_shrine", "mythling_0004", 1)
	model(assets, "Sparcub")
	Display.Refresh(base, data, assets)
	expect(shrine:FindFirstChild("Worker1")).toBeNil()
	expect(workers["1"]).toBe("first")
	model(assets, "Plipole")
	Display.Refresh(base, data, assets)
	local clone = assert(shrine:FindFirstChild("Worker1"), "Missing Water worker")
	expect(clone:FindFirstChild("Plipole_Skin")).toBeDefined()
	data.mythlings.first.variantId = "retired"
	Display.Refresh(base, data, assets)
	expect(shrine:FindFirstChild("Worker1")).toBeNil()
	expect(workers["1"]).toBe("first")
	expect(clone.Parent).toBeNil()
	data.mythlings.first.variantId = "regular"
	Display.Refresh(base, data, assets)
	local restored = assert(shrine:FindFirstChild("Worker1"))
	shrine:Destroy()
	expect(restored.Parent).toBeNil()
end)
