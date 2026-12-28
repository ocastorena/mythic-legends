--!strict
-- ServerStorage/Tests/__tests__/BaseLocations.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Shared = require(ReplicatedStorage.Shared.Types)
local Ui = StarterPlayer.StarterPlayerScripts.UI
local expect, it, jest = JestGlobals.expect, JestGlobals.it, JestGlobals.jest

-- The disposable test place has no authored click sound.
jest.mock(Ui.ButtonUtil, function()
	return { HookClick = function() end }
end)
local Locations = require(Ui.Screens.Base.Locations)
local root = Instance.new("Frame")
JestGlobals.afterEach(function()
	root:ClearAllChildren()
end)
JestGlobals.afterAll(function()
	root:Destroy()
	jest.unmock(Ui.ButtonUtil)
end)

local function fixture(unlocked: number, maximum: number)
	local view: Shared.BaseView = {
		status = {
			usedShrineSlots = 0,
			unlockedShrineSlots = unlocked,
			maxShrineSlots = maximum,
			craftingStation = { id = "station", craftingStationId = "basic_crafting_station" },
		},
		buildSlotUpgradeCount = unlocked - 1,
		shrines = {},
		buildOffers = {},
	}
	if unlocked < maximum then
		view.expansion = {
			expectedUpgradeCount = view.buildSlotUpgradeCount,
			goldCost = 100,
			ownedGold = 100,
			nextUnlockedSlots = unlocked + 1,
			canPurchase = true,
		}
	end

	local tab, info, action =
		Instance.new("TextButton"), Instance.new("TextButton"), Instance.new("TextButton")
	tab.Parent, info.Parent, action.Parent = root, root, root
	info.Visible = false
	local selectSlot = Locations.Bind(root, view, tab, info, action, nil, function() end)
	local cards: { ImageButton } = {}
	for id = 1, maximum do
		cards[id] = root:FindFirstChild(`Slot{id}`) :: ImageButton
	end
	return cards, selectSlot, action, tab
end

local function expectMapSize(maximum: number)
	local map = root:FindFirstChild("Islands") :: Frame
	local branches = 0
	for _, child in map:GetChildren() do
		if child.Name == "Branch" then
			branches += 1
		end
	end
	expect(branches).toBe(maximum / 2)
	for id = maximum + 1, 6 do
		expect(root:FindFirstChild(`Slot{id}`)).toBeNil()
	end
end

it("shows one open slot and a selectable lock on a single branch", function()
	local cards, selectSlot, action, tab = fixture(1, 2)
	expectMapSize(2)
	local left, right = cards[1], cards[2]
	expect(left:FindFirstChild("Lock")).toBeNil()
	expect(right:FindFirstChild("Lock")).toBeDefined()
	expect(right.Selectable).toBe(true)
	expect(tab.NextSelectionDown).toBe(left)
	expect(left.NextSelectionRight).toBe(right)
	expect(right.NextSelectionLeft).toBe(left)
	expect(right.NextSelectionUp).toBe(tab)
	selectSlot(2)
	expect(action.NextSelectionLeft).toBe(right)
	expect(right.NextSelectionRight).toBe(action)
end)

it("keeps the second slot in focus after unlocking without adding a third", function()
	local cards, selectSlot, action = fixture(2, 2)
	expectMapSize(2)
	selectSlot(2)
	expect(cards[2]:FindFirstChild("Lock")).toBeNil()
	expect(action.NextSelectionLeft).toBe(cards[2])
end)

it("keeps an existing second pair accessible without drawing a third pair", function()
	local cards, _, _, tab = fixture(3, 4)
	expectMapSize(4)
	expect(cards[2].NextSelectionUp).toBe(cards[4])
	expect(cards[4].NextSelectionDown).toBe(cards[2])
	expect(cards[4].NextSelectionUp).toBe(tab)
end)

it("keeps each pair aligned across the bridge with D-pad up leading away from home", function()
	local cards, selectSlot, action = fixture(6, 6)
	expectMapSize(6)
	for id = 1, 5, 2 do
		local left, right = cards[id], cards[id + 1]
		expect(left.Position.X.Scale < 0.5 and right.Position.X.Scale > 0.5).toBe(true)
		expect(left.Position.Y).toBe(right.Position.Y)
		selectSlot(id)
		expect(left.NextSelectionRight).toBe(right)
		expect(right.NextSelectionLeft).toBe(left)
		selectSlot(id + 1)
		expect(right.NextSelectionRight).toBe(action)
		expect(action.NextSelectionLeft).toBe(right)
	end
	for id = 1, 4 do
		local near, far = cards[id], cards[id + 2]
		expect(near.Position.X).toBe(far.Position.X)
		expect(near.Position.Y.Scale).toBeGreaterThan(far.Position.Y.Scale)
		expect(near.NextSelectionUp).toBe(far)
		expect(far.NextSelectionDown).toBe(near)
	end
end)

it("reaches the next unlock from either side without selecting a later island", function()
	local cards, selectSlot, action = fixture(2, 6)
	expect(cards[1].NextSelectionUp).toBe(cards[3])
	expect(cards[2].NextSelectionUp).toBe(cards[3])
	selectSlot(3)
	expect(cards[3].NextSelectionRight).toBe(action)
	for id = 4, 6 do
		expect(cards[id].Selectable).toBe(false)
		expect(cards[id].Active).toBe(false)
	end
end)
