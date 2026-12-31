--!strict
-- StarterPlayer/StarterPlayerScripts/UI/App

local Fusion = require(game:GetService("ReplicatedStorage").Packages.Fusion)

local Types = require(script.Parent.Parent.Types)
local Guide = require(script.Parent.Parent.Controllers.Guide)
local GuidePanel = require(script.Parent.Screens.GuidePanel)
local HUD = require(script.Parent:WaitForChild("Screens"):WaitForChild("HUD"))
local Hotbar = require(script.Parent:WaitForChild("Screens"):WaitForChild("Hotbar"))
local CombatActions = require(script.Parent:WaitForChild("Screens"):WaitForChild("CombatActions"))
local Inventory = require(script.Parent:WaitForChild("Screens"):WaitForChild("Inventory"))
local Shop = require(script.Parent:WaitForChild("Screens"):WaitForChild("Shop"))
local Shrine = require(script.Parent.Screens.Shrine)
local Crafting = require(script.Parent.Screens.Crafting)
local Base = require(script.Parent.Screens.Base)
local ModalBackdrop = require(script.Parent:WaitForChild("Overlays"):WaitForChild("ModalBackdrop"))
local Toast = require(script.Parent:WaitForChild("Overlays"):WaitForChild("Toast"))

export type Props = {
	guide: Guide.Session,
	crafting: Types.CraftingSession,
	selectedStation: () -> string?,
	baseMenu: Types.BaseMenuSession,
	shrineMenu: Types.ShrineMenuSession,
	selectedShrine: () -> (string?, string?),
	shortcuts: Types.HudShortcuts,
	shopView: Types.ShopViewSession,
	localData: Types.LocalDataApi,
	inventoryController: Types.InventoryControllerApi,
	hotbarController: Types.HotbarControllerApi,
	combatController: Types.CombatControllerApi,
}

local function App(scope: Fusion.Scope<typeof(Fusion)>, props: Props): { ScreenGui }
	local modalBackdrop = ModalBackdrop(scope)
	local toast, toastFrame = Toast(scope)
	local guide = GuidePanel(scope, props.guide, toastFrame)
	local inventory = Inventory(scope, props)
	local shop = Shop(scope, props)
	local base = Base(scope, props)
	local shrine = Shrine(scope, props)
	local crafting = Crafting(scope, props)
	local hotbar = Hotbar(scope, props)
	local combatActions = CombatActions(scope, props)
	local hud = HUD(scope, props)
	return {
		modalBackdrop,
		toast,
		guide,
		inventory,
		shop,
		base,
		shrine,
		crafting,
		hotbar,
		combatActions,
		hud,
	}
end

return App
