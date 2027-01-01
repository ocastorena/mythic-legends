--!strict
-- ServerStorage/Tests/__tests__/InventoryMythlingActions.spec

local Client = game:GetService("StarterPlayer").StarterPlayerScripts
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Shared = require(game:GetService("ReplicatedStorage").Shared.Types)
local Types = require(Client.Types)
local Actions = require(Client.UI.Screens.Inventory.MythlingActions)
local Panel = require(Client.UI.Components.Panel)
local expect, it = JestGlobals.expect, JestGlobals.it

-- The disposable test place has no authored click sound.
JestGlobals.jest.mock(Client.UI.ButtonUtil, function()
	return { HookClick = function() end }
end)
local Mythlings = require(Client.UI.Screens.Inventory.Mythlings)
JestGlobals.afterAll(function()
	JestGlobals.jest.unmock(Client.UI.ButtonUtil)
end)

it("hides unreleased cards, actions and Info hints while keeping XP and selling", function()
	local gui = Instance.new("ScreenGui")
	local panel = Panel.Create({ parent = gui, title = "Inventory", tabs = { "Mythlings" } })
	local tab = panel.Tabs.Mythlings
	local scale = Instance.new("UIScale")
	scale.Parent = panel.Card
	local available = { mythling_0001 = true, mythling_0002 = false }
	local state: { [string]: unknown } = {
		availableMythlingForms = available,
		mythlings = {
			ready = {
				typeId = "mythling_0001",
				variantId = "regular",
				claimedAt = 1,
				level = 30,
				xp = 42,
			},
			hidden = {
				typeId = "mythling_0003",
				variantId = "regular",
				claimedAt = 2,
				level = 40,
				xp = 0,
			},
		},
	}
	local data = {
		Peek = function(key: string)
			return state[key]
		end,
	}
	local view = Mythlings.Create(
		panel,
		gui,
		scale,
		(data :: unknown) :: Types.LocalDataApi,
		({} :: unknown) :: Types.InventoryControllerApi
	)
	view.Refresh(true)
	view.SetActive(true, true)
	local cells = assert(view.Root:FindFirstChild("Cells", true))
	local details = view.Root:FindFirstChild("MythlingInfo", true) :: Frame
	local evolve = details:FindFirstChild("Evolve", true) :: TextButton
	local info = details:FindFirstChild("Body", true) :: TextLabel
	expect(cells:FindFirstChild("hidden")).toBeNil()
	expect(tab.NextSelectionDown).toBe(assert(cells:FindFirstChild("ready")))
	expect(evolve.Visible).toBe(false)
	expect(evolve.Selectable).toBe(false)
	expect(info.Text).never.toContain("Evolves")
	expect((details:FindFirstChild("XP", true) :: TextLabel).Text).toBe("42 / 3600 XP")
	expect((details:FindFirstChild("Note", true) :: TextLabel).Text).toContain("Level 31 yield")
	expect((details:FindFirstChild("MoreButton", true) :: TextButton).Visible).toBe(true)
	available.mythling_0002 = true
	view.Refresh(false)
	expect(evolve.Visible).toBe(true)
	expect(evolve.Selectable).toBe(true)
	expect(info.Text).toContain("Evolves at level 30")
	state.availableMythlingForms = nil
	view.Refresh(false)
	expect(cells:FindFirstChild("ready")).toBeNil()
	expect(tab.NextSelectionDown).toBe(tab)
	expect(details.Visible).toBe(false)
	gui:Destroy()
end)

local function fixture(kind: "Sell" | "Evolve", targetEnabled: boolean?)
	local root = Instance.new("Folder")
	local gui = Instance.new("ScreenGui")
	gui.Parent = root
	local source = Instance.new("TextButton")
	source.Parent = gui
	local entry: Shared.MythlingEntry = {
		typeId = "mythling_0001",
		variantId = "regular",
		claimedAt = 0,
		level = 30,
		xp = 42,
	}
	local slots: { [string]: number } = {}
	if kind == "Evolve" then
		slots.selected = 1
	end
	local state = {
		transactionRevision = 17,
		availableMythlingForms = { mythling_0001 = true, mythling_0002 = targetEnabled ~= false },
		mythlings = { selected = entry, other = table.clone(entry) },
		mythlingShrineSlots = slots,
	}
	local data = {
		Peek = function(key: string)
			return (state :: { [string]: unknown })[key]
		end,
	}
	local sent: { Types.MythlingAction } = {}
	local controller = {
		SubmitMythlingAction = function(action: Types.MythlingAction)
			table.insert(sent, action)
			return true, ""
		end,
	}
	local handlers: { [string]: () -> () } = {}
	local actions = Actions.Create(
		gui,
		(data :: unknown) :: Types.LocalDataApi,
		(controller :: unknown) :: Types.InventoryControllerApi,
		function(button, handler)
			handlers[button.Name] = handler
		end
	)

	actions.Show(kind, "selected", entry, slots.selected ~= nil, source)
	local function refreshPreview()
		actions.Refresh()
		return (gui:FindFirstChild("Body", true) :: TextLabel).Text
	end
	local function confirmTwice()
		handlers.ConfirmButton()
		handlers.ConfirmButton()
		root:Destroy()
		return sent
	end
	return state, confirmTwice, handlers.CancelButton, refreshPreview, actions.Root
end

local function onlyAction(sent: { Types.MythlingAction }, revision: number): Types.MythlingAction
	expect(#sent).toBe(1)
	local request = sent[1].request
	expect(request.expectedRevision).toBe(revision)
	expect(string.match(request.requestId, "^%d+:")).toBe(`{revision}:`)
	expect(request.workerId).toBe("selected")
	expect(request.expectedFormId).toBe("mythling_0001")
	return sent[1]
end

it("sells only the quoted copy using the revision at confirmation", function()
	local state, confirm = fixture("Sell", false)
	state.transactionRevision = 20
	local action = onlyAction(confirm(), 20)
	assert(action.name == "SellMythling", "Expected a Mythling sale")
	expect(action.request.expectedGoldValue).toBe(25)
end)

it("never opens a preview for an unavailable evolution", function()
	local _, confirm, _, _, modal = fixture("Evolve", false)
	expect(modal.Visible).toBe(false)
	expect(#confirm()).toBe(0)
end)

it("dismisses a preview if its target becomes unavailable", function()
	local state, confirm, _, refresh, modal = fixture("Evolve")
	expect(modal.Visible).toBe(true)
	state.availableMythlingForms.mythling_0002 = false
	refresh()
	expect(modal.Visible).toBe(false)
	expect(#confirm()).toBe(0)
end)

it("rechecks the target on confirmation even before a refresh", function()
	local state, confirm = fixture("Evolve")
	state.availableMythlingForms.mythling_0002 = false
	expect(#confirm()).toBe(0)
end)

it("allows an assigned Mythling to earn XP across checkpoints before evolving", function()
	local state, confirm, _, refresh = fixture("Evolve")
	state.transactionRevision = 19
	state.mythlings.selected.xp = 102
	local preview = refresh()
	expect(preview).toContain("15.48/hr → 23.22/hr")
	expect(preview).toContain("Keep level 30 and 102 XP.")
	local action = onlyAction(confirm(), 19)
	assert(action.name == "EvolveMythling", "Expected a Mythling evolution")
	expect(action.request.expectedTargetFormId).toBe("mythling_0002")
end)

it("refreshes both Yield rates when a working Mythling levels up during confirmation", function()
	local state, confirm, _, refresh = fixture("Evolve")
	state.transactionRevision += 1
	state.mythlings.selected.level = 31
	state.mythlings.selected.xp = 3
	local preview = refresh()
	expect(preview).toContain("15.6/hr → 23.4/hr")
	expect(preview).toContain("Keep level 31 and 3 XP.")
	onlyAction(confirm(), 18)
end)

it("blocks a sale when the selected copy has been assigned", function()
	local state, confirm = fixture("Sell")
	state.transactionRevision += 1
	state.mythlingShrineSlots.selected = 2
	expect(#confirm()).toBe(0)
end)

it("does not evolve a copy that no longer meets the level requirement", function()
	local state, confirm = fixture("Evolve")
	state.mythlings.selected.level = 29
	expect(#confirm()).toBe(0)
end)

for _, kind in { "Sell" :: "Sell", "Evolve" :: "Evolve" } do
	it(`rejects {kind} when the current form is no longer available`, function()
		local state, confirm = fixture(kind)
		state.availableMythlingForms.mythling_0001 = false
		expect(#confirm()).toBe(0)
	end)

	it(`rejects {kind} if the selected copy changed form`, function()
		local state, confirm = fixture(kind)
		state.transactionRevision += 1
		state.mythlings.selected.typeId = "mythling_0002"
		expect(#confirm()).toBe(0)
	end)

	it(`ignores {kind} after cancellation`, function()
		local _, confirm, cancel = fixture(kind)
		cancel()
		expect(#confirm()).toBe(0)
	end)
end
