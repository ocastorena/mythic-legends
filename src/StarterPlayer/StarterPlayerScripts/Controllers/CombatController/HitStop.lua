--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/HitStop
-- Only the attack animation pauses. Character physics and combat clocks keep running.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local tuning = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).hitStop
local PresentationBus = require(script.Parent.PresentationBus)

local HitStop = {}

function HitStop.Bind(
	owner: Trove.Trove,
	track: AnimationTrack,
	sequence: number,
	reported: { [number]: Model },
	firstSeconds: number,
	contactEnd: number
)
	if firstSeconds <= 0 then
		return
	end
	local scope = owner:Extend()
	local confirmed: { [number]: boolean } = {}
	local count, played = 0, 0
	local resumeAt: number? = nil
	local resumePosition: number? = nil
	local speed = track.Speed
	local waitUntil: number? = nil
	local resolved = false

	scope:Connect(PresentationBus.GetEvent(), function(action, character, swing, userId, blocked)
		if
			(action ~= "SwingImpact" and action ~= "ImmuneContact")
			or swing ~= sequence
			or confirmed[userId]
		then
			return
		end
		-- A server-confirmed landing may reach a player outside the blade path.
		if action == "SwingImpact" and not reported[userId] then
			reported[userId] = character
		end
		if reported[userId] == character then
			confirmed[userId] = true
			resolved = true
			if action == "SwingImpact" and not blocked and count < tuning.maxPauses then
				count += 1
			end
		end
	end)
	scope:Connect(RunService.PreAnimation, function()
		if not track.IsPlaying or track.TimePosition < contactEnd or not next(reported) then
			return
		end
		local now = os.clock()
		-- Keep the blade moving while a report is in flight. Only slow the
		-- follow-through, after every possible contact has been sampled.
		if not resolved then
			if not waitUntil then
				waitUntil = now + tuning.maxWaitSeconds
				track:AdjustSpeed(speed * tuning.followThroughSpeed)
				return
			end
			if now < waitUntil then
				return
			end
			resolved = true
		end
		if waitUntil then
			waitUntil = nil
			track:AdjustSpeed(speed * tuning.recoverySpeed)
		end
		if resumeAt then
			if now >= resumeAt then
				resumeAt = nil
				resumePosition = track.TimePosition
				track:AdjustSpeed(speed * (if played < count then 1 else tuning.recoverySpeed))
			end
			return
		end
		-- Batch arrivals still need a visible frame of motion between stops.
		if played >= count or track.TimePosition == resumePosition or track.Speed <= 0 then
			return
		end
		played += 1
		resumeAt = now + (if played == 1 then firstSeconds else tuning.repeatSeconds)
		track:AdjustSpeed(0)
	end)
	scope:Add(function()
		if track.IsPlaying and track.Speed ~= speed then
			track:AdjustSpeed(speed)
		end
	end)
	scope:Connect(track.Stopped, function()
		owner:Remove(scope)
	end)
end

return table.freeze(HitStop)
