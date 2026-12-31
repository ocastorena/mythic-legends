--!strict
-- StarterPlayer/StarterPlayerScripts/UI/State/GuideHints
-- Each screen owns its live controls and the selection and dialog state needed to find them.

local Fusion = require(game:GetService("ReplicatedStorage").Packages.Fusion)
local GuideObjective = require(script.Parent.Parent.Parent.Controllers.GuideObjective)

local GuideHints = {}
type Resolve = (GuideObjective.Hint) -> (GuiObject?, string?)
local screens: { [string]: Resolve } = {}
local menus =
	{ Buy = "Shop", Build = "Base", Assign = "Shrine", Collect = "Shrine", Sell = "Inventory" }

function GuideHints.Bind(scope: Fusion.Scope<typeof(Fusion)>, name: string, resolve: Resolve)
	assert(screens[name] == nil, `Guide hints already bound for {name}`)
	screens[name] = resolve
	table.insert(scope, function()
		screens[name] = nil
	end)
end

function GuideHints.Applies(menu: string?, hint: GuideObjective.Hint): boolean
	if not menu then
		return hint.kind == "Buy" or hint.kind == "Sell"
	end
	return menu == menus[hint.kind]
end

function GuideHints.Resolve(menu: string?, hint: GuideObjective.Hint): (GuiObject?, string?)
	if not GuideHints.Applies(menu, hint) then
		return nil, nil
	end
	local resolve = screens[menu or "HUD"]
	if resolve then
		return resolve(hint)
	end
	return nil, nil
end

return table.freeze(GuideHints)
