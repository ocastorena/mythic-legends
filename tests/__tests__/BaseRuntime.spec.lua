--!strict
-- ServerStorage/Tests/__tests__/BaseRuntime.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Types = require(ReplicatedStorage.Shared.Types)
local Bases = require(ReplicatedStorage.Shared.Configurations.Bases)
local Stations = require(ReplicatedStorage.Shared.Configurations.CraftingStations)
local BaseRuntime = require(ServerScriptService.Services.BaseService.BaseRuntime)
local ShrinePlacement = require(ServerScriptService.Services.BaseService.ShrinePlacement)
local WorldAccess = require(ServerScriptService.Services.BaseService.WorldAccessUtil)
local CraftingPrompt =
	require(game:GetService("StarterPlayer").StarterPlayerScripts.Controllers.CraftingPrompt)

local afterEach = JestGlobals.afterEach
local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local STATION_DEFINITION_ID = "basic_crafting_station"
local STATION_MODEL_NAME = "PB_CraftingStation_Root"
local stationDefinition = Stations[STATION_DEFINITION_ID]
local anchorPath = stationDefinition.interactionAnchorPath
local fixtureRoots: { Instance } = {}

type Slots = { [number]: { userId: number, base: Model } }
type Fixture = {
	template: Model,
	arena: BasePart,
	baseIslands: Folder,
	basesFolder: Folder,
	shrineAssets: Folder,
}

local function track<T>(instance: T): T
	table.insert(fixtureRoots, instance :: any)
	return instance
end

local function fakePlayer(userId: number): Player
	return ({ UserId = userId, DisplayName = `Player {userId}` } :: unknown) :: Player
end

local function savedBase(): Types.BaseRecord
	return {
		stands = {
			["1"] = {},
			["2"] = {},
			["3"] = {},
			["4"] = {},
		},
		buildSlotUpgrades = 0,
		shrines = {},
		craftingStation = {
			id = "station_123",
			craftingStationId = STATION_DEFINITION_ID,
		},
	}
end

local function createTemplate(stationKind: "Model" | "Folder" | "Missing"): Model
	local template = track(Instance.new("Model"))
	template.Name = "BaseLevel1"

	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Anchored = true
	floor.Size = Vector3.new(20, 2, 20)
	floor.Parent = template

	local nameSign = Instance.new("Part")
	nameSign.Name = "NameSign"
	nameSign.Anchored = true
	nameSign.Parent = template

	local surfaceGui = Instance.new("SurfaceGui")
	surfaceGui.Name = "SurfaceGui"
	surfaceGui.Parent = nameSign

	local label = Instance.new("TextLabel")
	label.Name = "Name"
	label.Parent = surfaceGui

	local spawn = Instance.new("Part")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Parent = template

	local markers = Instance.new("Folder")
	markers.Name = "ShrineSlots"
	markers.Parent = template
	for id = 1, 6 do
		local marker = Instance.new("Part")
		marker.Name = `Slot{id}`
		marker.Anchored = true
		marker.Transparency = 1
		marker.CFrame = CFrame.lookAt(Vector3.new(id * 3, -1, -12), Vector3.new(0, -1, 0))
		marker.Parent = markers
		local anchor = Instance.new("Attachment")
		anchor.Name = "ShrinePromptAttachment"
		anchor.Parent = marker
	end

	if stationKind ~= "Missing" then
		local station = Instance.new(stationKind)
		station.Name = STATION_MODEL_NAME
		station.Parent = template
		if station:IsA("Model") then
			local stationVisual = Instance.new("Part")
			stationVisual.Name = "StationVisual"
			stationVisual.Anchored = true
			stationVisual.Parent = station
		end
	end

	return template
end

local function createFixture(stationKind: "Model" | "Folder" | "Missing"): Fixture
	local arena = track(Instance.new("Part"))
	arena.Name = "Arena"
	arena.Anchored = true
	arena.Position = Vector3.new(100, 0, 0)

	local baseIslands = track(Instance.new("Folder"))
	baseIslands.Name = "BaseIslands"
	local island = Instance.new("Model")
	island.Name = "BaseIsland0"
	island.Parent = baseIslands
	local collision = Instance.new("Folder")
	collision.Name = "Collision"
	collision.Parent = island
	local grass = Instance.new("Part")
	grass.Name = "Grass"
	grass.Anchored = true
	grass.Size = Vector3.new(64, 2, 64)
	grass.Parent = collision

	local basesFolder = track(Instance.new("Folder"))
	basesFolder.Name = "Bases"

	local shrineAssets = track(Instance.new("Folder"))
	for _, element in { "Fire", "Water", "Earth" } do
		local template = Instance.new("Model")
		template.Name = `{element}ShrineLevel1`
		template.Parent = shrineAssets
		local part = Instance.new("Part")
		part.Name = element
		part.Anchored = true
		part.Parent = template
		Instance.new("ParticleEmitter").Parent = part
	end

	return {
		template = createTemplate(stationKind),
		arena = arena,
		baseIslands = baseIslands,
		basesFolder = basesFolder,
		shrineAssets = shrineAssets,
	}
end

local function spawn(
	player: Player,
	slots: Slots,
	fixture: Fixture,
	baseRecord: Types.BaseRecord
): (boolean, string?)
	return BaseRuntime.SpawnBaseFor(
		player,
		slots,
		1,
		fixture.template,
		baseRecord,
		fixture.arena,
		fixture.baseIslands,
		fixture.basesFolder,
		fixture.shrineAssets
	)
end

local function getSlot(base: Model, id: number): BasePart
	local folder = assert(base:FindFirstChild("ShrineSlots"), "Expected ShrineSlots folder")
	local slot = folder:FindFirstChild(`Slot{id}`)
	assert(slot and slot:IsA("BasePart"), "Expected a permanent Shrine marker")
	return slot
end

local function addBiomes(assets: Folder): Folder
	local biomes = Instance.new("Folder")
	biomes.Name = "Biomes"
	biomes.Parent = assets
	for _, id in { "fire_shrine", "water_shrine" } do
		local model = Instance.new("Model")
		model.Name = id
		model.Parent = biomes
		local scenery = Instance.new("Part")
		scenery.Name = id
		scenery.Anchored = true
		scenery.CanCollide = false
		scenery.Parent = model
	end
	return biomes
end

local function getStation(base: Model): Model
	local station = base:FindFirstChild(STATION_MODEL_NAME)
	assert(station and station:IsA("Model"), "Expected the spawned Crafting Station model")
	return station
end

local function addStationMesh(fixture: Fixture): BasePart
	local model = Instance.new("Model")
	model.Name = anchorPath[1]
	model.Parent = getStation(fixture.template)
	local mesh = Instance.new("Part")
	mesh.Name = anchorPath[2]
	mesh.Anchored = true
	mesh.Parent = model
	return mesh
end

local function getStationAnchor(station: Model): Attachment
	local anchor = WorldAccess.ResolveAnchor(station, anchorPath)
	assert(anchor and anchor:IsA("Attachment"), "Expected one usable station attachment")
	return anchor
end

local function expectNoSpawn(slots: Slots, basesFolder: Folder)
	expect(slots[1]).toBeNil()
	expect(#basesFolder:GetChildren()).toBe(0)
end

afterEach(function()
	for _, instance in fixtureRoots do
		instance:Destroy()
	end
	table.clear(fixtureRoots)
end)

describe("BaseRuntime", function()
	it("adds a missing workbench attachment to the spawned copy only", function()
		local fixture = createFixture("Model")
		local mesh = addStationMesh(fixture)
		local light = Instance.new("Attachment")
		light.Name = "ForgeLight"
		light.Parent = mesh
		local slots: Slots = {}
		expect((spawn(fakePlayer(42), slots, fixture, savedBase()))).toBe(true)
		local station = getStation(slots[1].base)
		local anchor = getStationAnchor(station)
		expect(anchor.Position).toBe(stationDefinition.promptPosition)
		expect(mesh:FindFirstChild(anchor.Name)).toBeNil()
		expect(station:FindFirstChild("ForgeLight", true) ~= nil).toBe(true)
		expect(CraftingPrompt.Station(anchor, fixture.basesFolder, 42)).toBe(station)
	end)

	it("preserves an authored crafting attachment including its local transform", function()
		local fixture = createFixture("Model")
		local authored = Instance.new("Attachment")
		authored.Name = anchorPath[#anchorPath]
		authored.CFrame = CFrame.new(1, 2, 3) * CFrame.Angles(0, math.pi / 2, 0)
		authored.Parent = addStationMesh(fixture)
		local slots: Slots = {}
		expect((spawn(fakePlayer(42), slots, fixture, savedBase()))).toBe(true)
		local anchor = getStationAnchor(getStation(slots[1].base))
		expect(anchor).never.toBe(authored)
		expect((anchor.Position - authored.Position).Magnitude < 0.001).toBe(true)
		expect(anchor.CFrame.LookVector:Dot(authored.CFrame.LookVector) > 0.999).toBe(true)
	end)

	it("binds only the owner's station and its exact prompt path inside runtime Bases", function()
		local fixture = createFixture("Model")
		addStationMesh(fixture)
		local slots: Slots = {}
		expect((spawn(fakePlayer(42), slots, fixture, savedBase()))).toBe(true)
		local base = slots[1].base
		local station = getStation(base)
		local anchor = getStationAnchor(station)
		local bases = fixture.basesFolder
		expect(CraftingPrompt.Station(anchor, bases, 42)).toBe(station)
		expect(CraftingPrompt.Station(anchor, bases, 43)).toBeNil()
		expect(CraftingPrompt.Station(anchor, fixture.baseIslands, 42)).toBeNil()
		expect(CraftingPrompt.Station(station, bases, 42)).toBeNil()
		local misplaced = anchor:Clone()
		misplaced.Parent = getSlot(base, 1)
		expect(CraftingPrompt.Station(misplaced, bases, 42)).toBeNil()
		local mesh = assert(anchor.Parent, "Missing station mesh")
		for _, node in { anchor, mesh, station } do
			local name = node.Name
			node.Name = "Unrelated"
			expect(CraftingPrompt.Station(anchor, bases, 42)).toBeNil()
			node.Name = name
		end
		station.Parent = fixture.basesFolder
		expect(CraftingPrompt.Station(anchor, bases, 42)).toBeNil()
	end)

	it("refreshes capacity after construction without changing the permanent Station", function()
		local fixture = createFixture("Model")
		local player = fakePlayer(42)
		local slots: Slots = {}
		local record = savedBase()
		expect((spawn(player, slots, fixture, record))).toBe(true)
		local base = slots[1].base
		record.shrines = {
			built = { id = "built", shrineId = "fire_shrine", buildSlotId = 1, level = 1 },
		}
		expect(BaseRuntime.RefreshCapacity(base, record, fixture.shrineAssets)).toBe(true)
		expect(base:GetAttribute("UsedShrineSlots")).toBe(1)
		expect(base:GetAttribute("UnlockedShrineSlots")).toBe(2)
		expect(getStation(base):GetAttribute("StationInstanceId")).toBe("station_123")
		record.buildSlotUpgrades = -1
		expect(BaseRuntime.RefreshCapacity(base, record)).toBe(false)
		expect(base:GetAttribute("UsedShrineSlots")).toBe(1)
	end)

	it(
		"shows the two starting pads, restores a selected slot, and keeps its effects on upgrade",
		function()
			local fixture = createFixture("Model")
			local slots: Slots = {}
			local player = fakePlayer(45)
			local record = savedBase()
			local saved = { id = "saved", shrineId = "fire_shrine", buildSlotId = 2, level = 1 }
			record.shrines = { saved = saved }
			expect((spawn(player, slots, fixture, record))).toBe(true)
			local base = slots[1].base
			local first, selected = getSlot(base, 1), getSlot(base, 2)
			expect(first:FindFirstChild("Foundation") ~= nil).toBe(true)
			expect(first:FindFirstChild("Shrine")).toBeNil()
			expect(getSlot(base, 3):FindFirstChild("Foundation")).toBeNil()
			local model = selected:FindFirstChild("Shrine")
			assert(model and model:IsA("Model"), "Expected the restored Fire Shrine")
			local offset = selected.CFrame:ToObjectSpace(model:GetPivot())
			expect(
				(offset.Position - Vector3.yAxis * Bases.foundationHeightStuds).Magnitude < 0.001
			).toBe(true)
			expect(offset.LookVector.Z < -0.999).toBe(true)
			expect(model:FindFirstChildWhichIsA("ParticleEmitter", true) ~= nil).toBe(true)
			expect(selected:GetAttribute("ShrineInstanceId")).toBe("saved")
			expect(selected:GetAttribute("ShrineDefinitionId")).toBe("fire_shrine")
			saved.level = 2
			record.buildSlotUpgrades = 1
			expect(BaseRuntime.RefreshCapacity(base, record, fixture.shrineAssets)).toBe(true)
			expect(selected:FindFirstChild("Shrine")).toBe(model)
			expect(selected:GetAttribute("ShrineLevel")).toBe(2)
			expect(getSlot(base, 3):FindFirstChild("Foundation") ~= nil).toBe(true)
			expect(getSlot(base, 4):FindFirstChild("Foundation")).toBeNil()
			expect((BaseRuntime.RemoveBaseFor(player, slots))).toBe(true)
			expect(model.Parent).toBeNil()
			expect((spawn(player, slots, fixture, record))).toBe(true)
			local restored = getSlot(slots[1].base, 2)
			expect(restored:GetAttribute("ShrineLevel")).toBe(2)
			expect(restored:FindFirstChild("Shrine") ~= nil).toBe(true)
		end
	)

	it(
		"refreshes duplicate and unrendered Shrines without replacing anchors or other copies",
		function()
			local f = createFixture("Model")
			local slots: Slots = {}
			local record = savedBase()
			record.buildSlotUpgrades = 4
			expect((spawn(fakePlayer(14), slots, f, record))).toBe(true)
			local base = slots[1].base
			local first, last = getSlot(base, 1), getSlot(base, 6)
			local anchor = assert(
				first:FindFirstChild("ShrinePromptAttachment"),
				"Expected permanent prompt anchor"
			)
			local shrines: { [string]: Types.ShrineRecord } = {
				a = { id = "a", shrineId = "fire_shrine", buildSlotId = 1, level = 1 },
				b = { id = "b", shrineId = "fire_shrine", buildSlotId = 6, level = 3 },
				c = { id = "c", shrineId = "air_shrine", buildSlotId = 4, level = 1 },
			}
			record.shrines = shrines
			expect(BaseRuntime.RefreshCapacity(base, record, f.shrineAssets)).toBe(true)
			local original = assert(first:FindFirstChild("Shrine"), "Expected first Fire Shrine")
			local other = assert(last:FindFirstChild("Shrine"), "Expected second Fire Shrine")
			expect(getSlot(base, 4):GetAttribute("ShrineInstanceId")).toBe("c")
			expect(getSlot(base, 4):FindFirstChild("Shrine")).toBeNil()
			shrines.a = nil
			expect(BaseRuntime.RefreshCapacity(base, record, f.shrineAssets)).toBe(true)
			expect(original.Parent).toBeNil()
			expect(first:GetAttribute("ShrineInstanceId")).toBeNil()
			expect(first:FindFirstChild("Foundation") ~= nil).toBe(true)
			expect(first:FindFirstChild("ShrinePromptAttachment")).toBe(anchor)
			expect(last:FindFirstChild("Shrine")).toBe(other)
			expect(base:GetAttribute("UsedShrineSlots")).toBe(2)
			expect(base:GetAttribute("UnlockedShrineSlots")).toBe(6)
		end
	)

	it("aligns each biome with its island and replaces only the changed slot", function()
		local fixture = createFixture("Model")
		addBiomes(fixture.shrineAssets)
		local slots: Slots = {}
		local record = savedBase()
		local shrines: { [string]: Types.ShrineRecord } = {
			a = { id = "a", shrineId = "fire_shrine", buildSlotId = 1, level = 1 },
			b = { id = "b", shrineId = "fire_shrine", buildSlotId = 2, level = 1 },
		}
		record.shrines = shrines
		expect((spawn(fakePlayer(42), slots, fixture, record))).toBe(true)
		local base = slots[1].base
		local first, second = getSlot(base, 1), getSlot(base, 2)
		local fire = first:FindFirstChild("Biome")
		assert(fire and fire:IsA("Model"), "Expected Fire scenery on the first island")
		local other = assert(second:FindFirstChild("Biome"))
		expect(fire:FindFirstChild("fire_shrine")).never.toBeNil()
		expect(other).never.toBe(fire)
		local offset = first.CFrame:ToObjectSpace(fire:GetPivot())
		expect(offset.Position.Magnitude < 0.001).toBe(true)
		expect(offset.LookVector.Z < -0.999).toBe(true)
		expect(offset.UpVector.Y > 0.999).toBe(true)

		shrines.a = nil
		shrines.c = { id = "c", shrineId = "water_shrine", buildSlotId = 1, level = 1 }
		shrines.b.level = 2
		expect(BaseRuntime.RefreshCapacity(base, record, fixture.shrineAssets)).toBe(true)
		local water = assert(first:FindFirstChild("Biome"))
		expect(water:FindFirstChild("water_shrine")).never.toBeNil()
		expect(fire.Parent).toBeNil()
		expect(second:FindFirstChild("Biome")).toBe(other)

		shrines.c = nil
		expect(BaseRuntime.RefreshCapacity(base, record, fixture.shrineAssets)).toBe(true)
		expect(water.Parent).toBeNil()
		expect(first:FindFirstChild("Biome")).toBeNil()
		expect(first:FindFirstChild("Foundation")).never.toBeNil()
		expect(second:FindFirstChild("Biome")).toBe(other)
	end)

	it("ignores unusable biome art and can add it later without restarting the Shrine", function()
		local fixture = createFixture("Model")
		local biomes = addBiomes(fixture.shrineAssets)
		local id = "fire_shrine"
		local model = assert(biomes:FindFirstChild(id))
		local part = assert(model:FindFirstChildWhichIsA("BasePart"))
		part.Anchored = false
		expect(ShrinePlacement.CanBuild(fixture.template, fixture.shrineAssets, id, 1)).toBe(true)
		local slots: Slots = {}
		local record = savedBase()
		record.shrines = { a = { id = "a", shrineId = id, buildSlotId = 1, level = 1 } }
		expect((spawn(fakePlayer(42), slots, fixture, record))).toBe(true)
		local base = slots[1].base
		local first = getSlot(base, 1)
		local shrine = assert(first:FindFirstChild("Shrine"))
		expect(first:FindFirstChild("Biome")).toBeNil()
		part.Anchored = true
		expect(BaseRuntime.RefreshCapacity(base, record, fixture.shrineAssets)).toBe(true)
		expect(first:FindFirstChild("Biome")).never.toBeNil()
		expect(first:FindFirstChild("Shrine")).toBe(shrine)
		expect(getSlot(base, 2):FindFirstChild("Biome")).toBeNil()
	end)

	it("restores Water, Fire and Earth and keeps other Shrines when Fire is dismantled", function()
		local fixture = createFixture("Model")
		local slots: Slots = {}
		local record = savedBase()
		record.buildSlotUpgrades = 1
		record.shrines = {
			water = { id = "water", shrineId = "water_shrine", buildSlotId = 1, level = 3 },
			fire = { id = "fire", shrineId = "fire_shrine", buildSlotId = 2, level = 1 },
			earth = { id = "earth", shrineId = "earth_shrine", buildSlotId = 3, level = 2 },
		}
		expect((spawn(fakePlayer(47), slots, fixture, record))).toBe(true)
		local base = slots[1].base
		local first, second, third = getSlot(base, 1), getSlot(base, 2), getSlot(base, 3)
		local water = assert(first:FindFirstChild("Shrine"))
		local fire = assert(second:FindFirstChild("Shrine"))
		local earth = assert(third:FindFirstChild("Shrine"))
		expect(first:GetAttribute("ShrineDefinitionId")).toBe("water_shrine")
		expect(first:GetAttribute("ShrineLevel")).toBe(3)
		expect(third:GetAttribute("ShrineDefinitionId")).toBe("earth_shrine")
		expect(third:GetAttribute("ShrineLevel")).toBe(2)
		expect(water:FindFirstChild("Water") ~= nil).toBe(true)
		expect(fire:FindFirstChild("Fire") ~= nil).toBe(true)
		expect(earth:FindFirstChild("Earth") ~= nil).toBe(true)
		local effect = assert(water:FindFirstChildWhichIsA("ParticleEmitter", true))
		assert(record.shrines).fire = nil
		expect(BaseRuntime.RefreshCapacity(base, record, fixture.shrineAssets)).toBe(true)
		expect(second:FindFirstChild("Shrine")).toBeNil()
		expect(first:FindFirstChild("Shrine")).toBe(water)
		expect(third:FindFirstChild("Shrine")).toBe(earth)
		expect(effect:IsDescendantOf(water)).toBe(true)
	end)

	it("requires usable art and an anchored, unambiguous destination for construction", function()
		local f = createFixture("Model")
		local slot = getSlot(f.template, 2)
		local function ready(): boolean
			return ShrinePlacement.CanBuild(f.template, f.shrineAssets, "fire_shrine", 2)
		end
		expect(ready()).toBe(true)
		expect(ShrinePlacement.CanBuild(f.template, f.shrineAssets, "water_shrine", 2)).toBe(true)
		expect(ShrinePlacement.CanBuild(f.template, f.shrineAssets, "earth_shrine", 2)).toBe(true)
		assert(f.shrineAssets:FindFirstChild("WaterShrineLevel1")):Destroy()
		expect(ShrinePlacement.CanBuild(f.template, f.shrineAssets, "water_shrine", 2)).toBe(false)
		expect(ready()).toBe(true)
		expect(ShrinePlacement.CanBuild(f.template, nil, "fire_shrine", 2)).toBe(false)
		expect(ShrinePlacement.CanBuild(f.template, f.shrineAssets, "air_shrine", 2)).toBe(false)
		slot.Anchored = false
		expect(ready()).toBe(false)
		slot.Anchored = true
		local duplicate = slot:Clone()
		duplicate.Parent = slot.Parent
		expect(ready()).toBe(false)
		duplicate:Destroy()
		local art =
			assert(f.shrineAssets:FindFirstChild("FireShrineLevel1"), "Expected Fire template")
		art.Archivable = false
		expect(ready()).toBe(false)
		art.Archivable = true
		expect(ready()).toBe(true)
		assert(slot:FindFirstChild("ShrinePromptAttachment"), "Missing slot anchor"):Destroy()
		expect(ready()).toBe(false)
	end)

	it(
		"spawns without prototype stands and counts only built Shrines despite legacy save records",
		function()
			local fixture = createFixture("Model")
			local player = fakePlayer(42)
			local slots: Slots = {}

			local spawned, spawnError = spawn(player, slots, fixture, savedBase())

			expect(spawned).toBe(true)
			expect(spawnError).toBeNil()
			local base = slots[1].base
			expect(base.Parent).toBe(fixture.basesFolder)
			expect(base:GetAttribute("UsedShrineSlots")).toBe(0)
			expect(base:GetAttribute("UnlockedShrineSlots")).toBe(2)
			expect(base:GetAttribute("MaxShrineSlots")).toBe(6)

			local station = getStation(base)
			expect(station:GetAttribute("StationInstanceId")).toBe("station_123")
			expect(station:GetAttribute("StationDefinitionId")).toBe(STATION_DEFINITION_ID)
			expect(station:GetAttribute("OwnerId")).toBe(player.UserId)

			expect(base:FindFirstChild("Stands")).toBeNil()
			expect(getSlot(base, 1):FindFirstChild("Foundation")).never.toBeNil()
		end
	)

	it("keeps the saved Station identity after removing and respawning the runtime Base", function()
		local fixture = createFixture("Model")
		local player = fakePlayer(57)
		local slots: Slots = {}
		local baseRecord = savedBase()

		expect((spawn(player, slots, fixture, baseRecord))).toBe(true)
		local firstStation = getStation(slots[1].base)
		local firstInstanceId = firstStation:GetAttribute("StationInstanceId")
		local firstDefinitionId = firstStation:GetAttribute("StationDefinitionId")

		local removed, removeError = BaseRuntime.RemoveBaseFor(player, slots)
		expect(removed).toBe(true)
		expect(removeError).toBeNil()
		expectNoSpawn(slots, fixture.basesFolder)

		expect((spawn(player, slots, fixture, baseRecord))).toBe(true)
		local secondStation = getStation(slots[1].base)
		expect(secondStation:GetAttribute("StationInstanceId")).toBe(firstInstanceId)
		expect(secondStation:GetAttribute("StationDefinitionId")).toBe(firstDefinitionId)
	end)

	it("rejects missing or invalid saved Base state without allocating a runtime slot", function()
		local fixture = createFixture("Model")
		local player = fakePlayer(71)
		local slots: Slots = {}

		local missing = (nil :: unknown) :: Types.BaseRecord
		expect((spawn(player, slots, fixture, missing))).toBe(false)
		expectNoSpawn(slots, fixture.basesFolder)

		local invalid = savedBase()
		invalid.craftingStation = {
			id = "",
			craftingStationId = STATION_DEFINITION_ID,
		}
		expect((spawn(player, slots, fixture, invalid))).toBe(false)
		expectNoSpawn(slots, fixture.basesFolder)
	end)

	it(
		"rejects missing or invalid Station assets without leaving a slot or orphaned Base",
		function()
			local player = fakePlayer(88)

			for _, stationKind in { "Missing", "Folder" } do
				local fixture = createFixture(stationKind :: "Missing" | "Folder")
				local slots: Slots = {}

				expect((spawn(player, slots, fixture, savedBase()))).toBe(false)
				expectNoSpawn(slots, fixture.basesFolder)
			end
		end
	)
end)
