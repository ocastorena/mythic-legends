--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/NotificationController

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(script.Parent.Parent.Types)
local Mythlings = require(ReplicatedStorage.Shared.Configurations.Mythlings)
local Forms = require(ReplicatedStorage.Shared.Configurations.MythlingForms)
local Trove = require(ReplicatedStorage.Packages.Trove)
local ToastBus =
	require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("State"):WaitForChild("ToastBus"))

local NotificationController = {}

type CaptureResult = {
	typeId: string,
	variantId: string?,
	winnerUserId: number,
	winnerName: string?,
	level: number?,
	xp: number?,
}

local isInitialized = false
local lifetime = Trove.new()
local isRunning = false
local spawnEvent: RemoteEvent

local function showCapture(result: CaptureResult)
	local form = Mythlings[result.typeId]
	if not form or type(result.winnerUserId) ~= "number" then
		return
	end
	if result.winnerUserId == Players.LocalPlayer.UserId then
		local variant = result.variantId and form.variants[result.variantId]
		local definition = Forms[result.typeId]
		local stats = form.rarity
		if type(result.level) == "number" and type(result.xp) == "number" then
			stats = `{stats}  ·  Level {result.level}  ·  {result.xp} XP`
		end
		ToastBus.Show({
			kind = "Winner",
			message = `You caught {form.displayName}!`,
			thumbnail = if variant then variant.thumbnail else nil,
			rarity = form.rarity,
			element = if definition then definition.element else nil,
			stats = stats,
		})
	elseif result.winnerName then
		ToastBus.Show({
			kind = "Rival",
			message = `{result.winnerName} caught {form.displayName}`,
		})
	end
end

function NotificationController.Init(_context: Types.ClientContext)
	if isInitialized then
		return
	end
	isInitialized = true
	spawnEvent = ReplicatedStorage:WaitForChild("Network")
		:WaitForChild("World")
		:WaitForChild("Spawned") :: RemoteEvent
end

function NotificationController.Start()
	assert(isInitialized, "[NotificationController] Init must run before Start")
	if isRunning then
		return
	end

	isRunning = true
	lifetime:Connect(spawnEvent.OnClientEvent, function(eventName: unknown, rawPayload: unknown)
		if eventName ~= "CaptureResult" or type(rawPayload) ~= "table" then
			return
		end
		showCapture(rawPayload :: CaptureResult)
	end)
end

function NotificationController.Stop()
	isRunning = false
	lifetime:Clean()
end

return NotificationController
