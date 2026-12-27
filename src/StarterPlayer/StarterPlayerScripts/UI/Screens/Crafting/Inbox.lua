--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Crafting/Inbox

local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local hook = require(Ui.ButtonUtil).HookClick
local Controls = require(script.Parent.Parent.Inventory.EquipmentDetails)
local Visuals = require(script.Parent.Visuals)
local Dialog = require(script.Parent.Dialog)

local Inbox = {}
local PAGE_SIZE = 6
export type Selection = { checked: { [string]: boolean }, page: number }

-- A job identifies an individual copy, even when several copies share one recipe.
function Inbox.Ids(
	items: { Types.CraftingInboxItem },
	selection: Selection,
	all: boolean
): { string }
	local ids = {}
	for _, entry in items do
		if all or selection.checked[entry.jobId] then
			table.insert(ids, entry.jobId)
		end
	end
	return ids
end

function Inbox.Create(
	gui: ScreenGui,
	items: { Types.CraftingInboxItem },
	selection: Selection,
	color: Color3,
	dismiss: () -> (),
	collect: ({ string }) -> (),
	redraw: () -> ()
): Dialog.Handle
	local pages = math.ceil(#items / PAGE_SIZE)
	selection.page = math.clamp(selection.page, 1, pages)
	local dialog = Dialog.New(gui, "Inbox", 482, dismiss)
	local root = dialog.Body
	local function send(all: boolean)
		local ids = Inbox.Ids(items, selection, all)
		if #ids > 0 then
			collect(ids)
		end
	end
	local all, primary = Dialog.Actions(dialog, "Collect All", "Collect", function()
		send(true)
	end, function()
		send(false)
	end)
	all.Name = "CollectAll"
	primary.Name = "Collect"
	local cards: { TextButton } = {}
	local previous: TextButton? = nil
	local following: TextButton? = nil
	local function refresh()
		local canCollect = #Inbox.Ids(items, selection, false) > 0
		Panel.SetButtonEnabled(primary, canCollect, color)
		all.NextSelectionRight = if canCollect then primary else all
		if following then
			following.NextSelectionDown = if canCollect then primary else all
		end
		for i, card in cards do
			if i + 3 > #cards then
				card.NextSelectionDown = if i % 3 == 1
					then previous or all
					else following or (if canCollect then primary else all)
			end
		end
	end
	local compact = gui.AbsoluteSize.Y < 440
	local gap = 10
	local cellH = if compact then 101 else 148
	local first = (selection.page - 1) * PAGE_SIZE
	local last = math.min(first + PAGE_SIZE, #items)
	local rows = math.ceil((last - first) / 3)
	local height = rows * (cellH + gap)
	for i = first + 1, last do
		local slot = i - first
		local item = items[i]
		local tile = Visuals.Tile(root)
		local button = tile.Button
		table.insert(cards, button)
		button.Name = `Item{slot}`
		button:SetAttribute("JobId", item.jobId)
		button.Size = UDim2.fromOffset(142, cellH)
		button.Position = UDim2.fromOffset(
			2 + ((slot - 1) % 3) * 152,
			2 + math.floor((slot - 1) / 3) * (cellH + gap)
		)
		tile.Update(Visuals.Product(item, true), nil)
		tile.Layout(compact)
		local check = Controls.Label(button, "Checkbox", "", 18, Theme.ink.onCyan)
		check.Size = UDim2.fromOffset(22, 22)
		check.Position = UDim2.new(1, -29, 0, 7)
		check.FontFace = Theme.font.heavy
		check.TextXAlignment = Enum.TextXAlignment.Center
		check.ZIndex = 4
		check.BackgroundTransparency = 0
		Theme.Corner(check, 6)
		local outline = Theme.Ring(check, Color3.fromHex("91a2bc"), 1.6)
		local function update()
			local chosen = selection.checked[item.jobId] == true
			tile.Highlight(chosen, color)
			check.BackgroundColor3 = if chosen then color else Theme.surface.scrim.color
			check.Text = if chosen then "✓" else ""
			outline.Enabled = not chosen
		end
		hook(button, function()
			selection.checked[item.jobId] = if selection.checked[item.jobId] then nil else true
			update()
			refresh()
		end)
		update()
	end
	local firstCard = cards[1]
	dialog.Focus = firstCard
	dialog.Close.NextSelectionDown = cards[math.min(3, #cards)]
	for i, button in cards do
		button.NextSelectionLeft = if i % 3 == 1 then button else cards[i - 1]
		button.NextSelectionRight = if i % 3 == 0 then button else cards[i + 1] or button
		button.NextSelectionUp = cards[i - 3] or dialog.Close
		button.NextSelectionDown = cards[i + 3] or all
	end
	all.NextSelectionUp = cards[if rows == 2 then 4 else 1]
	primary.NextSelectionUp = cards[#cards]
	if pages > 1 then
		local function change(delta: number)
			selection.page = (selection.page - 1 + delta) % pages + 1
			redraw()
		end
		local prev = Controls.Button(root, "Previous", "‹")
		local nextPage = Controls.Button(root, "Next", "›")
		previous, following = prev, nextPage
		local number = Controls.Label(root, "Page", `{selection.page} / {pages}`, 15, nil)
		number.TextXAlignment = Enum.TextXAlignment.Center
		number.Position = UDim2.fromOffset(188, height)
		number.Size = UDim2.fromOffset(74, 42)
		for i, button in { prev, nextPage } do
			button.Size = UDim2.fromOffset(44, 42)
			button.Position = UDim2.fromOffset(if i == 1 then 144 else 262, height)
			button.TextSize = 25
			button.NextSelectionUp = cards[#cards]
		end
		prev.NextSelectionRight = nextPage
		nextPage.NextSelectionLeft = prev
		prev.NextSelectionDown = all
		all.NextSelectionUp = prev
		primary.NextSelectionUp = nextPage
		hook(prev, function()
			change(-1)
		end)
		hook(nextPage, function()
			change(1)
		end)
		height += 48
	end
	refresh()
	dialog.Fit(height + 67)
	return dialog
end

return table.freeze(Inbox)
