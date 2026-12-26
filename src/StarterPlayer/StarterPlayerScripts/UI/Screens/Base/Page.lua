--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base/Page

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local Config = ReplicatedStorage.Shared.Configurations
local Shared = require(ReplicatedStorage.Shared.Types)
local Bases = require(Config.Bases)
local Shrines = require(Config.Shrines)
local Materials = require(Config.Materials)
local Ui = script.Parent.Parent.Parent
local Inventory = script.Parent.Parent.Inventory
local Gallery = require(Inventory.Gallery)
local PhoneLayout = require(Inventory.PhoneLayout)
local number = require(Inventory.MaterialDetails).Number
local StackDetails = require(Inventory.StackDetails)
local Preview = require(Ui.EquipmentPreviewUtil)
local Panel = require(Ui.Components.Panel)
local ElementIcon = require(Ui.Components.ElementIcon)
local Primitives = require(Ui.Components.Panel.Primitives)
local ButtonUtil = require(Ui.ButtonUtil)
local Theme = require(Ui.Theme)
local Locations = require(script.Parent.Locations)

local Page = {}
local FIRE_ID = "fire_shrine"
local DISABLED: { [string]: string } = {
	InsufficientMaterials = "More Materials needed",
	InsufficientGold = "Not enough Gold",
	BaseFull = "No open slots",
	MaxBaseSlots = "Maximum build slots unlocked",
}

local function placementOffer(view: Shared.BaseView): Shared.ShrineBuildOffer?
	for _, offer in view.buildOffers do
		if offer.shrineId == FIRE_ID then
			return offer
		end
	end
	return nil
end

function Page.Create(
	root: CanvasGroup,
	tab: TextButton,
	scale: UIScale,
	view: Shared.BaseView,
	selection: { slot: number? },
	submit: (string?, number?) -> boolean
)
	local building = tab.Name == "Shrines"
	local accent = if building then Theme.accent.gold else Theme.tabIcon.upgrades
	local status = view.status
	local left = Primitives.NewFrame("Gallery", root)
	local heading = Primitives.NewLabel("Heading", left)
	heading.Text = if not building
		then "Materials"
		elseif status.usedShrineSlots == status.unlockedShrineSlots then "Shrine slots"
		else "Choose a slot"
	heading.TextSize = 18
	heading.Size = UDim2.fromScale(0.58, 1)
	local count = Primitives.NewLabel("Count", left)
	count.Size = UDim2.fromScale(0.52, 1)
	count.Position = UDim2.fromScale(0.48, 0)
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.TextSize = 16
	count.TextColor3 = Theme.textColors.body
	count.Text = if building
		then `{status.usedShrineSlots} / {status.unlockedShrineSlots} built`
		else "Owned / required"

	local grid = Primitives.NewFrame("Items", left)
	local cells = Instance.new("UIGridLayout")
	cells.SortOrder = Enum.SortOrder.LayoutOrder
	cells.CellPadding = UDim2.fromOffset(10, 10)
	cells.FillDirectionMaxCells = 2
	cells.Parent = grid
	local details = StackDetails(
		root,
		if building then "Shrine" else "Expansion",
		accent,
		if building then "Build" else "Unlock",
		if building then "Build cost" else "Build slots",
		if building then "Mythling slots" else "Gold",
		if building then "Storage" else "Each Material"
	)
	local info = details.InfoButton
	local action = details.Primary
	details.SecondaryButton.Visible = false
	action.Size = UDim2.new(1, 0, 0, 48)
	action.NextSelectionRight = action
	action.NextSelectionDown = action
	info.NextSelectionUp = tab
	info.NextSelectionLeft = tab
	action.NextSelectionLeft = tab
	tab.NextSelectionDown = info
	ButtonUtil.HookClick(info, details.Information.Toggle)

	local function enable(eligible: boolean, label: string, reason: string?)
		action.Text = if eligible then label else DISABLED[reason or ""] or "Unavailable"
		Panel.SetButtonEnabled(action, eligible, accent)
		info.NextSelectionDown = if eligible then action else info
	end

	if building then
		local offer = placementOffer(view)
		local meta = Shrines[FIRE_ID]
		local level = meta.levels[meta.initialLevel]
		details.Gradient.Color = Theme.ElementGradient(meta.element, accent)
		details.Title.Text = meta.displayName
		local showElement = ElementIcon.Bind(details.Subtitle)
		showElement(meta.element, meta.element)
		details.Source.Text = `Level {meta.initialLevel}`
		details.First.Text = tostring(level.workerSlots)
		details.Second.Text = `{number(level.capacity)} Materials`
		details.Information.Set(
			FIRE_ID,
			"Produces Fire Material with an assigned Fire Mythling. Slot positions are shown as you face the Base from the Arena bridge.",
			if offer then `Build cost · {number(offer.goldCost)} Gold` else nil
		)
		details.Value.Text = if offer then `{number(offer.goldCost)} Gold` else "—"
		details.Value.TextColor3 = Theme.accent.gold
		local assets = ReplicatedStorage.Assets:FindFirstChild("Shrines")
		local model = assets and assets:FindFirstChild(Bases.shrineTemplates[FIRE_ID])
		local box = Primitives.NewFrame("Model", details.Art)
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromScale(0.5, 0.5)
		box.Size = UDim2.fromScale(1, 1)
		Instance.new("UIAspectRatioConstraint").Parent = box
		if not Preview.Render(box, model, CFrame.Angles(math.rad(22), math.rad(158), 0)) then
			ElementIcon.Set(details.Art, meta.element)
		end
		enable(false, "", if offer then offer.buildCode else nil)
		Locations.Bind(grid, view, tab, info, action, selection.slot, function(id)
			selection.slot = id
			if offer then
				enable(offer.canBuild, `Build in slot {id}`, offer.buildCode)
			end
		end)
	else
		local expansion = assert(view.expansion, "[Page] Missing Base expansion")
		details.Title.Text = "Expansion"
		details.Gradient.Color = Theme.ElementGradient(nil, accent)
		details.Subtitle.Text = "+1 Shrine slot"
		details.Subtitle.TextColor3 = accent:Lerp(Theme.textColors.strong, 0.35)
		details.Source.Text = "Permanent"
		details.Art.Image = (tab:FindFirstChild("Icon", true) :: ImageLabel).Image
		details.Art.ImageColor3 = accent
		details.Value.Text = `{status.unlockedShrineSlots} → {expansion.nextUnlockedSlots}`
		details.First.Text = number(expansion.goldCost)
		details.Second.Text = number(expansion.materialQuantity)
		details.Information.Set(
			"Expand",
			`Unlock slot {expansion.nextUnlockedSlots} permanently. Pay {number(expansion.goldCost)} Gold and {expansion.materialQuantity} of each Material from Inventory.`,
			nil
		)
		for index, cost in expansion.materials do
			local meta = Materials[cost.materialId]
			local card, icon, title, state =
				Locations.Card(grid, index, meta.element or meta.displayName)
			card.Name = cost.materialId
			ElementIcon.Set(icon, meta.element)
			local visual = Theme.Element(meta.element)
			if visual then
				title.TextColor3 = visual.tint
				card.BackgroundColor3 = Theme.textColors.strong
				local gradient = Instance.new("UIGradient")
				gradient.Rotation = 180
				gradient.Color = Theme.ElementGradient(meta.element, accent)
				gradient.Parent = card
			end
			state.Text = `{number(cost.ownedQuantity)} / {number(cost.quantity)}`
			if cost.ownedQuantity < cost.quantity then
				state.TextColor3 = Theme.accent.red
			end
		end
		enable(
			expansion.canPurchase,
			`Unlock slot {expansion.nextUnlockedSlots}`,
			expansion.purchaseCode
		)
	end

	ButtonUtil.HookClick(action, function()
		if not action.Active or not root.Interactable or not root.Visible then
			return
		end
		if submit(if building then FIRE_ID else nil, if building then selection.slot else nil) then
			action.Text = if building then "Building…" else "Expanding…"
			Panel.SetButtonEnabled(action, false)
			grid.Interactable = false
		end
	end)
	local function layout()
		local size = root.AbsoluteSize / scale.Scale
		local phone = Gallery.Phone(size)
		details.Layout(phone, size)
		if building and not phone then
			details.Art.Position = UDim2.fromScale(0.4, 0.015)
			details.Art.Size = UDim2.fromScale(0.48, 0.97)
		end
		local width = if phone then PhoneLayout.Split(size.X) else math.floor(size.X * 0.61) - 8
		local top = if phone then 28 else 38
		left.Size = UDim2.new(0, width, 1, 0)
		heading.Size = UDim2.new(0.58, 0, 0, top - 5)
		count.Size = UDim2.new(0.52, 0, 0, top - 5)
		heading.TextSize = if phone then 15 else 18
		count.TextSize = if phone then 14 else 16
		grid.Position = UDim2.fromOffset(3, top)
		grid.Size = UDim2.new(1, -6, 1, -top - 4)
		local gap = if phone then 7 else 10
		cells.CellPadding = UDim2.fromOffset(gap, gap)
		cells.CellSize = UDim2.new(0.5, -math.ceil(gap / 2), 1 / 3, -math.ceil(2 * gap / 3))
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	return function()
		if details.Information.Dismiss() then
			return true
		end
		local focused = GuiService.SelectedObject
		if focused and focused:IsDescendantOf(details.Root) then
			GuiService.SelectedObject = tab.NextSelectionDown
			if GuiService.SelectedObject == info then
				GuiService.SelectedObject = tab
			end
			return true
		end
		return false
	end
end

return table.freeze(Page)
