--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory

local Fusion = require(game:GetService("ReplicatedStorage").Packages.Fusion)

local Types = require(script.Parent.Parent.Parent.Types)
local Guide = require(script.Parent.Parent.Parent.Controllers.Guide)

local Gallery = require(script.Gallery)
local PhoneLayout = require(script.PhoneLayout)
local GuideHints = require(script.Parent.Parent.State.GuideHints)
local Toast = require(script.Parent.Parent.State.ToastBus)
local CapacityInfo = require(script.CapacityInfo)
local Header = require(script.Header)
local Mythlings = require(script.Mythlings)
local Materials = require(script.Materials)
local Equipment = require(script.Equipment)
local Consumables = require(script.Consumables)

export type Props = {
	guide: Guide.Session,
	localData: Types.LocalDataApi,
	inventoryController: Types.InventoryControllerApi,
}

local function Inventory(scope: Fusion.Scope<typeof(Fusion)>, props: Props): ScreenGui
	local connections = scope
	-- Flavour text lives behind the [ i ] button, while each selected item exposes its primary
	-- action in the details footer and secondary actions through the adjacent overflow menu.

	local Players = game:GetService("Players")
	local LocalData = props.localData

	-- Identifies this panel to ModalState, which owns the backdrop and input guard.
	local PANEL_NAME = "Inventory"

	-- Modules
	local Ui = script.Parent.Parent
	local ButtonUtil = require(Ui:WaitForChild("ButtonUtil"))
	local MenuState = require(Ui:WaitForChild("State"):WaitForChild("MenuState"))
	local Motion = require(Ui:WaitForChild("Motion"))
	local Theme = require(Ui:WaitForChild("Theme"))
	local ViewportUtil = require(Ui.ViewportUtil)
	local Panel = require(Ui:WaitForChild("Components"):WaitForChild("Panel"))

	local Sizing = require(Ui.Components.Panel.Sizing)

	local inventoryGui = scope:New("ScreenGui")({
		Name = "InventoryGui",
		Enabled = false,
		DisplayOrder = Theme.layer.panel,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	}) :: ScreenGui

	local input = game:GetService("UserInputService")
	local guiService = game:GetService("GuiService")

	--------------------------------------------------------------------------------
	-- Shell
	--------------------------------------------------------------------------------

	local panel = Panel.Create({
		parent = inventoryGui,
		title = "Inventory",
		titleTextEm = Theme.em.panelTitleLarge,
		tabs = {
			{
				name = "Mythlings",
				icon = "rbxassetid://15909461117",
				color = Theme.tabIcon.mythlings,
			},
			{
				name = "Equipment",
				icon = "rbxassetid://16181366859",
				color = Theme.tabIcon.equipment,
			},
			{
				name = "Consumables",
				icon = "rbxassetid://16181402439",
				color = Theme.tabIcon.consumables,
			},
			{
				name = "Materials",
				icon = "rbxassetid://15562720000",
				color = Theme.tabIcon.materials,
			},
		},
		size = Sizing.PanelSize,
		-- The HUD coin pill stays visible
		-- above open panels, so there is no duplicate currency display here.
		accent = Theme.accent.gold,
	})

	panel.Columns.Visible = false
	panel.Card.SelectionGroup = true
	panel.Card.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	panel.Card.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	panel.Card.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	panel.Card.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	local inventoryScale = Instance.new("UIScale")
	inventoryScale.Name = "ResponsiveContentScale"
	inventoryScale.Scale = Sizing.ContentScale(
		workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	)
	inventoryScale.Parent = panel.Card

	local mythlingsTab = panel.Tabs.Mythlings
	local equipmentTab = panel.Tabs.Equipment
	local consumablesTab = panel.Tabs.Consumables
	local materialsTab = panel.Tabs.Materials
	local tabs = { mythlingsTab, equipmentTab, consumablesTab, materialsTab }
	local help = Instance.new("TextButton")
	help.Name = "OpenGuide"
	help.Text = "?"
	help.TextSize = 22
	help.FontFace = Theme.font.heavy
	help.TextColor3 = Theme.textColors.strong
	help.LayoutOrder = 2
	Theme.Paint(help, Theme.surface.chip)
	Theme.Pill(help)
	help.Parent = panel.CloseButton.Parent
	ButtonUtil.HookClick(help, function()
		if MenuState.GetActiveName() == PANEL_NAME then
			props.guide.SetDismissed(false)
		end
	end)
	local layoutHeader = Header.Bind(panel, inventoryScale, PANEL_NAME)
	local function syncGuide()
		local status = LocalData.Peek("guideStatus")
		help.Visible = status == "dismissed" or status == "complete"
		layoutHeader()
	end
	table.insert(
		scope,
		LocalData.OnStateChanged:Connect(function(key)
			if key == "guideStatus" then
				syncGuide()
			end
		end)
	)
	syncGuide()

	--------------------------------------------------------------------------------
	-- Grids
	--------------------------------------------------------------------------------

	local materialView =
		Materials.Create(panel, inventoryGui, inventoryScale, LocalData, props.inventoryController)
	local consumableView = Consumables.Create(panel, inventoryGui, inventoryScale)
	local function refreshConsumables()
		consumableView.Replace(
			LocalData.Peek("craftedConsumables") or {},
			LocalData.Peek("consumables") or {}
		)
	end
	-- Inset the inventory card inside its safe canvas without moving the separate modals.
	local margins = Instance.new("UIPadding")
	margins.Parent = panel.MotionRoot

	table.insert(
		connections,
		ViewportUtil.Observe(inventoryGui, function(viewport)
			local side = if Theme.IsPhone(viewport) then PhoneLayout.sideMargin else UDim.new()
			margins.PaddingLeft = side
			margins.PaddingRight = side
			inventoryScale.Scale = Sizing.ContentScale(viewport)
			layoutHeader()
		end)
	)

	local function resetStacks()
		materialView.Reset()
		consumableView.Reset()
	end

	local selectedTab: TextButton? = nil

	local mythlings =
		Mythlings.Create(panel, inventoryGui, inventoryScale, LocalData, props.inventoryController)

	local equipment =
		Equipment.Create(panel, inventoryGui, inventoryScale, LocalData, props.inventoryController)
	table.insert(scope, equipment.Destroy)
	local viewsByTab = {
		[mythlingsTab] = mythlings,
		[equipmentTab] = equipment,
		[consumablesTab] = consumableView,
		[materialsTab] = materialView,
	}
	GuideHints.Bind(scope, PANEL_NAME, function(hint): (GuiObject?, string?)
		local tab = selectedTab
		if hint.kind ~= "Sell" or not tab or viewsByTab[tab].HasPopup() then
			return nil, nil
		end
		if tab ~= mythlingsTab then
			if viewsByTab[tab].Overflow.Root.Visible then
				return nil, nil
			end
			return mythlingsTab, nil
		end
		return mythlings.SaleHint(hint.workerId)
	end)

	local function updateSlots()
		local usage = LocalData.Peek("inventoryCapacity")
		mythlings.UpdateSlots(CapacityInfo.FreeSlots(usage and usage.mythlings))
		equipment.UpdateSlots(CapacityInfo.FreeSlots(usage and usage.equipment))
		materialView.UpdateSlots(CapacityInfo.FreeSlots(usage and usage.materials))
	end

	local function updateScale()
		local viewport = if workspace.CurrentCamera
			then workspace.CurrentCamera.ViewportSize
			else Vector2.new(1280, 720)
		layoutHeader()
		inventoryScale.Scale = Sizing.ContentScale(viewport)
		panel.Card.Size = Sizing.PanelSize(viewport)
	end
	table.insert(
		scope,
		input:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			updateScale()
			mythlings.Layout()
			equipment.Layout()
			materialView.Layout()
			consumableView.Layout()
			local focused = guiService.SelectedObject
			if
				input.PreferredInput == Enum.PreferredInput.Touch
				and focused
				and focused:IsDescendantOf(inventoryGui)
			then
				guiService.SelectedObject = nil
			end
			local tab = selectedTab
			if
				not inventoryGui.Enabled
				or MenuState.GetActiveName() ~= PANEL_NAME
				or input.PreferredInput ~= Enum.PreferredInput.Gamepad
				or not tab
			then
				return
			end
			local view = viewsByTab[tab]
			if view.Overflow.Root.Visible then
				view.Overflow.Focus()
			elseif view.HasPopup() then
				view.FocusPopup()
			elseif tab == equipmentTab then
				equipment.SetActive(true)
			elseif tab == mythlingsTab then
				mythlings.SetActive(true)
			elseif tab == materialsTab then
				materialView.Focus()
			else
				consumableView.Focus()
			end
		end)
	)
	-- Core UI insets can change independently of camera resolution.
	table.insert(scope, inventoryGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateScale))
	local cancelTabTransition: (() -> ())? = nil
	local function cancelTab()
		if cancelTabTransition then
			cancelTabTransition()
			cancelTabTransition = nil
		end
	end
	table.insert(scope, cancelTab)

	local function selectTab(tab: TextButton, skipAnimation: boolean?)
		if selectedTab == tab and not skipAnimation then
			if guiService.SelectedObject == tab and Gallery.Gamepad() then
				guiService.SelectedObject = tab.NextSelectionDown or tab
			end
			return
		end

		cancelTab()
		local previousTab = selectedTab
		-- A fast tab change can interrupt a slide with two pages still visible.
		for button, view in viewsByTab do
			view.Root.Visible = button == tab
			view.Root.Position = UDim2.new()
			view.Root.GroupTransparency = 0
		end
		if previousTab then
			viewsByTab[previousTab].Overflow.Close()
			Panel.SetTabActive(previousTab, false, panel.accent)
		end

		resetStacks()
		Panel.SetTabActive(tab, true, panel.accent)
		selectedTab = tab
		if tab == equipmentTab then
			equipment.Refresh(not Gallery.Gamepad())
		end
		equipment.SetActive(tab == equipmentTab, previousTab ~= nil and not skipAnimation)
		mythlings.SetActive(tab == mythlingsTab, previousTab ~= nil and not skipAnimation)
		if tab ~= mythlingsTab and Gallery.Gamepad() then
			guiService.SelectedObject = tab
		end
		updateScale()

		if previousTab and not skipAnimation then
			local direction = if previousTab.LayoutOrder < tab.LayoutOrder then 1 else -1
			cancelTabTransition = Motion.TransitionTab(
				{ viewsByTab[previousTab].Root },
				{ viewsByTab[tab].Root },
				direction,
				function()
					if selectedTab == tab then
						if tab == equipmentTab then
							equipment.SetActive(true)
						elseif tab == mythlingsTab then
							mythlings.SetActive(true)
						elseif inventoryGui.Enabled then
							local view = if tab == materialsTab
								then materialView
								else consumableView
							if not view.HasPopup() then
								view.Focus()
							end
						end
					end
				end
			)
		end
	end

	table.insert(
		connections,
		LocalData.OnStateChanged:Connect(function(key, value, previous)
			if key == "inventoryCapacity" then
				updateSlots()
				local notice = CapacityInfo.Notice(previous, value)
				if notice then
					Toast.Show({ kind = "Capacity", message = notice })
				end
			end
			if selectedTab == equipmentTab and (key == "equipment" or key == "combatLoadout") then
				equipment.Overflow.Close()
				equipment.Refresh(false)
			elseif
				key == "mythlings"
				or key == "mythlingShrineSlots"
				or key == "availableMythlingForms"
			then
				mythlings.Overflow.Close()
				mythlings.Refresh(false)
			elseif key == "consumables" or key == "craftedConsumables" then
				consumableView.Overflow.Close()
				refreshConsumables()
			elseif key == "materials" then
				materialView.Overflow.Close()
				materialView.Replace(value or {})
			end
		end)
	)

	table.insert(
		scope,
		input.InputBegan:Connect(function(event)
			local tab = selectedTab
			if
				not inventoryGui.Enabled
				or MenuState.GetActiveName() ~= PANEL_NAME
				or not tab
				or guiService.MenuIsOpen
				or input:GetFocusedTextBox()
			then
				return
			end
			-- A click can follow mapped D-pad input without a PreferredInput change.
			if
				event.UserInputType == Enum.UserInputType.MouseButton1
				or event.UserInputType == Enum.UserInputType.Touch
			then
				local focused = guiService.SelectedObject
				if focused and focused:IsDescendantOf(inventoryGui) then
					guiService.SelectedObject = nil
				end
				return
			end
			local key = event.KeyCode
			local back = key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.Backspace
			local view = viewsByTab[tab]
			if view.Overflow.Root.Visible then
				if back then
					view.Overflow.Close()
				elseif event.UserInputType == Enum.UserInputType.Keyboard then
					view.Overflow.HandleKey(key)
				end
				return
			end
			-- Native gamepads already navigate links and activate the selected button.
			if event.UserInputType == Enum.UserInputType.Keyboard and view.HandleKey(key) then
				return
			end
			if back then
				if not view.Dismiss() then
					MenuState.Close(PANEL_NAME)
				end
			elseif
				not view.HasPopup()
				and (key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1)
			then
				local index = table.find(tabs, tab) or 1
				local direction = if key == Enum.KeyCode.ButtonL1 then -1 else 1
				selectTab(tabs[(index - 1 + direction) % #tabs + 1])
			end
		end)
	)

	for _, tab in tabs do
		ButtonUtil.HookClick(tab, function()
			selectTab(tab)
		end)
	end

	-- Cloned card templates inherit the shared scale attributes, and Panel preserves them
	-- when a viewport change supplies a new device text root.
	Panel.ApplyTextScale(inventoryGui, panel.rootScale, Theme.menuTextScale)

	local menuTransition = Motion.CreateMenuTransition({
		screenGui = inventoryGui,
		motionRoot = panel.MotionRoot,
		panelName = PANEL_NAME,
		onOpen = function()
			updateSlots()
			mythlings.Refresh(true)
			refreshConsumables()
			materialView.Replace(LocalData.Peek("materials") or {})
			selectTab(mythlingsTab, true)
		end,
		onCloseStart = function()
			if selectedTab then
				viewsByTab[selectedTab].Overflow.Close()
			end
			materialView.Close()
			consumableView.Close()
			mythlings.SetActive(false)
			local focused = guiService.SelectedObject
			if focused and focused:IsDescendantOf(inventoryGui) then
				guiService.SelectedObject = nil
			end
			equipment.SetActive(false)
			cancelTab()
			resetStacks()
		end,
	})
	local unregisterMenu = MenuState.Register(PANEL_NAME, menuTransition)
	table.insert(scope, unregisterMenu)
	table.insert(scope, menuTransition.Destroy)

	return inventoryGui
end

return Inventory
