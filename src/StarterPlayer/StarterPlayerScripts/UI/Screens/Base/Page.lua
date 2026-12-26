--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base/Page

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local Config = ReplicatedStorage.Shared.Configurations
local Shared = require(ReplicatedStorage.Shared.Types)
local Shrines = require(Config.Shrines)
local Ui = script.Parent.Parent.Parent
local Inventory = script.Parent.Parent.Inventory
local Gallery = require(Inventory.Gallery)
local PhoneLayout = require(Inventory.PhoneLayout)
local number = require(Inventory.MaterialDetails).Number
local StackDetails = require(Inventory.StackDetails)
local ShrinePreview = require(script.Parent.Parent.ShrinePreview)
local Panel = require(Ui.Components.Panel)
local ElementIcon = require(Ui.Components.ElementIcon)
local Primitives = require(Ui.Components.Panel.Primitives)
local ButtonUtil = require(Ui.ButtonUtil)
local Theme = require(Ui.Theme)
local Locations = require(script.Parent.Locations)
local Picker = require(script.Parent.Picker)
local Payment = require(script.Parent.Payment)
local Offers = require(script.Parent.Offers)

local Page = {}
export type Selection = { slot: number?, shrineId: string?, unlock: number? }
local DISABLED: { [string]: string } = {
	InsufficientMaterials = "More Materials needed",
	InsufficientGold = "Not enough Gold",
	BaseFull = "No open slots",
}

function Page.Create(
	root: CanvasGroup,
	tab: TextButton,
	scale: UIScale,
	view: Shared.BaseView,
	selection: Selection,
	submit: (string?, number?) -> boolean
)
	local status = view.status
	local options = Offers.List(view)
	local offer = Offers.Selected(options, selection.shrineId)
	local expansion = view.expansion
	if offer then
		selection.shrineId = offer.shrineId
	end
	if not expansion or expansion.nextUnlockedSlots ~= selection.unlock then
		selection.unlock = nil
	end
	local left = Primitives.NewFrame("Gallery", root)
	local heading = Primitives.NewLabel("Heading", left)
	heading.Text = if status.unlockedShrineSlots == status.maxShrineSlots
		then "Maximum build slots unlocked"
		elseif status.usedShrineSlots == status.unlockedShrineSlots then "Shrine slots"
		else "Choose a slot"
	heading.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.Parent = heading
	local count = Primitives.NewLabel("Count", left)
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.TextColor3 = Theme.textColors.body
	count.Text = `{status.usedShrineSlots} / {status.unlockedShrineSlots} built`
	local grid = Primitives.NewFrame("Items", left)
	local cells = Instance.new("UIGridLayout")
	cells.SortOrder = Enum.SortOrder.LayoutOrder
	cells.FillDirectionMaxCells = 2
	cells.Parent = grid

	local gold = Theme.accent.gold
	local details =
		StackDetails(root, "Shrine", gold, "Build", "Build cost", "Mythling slots", "Storage")
	local info, action = details.InfoButton, details.Primary
	local showElement = ElementIcon.Bind(details.Subtitle)
	details.SecondaryButton.Visible = false
	action.Size = UDim2.new(1, 0, 0, 48)
	action.NextSelectionRight = action
	action.NextSelectionDown = action
	info.NextSelectionUp = tab
	ButtonUtil.HookClick(info, details.Information.Toggle)
	local costs: Frame? = nil
	local ingredients = ""
	if expansion then
		costs, ingredients = Payment(details.Tiles, expansion)
	end
	local function enable(canBuy: boolean, label: string, reason: string?)
		action.Text = if canBuy then label else DISABLED[reason or ""] or label
		Panel.SetButtonEnabled(
			action,
			canBuy,
			if selection.unlock then Theme.tabIcon.upgrades else gold
		)
		info.NextSelectionDown = if canBuy then action else info
	end

	local previewId: string? = nil
	local function preview()
		local building = not selection.unlock
		local first = details.First.Parent :: Frame
		local second = details.Second.Parent :: Frame
		first.Visible = building
		second.Visible = building
		if costs then
			costs.Visible = not building
		end
		local chosen = offer
		local id = if building and chosen then chosen.shrineId else nil
		if id ~= previewId then
			local old = details.Art:FindFirstChild("Model")
			if old then
				old:Destroy()
			end
			previewId = id
			details.Art.Image = ""
			details.Art.ImageColor3 = Color3.new(1, 1, 1)
			if id then
				ShrinePreview(details.Art, id)
			end
		end

		details.Value.TextColor3 = gold
		if selection.unlock and expansion then
			local accent = Theme.tabIcon.upgrades
			details.Title.Text = `Slot {selection.unlock}`
			details.Gradient.Color = Theme.ElementGradient(nil, accent)
			showElement(nil, `{status.unlockedShrineSlots} → {expansion.nextUnlockedSlots} slots`)
			details.Subtitle.TextColor3 = accent:Lerp(Theme.textColors.strong, 0.35)
			details.Source.Text = "Owned / required"
			details.Art.Image = "rbxassetid://12338897538"
			details.Art.ImageColor3 = accent
			details.Caption.Text = "Unlock cost"
			details.Value.Text = `{number(expansion.goldCost)} Gold`
			details.Information.Set("Unlock", ingredients, "Permanently adds one Shrine slot.")
			enable(expansion.canPurchase, `Unlock slot {selection.unlock}`, expansion.purchaseCode)
		elseif chosen then
			local meta = Shrines[chosen.shrineId]
			local level = meta.levels[meta.initialLevel]
			details.Title.Text = meta.displayName
			details.Gradient.Color = Theme.ElementGradient(meta.element, gold)
			showElement(meta.element, meta.element)
			details.Source.Text = `Level {meta.initialLevel}`
			details.First.Text = tostring(level.workerSlots)
			details.Second.Text = `{number(level.capacity)} Materials`
			details.Caption.Text = "Build cost"
			details.Value.Text = `{number(chosen.goldCost)} Gold`
			details.Information.Set(
				chosen.shrineId,
				`Assign a {meta.element} Mythling to produce {meta.element} Material. Slot positions face the Base from the Arena bridge.`,
				`Build cost · {number(chosen.goldCost)} Gold`
			)
			local slot = selection.slot
			enable(
				slot ~= nil and chosen.canBuild,
				if slot then `Build in slot {slot}` else "Choose a slot",
				chosen.buildCode
			)
		else
			details.Title.Text = "Choose a Shrine"
			showElement(nil, "")
			details.Source.Text = ""
			details.Art.Image = ""
			details.Caption.Text = "Build cost"
			details.Value.Text = "—"
			details.First.Text = "—"
			details.Second.Text = "—"
			details.Information.Set(
				"Unavailable",
				"Select an available element above the slots.",
				nil
			)
			enable(false, "Choose a Shrine", nil)
		end
	end

	local selectLocation: (number?) -> ()
	local picker = Picker.Create(left, tab, info, options, function(chosen)
		if not root.Interactable then
			return
		end
		offer = chosen
		selection.shrineId = chosen.shrineId
		selectLocation(selection.slot)
	end)
	selectLocation = Locations.Bind(
		grid,
		view,
		tab,
		info,
		action,
		selection.unlock or selection.slot,
		function(id, below)
			if expansion and id == expansion.nextUnlockedSlots then
				selection.unlock = id
			else
				selection.unlock = nil
				selection.slot = id
			end
			preview()
			return picker.Highlight(if selection.unlock then nil else selection.shrineId, below)
		end
	)

	ButtonUtil.HookClick(action, function()
		if not action.Active or not root.Interactable or not root.Visible then
			return
		end
		local unlocking = selection.unlock ~= nil
		local sent = if unlocking
			then submit(nil, nil)
			else offer ~= nil and selection.slot ~= nil and submit(
				offer.shrineId,
				selection.slot
			)
		if sent then
			root.Interactable = false
			action.Text = if unlocking then "Unlocking…" else "Building…"
			Panel.SetButtonEnabled(action, false)
		end
	end)
	local function layout()
		local size = root.AbsoluteSize / scale.Scale
		local phone = Gallery.Phone(size)
		details.Layout(phone, size)
		if not phone then
			details.Art.Position = UDim2.fromScale(0.4, 0.015)
			details.Art.Size = UDim2.fromScale(0.48, 0.97)
		end
		local width = if phone then PhoneLayout.Split(size.X) else math.floor(size.X * 0.61) - 8
		left.Size = UDim2.new(0, width, 1, 0)
		local offset = picker.Layout(width, phone)
		local line = if phone then 26 else 36
		heading.Position = UDim2.fromOffset(0, offset)
		heading.Size = UDim2.new(0.66, 0, 0, line - 5)
		count.Position = UDim2.new(0.66, 0, 0, offset)
		count.Size = UDim2.new(0.34, 0, 0, line - 5)
		limit.MaxTextSize = if phone then 15 else 18
		count.TextSize = if phone then 14 else 16
		local top = offset + line
		grid.Position = UDim2.fromOffset(3, top)
		grid.Size = UDim2.new(1, -6, 1, -top - 4)
		local gap = if phone then 6 else 10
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
			GuiService.SelectedObject = if tab.NextSelectionDown == info
				then tab
				else tab.NextSelectionDown
			return true
		end
		if selection.unlock and root.Interactable then
			selectLocation(selection.slot)
			if Gallery.Gamepad() then
				GuiService.SelectedObject = tab
			end
			return true
		end
		return false
	end
end

return table.freeze(Page)
