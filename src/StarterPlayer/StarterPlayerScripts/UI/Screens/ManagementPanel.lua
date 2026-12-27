--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/ManagementPanel

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Ui = script.Parent.Parent
local Panel = require(Ui.Components.Panel)
local Sizing = require(Ui.Components.Panel.Sizing)
local Theme = require(Ui.Theme)
local ViewportUtil = require(Ui.ViewportUtil)
local Header = require(script.Parent.Inventory.Header)
local PhoneLayout = require(script.Parent.Inventory.PhoneLayout)

-- Base and individual Shrines share the safe-area panel, header and scaling.
return function(
	scope: Fusion.Scope<typeof(Fusion)>,
	name: string,
	title: string,
	tabs: { string | { name: string, icon: string?, color: Color3? } }
)
	local gui = scope:New("ScreenGui")({
		Name = name .. "Gui",
		Enabled = false,
		DisplayOrder = Theme.layer.panel,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ClipToDeviceSafeArea = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	}) :: ScreenGui
	local panel = Panel.Create({
		parent = gui,
		title = title,
		titleTextEm = Theme.em.panelTitleLarge,
		tabs = tabs,
		size = Sizing.PanelSize,
	})
	panel.Columns.Visible = false
	panel.Card.SelectionGroup = true
	panel.Card.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	panel.Card.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	panel.Card.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	panel.Card.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	local scale = Instance.new("UIScale")
	scale.Name = "ResponsiveContentScale"
	scale.Parent = panel.Card
	local margins = Instance.new("UIPadding")
	margins.Parent = panel.MotionRoot
	local layoutHeader = Header.Bind(panel, scale, name)
	local function layout(viewport: Vector2)
		local side = if Theme.IsPhone(viewport) then PhoneLayout.sideMargin else UDim.new()
		margins.PaddingLeft = side
		margins.PaddingRight = side
		scale.Scale = Sizing.ContentScale(viewport)
		panel.Card.Size = Sizing.PanelSize(viewport)
		layoutHeader()
	end
	table.insert(scope, ViewportUtil.Observe(gui, layout))
	Panel.ApplyTextScale(gui, panel.rootScale, Theme.menuTextScale)

	local outside = Instance.new("TextButton")
	outside.Name = "Dismiss"
	outside.Text = ""
	outside.BackgroundTransparency = 1
	outside.Selectable = false
	outside.Size = UDim2.fromScale(1, 1)
	outside.ZIndex = 0
	outside.Parent = gui
	panel.Card.Active = true
	return gui, panel, scale, layout, outside
end
