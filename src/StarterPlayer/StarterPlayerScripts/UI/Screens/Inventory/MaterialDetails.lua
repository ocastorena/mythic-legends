--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/MaterialDetails

local Shared = require(game:GetService("ReplicatedStorage").Shared.Types)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local createDetails = require(script.Parent.StackDetails)
local Art = require(script.Parent.MaterialArt)
local amber = Theme.tabIcon.materials
local MaterialDetails = {}

function MaterialDetails.Number(n: number): string
	local groups = string.reverse(string.format("%.0f", n)):gsub("(%d%d%d)", "%1,")
	return (string.reverse(groups):gsub("^,", ""))
end

local number = MaterialDetails.Number
function MaterialDetails.Create(page: GuiObject)
	local view =
		createDetails(page, "MaterialInfo", amber, "Sell", "Owned", "Sell Price", "Slots Used")
	view.Primary:SetAttribute("ServerAction", "SellMaterial")
	local current: string? = nil
	local function show(id: string, meta: Shared.MaterialDef, total: number)
		local tint = Theme.ElementColor(meta.element)
		local base = Color3.fromHex("161d2c")
		view.Gradient.Color = ColorSequence.new(base, base:Lerp(tint, 0.49))
		view.Title.Text = meta.displayName
		view.Subtitle.Text = meta.element or ""
		view.Subtitle.TextColor3 = tint:Lerp(Color3.new(1, 1, 1), 0.38)
		if current ~= id then
			Art.Render(view.Art, meta.element, meta.thumbnail)
			current = id
		end
		local limit = meta.stackLimit
		local unit = meta.sellGold
		local usable = meta.launchEnabled and total > 0
		view.Source.Text = if meta.element then "Shrines & Shop" else ""
		view.Value.Text = number(total)
		view.First.Text = if unit then `{number(unit)} Gold` else "—"
		view.Second.Text = if limit then number(math.ceil(total / limit)) else "—"
		view.Primary.Visible = usable and unit ~= nil
		view.SecondaryButton.Visible = usable
		view.InfoButton.NextSelectionDown = if view.Primary.Visible
			then view.Primary
			else view.InfoButton
		local description = if meta.element and limit
			then `Collect from a {meta.element} Shrine or buy in the Shop. Used for crafting, Shrine upgrades, Base expansions and Inventory upgrades.`
			else meta.description
		view.Information.Set(id, description, if limit then `{number(limit)} per slot` else nil)
	end
	return {
		Root = view.Root,
		InfoButton = view.InfoButton,
		SecondaryButton = view.SecondaryButton,
		Sell = view.Primary,
		Information = view.Information,
		Show = show,
		Layout = view.Layout,
	}
end
return MaterialDetails
