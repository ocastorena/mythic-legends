--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/ClaimController
-- Only the local player's focused contest expands a world timer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Types = require(ReplicatedStorage.Shared.Types)

local ClaimController = {}
local lifetime = Trove.new()
local isRunning = false
local focused: Types.ClaimUpdate? = nil
local lastSample = -math.huge

function ClaimController.Init(_context: unknown) end

function ClaimController.GetFocused(): Types.ClaimUpdate?
	return focused
end

function ClaimController.Start()
	if isRunning then
		return
	end
	isRunning = true
	local player = Players.LocalPlayer
	lifetime:Connect(player.CharacterRemoving, function()
		focused = nil
	end)
	local claimEvent = ReplicatedStorage.Network.World.ClaimState
	lifetime:Connect(claimEvent.OnClientEvent, function(verb: string, rawPayload: unknown)
		if type(rawPayload) ~= "table" then
			return
		end
		local payload = rawPayload :: { [string]: unknown }
		if verb == "Claimed" then
			if focused and payload.mythlingId == focused.mythlingId then
				focused = nil
			end
			return
		end
		if verb ~= "StateUpdate" then
			return
		end
		local update = rawPayload :: Types.ClaimUpdate
		if
			type(update.sampledAt) ~= "number"
			or update.userId ~= player.UserId
			or update.character ~= player.Character
			or update.sampledAt < lastSample
		then
			return
		end
		lastSample = update.sampledAt
		focused = if update.mode == "Idle" then nil else update
	end)
end

function ClaimController.Stop()
	isRunning = false
	lifetime:Clean()
	focused = nil
	lastSample = -math.huge
end

return ClaimController
