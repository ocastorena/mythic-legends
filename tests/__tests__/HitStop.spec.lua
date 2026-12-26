--!strict
-- ServerStorage/Tests/__tests__/HitStop.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local HitStop = require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.HitStop)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local Equipment = require(ReplicatedStorage.Shared.Configurations.Equipment)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
local tuning = runtime.hitStop

describe("Sword contact while waiting for confirmation", function()
	it("limits an unanswered report to one round trip plus a short allowance", function()
		expect(HitStop.WaitSeconds(0)).toBe(tuning.replyAllowanceSeconds)
		expect(HitStop.WaitSeconds(0.15)).toBeCloseTo(0.15 + tuning.replyAllowanceSeconds, 6)
		expect(HitStop.WaitSeconds(0.25) >= 0.285).toBe(true)
		expect(HitStop.WaitSeconds(1)).toBe(tuning.maxWaitSeconds)
	end)

	it("keeps the blade moving without extending any cut's sampling time", function()
		local rate = tuning.pendingSpeed
		expect(rate > 0 and rate < 1).toBe(true)
		local markers = assert(Equipment.profiles.wooden_sword.hitMarkers, "Missing opener markers")
		local windows = {
			{ markers.startSeconds, markers.endSeconds },
			{ runtime.swordChain.sweepStartSeconds, runtime.swordChain.sweepEndSeconds },
			{ runtime.swordChain.finisherStartSeconds, runtime.swordChain.finisherEndSeconds },
		}
		for _, window in windows do
			local first = window[1] + (window[2] - window[1]) * 0.31
			for _, fps in { 30, 60, 144 } do
				local previous, limit = first, window[2]
				for _ = 1, fps do
					local current = previous + runtime.swordPlaybackSpeed * rate / fps
					limit = HitStop.SampleLimit(previous, current, limit, rate)
					if current >= limit then
						break
					end
					previous = current
				end
				-- Clip the last frame at the original real-time deadline.
				expect((limit - first) / rate).toBeCloseTo(window[2] - first, 6)
			end
		end
	end)

	it("leaves full-speed sweeps, held frames and closed windows alone", function()
		expect(HitStop.SampleLimit(0.2, 0.25, 0.3, 1)).toBe(0.3)
		expect(HitStop.SampleLimit(0.2, 0.2, 0.3, 0)).toBe(0.3)
		expect(HitStop.SampleLimit(0.3, 0.32, 0.3, tuning.pendingSpeed)).toBe(0.3)
	end)

	it("recovers only the lost motion, bounded even after a timeout", function()
		expect(HitStop.RecoveryRate(0, 0.2)).toBe(1)
		expect(HitStop.RecoveryRate(0.1, 0)).toBe(1)
		local waitTime, remaining = 1 / 60, 0.2
		local rate = HitStop.RecoveryRate(waitTime, remaining)
		local lost = waitTime * (1 - tuning.pendingSpeed)
		expect(remaining / rate + lost).toBeCloseTo(remaining, 6)
		expect(HitStop.RecoveryRate(tuning.maxWaitSeconds, 0.03)).toBeCloseTo(
			tuning.maxRecoverySpeed,
			6
		)
	end)
end)
