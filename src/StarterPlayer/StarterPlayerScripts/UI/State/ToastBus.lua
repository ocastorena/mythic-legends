--!strict
-- StarterPlayer/StarterPlayerScripts/UI/State/ToastBus
-- Event-only toast API. UI/Overlays/Toast owns rendering and animation.

local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local SubscriptionList = require(script.Parent.SubscriptionList)

local ToastBus = {}

export type Notice = string | { kind: "Rival" | "Capacity", message: string } | {
	kind: "Winner",
	message: string,
	thumbnail: string?,
	element: Types.Element?,
	rarity: string,
	stats: string,
}
export type Listener = (message: Notice) -> ()

local listeners: SubscriptionList.Channel<Notice> = (SubscriptionList.new :: (
	string
) -> SubscriptionList.Channel<Notice>)("ToastBus.SubscriptionList")

function ToastBus.Subscribe(listener: Listener): () -> ()
	return listeners.Subscribe(listener)
end
function ToastBus.Show(message: Notice)
	if message == "" then
		return
	end
	listeners.Publish(message)
end

return ToastBus
