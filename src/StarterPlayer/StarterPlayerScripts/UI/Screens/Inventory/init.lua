--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory

local Fusion = require(game:GetService("ReplicatedStorage").Packages.Fusion)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(script.Parent.Parent.Parent.Types)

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
	--
	-- The inventory is the panel the design system was derived from, so it composes the shell
	-- verbatim: header (identity · 88px tabs · coin pill + ✕), body split grid 2/3 · details
	-- 1/3, and a details column of hero art, hero stats and a footer button.
	--
	-- Flavour text lives behind the [ i ] button, while each selected item exposes its primary
	-- action in the details footer and secondary actions through the adjacent overflow menu.

	local Players = game:GetService("Players")
	local LocalData = props.localData

	-- Identifies this panel to ModalState, which owns the backdrop and input guard.
	local PANEL_NAME = "Inventory"

	-- Modules
	local Ui = script.Parent.Parent
	local ButtonUtil = require(Ui:WaitForChild("ButtonUtil"))
	local CardList = require(Ui:WaitForChild("Components"):WaitForChild("CardList"))
	local MenuState = require(Ui:WaitForChild("State"):WaitForChild("MenuState"))
	local Motion = require(Ui:WaitForChild("Motion"))
	local Theme = require(Ui:WaitForChild("Theme"))
	local ViewportUtil = require(Ui.ViewportUtil)
	local Panel = require(Ui:WaitForChild("Components"):WaitForChild("Panel"))
	local MaterialsMeta = require(ReplicatedStorage.Shared.Configurations.Materials)

	local SELL_ICON = "rbxassetid://112895221053745"
	local INVENTORY_CONTENT_SCALE = 1.15

	local inventoryGui = scope:New("ScreenGui")({
		Name = "InventoryGui",
		Enabled = false,
		DisplayOrder = Theme.layer.panel,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	}) :: ScreenGui

	--- Material categories are stored lowercase, but every other label in the
	--- panel is title case, so they are capitalised for display rather than in the metadata.
	local function titleCase(value: string): string
		return (value:gsub("^%l", string.upper))
	end

	local input = game:GetService("UserInputService")
	local guiService = game:GetService("GuiService")
	local useShowcase = true
	local function inventoryContentScale(viewport: Vector2): number
		if Theme.IsPhone(viewport) or (useShowcase and viewport.Y < 650) then
			return 1
		end
		if
			useShowcase
			and (
				guiService:IsTenFootInterface()
				or input.PreferredInput == Enum.PreferredInput.Gamepad
			)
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
				- (
					if useShowcase
						then Theme.metric.hotbarSlot + Theme.platform.topbarEdgePadding + 12
						else 16
				)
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

	local inventoryScale = Instance.new("UIScale")
	inventoryScale.Name = "ResponsiveContentScale"
	inventoryScale.Scale = inventoryContentScale(
		workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	)
	inventoryScale.Parent = panel.Card

	table.insert(
		connections,
		ViewportUtil.Observe(inventoryGui, function(viewport)
			inventoryScale.Scale = inventoryContentScale(viewport)
			panel.TitleLabel.Visible = not useShowcase or viewport.X >= 690
		end)
	)

	local mythlingsTab = panel.Tabs.Mythlings
	local equipmentTab = panel.Tabs.Equipment
	local consumablesTab = panel.Tabs.Consumables
	local materialsTab = panel.Tabs.Materials

	--------------------------------------------------------------------------------
	-- Grids
	--------------------------------------------------------------------------------

	--- Each tab owns a grid; only the selected one is visible, so the 2/3 column always holds
	--- exactly one set of cells.
	local function newGridColumn(name: string): ScrollingFrame
		local holder = Instance.new("CanvasGroup")
		holder.Name = name
		holder.Size = UDim2.fromScale(1, 1)
		holder.BackgroundTransparency = 1
		holder.BorderSizePixel = 0
		holder.Visible = false
		holder.Parent = panel.Grid
		return Panel.CreateGrid(holder)
	end

	local consumablesFrame = newGridColumn("ConsumablesFrame")
	local materialsFrame = newGridColumn("MaterialsFrame")

	local materialsCardTemplate = Panel.CreateCellTemplate({
		parent = materialsFrame,
		quantity = true,
		root = panel.rootScale,
	})
	local consumablesCardTemplate = Panel.CreateCellTemplate({
		parent = consumablesFrame,
		quantity = true,
		root = panel.rootScale,
	})

	--------------------------------------------------------------------------------
	-- Details panes
	--------------------------------------------------------------------------------

	--- Both tabs get their own details column inside the shell's details slot, toggled with
	--- the grid so tab switching swaps the whole 1/3 column at once.
	local function newDetailsColumn(name: string): CanvasGroup
		local column = Instance.new("CanvasGroup")
		column.Name = name
		column.Size = UDim2.fromScale(1, 1)
		column.BackgroundTransparency = 1
		column.BorderSizePixel = 0
		column.Visible = false
		column.Parent = panel.Details
		return column
	end

	local materialInfoColumn = newDetailsColumn("MaterialInfo")
	local consumableInfoColumn = newDetailsColumn("ConsumableInfo")
	local materialInfo = Panel.CreateDetails({
		parent = materialInfoColumn,
		root = panel.rootScale,
		accent = Theme.accent.gold,
		stats = 2,
		info = true,
		overflow = true,
	})
	local consumableInfo = Panel.CreateDetails({
		parent = consumableInfoColumn,
		root = panel.rootScale,
		accent = Theme.accent.gold,
		stats = 3,
		info = true,
		primary = "Add to Hotbar",
		overflow = true,
	})

	if consumableInfo.PrimaryButton then
		consumableInfo.PrimaryButton:SetAttribute("ServerAction", "AddToHotbar")
		Panel.SetButtonEnabled(consumableInfo.PrimaryButton, false, Theme.tabIcon.consumables)
	end

	local actionMenu = Panel.CreateActionMenu({
		parent = panel.Details,
		root = panel.rootScale,
		items = {
			{
				id = "Sell",
				label = "Sell",
				icon = SELL_ICON,
				iconColor = Theme.accent.gold,
				enabled = false,
			},
		},
	})
	actionMenu.Options.Sell:SetAttribute("ServerAction", "Sell")

	local function connectOverflow(details: Panel.Details, category: string)
		local button = details.SecondaryButton
		if not button then
			return
		end
		button:SetAttribute("InventoryCategory", category)
		ButtonUtil.HookClick(button, function()
			actionMenu.Root:SetAttribute("InventoryCategory", category)
			actionMenu.Toggle(button)
		end)
	end

	connectOverflow(consumableInfo, "Consumables")
	connectOverflow(materialInfo, "Materials")

	for _, details in ipairs({ consumableInfo, materialInfo }) do
		if details.Footer then
			details.Footer.Visible = false
		end
	end

	local function showActions(details: Panel.Details)
		if details.Footer then
			details.Footer.Visible = true
		end
		actionMenu.Close()
	end

	--------------------------------------------------------------------------------
	-- Lore modal
	--------------------------------------------------------------------------------

	local loreModal = Panel.CreateModal({
		parent = inventoryGui,
		root = panel.rootScale,
		name = "LoreModal",
		subtitle = true,
		body = true,
	})

	--------------------------------------------------------------------------------
	-- State
	--------------------------------------------------------------------------------

	local selectedTab: TextButton? = nil

	local mythlings =
		Mythlings.Create(panel, inventoryGui, inventoryScale, LocalData, props.inventoryController)
	local close = Panel.CloseButton(panel.Header:WaitForChild("Actions"))
	close.Size = UDim2.fromOffset(42, 42)
	ButtonUtil.HookClick(close, function()
		MenuState.Close(PANEL_NAME)
	end)

	local materialList = Materials.Create({
		template = materialsCardTemplate,
		parent = materialsFrame,
		details = materialInfo,
		onSelected = showActions,
	})

	local equipment =
		Equipment.Create(panel, inventoryGui, inventoryScale, LocalData, props.inventoryController)
	table.insert(scope, equipment.Destroy)
	local consumableList = Consumables.Create({
		template = consumablesCardTemplate,
		parent = consumablesFrame,
		details = consumableInfo,
		onSelected = showActions,
	})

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
	local function emptyList<T>(list: CardList.List<T>)
		return function()
			return list:GetSelectedId() == nil
		end
	end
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
			"Craft Equipment at your Station or buy a Featured Shop offer."
		),
		[consumablesTab] = newTabConfig(
			emptyList(consumableList),
			{ consumablesFrame.Parent :: GuiObject, consumableInfoColumn },
			"Consumables",
			"rbxassetid://16181402439",
			Theme.tabIcon.consumables,
			"No Consumables yet",
			"Craft Consumables at a Crafting Station."
		),
		[materialsTab] = newTabConfig(
			emptyList(materialList),
			{ materialsFrame.Parent :: GuiObject, materialInfoColumn },
			"Materials",
			"rbxassetid://15562720000",
			Theme.tabIcon.materials,
			"No Materials yet",
			"Assign Mythlings to Shrines and collect their output."
		),
	}

	local function updateScale()
		useShowcase = selectedTab == mythlingsTab or selectedTab == equipmentTab
		local viewport = if workspace.CurrentCamera
			then workspace.CurrentCamera.ViewportSize
			else Vector2.new(1280, 720)
		panel.TitleLabel.Visible = not useShowcase or viewport.X >= 690
		inventoryScale.Scale = inventoryContentScale(viewport)
		panel.Card.Size = inventoryPanelSize(viewport)
	end
	table.insert(
		scope,
		input:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			updateScale()
			local focused = guiService.SelectedObject
			if
				input.PreferredInput == Enum.PreferredInput.Touch
				and focused
				and focused:IsDescendantOf(inventoryGui)
			then
				guiService.SelectedObject = nil
			end
			if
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
			Panel.SetDetailsVisible(panel, true)
			return
		end

		local empty = isEmpty(config)
		Panel.SetDetailsVisible(panel, not empty)
		if empty then
			actionMenu.Close()
			config.emptyState.Root.Visible = true
		else
			for _, page in config.pages do
				page.Visible = true
			end
		end
	end

	--- The [ i ] button on each hero frame opens the lore modal, which is the only place
	--- flavour text appears.
	local function openLore(
		title: string,
		subtitle: string,
		body: string,
		tint: Color3,
		icon: string
	)
		loreModal.TitleLabel.Text = title
		loreModal.IconDisc.BackgroundColor3 = tint
		loreModal.IconDisc.Image = icon
		if loreModal.SubtitleLabel then
			loreModal.SubtitleLabel.Text = subtitle
			loreModal.SubtitleLabel.TextColor3 = tint
		end
		if loreModal.BodyLabel then
			loreModal.BodyLabel.Text = body
		end
		loreModal:Open()
	end

	if materialInfo.InfoButton then
		ButtonUtil.HookClick(materialInfo.InfoButton, function()
			local id = materialList:GetSelectedId()
			local metadata = id and MaterialsMeta[id]
			if not metadata then
				return
			end
			openLore(
				metadata.displayName,
				titleCase(metadata.category),
				metadata.description,
				Color3.fromHex(metadata.guiColor),
				metadata.thumbnail
			)
		end)
	end

	if consumableInfo.InfoButton then
		ButtonUtil.HookClick(consumableInfo.InfoButton, function()
			local id = consumableList:GetSelectedId()
			local entry = id and consumableList:GetData(id)
			if not id or not entry then
				return
			end
			local metadata = entry and Consumables.GetMetadata(entry.consumableId or id)
			if not metadata then
				return
			end
			local rarity = metadata.rarity or "Common"
			openLore(
				metadata.displayName or titleCase(entry.consumableId or id),
				`{Theme.Tier(rarity)} · {metadata.category or "Consumable"}`,
				metadata.description or "A Consumable used in the Arena.",
				Theme.RarityColor(rarity),
				metadata.thumbnail or ""
			)
		end)
	end

	--------------------------------------------------------------------------------
	-- Tabs
	--------------------------------------------------------------------------------

	local function selectTab(tab: TextButton, skipAnimation: boolean?)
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

		actionMenu.Close()
		Panel.SetTabActive(tab, true, panel.accent)
		selectedTab = tab
		close.Visible = tab == mythlingsTab or tab == equipmentTab
		if tab == equipmentTab then
			equipment.Refresh(true)
		end
		equipment.SetActive(tab == equipmentTab, previousTab ~= nil and not skipAnimation)
		mythlings.SetActive(tab == mythlingsTab, previousTab ~= nil and not skipAnimation)
		if
			tab ~= mythlingsTab
			and (
				guiService:IsTenFootInterface()
				or input.PreferredInput == Enum.PreferredInput.Gamepad
			)
		then
			guiService.SelectedObject = tab
		end
		updateScale()
		transitionGeneration += 1
		local generation = transitionGeneration

		if previousTab and previousConfig and not skipAnimation then
			local nextIsEmpty = isEmpty(nextConfig)
			if not nextIsEmpty then
				Panel.SetDetailsVisible(panel, true)
			end

			local direction = if previousTab.LayoutOrder < tab.LayoutOrder then 1 else -1
			cancelTabTransition = Motion.TransitionTab(
				tabObjects(previousConfig),
				tabObjects(nextConfig),
				direction,
				function()
					if transitionGeneration == generation and selectedTab == tab then
						Panel.SetDetailsVisible(panel, not nextIsEmpty)
						if tab == equipmentTab then
							equipment.SetActive(true)
						elseif tab == mythlingsTab then
							mythlings.SetActive(true)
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
		LocalData.OnStateChanged:Connect(function(key, value)
			if
				selectedTab == equipmentTab
				and (key == "equipment" or key == "combatLoadout" or key == "inventoryUpgrades")
			then
				equipment.Refresh(false)
				if key ~= "inventoryUpgrades" then
					refreshEmptyState()
					return
				end
			end
			if key == "mythlings" or key == "inventoryUpgrades" or key == "mythlingShrineSlots" then
				mythlings.Refresh(false)
			elseif key == "consumables" then
				consumableList:Replace(value or {})
			elseif key == "materials" then
				materialList:Replace(value or {})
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
			local key = event.KeyCode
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
						selectTab(consumablesTab)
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
			elseif
				not loreModal.Root.Visible
				and (
					(selectedTab == consumablesTab and key == Enum.KeyCode.ButtonL1)
					or (selectedTab == materialsTab and key == Enum.KeyCode.ButtonR1)
				)
			then
				selectTab(if selectedTab == consumablesTab then equipmentTab else mythlingsTab)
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
			consumableList:Replace(LocalData.Peek("consumables") or {})
			materialList:Replace(LocalData.Peek("materials") or {})
			selectTab(mythlingsTab, true)
		end,
		onCloseStart = function()
			mythlings.SetActive(false)
			local focused = guiService.SelectedObject
			if focused and focused:IsDescendantOf(inventoryGui) then
				guiService.SelectedObject = nil
			end
			equipment.SetActive(false)
			cancelTab()
			loreModal:Close()
			actionMenu.Close()
		end,
	})
	local unregisterMenu = MenuState.Register(PANEL_NAME, menuTransition)
	table.insert(scope, unregisterMenu)
	table.insert(scope, menuTransition.Destroy)

	return inventoryGui
end

return Inventory
