--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Shop

local Fusion = require(game:GetService("ReplicatedStorage").Packages.Fusion)

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Ui = script.Parent.Parent
local ButtonUtil = require(Ui:WaitForChild("ButtonUtil"))
local MenuState = require(Ui:WaitForChild("State"):WaitForChild("MenuState"))
local GuideHints = require(Ui.State.GuideHints)
local Motion = require(Ui:WaitForChild("Motion"))
local Panel = require(Ui:WaitForChild("Components"):WaitForChild("Panel"))
local Theme = require(Ui:WaitForChild("Theme"))
local ViewportUtil = require(Ui.ViewportUtil)
local Shared = require(game:GetService("ReplicatedStorage").Shared.Types)
local Types = require(Ui.Parent.Types)
local Header = require(script.Parent.Inventory.Header)
local MaterialPurchase = require(script.MaterialPurchase)
local Offers = require(script.Offers)
local PurchaseHint = require(script.PurchaseHint)
local Primitives = require(Ui.Components.Panel.Primitives)

local PANEL_NAME = "Shop"
local SHOP_CONTENT_SCALE = 1.15

local function contentScale(viewport: Vector2): number
	return if Theme.IsPhone(viewport) then 1 else SHOP_CONTENT_SCALE
end

local function panelSize(viewport: Vector2): UDim2
	if Theme.IsPhone(viewport) then
		return Theme.PanelSize(viewport)
	end

	local scale = contentScale(viewport)
	local width = math.min(math.floor(viewport.X * 0.9), 1240)
	local height = math.min(600, Theme.UsableHeight(viewport) - 16)
	return UDim2.fromOffset(math.floor(width / scale), math.floor(height / scale))
end

local function Shop(
	scope: Fusion.Scope<typeof(Fusion)>,
	props: { shopView: Types.ShopViewSession, localData: Types.LocalDataApi }
): ScreenGui
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local shopGui = scope:New("ScreenGui")({
		Name = "ShopGui",
		Enabled = false,
		DisplayOrder = Theme.layer.panel,
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ClipToDeviceSafeArea = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	}) :: ScreenGui

	local panel = Panel.Create({
		parent = shopGui,
		title = "Shop",
		titleTextEm = Theme.em.panelTitleLarge,
		tabs = {
			{
				name = "Materials",
				icon = "rbxassetid://15562720000",
				color = Theme.tabIcon.materials,
			},
			{
				name = "Featured",
				icon = "rbxassetid://15909461117",
				color = Theme.tabIcon.featured,
			},
			{
				name = "Upgrades",
				icon = "rbxassetid://12338897538",
				color = Theme.tabIcon.upgrades,
			},
		},
		size = panelSize,
		accent = Theme.accent.green,
	})

	local camera = workspace.CurrentCamera
	local initialViewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local responsiveScale = Instance.new("UIScale")
	responsiveScale.Name = "ResponsiveContentScale"
	responsiveScale.Scale = contentScale(initialViewport)
	responsiveScale.Parent = panel.Card
	table.insert(
		scope,
		ViewportUtil.Observe(shopGui, function(viewport)
			responsiveScale.Scale = contentScale(viewport)
		end)
	)

	panel.Columns.Visible = false
	local featured = panel.Tabs.Featured
	featured.Visible = false
	featured.Selectable = false
	local layoutHeader, tabs = Header.Bind(panel, responsiveScale, PANEL_NAME)
	local selectedTab = panel.Tabs.Materials
	local function setFeatured(visible: boolean)
		featured.Visible = visible
		featured.Selectable = visible
		layoutHeader()
	end
	local view: Shared.ShopView? = nil
	local loading = false
	local unavailable = false
	local selected: ImageButton? = nil
	local page: CanvasGroup? = nil
	local preview: Frame? = nil
	local stopSlide: (() -> ())? = nil
	local function cancelSlide()
		if stopSlide then
			stopSlide()
			stopSlide = nil
		end
	end
	table.insert(scope, cancelSlide)
	panel.Card.SelectionGroup = true
	panel.Card.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	panel.Card.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	panel.Card.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	panel.Card.SelectionBehaviorRight = Enum.SelectionBehavior.Stop

	local clock = Primitives.NewLabel("Restock", panel.Content)
	clock.Position = UDim2.new(0, 0, 1, -24)
	clock.Size = UDim2.new(1, 0, 0, 24)
	clock.TextSize = 14
	clock.TextXAlignment = Enum.TextXAlignment.Right
	clock.TextColor3 = Theme.textColors.body
	local clockTask: thread? = nil
	local function stopClock()
		if clockTask then
			task.cancel(clockTask)
			clockTask = nil
		end
	end
	table.insert(scope, stopClock)
	local function tickClock()
		clockTask = nil
		local snapshot = view
		if unavailable then
			clock.Text = "Refresh unavailable. Reopen Shop to update."
			return
		end
		if not clock.Visible or not snapshot then
			return
		end
		local seconds = math.ceil(snapshot.refreshAt - workspace:GetServerTimeNow())
		if seconds <= 0 then
			clock.Text = "Refreshing…"
			return
		end
		clock.Text = string.format("Refreshes in %02d:%02d", math.floor(seconds / 60), seconds % 60)
		clockTask = task.delay(1, tickClock)
	end

	local function clearFocus()
		local focused = GuiService.SelectedObject
		if focused and focused:IsDescendantOf(shopGui) then
			GuiService.SelectedObject = nil
		end
	end
	local function focus(target: GuiObject)
		if
			UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
			and MenuState.GetActiveName() == PANEL_NAME
			and shopGui.Enabled
			and panel.MotionRoot.Position == UDim2.new()
		then
			GuiService.SelectedObject = target
		end
	end

	local purchase = MaterialPurchase.Create(shopGui, props.localData, props.shopView, function()
		panel.Card.Interactable = true
		focus(selected or selectedTab)
	end)
	table.insert(scope, purchase.ClearTapGuard)
	local back = Panel.PrimaryButton(panel.Content, "Back", panel.rootScale, Theme.accent.cyan)
	back.Name = "Back"
	back.Size = UDim2.new(0.25, 0, 0, 44)
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.ZIndex = 2
	back.Visible = false
	back.NextSelectionUp = panel.CloseButton
	back.NextSelectionDown = back
	back.NextSelectionLeft = back
	back.NextSelectionRight = back
	local function hidePreview()
		if preview then
			preview:Destroy()
			preview = nil
			back.Visible = false
			panel.CloseButton.NextSelectionDown = tabs[#tabs]
			if page then
				page.Visible = true
			end
			focus(selected or selectedTab)
		end
	end
	ButtonUtil.HookClick(back, hidePreview)
	local function inspect(card: ImageButton, entry: Offers.Entry)
		if
			not page
			or card.Parent ~= page
			or preview
			or purchase.Root.Visible
			or MenuState.GetActiveName() ~= PANEL_NAME
		then
			return
		end
		selected = card
		if entry.material and not unavailable then
			if view and workspace:GetServerTimeNow() < view.refreshAt then
				purchase.Open(entry.material)
				panel.Card.Interactable = not purchase.Root.Visible
			end
			return
		end
		page.Visible = false
		local root = Primitives.NewFrame("Preview", panel.Content)
		root.Size = UDim2.new(1, 0, 1, if clock.Visible then -28 else 0)
		preview = root
		Offers.Draw(root, entry, true, true)
		back.Position = UDim2.new(0.17, 0, 1, if clock.Visible then -40 else -12)
		back.Visible = true
		panel.CloseButton.NextSelectionDown = back
		focus(back)
	end

	local function restoreFocus()
		purchase.Fit()
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then
			clearFocus()
		elseif purchase.Root.Visible then
			focus(purchase.Cancel)
		else
			focus(if preview then back else selectedTab)
		end
	end
	table.insert(scope, panel.MotionRoot:GetPropertyChangedSignal("Position"):Connect(restoreFocus))
	table.insert(
		scope,
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			layoutHeader()
			restoreFocus()
		end)
	)

	local materialCards: { [Shared.ShopOfferView]: ImageButton } = {}
	local function buildPage(tab: TextButton): CanvasGroup
		table.clear(materialCards)
		local root = Instance.new("CanvasGroup")
		root.Name = tab.Name .. "Offers"
		root.Size = UDim2.new(1, 0, 1, if clock.Visible then -28 else 0)
		root.BackgroundTransparency = 1
		root.Parent = panel.Content
		local entries = if view then Offers.List(tab.Name, view, props.localData) else {}
		local cards: { ImageButton } = {}
		selected = nil
		local maxed = tab == panel.Tabs.Upgrades and #entries > 0
		for _, quote in if view then view.upgrades else {} do
			if quote.nextCapacity then
				maxed = false
			end
		end
		if #entries == 0 or maxed then
			local empty = Panel.CreateEmptyState({ parent = root, root = panel.rootScale })
			empty.Root.Visible = true
			local icon = tab:FindFirstChild("Icon", true) :: ImageLabel
			empty.Icon.Image = icon.Image
			empty.Icon.ImageColor3 = icon.ImageColor3
			empty.IconDisc.BackgroundColor3 = icon.ImageColor3
			empty.TitleLabel.Text = if loading
				then "Loading Shop…"
				elseif maxed then "Maximum Inventory capacity"
				else "Shop unavailable"
			empty.BodyLabel.Text = if loading
				then ""
				elseif maxed then "All Inventory upgrades purchased."
				else "Reopen the Shop to try again."
			return root
		end
		local columns = math.min(3, #entries)
		local rows = math.ceil(#entries / columns)
		for index, entry in entries do
			local card = Instance.new("ImageButton")
			card.Name = entry.id
			card.Image = ""
			card.BorderSizePixel = 0
			card.Size = UDim2.new(1 / columns, -12, 1 / rows, -12)
			card.Position = UDim2.new(
				((index - 1) % columns) / columns,
				6,
				math.floor((index - 1) / columns) / rows,
				6
			)
			card.Parent = root
			if entry.material then
				materialCards[entry.material] = card
			end
			Offers.Draw(card, entry, #entries == 1, false)
			Theme.Ring(card, entry.color, 2).Transparency = 0.4
			local outline = Primitives.NewFrame("Focus", nil)
			outline.Size = UDim2.fromScale(1, 1)
			Theme.Corner(outline, Theme.radius.cell)
			Theme.Ring(outline, Theme.textColors.strong, 3)
			card.SelectionImageObject = outline
			card.Destroying:Once(function()
				outline:Destroy()
			end)
			card.SelectionGained:Connect(function()
				if page == root and not preview then
					selected = card
					tab.NextSelectionDown = card
				end
			end)
			ButtonUtil.HookClick(card, function()
				inspect(card, entry)
			end)
			cards[index] = card
		end
		for index, card in cards do
			card.NextSelectionLeft = if (index - 1) % columns == 0 then card else cards[index - 1]
			card.NextSelectionRight = if index % columns == 0
				then card
				else cards[index + 1] or card
			card.NextSelectionDown = cards[index + columns] or card
			card.NextSelectionUp = cards[index - columns] or tab
		end
		selected = cards[1]
		tab.NextSelectionDown = cards[1]
		return root
	end

	local outgoing: CanvasGroup? = nil
	GuideHints.Bind(scope, PANEL_NAME, function(hint): (GuiObject?, string?)
		local snapshot = view
		if
			hint.kind ~= "Buy"
			or not snapshot
			or unavailable
			or preview
			or outgoing
			or panel.MotionRoot.Position ~= UDim2.new()
			or workspace:GetServerTimeNow() >= snapshot.refreshAt
		then
			return nil, nil
		end
		for _, offer in snapshot.offers do
			if offer.materialId ~= hint.materialId then
				continue
			end
			if purchase.Root.Visible then
				return purchase.Hint(offer, hint.quantity, hint.cost)
			end
			if not PurchaseHint.Step(offer, hint.quantity, hint.cost, nil) then
				return nil, nil
			end
			if selectedTab ~= panel.Tabs.Materials then
				return panel.Tabs.Materials, nil
			end
			-- Keep the tabs and adjacent Material cards clear of floating text.
			return materialCards[offer], nil
		end
		return nil, nil
	end)
	local function removeOutgoing()
		cancelSlide()
		if outgoing then
			outgoing:Destroy()
			outgoing = nil
		end
	end
	local function show(tab: TextButton, animate: boolean)
		purchase.Close()
		if tab ~= selectedTab then
			purchase.ClearTapGuard()
		end
		panel.Card.Interactable = true
		removeOutgoing()
		hidePreview()
		local previous = selectedTab
		previous.NextSelectionDown = previous
		Panel.SetTabActive(previous, false, panel.accent)
		selectedTab = tab
		Panel.SetTabActive(tab, true, panel.accent)
		clock.Visible = view ~= nil and (unavailable or tab ~= panel.Tabs.Upgrades)
		stopClock()
		tickClock()
		local old = page
		local incoming = buildPage(tab)
		page = incoming
		focus(tab)
		if old and animate then
			outgoing = old
			old.Interactable = false
			stopSlide = Motion.TransitionTab(
				{ old },
				{ incoming },
				if previous.LayoutOrder < tab.LayoutOrder then 1 else -1,
				function()
					old:Destroy()
					outgoing = nil
					if not preview and not purchase.Root.Visible then
						focus(selected or tab)
					end
				end
			)
		elseif old then
			old:Destroy()
		end
	end
	local function selectTab(tab: TextButton)
		if purchase.Root.Visible or not tab.Visible then
			return
		end
		if tab == selectedTab then
			if preview then
				hidePreview()
			else
				focus(selected or tab)
			end
		else
			show(tab, true)
		end
	end
	for _, tab in panel.Tabs do
		ButtonUtil.HookClick(tab, function()
			selectTab(tab)
		end)
	end
	table.insert(
		scope,
		UserInputService.InputBegan:Connect(function(input)
			if
				MenuState.GetActiveName() ~= PANEL_NAME
				or GuiService.MenuIsOpen
				or UserInputService:GetFocusedTextBox()
			then
				return
			end
			local key = input.KeyCode
			if key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.Backspace then
				if purchase.Root.Visible then
					purchase.Dismiss()
				elseif preview then
					hidePreview()
				else
					MenuState.Close(PANEL_NAME)
				end
			elseif
				not preview and (key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1)
			then
				local index = assert(table.find(tabs, selectedTab))
				local delta = if key == Enum.KeyCode.ButtonL1 then -1 else 1
				selectTab(tabs[(index - 1 + delta) % #tabs + 1])
			end
		end)
	)

	Panel.ApplyTextScale(shopGui, panel.rootScale, Theme.menuTextScale)
	local menuTransition = Motion.CreateMenuTransition({
		screenGui = shopGui,
		motionRoot = panel.MotionRoot,
		panelName = PANEL_NAME,
		onOpen = function()
			loading = true
			unavailable = false
			view = nil
			setFeatured(false)
			show(panel.Tabs.Materials, false)
			props.shopView.Open(function(snapshot)
				local initial = loading
				loading = false
				unavailable = snapshot == nil
				view = snapshot or view
				setFeatured(
					snapshot ~= nil and #Offers.List("Featured", snapshot, props.localData) > 0
				)
				local target = if initial
						and featured.Visible
						and selectedTab == panel.Tabs.Materials
					then featured
					elseif selectedTab.Visible then selectedTab
					else panel.Tabs.Materials
				show(target, false)
			end)
		end,
		onCloseStart = function()
			purchase.Close()
			purchase.ClearTapGuard()
			props.shopView.Close()
			stopClock()
			removeOutgoing()
			clearFocus()
			view = nil
		end,
	})
	local unregisterMenu = MenuState.Register(PANEL_NAME, menuTransition)
	table.insert(scope, unregisterMenu)
	table.insert(scope, menuTransition.Destroy)
	return shopGui
end

return Shop
