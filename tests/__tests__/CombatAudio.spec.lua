--!strict
-- ServerStorage/Tests/__tests__/CombatAudio.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local CombatAudio =
	require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.CombatAudio)
local HitFreeze = require(StarterPlayer.StarterPlayerScripts.Controllers.CombatController.HitFreeze)
local config = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
local moves: { SharedTypes.SwordMove } = { "Opener", "Sweep", "Finisher" }

describe("Combat audio", function()
	it("uses the accepted move for strikes and lets the Shield override every cut", function()
		local strikes = {}
		for _, move in moves do
			local cue = CombatAudio.Impact(move, false, false)
			expect(strikes[cue] == nil).toBe(true)
			strikes[cue] = true
			expect(CombatAudio.Group(cue)).toBe("hit")
			expect(CombatAudio.Impact(move, true, false)).toBe("block")
			expect(CombatAudio.Impact(move, true, true)).toBe("exhausted")
		end
		expect(CombatAudio.Impact(nil, false, false)).toBe("hit")
		expect(CombatAudio.Impact("exhausted", false, true)).toBe("hit")
	end)

	it("keeps swishes and early taps out of the confirmed impact mix", function()
		for _, move in moves do
			expect(CombatAudio.Group(move)).toBe("swing")
			for _, layer in config.swingAudio[move] do
				-- A miss has no weapon impact asset or server result.
				expect(layer.asset ~= nil and layer.asset ~= "").toBe(true)
				local duration = (layer.delaySeconds or 0)
					+ (layer.endSeconds - layer.startSeconds) / layer.playbackSpeed
				expect(duration > 0 and layer.volume > 0).toBe(true)
				if move == "Opener" or move == "Sweep" then
					-- Even a cold player must leave room for the next buffered cut.
					expect(
						duration + config.combatMix.maxLoadWaitSeconds
							< config.swordChain.followUpSeconds
					).toBe(true)
				end
			end
		end
		expect(CombatAudio.Group("contact")).toBe("contact")
		expect(CombatAudio.Group("block")).toBe("hit")
		expect(CombatAudio.Group("exhausted")).toBe("hit")
	end)

	it("strikes immediately and lets the finisher ring and shards follow hit stop", function()
		for _, blocked in { false, true } do
			local seconds = HitFreeze.Duration("Finisher", blocked)
			local layers = if blocked
				then config.impactAudio.exhausted
				else config.impactAudio.finisherHit
			expect(layers[1].delaySeconds or 0).toBe(0)
			local accent = false
			for _, layer in layers do
				if layer.delaySeconds == seconds then
					accent = true
				end
			end
			expect(accent).toBe(true)
		end
	end)

	it("builds hit-stop across the chain while keeping every block equally short", function()
		local previous = 0
		for _, move in moves do
			local seconds = HitFreeze.Duration(move, false)
			expect(seconds > previous and seconds < config.swordChain.rehitSeconds).toBe(true)
			expect(HitFreeze.Duration(move, true)).toBe(config.hitStop.blockSeconds)
			previous = seconds
		end
	end)

	it("gives the same hit the same pitch for participants and spectators", function()
		local volume, pitch = CombatAudio.Mix(true, 0, 1)
		local distant, heard = CombatAudio.Mix(false, 0, 1)
		expect(volume).toBe(1)
		expect(distant).toBe(config.observerImpact.volumeScale)
		expect(distant < volume).toBe(true)
		expect(heard).toBe(pitch)
	end)

	it("separates adjacent hits and reduces overlap without silencing any target", function()
		local level, first = CombatAudio.Mix(true, 0, 1)
		local _, second = CombatAudio.Mix(true, 1, 2)
		expect(first == second).toBe(false)
		for n = 2, 7 do
			local gain, pitch = CombatAudio.Mix(true, n - 1, n)
			expect(gain < level and gain > 0).toBe(true)
			expect(pitch > 0).toBe(true)
			level = gain
		end
		local reset = CombatAudio.Mix(true, 0, 8)
		expect(reset).toBe(1)
	end)

	it("keeps the early tap shorter and quieter than a confirmed strike", function()
		local cues = config.impactAudio
		local tap, edge = cues.contact[1], cues.hit[1]
		expect(#cues.contact).toBe(1)
		expect(tap.volume < edge.volume).toBe(true)
		expect((tap.endSeconds - tap.startSeconds) / tap.playbackSpeed < 0.05).toBe(true)
	end)

	it("uses a quieter, shorter cut of the landing thud for a light descent", function()
		local cues = config.impactAudio
		local light, heavy = cues.softLand[1], cues.land[1]
		expect(light.asset).toBe(heavy.asset)
		expect(light.volume < heavy.volume).toBe(true)
		expect(light.playbackSpeed > heavy.playbackSpeed).toBe(true)
		local duration = (light.endSeconds - light.startSeconds) / light.playbackSpeed
		expect(duration < (heavy.endSeconds - heavy.startSeconds) / heavy.playbackSpeed).toBe(true)
	end)

	it("distinguishes a block, final fracture, launch and landing", function()
		local cues = config.impactAudio
		local block, final = cues.block[1], cues.exhausted[1]
		expect(block.asset).toBe(final.asset)
		expect(final.playbackSpeed < block.playbackSpeed).toBe(true)
		expect(cues.exhausted[2].asset == block.asset).toBe(false)
		expect(cues.launch[1].asset == block.asset).toBe(false)
		expect(cues.launch[1].asset == cues.land[1].asset).toBe(false)
		for _, layers in cues do
			for _, layer in layers do
				expect(layer.startSeconds >= 0 and layer.endSeconds > layer.startSeconds).toBe(true)
				expect(layer.volume > 0 and layer.playbackSpeed > 0).toBe(true)
			end
		end
	end)
end)
