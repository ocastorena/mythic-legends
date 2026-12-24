--!strict
-- ServerStorage/Tests/__tests__/ShopView.spec

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local Shared = require(ReplicatedStorage.Shared.Types)
local ShopView = require(StarterPlayer.StarterPlayerScripts.Controllers.ShopView)
local expect, it = JestGlobals.expect, JestGlobals.it

local function quote(period: number): Shared.ShopViewResult
	return {
		ok = true,
		revision = 1,
		view = {
			periodId = period,
			startsAt = period * 3600,
			sampledAt = period * 3600,
			refreshAt = (period + 1) * 3600,
			featuredElement = if period == 0 then "Fire" else "Water",
			offers = {},
			upgrades = {},
		},
	}
end

it("advances past an expired response without displaying it", function()
	local calls = 0
	local delivered = {}
	local session = ShopView.new(function()
		calls += 1
		return quote(calls - 1)
	end, function()
		return 3600
	end)
	session.Open(function(view)
		table.insert(delivered, if view then view.periodId else -1)
	end)
	-- Flush the deferred request and its zero-delay rollover. The clock is injected.
	task.wait()
	task.wait()
	session.Destroy()
	expect(calls).toBe(2)
	expect(delivered).toEqual({ 1 })
end)

it("cancels obsolete opens and reports a failed read once", function()
	local calls = 0
	local delivered = {}
	local session = ShopView.new(function()
		calls += 1
		return { ok = false, revision = 0, code = "RateLimited" }
	end)
	local function obsolete()
		table.insert(delivered, "stale")
	end
	session.Open(obsolete)
	session.Close()
	session.Open(obsolete)
	session.Open(function(view)
		table.insert(delivered, if view then "success" else "failure")
	end)
	task.wait()
	session.Open(obsolete)
	session.Destroy()
	session.Open(obsolete)
	task.wait()
	expect(calls).toBe(1)
	expect(delivered).toEqual({ "failure" })
end)
