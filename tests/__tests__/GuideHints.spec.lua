--!strict
-- ServerStorage/Tests/__tests__/GuideHints.spec

local Client = game:GetService("StarterPlayer").StarterPlayerScripts
local Fusion = require(game:GetService("ReplicatedStorage").Packages.Fusion)
local JestGlobals = require(script.Parent.Parent.DevPackages.JestGlobals)
local GuideObjective = require(Client.Controllers.GuideObjective)
local GuideHints = require(Client.UI.State.GuideHints)
local expect, it = JestGlobals.expect, JestGlobals.it

local buy: GuideObjective.Hint =
	{ kind = "Buy", materialId = "fire_material", quantity = 3, cost = 30 }
local sell: GuideObjective.Hint = { kind = "Sell", workerId = "spare" }

it("only suggests the relevant screen and limits shortcuts to buying and selling", function()
	local hints: { GuideObjective.Hint } = {
		buy,
		sell,
		{ kind = "Build", shrineId = "fire_shrine" },
		{ kind = "Assign", shrineInstanceId = "home", workerId = "keeper" },
		{ kind = "Collect", shrineInstanceId = "home" },
	}
	local screens = { "Shop", "Inventory", "Base", "Shrine", "Shrine" }
	for index, hint in hints do
		expect(GuideHints.Applies(nil, hint)).toBe(hint == buy or hint == sell)
		for _, screen in { "Shop", "Inventory", "Base", "Shrine", "Crafting" } do
			expect(GuideHints.Applies(screen, hint)).toBe(screens[index] == screen)
		end
	end
end)

it("follows a menu's live selection and releases its resolver on cleanup", function()
	local scope = Fusion.scoped(Fusion)
	local button = scope:New("TextButton")({}) :: TextButton
	local open = false
	GuideHints.Bind(scope, "Shop", function()
		return if open then button else nil, nil
	end)
	expect((GuideHints.Resolve("Shop", buy))).toBeNil()
	open = true
	expect((GuideHints.Resolve("Shop", buy))).toBe(button)
	expect((GuideHints.Resolve("Shop", sell))).toBeNil()
	Fusion.doCleanup(scope)
	expect((GuideHints.Resolve("Shop", buy))).toBeNil()
end)
