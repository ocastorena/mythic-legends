--!strict
-- ServerStorage/Tests/__tests__/InventoryEquipmentActions.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Catalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local Shared = require(ReplicatedStorage.Shared.Types)
local Types = require(Client.Types)
local Actions = require(Client.UI.Screens.Inventory.EquipmentActions)
local Details = require(Client.UI.Screens.Inventory.EquipmentDetails)
local expect, it = JestGlobals.expect, JestGlobals.it

local crafted: Shared.EquipmentEntry =
	{ definitionId = "elemental_sword_shield", finishId = "fire" }

local function confirmSale(
	current: Shared.EquipmentEntry?,
	loadout: Shared.CombatLoadout,
	withdrawn: boolean?
): { Types.EquipmentAction }
	local gui = Instance.new("ScreenGui")
	local page = Instance.new("Frame")
	page.Parent = gui
	local state: { [string]: unknown } = {
		transactionRevision = 17,
		equipment = { selected = crafted, other = table.clone(crafted) },
		combatLoadout = { primaryWeaponInstanceId = "other" },
	}
	local data = {
		Peek = function(key: string)
			return state[key]
		end,
	}
	local sent: { Types.EquipmentAction } = {}
	local controller = {
		BindEquipmentView = function()
			return {
				Select = function() end,
				Submit = function(action: Types.EquipmentAction)
					table.insert(sent, action)
				end,
				Destroy = function() end,
			}
		end,
	}
	local handlers: { [string]: () -> () } = {}
	local available = true
	local actions = Actions.Create(
		gui,
		(data :: unknown) :: Types.LocalDataApi,
		(controller :: unknown) :: Types.InventoryControllerApi,
		Details.Create(page),
		function(button, handler)
			handlers[button.Name] = handler
		end,
		function()
			return available
		end
	)
	local gear = assert(Catalog.Resolve(crafted.definitionId, crafted.finishId))
	actions.Select("selected", gear, false)
	actions.Sell()
	expect(actions.IsOpen()).toBe(true)
	-- State can advance before the gallery has updated the highlighted copy.
	state.transactionRevision = 20
	state.equipment = { selected = current, other = table.clone(crafted) }
	state.combatLoadout = loadout
	available = not withdrawn
	handlers.ConfirmButton()
	handlers.ConfirmButton()
	actions.Destroy()
	gui:Destroy()
	return sent
end

it("sells the exact unequipped copy once after a checkpoint at the quoted price", function()
	local sent = confirmSale(table.clone(crafted), { primaryWeaponInstanceId = "other" })
	expect(#sent).toBe(1)
	local action = sent[1]
	assert(action.name == "SellEquipment", "Expected an Equipment sale")
	local request = action.request
	expect(request.expectedRevision).toBe(20)
	expect(string.match(request.requestId, "^20:.+") ~= nil).toBe(true)
	expect(request.instanceId).toBe("selected")
	expect(request.expectedDefinitionId).toBe("elemental_sword_shield")
	expect(request.expectedFinishId).toBe("fire")
	expect(request.expectedGold).toBe(50)
end)

it("rejects missing or changed gear even when an identical spare remains", function()
	expect(#confirmSale(nil, {})).toBe(0)
	expect(#confirmSale({ definitionId = "elemental_sword_shield", finishId = "water" }, {})).toBe(
		0
	)
	expect(#confirmSale({ definitionId = "elemental_sword", finishId = "fire" }, {})).toBe(0)
end)

it("rejects a copy equipped while its sale confirmation was open", function()
	expect(#confirmSale(crafted, { primaryWeaponInstanceId = "selected" })).toBe(0)
end)

it("rejects a copy withdrawn while its sale confirmation was open", function()
	expect(#confirmSale(crafted, {}, true)).toBe(0)
end)
