--!strict
-- ServerStorage/Tests/__tests__/InventoryEquipment.spec

local Client = game:GetService("StarterPlayer").StarterPlayerScripts
local Inventory = Client.UI.Screens.Inventory
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Types = require(Client.Types)
local Catalog = require(game:GetService("ReplicatedStorage").Shared.EquipmentCatalog)
local Toast = require(Client.UI.State.ToastBus)
local Details = require(Inventory.EquipmentDetails)
local Actions = require(Inventory.EquipmentActions)
local expect, it = JestGlobals.expect, JestGlobals.it
local Panel = require(Client.UI.Components.Panel)

-- No authored click sound is present in the disposable test place.
JestGlobals.jest.mock(Client.UI.ButtonUtil, function()
	return { HookClick = function() end }
end)
local Equipment = require(Inventory.Equipment)
JestGlobals.afterAll(function()
	JestGlobals.jest.unmock(Client.UI.ButtonUtil)
end)

local starter = assert(Catalog.Resolve("wooden_sword_shield"))
local crafted = assert(Catalog.Resolve("elemental_sword_shield", "fire"))

it("keeps hidden copies out of the gallery, selection and empty state", function()
	local gui = Instance.new("ScreenGui")
	local panel = Panel.Create({ parent = gui, title = "Inventory", tabs = { "Equipment" } })
	local tab = panel.Tabs.Equipment
	local scale = Instance.new("UIScale")
	scale.Parent = panel.Card
	local owned = {
		hidden = { definitionId = crafted.definitionId, finishId = crafted.finishId },
		wood = { definitionId = starter.definitionId },
	}
	local selected: string? = nil
	local state: { [string]: unknown } = {
		equipment = owned,
		combatLoadout = { primaryWeaponInstanceId = "hidden" },
	}
	local data = {
		Peek = function(key: string)
			return state[key]
		end,
	}
	local controller = {
		BindEquipmentView = function()
			return {
				Select = function(id: string?)
					selected = id
				end,
				Destroy = function() end,
			}
		end,
	}
	local view = Equipment.Create(
		panel,
		gui,
		scale,
		(data :: unknown) :: Types.LocalDataApi,
		(controller :: unknown) :: Types.InventoryControllerApi,
		function(id, finish)
			return id == starter.definitionId and finish == nil
		end
	)
	view.Refresh(true)
	view.SetActive(true, true)
	local cells = assert(view.Root:FindFirstChild("Cells", true))
	local details = view.Root:FindFirstChild("EquipmentInfo", true) :: Frame
	local card = assert(cells:FindFirstChild("wood"))
	expect(cells:FindFirstChild("hidden")).toBeNil()
	expect(tab.NextSelectionDown).toBe(card)
	expect(card:FindFirstChild("Equipped")).toBeNil()
	expect(selected).toBe("wood")
	expect((details:FindFirstChild("ItemName", true) :: TextLabel).Text).toBe(starter.displayName)
	expect((details:FindFirstChild("Equip", true) :: TextButton).Text).toBe("Equip")
	state.equipment = { hidden = owned.hidden }
	view.Refresh(false)
	expect(cells:FindFirstChild("hidden")).toBeNil()
	expect(tab.NextSelectionDown).toBe(tab)
	expect(selected).toBeNil()
	expect(details.Visible).toBe(false)
	expect((view.Root:FindFirstChild("Status") :: TextLabel).Visible).toBe(false)
	view.Destroy()
	gui:Destroy()
end)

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
		expect(details.Primary.Text).toBe("Equip")
		expect(details.Primary.Active).toBe(true)
		expect(details.More.Visible).toBe(true)
		expect(details.More.NextSelectionLeft).toBe(details.Primary)
		details.Show("copy", crafted, true)
		expect(details.Primary.Text).toBe("Unequip")
		expect(details.Primary.Active).toBe(true)
		expect(details.More.Visible).toBe(false)
		page:Destroy()
	end
)

local function fixture(ready: boolean)
	local gui = Instance.new("ScreenGui")
	local page = Instance.new("Frame")
	page.Parent = gui
	local details = Details.Create(page)
	local handlers: { [GuiButton]: () -> () } = {}
	local sent: { Types.EquipmentAction } = {}
	local reply: (boolean, string) -> () = function() end
	local controller = {
		BindEquipmentView = function(
			_onPending: (boolean) -> (),
			onResult: (boolean, string) -> ()
		)
			reply = onResult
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
		end,
		function()
			return ready
		end
	)
	local function selectCopy(equipped: boolean)
		details.Show("copy", crafted, equipped)
		actions.Select("copy", crafted, equipped)
	end
	selectCopy(false)
	return {
		sent = sent,
		selectCopy = selectCopy,
		activate = handlers[details.Primary],
		reply = reply,
		actions = actions,
		details = details,
		removeModels = function()
			ready = false
		end,
		destroy = function()
			actions.Destroy()
			gui:Destroy()
		end,
	}
end

it("submits one revision-bound equip or unequip for the whole set without a hand picker", function()
	local f = fixture(true)
	f.activate()
	expect(f.actions.IsOpen()).toBe(false)
	expect(#f.sent).toBe(1)
	local equip = f.sent[1]
	assert(equip.name == "EquipEquipment", "Expected one set equip request")
	expect(equip.request.expectedRevision).toBe(17)
	expect(equip.request.instanceId).toBe("copy")
	expect(equip.request.expectedDefinitionId).toBe(crafted.definitionId)
	expect(equip.request.expectedFinishId).toBe("fire")
	f.selectCopy(true)
	f.activate()
	expect(#f.sent).toBe(2)
	local unequip = f.sent[2]
	assert(unequip.name == "UnequipEquipment", "Expected one set unequip request")
	expect(unequip.request.slot).toBe("PrimaryWeapon")
	expect(unequip.request.expectedInstanceId).toBe("copy")
	f.destroy()
end)

it("rechecks readiness on activation and lets players remove a saved unavailable set", function()
	local f = fixture(true)
	f.removeModels()
	f.activate()
	expect(#f.sent).toBe(0)
	f.selectCopy(true)
	f.activate()
	expect(#f.sent).toBe(1)
	expect(f.sent[1].name).toBe("UnequipEquipment")
	f.destroy()
end)

it("explains a server readiness rejection without claiming a successful equip", function()
	local f = fixture(true)
	local messages: { Toast.Notice } = {}
	local unsubscribe = Toast.Subscribe(function(message)
		table.insert(messages, message)
	end)
	f.activate()
	f.reply(false, "EquipmentNotReady")
	unsubscribe()
	expect(messages).toEqual({ "Inventory changed. Review your equipment again." })
	expect(f.details.Primary.Text).toBe("Equip")
	f.destroy()
end)
