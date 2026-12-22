--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory

local Fusion = require(game:GetService("ReplicatedStorage").Packages.Fusion)

local Types = require(script.Parent.Parent.Parent.Types)

local Gallery = require(script.Gallery)
local DetailsModal = require(script.DetailsModal)
local Toast = require(script.Parent.Parent.State.ToastBus)
local CapacityInfo = require(script.CapacityInfo)
local CapacityBadge = require(script.CapacityBadge)
local Mythlings = require(script.Mythlings)
local Materials = require(script.Materials)
local Equipment = require(script.Equipment)
local Consumables = require(script.Consumables)

export type Props = {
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

	local INVENTORY_CONTENT_SCALE = 1.15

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
	local function inventoryContentScale(viewport: Vector2): number
		if Theme.IsPhone(viewport) or viewport.Y < 650 then
			return 1
		end
		if
			guiService:IsTenFootInterface()
			or input.PreferredInput == Enum.PreferredInput.Gamepad
		then
			return math.clamp(
				math.min(viewport.X / 1170, viewport.Y / 655),
				INVENTORY_CONTENT_SCALE,
				1.65
			)
		end
		return INVENTORY_CONTENT_SCALE
	end

	local function inventoryPanelSize(viewport: Vector2): UDim2
		if Theme.IsPhone(viewport) then
			return Theme.PanelSize(viewport)
		end

		-- UIScale enlarges the complete composition. Give the card its logical dimensions
		-- here so its rendered footprint still lands at the intended responsive target.
		local scale = inventoryContentScale(viewport)
		local width = math.min(math.floor(viewport.X * 0.9), 1240 * scale / INVENTORY_CONTENT_SCALE)
		local height = math.min(
			600 * scale / INVENTORY_CONTENT_SCALE,
			Theme.UsableHeight(viewport)
				- (Theme.metric.hotbarSlot + Theme.platform.topbarEdgePadding + 12)
		)
		return UDim2.fromOffset(math.floor(width / scale), math.floor(height / scale))
	end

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
		size = inventoryPanelSize,
		-- The HUD coin pill stays visible
		-- above open panels, so there is no duplicate currency display here.
		accent = Theme.accent.gold,
	})

	panel.Columns.Visible = false
	local inventoryScale = Instance.new("UIScale")
	inventoryScale.Name = "ResponsiveContentScale"
	inventoryScale.Scale = inventoryContentScale(
		workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	)
	inventoryScale.Parent = panel.Card
	local modal = DetailsModal.Create(inventoryGui, panel)

	local mythlingsTab = panel.Tabs.Mythlings
	local equipmentTab = panel.Tabs.Equipment
	local consumablesTab = panel.Tabs.Consumables
	consumablesTab.Visible = game:GetService("RunService"):IsStudio()
	local materialsTab = panel.Tabs.Materials

	--------------------------------------------------------------------------------
	-- Grids
	--------------------------------------------------------------------------------

	local materialView = Materials.Create(
		panel,
		inventoryGui,
		inventoryScale,
		modal,
		LocalData,
		props.inventoryController
	)
	local consumableView = Consumables.Create(panel, inventoryGui, inventoryScale, modal)
	local capacity = CapacityBadge.Create(
		inventoryGui,
		panel,
		inventoryScale,
		LocalData,
		consumableView.AssignedCount
	)

	table.insert(
		connections,
		ViewportUtil.Observe(inventoryGui, function(viewport)
			inventoryScale.Scale = inventoryContentScale(viewport)
			capacity.Layout()
		end)
	)

	local function resetStacks()
		materialView.Reset()
		consumableView.Reset()
	end

	local selectedTab: TextButton? = nil

	local mythlings = Mythlings.Create(
		panel,
		inventoryGui,
		inventoryScale,
		LocalData,
		props.inventoryController,
		modal
	)
	local close = Panel.CloseButton(panel.Header:WaitForChild("Actions"))
	close.LayoutOrder = 4
	ButtonUtil.HookClick(close, function()
		MenuState.Close(PANEL_NAME)
	end)

	local equipment = Equipment.Create(
		panel,
		inventoryGui,
		inventoryScale,
		LocalData,
		props.inventoryController,
		modal
	)
	table.insert(scope, equipment.Destroy)
	local function dismissDetails()
		if selectedTab == mythlingsTab then
			mythlings.Dismiss()
		elseif selectedTab == equipmentTab then
			equipment.Dismiss()
		elseif selectedTab == materialsTab then
			materialView.Dismiss()
		else
			consumableView.Dismiss()
		end
	end
	ButtonUtil.HookClick(modal.Close, dismissDetails)
	ButtonUtil.HookClick(modal.Backdrop, dismissDetails)
	modal.Root:GetPropertyChangedSignal("Visible"):Connect(function()
		if not modal.Root.Visible then
			resetStacks()
		end
	end)
	local function newTabConfig(
		isEmpty: () -> boolean,
		pages: { GuiObject },
		category: string,
		icon: string,
		color: Color3,
		title: string,
		body: string
	)
		local emptyState = Panel.CreateEmptyState({
			parent = panel.Content,
			root = panel.rootScale,
		})
		emptyState.Root.Name = `{category}EmptyState`
		emptyState.Root:SetAttribute("InventoryCategory", category)
		emptyState.IconDisc.Size = UDim2.fromOffset(80, 80)
		emptyState.Icon.Size = UDim2.fromOffset(46, 46)
		emptyState.TitleLabel:SetAttribute("Em", Theme.em.panelTitleLarge)
		emptyState.BodyLabel:SetAttribute("Em", Theme.em.itemName)
		emptyState.BodyLabel.TextColor3 = Theme.textColors.body
		emptyState.BodyLabel.TextTransparency = 0.1
		emptyState.IconDisc.BackgroundColor3 = color
		emptyState.Icon.Image = icon
		emptyState.Icon.ImageColor3 = color
		emptyState.TitleLabel.Text = title
		emptyState.BodyLabel.Text = body

		return {
			isEmpty = isEmpty,
			pages = pages,
			emptyState = emptyState,
		}
	end

	type TabConfig = {
		isEmpty: () -> boolean,
		pages: { GuiObject },
		emptyState: Panel.EmptyStateView,
	}
	local emptyStateByTab: { [TextButton]: TabConfig } = {
		[mythlingsTab] = newTabConfig(
			mythlings.IsEmpty,
			{ mythlings.Root },
			"Mythlings",
			"rbxassetid://15909461117",
			Theme.tabIcon.mythlings,
			"No Mythlings yet",
			"Capture Mythlings in the Arena."
		),
		[equipmentTab] = newTabConfig(
			equipment.IsEmpty,
			{ equipment.Root },
			"Equipment",
			"rbxassetid://16181366859",
			Theme.tabIcon.equipment,
			"No Equipment yet",
			"Craft Equipment at your Crafting Station."
		),
		[consumablesTab] = newTabConfig(
			consumableView.IsEmpty,
			{ consumableView.Root },
			"Consumables",
			"rbxassetid://16181402439",
			Theme.tabIcon.consumables,
			"No Consumables yet",
			"No potions are currently available."
		),
		[materialsTab] = newTabConfig(
			materialView.IsEmpty,
			{ materialView.Root },
			"Materials",
			"rbxassetid://15562720000",
			Theme.tabIcon.materials,
			"No Materials yet",
			"Collect Materials from your Shrines."
		),
	}

	local function updateScale()
		local viewport = if workspace.CurrentCamera
			then workspace.CurrentCamera.ViewportSize
			else Vector2.new(1280, 720)
		local side = if Theme.IsPhone(viewport) then 44 else 42
		close.Size = UDim2.fromOffset(side, side)
		capacity.Layout()
		inventoryScale.Scale = inventoryContentScale(viewport)
		panel.Card.Size = inventoryPanelSize(viewport)
	end
	table.insert(
		scope,
		input:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			updateScale()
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
			if capacity.Popup.Root.Visible then
				if Gallery.Gamepad() then
					capacity.Popup.Focus()
				end
				return
			end
			if
				inventoryGui.Enabled
				and (materialView.HasPopup() or consumableView.HasPopup())
				and input.PreferredInput == Enum.PreferredInput.Gamepad
			then
				if consumableView.HasPopup() then
					consumableView.FocusPopup()
				else
					materialView.FocusPopup()
				end
			elseif
				inventoryGui.Enabled
				and modal.Root.Visible
				and input.PreferredInput == Enum.PreferredInput.Gamepad
			then
				if not equipment.HasPopup() and not mythlings.HasPopup() then
					guiService.SelectedObject = modal.Close
				end
			elseif
				inventoryGui.Enabled
				and (selectedTab == materialsTab or selectedTab == consumablesTab)
				and input.PreferredInput == Enum.PreferredInput.Gamepad
			then
				if selectedTab == materialsTab then
					materialView.Focus()
				else
					consumableView.Focus()
				end
			elseif
				inventoryGui.Enabled
				and selectedTab == equipmentTab
				and not equipment.HasPopup()
				and input.PreferredInput == Enum.PreferredInput.Gamepad
			then
				equipment.SetActive(true)
			elseif
				inventoryGui.Enabled
				and selectedTab == mythlingsTab
				and not mythlings.HasPopup()
				and input.PreferredInput == Enum.PreferredInput.Gamepad
			then
				mythlings.SetActive(true)
			end
		end)
	)
	-- Core UI insets can change independently of camera resolution.
	table.insert(scope, inventoryGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateScale))
	local transitionGeneration = 0
	local cancelTabTransition: (() -> ())? = nil
	local function cancelTab()
		if cancelTabTransition then
			cancelTabTransition()
			cancelTabTransition = nil
		end
	end
	table.insert(scope, cancelTab)

	local function isEmpty(config: TabConfig): boolean
		return config.isEmpty()
	end

	local function tabObjects(config: TabConfig): { GuiObject }
		if isEmpty(config) then
			return { config.emptyState.Root }
		end
		return config.pages
	end

	local function refreshEmptyState()
		cancelTab()
		transitionGeneration += 1
		for _, config in pairs(emptyStateByTab) do
			for _, page in config.pages do
				page.Visible = false
			end
			config.emptyState.Root.Visible = false
		end

		local config = selectedTab and emptyStateByTab[selectedTab]
		if not config then
			return
		end

		local empty = isEmpty(config)
		if empty then
			config.emptyState.Root.Visible = true
		else
			for _, page in config.pages do
				page.Visible = true
			end
		end
	end

	local function selectTab(tab: TextButton, skipAnimation: boolean?)
		capacity.Update(tab)
		if selectedTab == tab then
			refreshEmptyState()
			return
		end

		local nextConfig = emptyStateByTab[tab]
		if not nextConfig then
			return
		end

		cancelTab()
		local previousTab = selectedTab
		local previousConfig = previousTab and emptyStateByTab[previousTab]
		if previousTab then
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
		transitionGeneration += 1
		local generation = transitionGeneration

		if previousTab and previousConfig and not skipAnimation then
			local direction = if previousTab.LayoutOrder < tab.LayoutOrder then 1 else -1
			cancelTabTransition = Motion.TransitionTab(
				tabObjects(previousConfig),
				tabObjects(nextConfig),
				direction,
				function()
					if
						transitionGeneration == generation
						and selectedTab == tab
						and not capacity.Popup.Root.Visible
					then
						if tab == equipmentTab then
							equipment.SetActive(true)
						elseif tab == mythlingsTab then
							mythlings.SetActive(true)
						elseif inventoryGui.Enabled and not modal.Root.Visible then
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
		else
			refreshEmptyState()
		end
	end

	table.insert(
		connections,
		LocalData.OnStateChanged:Connect(function(key, value, previous)
			if key == "inventoryCapacity" then
				local notice = CapacityInfo.Notice(previous, value)
				if notice then
					Toast.Show({ kind = "Capacity", message = notice })
				end
				capacity.Update(selectedTab)
			end
			if selectedTab == equipmentTab and (key == "equipment" or key == "combatLoadout") then
				equipment.Refresh(false)
				refreshEmptyState()
				return
			end
			if key == "mythlings" or key == "mythlingShrineSlots" then
				mythlings.Refresh(false)
			elseif key == "consumables" then
				consumableView.Replace(value or {})
				capacity.Update(selectedTab)
			elseif key == "materials" then
				materialView.Replace(value or {})
			else
				return
			end
			refreshEmptyState()
		end)
	)

	table.insert(
		scope,
		input.InputBegan:Connect(function(event)
			if not inventoryGui.Enabled or guiService.MenuIsOpen or input:GetFocusedTextBox() then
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
			if capacity.Handle(key, event.UserInputType == Enum.UserInputType.Keyboard) then
				return
			end
			if
				(modal.Root.Visible or materialView.HasPopup() or consumableView.HasPopup())
				and (key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1)
			then
				return
			end
			if selectedTab == equipmentTab then
				if
					event.UserInputType == Enum.UserInputType.Keyboard and equipment.HandleKey(key)
				then
					return
				end
				if key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.Backspace then
					if not equipment.Dismiss() then
						MenuState.Close(PANEL_NAME)
					end
				elseif not equipment.HasPopup() then
					if key == Enum.KeyCode.ButtonL1 then
						selectTab(mythlingsTab)
					elseif key == Enum.KeyCode.ButtonR1 then
						selectTab(if consumablesTab.Visible then consumablesTab else materialsTab)
					end
				end
			elseif selectedTab == mythlingsTab then
				if
					event.UserInputType == Enum.UserInputType.Keyboard and mythlings.HandleKey(key)
				then
					return
				end
				if key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.Backspace then
					if not mythlings.Dismiss() then
						MenuState.Close(PANEL_NAME)
					end
				elseif not mythlings.HasPopup() then
					if key == Enum.KeyCode.ButtonR1 then
						selectTab(equipmentTab)
					elseif key == Enum.KeyCode.ButtonL1 then
						selectTab(materialsTab)
					end
				end
			else
				local view = if selectedTab == materialsTab then materialView else consumableView
				if event.UserInputType == Enum.UserInputType.Keyboard and view.HandleKey(key) then
					return
				end
				if key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.Backspace then
					if not view.Dismiss() then
						MenuState.Close(PANEL_NAME)
					end
				elseif key == Enum.KeyCode.ButtonL1 then
					selectTab(
						if selectedTab == consumablesTab or not consumablesTab.Visible
							then equipmentTab
							else consumablesTab
					)
				elseif key == Enum.KeyCode.ButtonR1 then
					selectTab(if selectedTab == consumablesTab then materialsTab else mythlingsTab)
				end
			end
		end)
	)

	ButtonUtil.HookClick(mythlingsTab, function()
		selectTab(mythlingsTab)
	end)

	ButtonUtil.HookClick(materialsTab, function()
		selectTab(materialsTab)
	end)

	ButtonUtil.HookClick(equipmentTab, function()
		selectTab(equipmentTab)
	end)

	ButtonUtil.HookClick(consumablesTab, function()
		selectTab(consumablesTab)
	end)

	-- Cloned card templates inherit the shared scale attributes, and Panel preserves them
	-- when a viewport change supplies a new device text root.
	Panel.ApplyTextScale(inventoryGui, panel.rootScale, Theme.menuTextScale)

	local menuTransition = Motion.CreateMenuTransition({
		screenGui = inventoryGui,
		motionRoot = panel.MotionRoot,
		panelName = PANEL_NAME,
		onOpen = function()
			mythlings.Refresh(true)
			if selectedTab == mythlingsTab then
				mythlings.SetActive(true)
			end
			consumableView.Replace(LocalData.Peek("consumables") or {})
			materialView.Replace(LocalData.Peek("materials") or {})
			selectTab(mythlingsTab, true)
		end,
		onCloseStart = function()
			capacity.Popup.Close()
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
