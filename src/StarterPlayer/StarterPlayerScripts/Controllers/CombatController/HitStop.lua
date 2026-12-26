--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/HitStop
-- An unanswered report can ease the sword. Only an accepted impact can stop a fighter.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local tuning = runtime.hitStop
local HitFreeze = require(script.Parent.HitFreeze)
local Knockback = require(script.Parent.Knockback)
local PresentationBus = require(script.Parent.PresentationBus)

local HitStop = {}

function HitStop.WaitSeconds(ping: number): number
	return math.min(tuning.maxWaitSeconds, math.max(0, ping) + tuning.replyAllowanceSeconds)
end

-- Spend the normal clip-time budget even when the visible edge slows down.
-- If the budget ends inside this step, clip both blade and target to that instant.
function HitStop.SampleLimit(previous: number, current: number, limit: number, rate: number): number
	if rate <= 0 or rate >= 1 or current <= previous or previous >= limit then
		return limit
	end
	local remaining = limit - previous
	local spent = (current - previous) / rate
	if spent >= remaining then
		return previous + remaining * rate
	end
	return current + remaining - spent
end

-- Recover only the time actually lost to waiting. Low ping should not
-- accelerate an entire follow-through for a single slowed frame.
function HitStop.RecoveryRate(waited: number, remaining: number): number
	if remaining <= 0 or waited <= 0 then
		return 1
	end
	local lost = waited * (1 - tuning.pendingSpeed)
	return remaining / math.max(remaining / tuning.maxRecoverySpeed, remaining - lost)
end

local function hasOtherTargets(
	attacker: Model,
	reported: { [number]: Model },
	reach: number
): boolean
	-- Leave room for both players to move. This test can only postpone the
	-- animation change. The actual sweep and server checks decide every hit.
	local origin = attacker:GetPivot().Position
	local margin = reach + 2 * runtime.maxContactStepStuds
	for _, player in Players:GetPlayers() do
		local target = player.Character
		if
			target
			and target ~= attacker
			and not reported[player.UserId]
			and (target:GetPivot().Position - origin).Magnitude <= margin
		then
			return true
		end
	end
	return false
end

function HitStop.Bind(
	owner: Trove.Trove,
	track: AnimationTrack,
	sequence: number,
	reported: { [number]: Model },
	attacker: Model,
	contactEnd: number,
	recoveryEnd: number,
	reach: number
)
	local scope = owner:Extend()
	local resolved: { [number]: boolean } = {}
	local pauses: { number } = {}
	local played = 0
	local resumePosition: number? = nil
	local speed = track.Speed
	local waitUntil: number? = nil
	local easedAt: number? = nil
	local listenUntil = recoveryEnd + tuning.maxWaitSeconds

	local function releaseBlade(now: number)
		local started = easedAt
		if started and track.IsPlaying and track.Speed > 0 then
			easedAt = nil
			local remaining = (track.Length - track.TimePosition) / speed
			track:AdjustSpeed(speed * HitStop.RecoveryRate(now - started, remaining))
		end
	end

	scope:Connect(PresentationBus.GetEvent(), function(action, character, swing, userId, detail)
		if
			swing ~= sequence
			or not character
			or reported[userId] ~= character
			or resolved[userId]
		then
			return
		end
		if action == "LocalContact" then
			-- Once per swing, after the first report. Later targets cannot extend it.
			if not next(resolved) and not waitUntil and type(detail) == "number" then
				waitUntil = detail + HitStop.WaitSeconds(Players.LocalPlayer:GetNetworkPing())
			end
			return
		end
		if action ~= "SwingImpact" and action ~= "ImmuneContact" then
			return
		end
		resolved[userId] = true
		if action == "ImmuneContact" then
			-- A glance on one target cannot dismiss another pending report.
			for id in reported do
				if not resolved[id] then
					return
				end
			end
		end
		waitUntil = nil
		if action == "SwingImpact" and type(detail) == "number" and #pauses < tuning.maxPauses then
			table.insert(pauses, detail)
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
			waitUntil = nil
			if not HitFreeze.Active(attacker) then
				releaseBlade(now)
			end
			return
		end
		if HitFreeze.Active(attacker) then
			return
		end
		local deadline = waitUntil
		if deadline and now < deadline and track.IsPlaying then
			if
				not easedAt
				and (
					track.TimePosition >= contactEnd
					or not hasOtherTargets(attacker, reported, reach)
				)
			then
				easedAt = now
				track:AdjustSpeed(speed * tuning.pendingSpeed)
			end
			return
		end
		waitUntil = nil
		-- Hold snapshots the release speed. Never resume at the pending rate.
		releaseBlade(now)
		-- Separate simultaneous confirmations by one moving animation frame.
		if
			played < #pauses
			and (not track.IsPlaying or (track.TimePosition ~= resumePosition and track.Speed > 0))
		then
			if HitFreeze.Hold(scope, attacker, pauses[played + 1], nil) then
				played += 1
				resumePosition = track.TimePosition
			end
		end
	end)
	scope:Add(function()
		if track.IsPlaying and track.Speed ~= speed then
			track:AdjustSpeed(speed)
		end
	end)
end

return table.freeze(HitStop)
