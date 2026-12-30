--!strict
-- ServerStorage/Tests/__tests__/BaseOffers.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Shared = require(ReplicatedStorage.Shared.Types)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local Ui = StarterPlayer.StarterPlayerScripts.UI
local Offers = require(Ui.Screens.Base.Offers)
local expect, it = JestGlobals.expect, JestGlobals.it

-- Drive the actual picker without the authored click sound.
local clicks: { [GuiButton]: () -> () } = {}
JestGlobals.jest.mock(Ui.ButtonUtil, function()
	return {
		HookClick = function(button: GuiButton, handler: () -> ())
			clicks[button] = handler
		end,
	}
end)
local Picker = require(Ui.Screens.Base.Picker)
JestGlobals.afterAll(function()
	JestGlobals.jest.unmock(Ui.ButtonUtil)
end)

local function fixture(): Shared.BaseView
	local offers: { Shared.ShrineBuildOffer } = {}
	for id, shrine in Shrines do
		table.insert(offers, {
			shrineId = id,
			materialId = shrine.materialId,
			materialQuantity = shrine.buildMaterialQuantity,
			ownedQuantity = 24,
			canBuild = true,
		})
	end
	table.sort(offers, function(a: Shared.ShrineBuildOffer, b: Shared.ShrineBuildOffer)
		return a.shrineId < b.shrineId
	end)
	return {
		status = {
			usedShrineSlots = 1,
			unlockedShrineSlots = 2,
			maxShrineSlots = 2,
			craftingStation = { id = "station", craftingStationId = "basic_crafting_station" },
		},
		buildSlotUpgradeCount = 1,
		shrines = {
			{
				id = "first",
				shrineId = "fire_shrine",
				buildSlotId = 1,
				level = 1,
				stored = 0,
				workerCount = 0,
				yieldPerHour = 0,
			},
		},
		buildOffers = offers,
	}
end

it("lists released Shrines in element order without changing the server view", function()
	local view = fixture()
	local options = Offers.List(view)
	local expected = {
		"fire_shrine",
		"water_shrine",
		"earth_shrine",
		"air_shrine",
	}
	expect(#options).toBe(#expected)
	for index, id in expected do
		expect(options[index].shrineId).toBe(id)
		expect(options[index].materialId).toBe(Shrines[id].materialId)
		expect(options[index].materialQuantity).toBe(Shrines[id].buildMaterialQuantity)
	end
	expect(view.buildOffers[1].shrineId).toBe("air_shrine")
	expect(Offers.Selected(options, nil)).toBe(options[1])
	expect(Offers.Selected(options, "light_shrine")).toBeNil()
	expect(Offers.Selected(options, "dark_shrine")).toBeNil()
end)

it("keeps model readiness distinct from price, occupancy and an existing copy", function()
	local view = fixture()
	local fire = assert(Offers.Selected(Offers.List(view), "fire_shrine"))
	expect(fire.canBuild).toBe(true)
	for _, reason in { "InsufficientMaterials", "BaseFull" } do
		fire.materialQuantity = 153
		fire.canBuild = false
		fire.buildCode = reason
		local options = Offers.List(view)
		local selected = assert(Offers.Selected(options, "fire_shrine"))
		expect(selected.materialQuantity).toBe(153)
		expect(selected.canBuild).toBe(false)
		expect(selected.buildCode).toBe(reason)
		expect(Offers.Selected(options, "water_shrine")).toBe(options[2])
	end
end)

it("never replaces a disabled, removed or unknown selection with a different Shrine", function()
	local view = fixture()
	local water = assert(Offers.Selected(Offers.List(view), "water_shrine"))
	view.buildOffers = { water }
	table.insert(view.buildOffers, {
		shrineId = "unknown",
		materialId = "unknown",
		materialQuantity = 1,
		ownedQuantity = 1,
		canBuild = true,
	})
	local options = Offers.List(view)
	expect(#options).toBe(1)
	expect(Offers.Selected(options, nil)).toBe(water)
	expect(Offers.Selected(options, "fire_shrine")).toBeNil()
	expect(Offers.Selected(options, "earth_shrine")).toBeNil()
	expect(Offers.Selected(options, "unknown")).toBeNil()
	view.buildOffers = {}
	local refreshed = Offers.List(view)
	expect(Offers.Selected(refreshed, "water_shrine")).toBeNil()
	expect(Offers.Selected(refreshed, nil)).toBeNil()
end)

it(
	"spaces just the four ready gems and keeps a stale choice unselected until activation",
	function()
		local frame = Instance.new("Frame")
		local cancel, confirm = Instance.new("TextButton"), Instance.new("TextButton")
		cancel.Parent, confirm.Parent = frame, frame
		local options = Offers.List(fixture())
		local chosen: Shared.ShrineBuildOffer? = nil
		local row, focus = Picker.Create(
			frame,
			cancel,
			confirm,
			options,
			"light_shrine",
			function(offer)
				chosen = offer
				confirm.Selectable = offer ~= nil and offer.canBuild
			end
		)
		expect(chosen).toBeNil()
		expect(confirm.Selectable).toBe(false)
		expect(row:FindFirstChild("Light")).toBeNil()
		expect(row:FindFirstChild("Dark")).toBeNil()
		local buttons: { ImageButton } = {}
		for index, element in { "Fire", "Water", "Earth", "Air" } do
			local button = row:FindFirstChild(element) :: ImageButton
			buttons[index] = button
			expect(button.Size.X.Scale).toBe(0.25)
			expect(button.Position.X.Scale).toBe((index - 1) / 4)
			expect(button.NextSelectionDown).toBe(cancel)
			if index > 1 then
				expect(button.NextSelectionLeft).toBe(buttons[index - 1])
				expect(buttons[index - 1].NextSelectionRight).toBe(button)
			end
		end
		expect(focus()).toBe(buttons[1])
		clicks[buttons[4]]()
		expect(chosen).toBe(options[4])
		expect(confirm.NextSelectionUp).toBe(buttons[4])
		expect(buttons[4].NextSelectionDown).toBe(confirm)
		table.clear(clicks)
		frame:Destroy()
	end
)
