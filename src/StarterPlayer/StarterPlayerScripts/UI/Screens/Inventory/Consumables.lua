--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/Consumables

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local Potions = require(Shared.Configurations.StudioPotions)
local Ui = script.Parent.Parent.Parent
local Panel = require(Ui.Components.Panel)
local ButtonUtil = require(Ui.ButtonUtil)
local CardList = require(Ui.Components.CardList)
local Theme = require(Ui.Theme)
local Gallery = require(script.Parent.Gallery)
local OverflowMenu = require(script.Parent.OverflowMenu)
local StackGallery = require(script.Parent.StackGallery)
local createDetails = require(script.Parent.StackDetails)
local Assignment = require(script.Parent.HotbarAssignment)
local Art = require(script.Parent.PotionArt)
local label = require(script.Parent.EquipmentDetails).Label
local green = Theme.tabIcon.consumables
local Consumables = {}
-- The grid has a visual minimum only. Consumables have no server capacity limit.
local DISPLAY_SLOTS = 12

function Consumables.Create(panel: Panel.Panel, gui: ScreenGui, scale: UIScale)
	local tab = panel.Tabs.Consumables
	local gallery = Gallery.Create(panel, scale, "Consumables", green)
	gallery.UpdateSlots(DISPLAY_SLOTS)
	local details = createDetails(
		gallery.Root,
		"ConsumableInfo",
		green,
		"Hotbar",
		"Effect",
		"Duration",
		"Cooldown"
	)
	local primary, more, info = details.Primary, details.SecondaryButton, details.InfoButton
	details.Caption.Size = UDim2.new(1, -78, 0, 24)
	details.Value.Position = UDim2.new(1, -78, 0, 0)
	details.Value.Size = UDim2.fromOffset(78, 24)
	info.NextSelectionDown = primary
	local slots: { [number]: string } = {}
	local initialized = false
	local function slotOf(id: string): number?
		for index, assigned in slots do
			if assigned == id then
				return index
			end
		end
		return nil
	end
	local function actions(id: string)
		local index = slotOf(id)
		primary.Text = if index then "Move Slot" else "Add to Hotbar"
		primary.Size = UDim2.new(1, if index then -58 else 0, 0, 48)
		primary.NextSelectionRight = if index then more else primary
		more.Visible = index ~= nil
		more.Selectable = more.Visible
	end
	local function updateBadge(card: GuiButton, id: string)
		local badge = card:FindFirstChild("HotbarSlot") :: TextLabel
		local index = slotOf(id)
		badge.Text = if index then tostring(index) else ""
		badge.Visible = index ~= nil
	end
	local list = CardList.new({
		parent = gallery.Scroll,
		template = gallery.Template,
		autoSelectFirst = false,
		setHighlight = Gallery.Highlight,
		decorate = function(card, id, entry: Types.ConsumableEntry)
			local meta = Potions[id]
			card:SetAttribute("Rarity", meta.rarity)
			local art = card:FindFirstChild("2dPreview") :: ImageLabel
			art.Size = UDim2.fromScale(0.83, 0.83)
			art.Position = UDim2.fromScale(0.5, 0.46)
			Art.Render(art, id)
			local quantity = card:FindFirstChild("QuantityLabel") :: TextLabel
			quantity.Text = `×{entry.quantity}`
			local badge = label(card, "HotbarSlot", "", 15, Color3.fromHex("10271d"))
			badge.BackgroundTransparency = 0
			badge.BackgroundColor3 = green
			badge.FontFace = Theme.font.heavy
			badge.TextXAlignment = Enum.TextXAlignment.Center
			badge.Size = UDim2.fromOffset(23, 23)
			badge.Position = UDim2.new(1, -28, 0, 5)
			badge.ZIndex = 4
			Theme.Corner(badge, 7)
			updateBadge(card, id)
			Gallery.Highlight(card, false)
		end,
		onSelect = function(id, entry)
			local meta = Potions[id]
			local base = Color3.fromHex("161d2c")
			details.Gradient.Color =
				ColorSequence.new(base, base:Lerp(Color3.fromHex(meta.color), 0.48))
			details.Title.Text = meta.name
			details.Subtitle.Text = meta.rarity
			details.Subtitle.TextColor3 = Theme.RarityColor(meta.rarity)
				:Lerp(Color3.new(1, 1, 1), 0.34)
			details.Source.Text = `{entry.quantity} owned`
			Art.Render(details.Art, id)
			details.Caption.Text = meta.effect
			details.Value.Text = meta.value
			details.First.Text = `{meta.durationSeconds}s`
			details.Second.Text = `{meta.cooldownSeconds}s`
			details.Information.Set(
				id,
				`{meta.description} Crafted at a Crafting Station for Arena use.`,
				"Studio preview · No active buffs"
			)
			actions(id)
		end,
	})
	local view = StackGallery.Bind(
		gallery,
		scale,
		tab,
		details,
		primary,
		list,
		details.Information.Toggle,
		function(phone, size)
			details.Layout(phone, size)
			primary.NextSelectionLeft = list:GetSelectedCard() or tab
		end
	)
	local handlers: { [GuiButton]: () -> () } = {}
	local function click(button: GuiButton, handler: () -> ())
		handlers[button] = handler
		ButtonUtil.HookClick(button, handler)
	end
	local function apply(index: number?)
		local id = list:GetSelectedId()
		if not id then
			return
		end
		local old = slotOf(id)
		if old then
			slots[old] = nil
		end
		if index then
			slots[index] = id
		end
		for key, card in list:Cards() do
			updateBadge(card, key)
		end
		actions(id)
	end
	local function restore()
		if gui.Enabled then
			GuiService.SelectedObject = if details.Root.Visible
				then primary
				else list:GetSelectedCard() or tab
		end
	end
	local popup = Assignment.Create(gui, slots, click, apply, restore)
	local function open()
		local id = list:GetSelectedId()
		if id then
			popup.Open(id, slotOf(id))
		end
	end
	click(primary, open)
	local function removeFromHotbar()
		local id = list:GetSelectedId()
		if id and slotOf(id) then
			local restoreFocus = GuiService.SelectedObject == more
			apply(nil)
			if restoreFocus then
				GuiService.SelectedObject = primary
			end
		end
	end
	local overflow = OverflowMenu.Bind(gui, details.Root, more, click, {
		{ id = "RemoveFromHotbar", label = "Remove from Hotbar", run = removeFromHotbar },
	})
	click(info, details.Information.Toggle)
	local function dismiss()
		if popup.Root.Visible then
			popup.Dismiss()
			return true
		end
		return details.Information.Dismiss() or Gallery.ReturnToCard(details.Root, tab)
	end
	local function handleKey(key: Enum.KeyCode): boolean
		if not popup.Root.Visible and view.HandleKey(key) then
			return true
		end
		local focused = GuiService.SelectedObject
		if not focused or not focused:IsA("GuiButton") or not handlers[focused] then
			return false
		end
		if popup.Root.Visible ~= focused:IsDescendantOf(popup.Card) then
			return false
		end
		local target: GuiObject? = nil
		if key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.Return then
			if focused.Visible and focused.Active then
				handlers[focused]()
			end
			return true
		elseif key == Enum.KeyCode.DPadLeft or key == Enum.KeyCode.Left then
			target = focused.NextSelectionLeft
		elseif key == Enum.KeyCode.DPadRight or key == Enum.KeyCode.Right then
			target = focused.NextSelectionRight
		elseif key == Enum.KeyCode.DPadUp or key == Enum.KeyCode.Up then
			target = focused.NextSelectionUp
		elseif key == Enum.KeyCode.DPadDown or key == Enum.KeyCode.Down then
			target = focused.NextSelectionDown
		end
		if target and target.Visible and target.Selectable then
			GuiService.SelectedObject = target
			return true
		end
		return false
	end
	local function replace(entries: { [string]: Types.ConsumableEntry })
		if not RunService:IsStudio() then
			return
		end
		local samples: { [string]: Types.ConsumableEntry } = {}
		local changed = false
		for id, meta in Potions do
			local entry = entries[id]
			local previous = list:GetData(id)
			if
				type(entry) == "table"
				and type(entry.quantity) == "number"
				and entry.quantity > 0
			then
				samples[id] = entry
				if not initialized and meta.slot then
					slots[meta.slot] = id
				end
			end
			if (previous and previous.quantity) ~= (samples[id] and samples[id].quantity) then
				changed = true
			end
		end
		if not changed then
			return
		end
		initialized = true
		if popup.Root.Visible then
			popup.Close()
		end
		for slot, id in slots do
			if not samples[id] then
				slots[slot] = nil
			end
		end
		local count = view.Replace(samples)
		gallery.UpdateSlots(math.max(0, DISPLAY_SLOTS - count))
	end
	return {
		Overflow = overflow,
		Root = gallery.Root,
		Layout = view.Layout,
		Focus = view.Focus,
		Replace = replace,
		Dismiss = dismiss,
		HandleKey = handleKey,
		Reset = details.Information.Reset,
		HasPopup = function()
			return popup.Root.Visible
		end,
		FocusPopup = popup.Focus,
		Close = function()
			if popup.Root.Visible then
				popup.Close()
			end
			details.Information.Reset()
		end,
	}
end

return Consumables
