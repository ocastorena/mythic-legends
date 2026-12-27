--!strict
-- StarterPlayer/StarterPlayerScripts/Types
-- Client presentation and controller contracts. Authoritative payloads remain shared.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedTypes = require(ReplicatedStorage.Shared.Types)

export type LocalDataApi = {
	OnStateChanged: RBXScriptSignal,
	Peek: (string) -> any?,
	GetRevision: () -> number,
}
export type EquipmentAction =
	{ name: "SellEquipment", request: SharedTypes.SellEquipmentRequest }
	| { name: "EquipEquipment", request: SharedTypes.EquipEquipmentRequest }
	| { name: "UnequipEquipment", request: SharedTypes.UnequipEquipmentRequest }
export type InventoryEquipmentSession = {
	Select: (string?) -> (),
	Submit: (EquipmentAction) -> (),
	Destroy: () -> (),
}
export type MythlingAction =
	{ name: "SellMythling", request: SharedTypes.SellMythlingRequest }
	| { name: "EvolveMythling", request: SharedTypes.EvolveMythlingRequest }
export type MaterialAction =
	{ name: "SellMaterial", request: SharedTypes.SellMaterialRequest }
	| { name: "DiscardMaterial", request: SharedTypes.DiscardMaterialRequest }
export type InventoryControllerApi = {
	SubmitMaterialAction: (MaterialAction) -> SharedTypes.TransactionResult?,
	SubmitMythlingAction: (MythlingAction) -> (boolean, string),
	DeleteMythling: (string) -> boolean,
	BindEquipmentView: (
		onPending: (boolean) -> (),
		onResult: (boolean, string) -> ()
	) -> InventoryEquipmentSession,
}
export type HudShortcuts = { inventory: InputAction, shop: InputAction }
export type ShopViewSession = {
	Open: ((SharedTypes.ShopView?) -> ()) -> (),
	Buy: (SharedTypes.ShopOfferView, number, (SharedTypes.TransactionResult?) -> ()) -> boolean,
	Close: () -> (),
}
export type BaseAction = "Build" | "Unlock" | "Dismantle"
export type BaseMenuSession = {
	Open: (
		receive: (SharedTypes.BaseView?, string?) -> (),
		onResult: (SharedTypes.TransactionResult?, BaseAction, number) -> ()
	) -> (),
	Build: (shrineId: string, slot: number) -> boolean,
	Expand: () -> boolean,
	Dismantle: (slot: number) -> boolean,
	Close: () -> (),
	Destroy: () -> (),
}
export type CraftingSession = {
	Open: (
		stationId: string,
		receive: (SharedTypes.CraftingStationView?, string?) -> (),
		onResult: (string, SharedTypes.TransactionResult?) -> ()
	) -> (),
	Start: (SharedTypes.CraftingRecipeView) -> boolean,
	Cancel: (string) -> boolean,
	Collect: ({ string }) -> boolean,
	Close: () -> (),
	Destroy: () -> (),
}
export type ShrineMenuSession = {
	Open: (
		shrineInstanceId: string,
		receive: (SharedTypes.ShrineView?, string?) -> (),
		onResult: (action: string, reply: SharedTypes.TransactionResult?) -> ()
	) -> (),
	Assign: (slotId: number, workerId: string) -> boolean,
	Remove: (slotId: number, expectedWorkerId: string) -> boolean,
	Collect: (quantity: number) -> boolean,
	Upgrade: (offer: SharedTypes.ShrineUpgradeOffer) -> boolean,
	Close: () -> (),
	Destroy: () -> (),
}
export type HotbarSlotView = {
	button: ImageButton,
	icon: ImageLabel,
	label: TextLabel,
	keyLabel: TextLabel,
	ring: UIStroke,
}
export type HotbarView = {
	screenGui: ScreenGui,
	tray: Frame,
	slots: { HotbarSlotView },
}
export type HotbarControllerApi = { BindView: (HotbarView) -> () -> () }
export type GuardButtonState = "Unavailable" | "Ready" | "Pending" | "Guarding"
export type GuardButtonRenderer = (
	state: GuardButtonState,
	strength: number,
	capacity: number
) -> ()
export type CombatActionView = {
	root: Frame,
	shieldButton: ImageButton,
	setTouchEnabled: (enabled: boolean) -> (),
	setActionState: GuardButtonRenderer,
	relayout: () -> (),
}
export type CombatControllerApi = {
	BindView: (CombatActionView) -> () -> (),
}
export type ClientContext = { PlayerScripts: Instance, LocalData: LocalDataApi }
export type Controller = {
	Init: (ClientContext) -> (),
	Start: () -> (),
	Stop: () -> (),
}

return {}
