--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/Mythlings

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local Ui = script.Parent.Parent.Parent
local Theme = require(Ui.Theme)
local CardList = require(Ui.Components.CardList)
local Panel = require(Ui.Components.Panel)
local MythlingThumbnailUtil = require(Ui.MythlingThumbnailUtil)
local MythlingsData = require(ReplicatedStorage.Shared.Configurations.Mythlings)
local MythlingForms = require(ReplicatedStorage.Shared.Configurations.MythlingForms)
local Progression = require(ReplicatedStorage.Shared.Configurations.MythlingProgression)
local MaterialsMeta = require(ReplicatedStorage.Shared.Configurations.Materials)

local function setRingHighlight(card: GuiButton, selected: boolean)
	local rarity = card:GetAttribute("Rarity")
	local ringColor = card:GetAttribute("RingColor")
	Panel.SetCellRing(
		card,
		if type(rarity) == "string" then rarity else nil,
		selected,
		if typeof(ringColor) == "Color3" then ringColor else nil
	)
end

local Mythlings = {}

-- A new visit opens on the latest catch. While browsing, keep the selected copy
-- through server updates, even when another copy has the same form and level.
function Mythlings.Refresh(
	list: CardList.List<SharedTypes.MythlingEntry>,
	owned: { [string]: SharedTypes.MythlingEntry },
	selectedId: string?
)
	local ids = {}
	for id in owned do
		table.insert(ids, id)
	end
	table.sort(ids, function(a: string, b: string)
		local first = owned[a].claimedAt or 0
		local second = owned[b].claimedAt or 0
		return if first == second then a < b else first > second
	end)
	list:Clear()
	for index, id in ids do
		local card = list:Add(id, owned[id])
		if card then
			card.LayoutOrder = index
		end
	end
	local target = if selectedId and owned[selectedId] then selectedId else ids[1]
	if target then
		list:Select(target)
	end
end

local function showProgress(details: Panel.Details, entry: SharedTypes.MythlingEntry)
	local label, detail = details.ProgressLabel, details.ProgressDetail
	if not label or not detail then
		return
	end
	local level, xp = entry.level, entry.xp
	if not level or not xp then
		label.Text = if level then `Level {level}` else ""
		detail.Text = ""
		Panel.SetProgress(details, 0)
		return
	end
	local capped = level >= Progression.levelCap
	local needed = Progression.xpPerLevel * level
	label.Text = `Level {level}`
	detail.Text = if capped then "Max level" else `{math.floor(xp)} / {needed} XP`
	Panel.SetProgress(details, if capped then 1 else xp / needed)
end

export type Config = {
	template: GuiButton,
	parent: Instance,
	details: Panel.Details,
	onSelected: (Panel.Details) -> (),
}

function Mythlings.Create(config: Config): CardList.List<SharedTypes.MythlingEntry>
	return CardList.new({
		template = config.template,
		parent = config.parent,
		autoSelectFirst = false,
		setHighlight = setRingHighlight,
		decorate = function(card: GuiButton, _id: string, entry: SharedTypes.MythlingEntry)
			local metadata = MythlingsData[entry.typeId]
			local variant = metadata.variants[entry.variantId]
			local preview = card:WaitForChild("2dPreview") :: ImageLabel
			MythlingThumbnailUtil.Render(preview, variant.thumbnail)
			-- Read back by setRingHighlight, which only receives the card.
			card:SetAttribute("Rarity", metadata.rarity)
			Panel.SetCellRing(card, metadata.rarity, false)
			local badge = card:FindFirstChild("LevelBadge")
			if badge and badge:IsA("TextLabel") and entry.level then
				badge.Text = `Lv {entry.level}`
				badge.Visible = true
			end

			-- The green check marks a Mythling already working a stand.
			local check = card:FindFirstChild("EquippedCheck")
			if check and check:IsA("GuiObject") then
				check.Visible = entry.standId ~= nil
			end
		end,
		onSelect = function(_id: string, entry: SharedTypes.MythlingEntry)
			config.onSelected(config.details)
			local metadata = MythlingsData[entry.typeId]
			local material = MaterialsMeta[metadata.production.materialId]
			local variant = metadata.variants[entry.variantId]

			config.details.NameLabel.Text = metadata.displayName
			MythlingThumbnailUtil.Render(config.details.Art, variant.thumbnail)
			Panel.SetHeroRarity(config.details, metadata.rarity)
			-- Match the capture result while keeping the shared panel's rarity colors.
			config.details.RarityLabel.Text = metadata.rarity
			showProgress(config.details, entry)

			local form = MythlingForms[entry.typeId]
			config.details.ElementIcon.BackgroundColor3 = if form
				then Theme.ElementColor(form.element)
				else Color3.fromHex(material.guiColor)
			config.details.ElementIcon.Image = material.thumbnail

			config.details.Stats[1].Value.Text =
				string.format("%.2g/min", metadata.production.materialsPerMinute)
			config.details.Stats[1].Label.Text = material.displayName
			config.details.Stats[2].Value.Text = tostring(metadata.production.baseCapacity)
			config.details.Stats[2].Label.Text = "Max Storage"
			config.details.Stats[3].Value.Text = entry.standId and `#{entry.standId}` or "—"
			config.details.Stats[3].Label.Text = "Stationed At"
		end,
	})
end

return Mythlings
