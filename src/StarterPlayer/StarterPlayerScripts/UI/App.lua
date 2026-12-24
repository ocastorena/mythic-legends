--!strict
-- StarterPlayer/StarterPlayerScripts/UI/App

local Fusion = require(game:GetService("ReplicatedStorage").Packages.Fusion)

local Types = require(script.Parent.Parent.Types)
local HUD = require(script.Parent:WaitForChild("Screens"):WaitForChild("HUD"))
local Hotbar = require(script.Parent:WaitForChild("Screens"):WaitForChild("Hotbar"))
local CombatActions = require(script.Parent:WaitForChild("Screens"):WaitForChild("CombatActions"))
local Inventory = require(script.Parent:WaitForChild("Screens"):WaitForChild("Inventory"))
local Shop = require(script.Parent:WaitForChild("Screens"):WaitForChild("Shop"))
local Stand = require(script.Parent:WaitForChild("Screens"):WaitForChild("Stand"))
local ModalBackdrop = require(script.Parent:WaitForChild("Overlays"):WaitForChild("ModalBackdrop"))
local Toast = require(script.Parent:WaitForChild("Overlays"):WaitForChild("Toast"))

export type Props = {
	shortcuts: Types.HudShortcuts,
	shopView: Types.ShopViewSession,
	localData: Types.LocalDataApi,
	inventoryController: Types.InventoryControllerApi,
	standController: Types.StandControllerApi,
	hotbarController: Types.HotbarControllerApi,
	combatController: Types.CombatControllerApi,
}

local function App(scope: Fusion.Scope<typeof(Fusion)>, props: Props): { ScreenGui }
	local modalBackdrop = ModalBackdrop(scope)
	local toast = Toast(scope)
	local inventory = Inventory(scope, props)
	local shop = Shop(scope, props)
	local stand = Stand(scope, props)
	local hotbar = Hotbar(scope, props)
	local combatActions = CombatActions(scope, props)
	local hud = HUD(scope, props)
	return { modalBackdrop, toast, inventory, shop, stand, hotbar, combatActions, hud }
end

return App
