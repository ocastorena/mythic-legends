--!strict
-- ServerStorage/Tests/__tests__/SwingAuthorization.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local EquipmentCatalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local SwingAuthorization = require(ServerScriptService.Services.CombatService.SwingAuthorization)
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("SwingAuthorization", function()
	local sword = assert(
		EquipmentCatalog.Resolve("wooden_sword"),
		"[SwingAuthorization.spec] Missing wooden sword"
	)
	local equipped = { instanceId = "starter", item = sword }
	local claim = SwingAuthorization.ClaimTarget

	it("admits seven different opponents once each even with interleaved duplicates", function()
		local swing = SwingAuthorization.new(1, equipped, 1)
		for _, id in { -2, -3, 4, 5, 6, 7, 8 } do
			expect(claim(swing, 1, equipped, id, 0.3)).toBe(true)
			expect(claim(swing, 1, equipped, id, 0.3)).toBe(false)
		end
		expect(claim(swing, 1, equipped, -2, 0.99)).toBe(false)
	end)

	it("resets targets on a new swing and rejects old or premature sequences", function()
		local first = SwingAuthorization.new(1, equipped, 1)
		expect(claim(first, 1, equipped, 42, 0.3)).toBe(true)
		local second = SwingAuthorization.new(2, equipped, 2)
		expect(claim(second, 1, equipped, 42, 1.3)).toBe(false)
		expect(claim(second, 3, equipped, 42, 1.3)).toBe(false)
		expect(claim(second, 2, equipped, 42, 1.3)).toBe(true)
	end)

	it("keeps the original weapon and deadline for every target", function()
		local swing = SwingAuthorization.new(1, equipped, 1)
		local otherCopy = { instanceId = "other", item = sword }
		expect(claim(swing, 1, equipped, 41, 0.3)).toBe(true)
		expect(claim(swing, 1, otherCopy, 42, 0.32)).toBe(false)
		expect(claim(swing, 1, equipped, 42, 1)).toBe(true)
		expect(claim(swing, 1, equipped, 43, 1.01)).toBe(false)
	end)
end)
