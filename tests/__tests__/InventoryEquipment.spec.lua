--!strict
-- ServerStorage/Tests/__tests__/InventoryEquipment.spec

local Client = game:GetService("StarterPlayer").StarterPlayerScripts
local Inventory = Client.UI.Screens.Inventory
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Types = require(Client.Types)
local Catalog = require(game:GetService("ReplicatedStorage").Shared.EquipmentCatalog)
local Details = require(Inventory.EquipmentDetails)
local Actions = require(Inventory.EquipmentActions)
local expect, it = JestGlobals.expect, JestGlobals.it

local starter = assert(Catalog.Resolve("wooden_sword_shield"))
local crafted = assert(Catalog.Resolve("elemental_sword_shield", "fire"))

it(
	"shows sword timing and shield capacity and only offers sale for unequipped crafted sets",
	function()
		local page = Instance.new("Frame")
		local details = Details.Create(page)
		local function text(group: string, field: string): string
			local section = assert(details.Root:FindFirstChild(group, true))
			return (section:FindFirstChild(field) :: TextLabel).Text
		end
		details.Show("starter", starter, false)
		details.Layout(true, Vector2.new(638, 200))
		expect(text("Hero", "ItemName")).toBe("Wooden Sword & Shield")
		expect(text("Stat1", "Caption")).toBe("Attack cooldown")
		expect(text("Stat1", "Value")).toBe("1s")
		expect(text("Stat2", "Caption")).toBe("Shield strength")
		expect(text("Stat2", "Value")).toBe("3 blocks")
		expect(text("Stat3", "Value")).toBe("None")
		expect(details.More.Visible).toBe(false)
		details.Show("copy", crafted, false)
		details.Layout(true, Vector2.new(638, 200))
		expect(text("Hero", "ItemName")).toBe("Vulcan Sword & Shield")
		expect(text("Stat2", "Value")).toBe("4 blocks")
		expect(text("Stat3", "Value")).toBe("Burn")
		expect(details.More.Visible).toBe(true)
		details.Show("copy", crafted, true)
		expect(details.Primary.Text).toBe("Unequip")
		expect(details.More.Visible).toBe(false)
		page:Destroy()
	end
)

it("submits one revision-bound equip or unequip for the whole set without a hand picker", function()
	local gui = Instance.new("ScreenGui")
	local page = Instance.new("Frame")
	page.Parent = gui
	local details = Details.Create(page)
	local handlers: { [GuiButton]: () -> () } = {}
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
	local data = {
		Peek = function(key: string)
			return if key == "transactionRevision" then 17 else nil
		end,
	}
	local actions = Actions.Create(
		gui,
		(data :: unknown) :: Types.LocalDataApi,
		(controller :: unknown) :: Types.InventoryControllerApi,
		details,
		function(button, handler)
			handlers[button] = handler
		end
	)
	actions.Select("copy", crafted, false)
	handlers[details.Primary]()
	expect(actions.IsOpen()).toBe(false)
	expect(#sent).toBe(1)
	local equip = sent[1]
	assert(equip.name == "EquipEquipment", "Expected one set equip request")
	expect(equip.request.expectedRevision).toBe(17)
	expect(equip.request.instanceId).toBe("copy")
	expect(equip.request.expectedDefinitionId).toBe(crafted.definitionId)
	expect(equip.request.expectedFinishId).toBe("fire")
	actions.Select("copy", crafted, true)
	handlers[details.Primary]()
	expect(#sent).toBe(2)
	local unequip = sent[2]
	assert(unequip.name == "UnequipEquipment", "Expected one set unequip request")
	expect(unequip.request.slot).toBe("PrimaryWeapon")
	expect(unequip.request.expectedInstanceId).toBe("copy")
	actions.Destroy()
	gui:Destroy()
end)
