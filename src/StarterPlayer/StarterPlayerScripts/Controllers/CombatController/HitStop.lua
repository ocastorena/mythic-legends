--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/HitStop
-- Queue confirmed contacts on the live swing. All participants use the same hold.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local tuning = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).hitStop
local HitFreeze = require(script.Parent.HitFreeze)
local Knockback = require(script.Parent.Knockback)
local PresentationBus = require(script.Parent.PresentationBus)

local HitStop = {}

function HitStop.Bind(
	owner: Trove.Trove,
	track: AnimationTrack,
	sequence: number,
	reported: { [number]: Model },
	attacker: Model,
	contactEnd: number,
	recoveryEnd: number
)
	local scope = owner:Extend()
	local confirmed: { [number]: boolean } = {}
	-- A single arc can connect with a body and a Shield on different frames.
	local pauses: { number } = {}
	local played = 0
	local resumePosition: number? = nil
	local speed = track.Speed
	local waitUntil: number? = nil
	local resolved = false
	local listenUntil = recoveryEnd + tuning.maxWaitSeconds

	scope:Connect(PresentationBus.GetEvent(), function(action, character, swing, userId, detail)
		if
			(action ~= "SwingImpact" and action ~= "ImmuneContact")
			or swing ~= sequence
			or confirmed[userId]
		then
			return
		end
		if character and reported[userId] == character then
			confirmed[userId] = true
			resolved = true
			if
				action == "SwingImpact"
				and type(detail) == "number"
				and #pauses < tuning.maxPauses
			then
				table.insert(pauses, detail)
			end
		end
	end)
	scope:Connect(RunService.PreAnimation, function()
		-- A blade report can still be awaiting confirmation after the clip.
		-- Guard and the next attack dispose of this listener immediately.
		local now = os.clock()
		if not track.IsPlaying and now >= listenUntil and not HitFreeze.Active(attacker) then
			owner:Remove(scope)
			return
		end
		if not next(reported) then
			return
		end
		if HitFreeze.Receiving(attacker) or Knockback.Phase(attacker) then
			-- In a trade the incoming hit already froze us. Never brake its launch.
			played = #pauses
			return
		end
		if HitFreeze.Active(attacker) then
			return
		end
		-- Freeze immediately on confirmation, even mid-cut. The same track
		-- resumes blade sampling at its held position. Leave one moving frame
		-- between confirmations that arrived together.
		if
			played < #pauses
			and (not track.IsPlaying or (track.TimePosition ~= resumePosition and track.Speed > 0))
		then
			if HitFreeze.Hold(scope, attacker, pauses[played + 1], nil) then
				played += 1
				resumePosition = track.TimePosition
				return
			end
		end
		if not track.IsPlaying or track.TimePosition < contactEnd then
			return
		end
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
	end)
	scope:Add(function()
		if track.IsPlaying and track.Speed ~= speed then
			track:AdjustSpeed(speed)
		end
	end)
end

return table.freeze(HitStop)
