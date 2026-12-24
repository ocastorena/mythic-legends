--!strict
-- StarterPlayer/StarterPlayerScripts/Types
-- Client presentation and controller contracts. Authoritative payloads remain shared.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedTypes = require(ReplicatedStorage.Shared.Types)

export type ProductionStatus = SharedTypes.ProductionStatus
export type ProductionCollection = SharedTypes.ProductionCollection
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
export type StandSessionProps = {
	onPending: (boolean) -> (),
	onStatus: (ProductionStatus?) -> (),
	onAssigned: (string?) -> (),
	onCollection: (ProductionCollection?) -> (),
}
export type StandSession = {
	Open: (number) -> (),
	Close: () -> (),
	Refresh: () -> (),
	Collect: () -> (),
	Assign: (string, string?) -> (),
	Remove: (string) -> (),
	Destroy: () -> (),
}
export type StandControllerApi = {
	OnStandRequested: RBXScriptSignal,
	GetProductionStatus: (number) -> ProductionStatus?,
	Collect: (number) -> ProductionCollection?,
	Place: (number, string) -> boolean,
	Remove: (number, string) -> boolean,
	BindSession: (StandSessionProps) -> StandSession,
}
export type HudShortcuts = { inventory: InputAction, shop: InputAction }
export type ShopViewSession = {
	Open: ((SharedTypes.ShopView?) -> ()) -> (),
	Close: () -> (),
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
