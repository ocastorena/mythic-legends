--!strict
-- ServerStorage/Tests/__tests__/InventoryMythlingActions.spec

local Client = game:GetService("StarterPlayer").StarterPlayerScripts
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Shared = require(game:GetService("ReplicatedStorage").Shared.Types)
local Types = require(Client.Types)
local Actions = require(Client.UI.Screens.Inventory.MythlingActions)
local expect, it = JestGlobals.expect, JestGlobals.it

it("submits one revision-bound sale for the selected Mythling on repeated confirmation", function()
	local gui = Instance.new("ScreenGui")
	local source = Instance.new("TextButton")
	source.Parent = gui
	local entry: Shared.MythlingEntry = {
		typeId = "mythling_0007",
		variantId = "regular",
		claimedAt = 0,
	}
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

	actions.Show("Sell", "selected", entry, false, source)
	handlers.ConfirmButton()
	handlers.ConfirmButton()
	gui:Destroy()

	expect(#sent).toBe(1)
	local action = sent[1]
	assert(action.name == "SellMythling", "Expected a Mythling sale")
	local request = action.request
	expect(request.expectedRevision).toBe(17)
	expect(string.match(request.requestId, "^17:.+") ~= nil).toBe(true)
	expect(request.workerId).toBe("selected")
	expect(request.expectedFormId).toBe(entry.typeId)
	expect(request.expectedGoldValue).toBe(25)
end)
