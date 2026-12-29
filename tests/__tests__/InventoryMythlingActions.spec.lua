--!strict
-- ServerStorage/Tests/__tests__/InventoryMythlingActions.spec

local Client = game:GetService("StarterPlayer").StarterPlayerScripts
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Shared = require(game:GetService("ReplicatedStorage").Shared.Types)
local Types = require(Client.Types)
local Actions = require(Client.UI.Screens.Inventory.MythlingActions)
local expect, it = JestGlobals.expect, JestGlobals.it

local function confirmTwice(
	kind: "Sell" | "Evolve",
	entry: Shared.MythlingEntry,
	assigned: boolean
): Types.MythlingAction
	local gui = Instance.new("ScreenGui")
	local source = Instance.new("TextButton")
	source.Parent = gui
	local state: { [string]: unknown } = {
		transactionRevision = 17,
		mythlings = { selected = entry, other = table.clone(entry) },
	}
	local data = {
		Peek = function(key: string)
			return state[key]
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

	actions.Show(kind, "selected", entry, assigned, source)
	handlers.ConfirmButton()
	handlers.ConfirmButton()
	gui:Destroy()

	expect(#sent).toBe(1)
	local request = sent[1].request
	expect(request.expectedRevision).toBe(17)
	expect(string.match(request.requestId, "^17:.+") ~= nil).toBe(true)
	expect(request.workerId).toBe("selected")
	expect(request.expectedFormId).toBe(entry.typeId)
	return sent[1]
end

it("submits one revision-bound sale for the selected Mythling on repeated confirmation", function()
	local action = confirmTwice("Sell", {
		typeId = "mythling_0007",
		variantId = "regular",
		claimedAt = 0,
	}, false)
	assert(action.name == "SellMythling", "Expected a Mythling sale")
	expect(action.request.expectedGoldValue).toBe(25)
end)

it("submits one revision-bound evolution for the selected assigned Mythling", function()
	local action = confirmTwice("Evolve", {
		typeId = "mythling_0001",
		variantId = "regular",
		claimedAt = 0,
		level = 6,
		xp = 42,
	}, true)
	assert(action.name == "EvolveMythling", "Expected a Mythling evolution")
	expect(action.request.expectedTargetFormId).toBe("mythling_0002")
end)
