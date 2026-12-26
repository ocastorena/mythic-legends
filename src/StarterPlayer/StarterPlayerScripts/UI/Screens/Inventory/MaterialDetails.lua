--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/MaterialDetails

local Shared = require(game:GetService("ReplicatedStorage").Shared.Types)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local createDetails = require(script.Parent.StackDetails)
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
	local function show(id: string, meta: Shared.MaterialDef, total: number)
		local visual = Theme.Element(meta.element)
		view.Gradient.Color = Theme.ElementGradient(meta.element, Color3.fromHex(meta.guiColor))
		view.Title.Text = meta.displayName
		view.Subtitle.Text = meta.element or ""
		view.Subtitle.TextColor3 = if visual then visual.tint else Theme.textColors.body
		view.Art.Image = meta.thumbnail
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
