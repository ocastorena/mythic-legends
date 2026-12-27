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

local function fixture(unlocked: number)
	local view: Shared.BaseView = {
		status = {
			usedShrineSlots = 0,
			unlockedShrineSlots = unlocked,
			maxShrineSlots = 6,
			craftingStation = { id = "station", craftingStationId = "basic_crafting_station" },
		},
		buildSlotUpgradeCount = unlocked - 2,
		shrines = {},
		buildOffers = {},
	}
	if unlocked < 6 then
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
	for id = 1, 6 do
		cards[id] = root:FindFirstChild(`Slot{id}`) :: ImageButton
	end
	return cards, selectSlot, action
end

it("keeps each pair aligned across the bridge with D-pad up leading away from home", function()
	local cards, selectSlot, action = fixture(6)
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
	local cards, selectSlot, action = fixture(2)
	expect(cards[1].NextSelectionUp).toBe(cards[3])
	expect(cards[2].NextSelectionUp).toBe(cards[3])
	selectSlot(3)
	expect(cards[3].NextSelectionRight).toBe(action)
	for id = 4, 6 do
		expect(cards[id].Selectable).toBe(false)
		expect(cards[id].Active).toBe(false)
	end
end)
