--!strict
-- ServerStorage/Tests/__tests__/InventoryMaterialQuantity.spec

local Client = game:GetService("StarterPlayer").StarterPlayerScripts
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Materials = require(game:GetService("ReplicatedStorage").Shared.Configurations.Materials)
local Types = require(Client.Types)
local MaterialQuantity = require(Client.UI.Screens.Inventory.MaterialQuantity)
local expect, it = JestGlobals.expect, JestGlobals.it

local function confirm(
	sale: boolean,
	change: "revision" | "quantity" | "cancel"
): { Types.MaterialAction }
	local root = Instance.new("Folder")
	local gui = Instance.new("ScreenGui")
	gui.Parent = root
	local source = Instance.new("TextButton")
	source.Parent = gui
	local entry = { total = 235 }
	local state: { [string]: unknown } = {
		transactionRevision = 17,
		materials = { fire_material = entry },
	}
	local data = {
		Peek = function(key: string)
			return state[key]
		end,
	}
	local sent: { Types.MaterialAction } = {}
	local controller = {
		SubmitMaterialAction = function(action: Types.MaterialAction)
			table.insert(sent, action)
			return {
				ok = true,
				revision = 19,
				values = {
					materialId = "fire_material",
					quantity = 117,
					goldGranted = if sale then 234 else 0,
				},
			}
		end,
	}
	local handlers: { [string]: () -> () } = {}
	local dialog = MaterialQuantity.Create(
		gui,
		(data :: unknown) :: Types.LocalDataApi,
		(controller :: unknown) :: Types.InventoryControllerApi,
		function(button, handler)
			handlers[button.Name] = handler
		end,
		function() end
	)
	dialog.Open("fire_material", sale, source)
	handlers.Half()
	if change == "revision" then
		state.transactionRevision = 18
	elseif change == "quantity" then
		entry.total = 234
	else
		handlers.Cancel()
	end
	handlers.Confirm()
	handlers.Confirm()
	root:Destroy()
	return sent
end

for _, name in { "SellMaterial", "DiscardMaterial" } do
	local sale = name == "SellMaterial"
	it(`{name} submits the selected quantity once using the latest revision`, function()
		local sent = confirm(sale, "revision")
		expect(#sent).toBe(1)
		local request = sent[1].request
		expect(sent[1].name).toBe(name)
		expect(string.match(request.requestId, "^18:.+") ~= nil).toBe(true)
		expect(request).toEqual({
			requestId = request.requestId,
			expectedRevision = 18,
			materialId = "fire_material",
			quantity = 117,
			expectedOwnedQuantity = 235,
			expectedUnitGold = if sale then Materials.fire_material.sellGold else nil,
		})
	end)

	it(`{name} requires a new confirmation when the owned total changes`, function()
		expect(#confirm(sale, "quantity")).toBe(0)
	end)

	it(`{name} ignores confirmation after cancellation`, function()
		expect(#confirm(sale, "cancel")).toBe(0)
	end)
end
