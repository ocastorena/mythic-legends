--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/MythlingActions

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Config = ReplicatedStorage.Shared.Configurations
local Shared = require(ReplicatedStorage.Shared.Types)
local Forms = require(Config.MythlingForms)
local Art = require(Config.Mythlings)
local Progression = require(Config.MythlingProgression)
local Ui = script.Parent.Parent.Parent
local Types = require(Ui.Parent.Types)
local Toast = require(Ui.State.ToastBus)
local Theme = require(Ui.Theme)
local Panel = require(Ui.Components.Panel)
local Details = require(script.Parent.MythlingDetails)
local ButtonUtil = require(Ui.ButtonUtil)

local Actions = {}
function Actions.Create(
	gui: ScreenGui,
	data: Types.LocalDataApi,
	controller: Types.InventoryControllerApi
)
	local modal = Panel.CreateModal({
		parent = gui,
		root = Theme.Root(
			if workspace.CurrentCamera
				then workspace.CurrentCamera.ViewportSize
				else Vector2.new(1280, 720)
		),
		name = "MythlingDialog",
		subtitle = true,
		body = true,
		confirm = "Confirm",
		cancel = "Cancel",
	})
	local confirm = assert(modal.ConfirmButton, "Missing ConfirmButton")
	local cancel = assert(modal.CancelButton, "Missing CancelButton")
	local subtitle = assert(modal.SubtitleLabel, "Missing SubtitleLabel")
	local body = assert(modal.BodyLabel, "Missing BodyLabel")
	modal.Card.SelectionGroup = true
	local block = modal.Root:FindFirstChild("Blocker") :: TextButton
	block.Selectable = false
	local modalScale = Instance.new("UIScale")
	modalScale.Parent = modal.Card
	local function fit()
		modalScale.Scale = math.min(
			if GuiService:IsTenFootInterface() then 1.5 else 1,
			gui.AbsoluteSize.Y / 270,
			gui.AbsoluteSize.X / 400
		)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	local quote: Types.MythlingAction? = nil
	local pending = false
	local returnFocus: GuiObject? = nil
	local function close()
		modal:Close()
		quote = nil
	end
	ButtonUtil.HookClick(cancel, close)
	modal.Root:GetPropertyChangedSignal("Visible"):Connect(function()
		if not modal.Root.Visible then
			quote = nil
			if returnFocus and returnFocus.Parent and gui.Enabled and returnFocus.Visible then
				GuiService.SelectedObject = returnFocus
			end
			returnFocus = nil
		end
	end)
	local function show(kind: string, id: string, entry: Shared.MythlingEntry, assigned: boolean)
		if pending then
			return
		end
		local form = Forms[entry.typeId]
		local meta = Art[entry.typeId]
		local name = Details.Name(entry.typeId)
		local level = entry.level or 1
		local revision = data.Peek("transactionRevision")
		quote = nil
		modal.TitleLabel.Text = name
		modal.IconDisc.Image = Details.Image(entry) or ""
		modal.IconDisc.BackgroundColor3 = Theme.ElementColor(form and form.element)
		subtitle.Text = if form
			then `{form.element}  •  {form.rarity}  •  Level {level}`
			else (meta and meta.rarity or "")
		body.Text = if meta then meta.description else ""
		confirm.Visible = false
		cancel.Text = "Close"
		if kind == "Info" then
			if form and not entry.legacyPrototype and level < Progression.levelCap then
				body.Text ..= `\nLevel {level + 1} yield  ·  {Details.Rate(entry.typeId, level + 1)}`
			end
		elseif form and not entry.legacyPrototype then
			if type(revision) ~= "number" then
				body.Text = "Waiting for inventory to sync."
			elseif kind == "Sell" then
				local gold = form.sale.gold
				modal.TitleLabel.Text = `Sell {name}?`
				body.Text = if assigned
					then "Unassign this Mythling before selling it."
					else `Permanently remove this copy for {gold} Gold? This cannot be undone.`
				if not assigned then
					quote = {
						name = "SellMythling" :: "SellMythling",
						request = {
							requestId = HttpService:GenerateGUID(false),
							expectedRevision = revision,
							workerId = id,
							expectedFormId = entry.typeId,
							expectedGoldValue = gold,
						},
					}
					confirm.Text = `Sell for {gold} Gold`
					Panel.SetButtonEnabled(confirm, true, Theme.accent.red)
				end
			elseif form.evolution and level >= form.evolution.requiredLevel then
				local target = form.evolution.targetFormId
				local nextForm = Forms[target]
				modal.TitleLabel.Text = `Evolve {name}?`
				subtitle.Text =
					`{Details.Name(target)}  •  {nextForm.rarity}  •  Level {form.evolution.requiredLevel} required`
				body.Text = `Yield   {Details.Rate(entry.typeId, level)} → {Details.Rate(
					target,
					level
				)}\nSale value   {form.sale.gold} → {nextForm.sale.gold} Gold\nKeep level {level} and {math.floor(
					entry.xp or 0
				)} XP.`
				quote = {
					name = "EvolveMythling" :: "EvolveMythling",
					request = {
						requestId = HttpService:GenerateGUID(false),
						expectedRevision = revision,
						workerId = id,
						expectedFormId = entry.typeId,
						expectedTargetFormId = target,
					},
				}
				confirm.Text = "Evolve"
				Panel.SetButtonEnabled(confirm, true, Theme.accent.gold)
			end
		end
		if quote then
			confirm.Visible = true
			cancel.Text = "Cancel"
		end
		local selected = GuiService.SelectedObject
		returnFocus = if selected and selected:IsDescendantOf(gui) then selected else nil
		modal:Open()
		if returnFocus then
			GuiService.SelectedObject = cancel
		end
	end

	ButtonUtil.HookClick(confirm, function()
		local action = quote
		if pending or not action or not modal.Root.Visible then
			return
		end
		local request = action.request
		local owned = data.Peek("mythlings")
		local entry = owned and owned[request.workerId]
		if
			not entry
			or entry.typeId ~= request.expectedFormId
			or request.expectedRevision ~= data.Peek("transactionRevision")
		then
			close()
			Toast.Show("Inventory changed. Review this Mythling again.")
			return
		end
		pending = true
		quote = nil
		confirm.Text = "Working…"
		Panel.SetButtonEnabled(confirm, false)
		local ok, code = controller.SubmitMythlingAction(action)
		pending = false
		if not gui.Parent then
			return
		end
		close()
		if ok then
			Toast.Show(
				if action.name == "SellMythling"
					then `Sold for {Forms[request.expectedFormId].sale.gold} Gold.`
					else "Mythling evolved."
			)
		elseif code == "WorkerAlreadyAssigned" then
			Toast.Show("Unassign this Mythling first.")
		else
			Toast.Show("Could not confirm. Check your inventory and try again.")
		end
	end)
	return { Show = show, Close = close, Root = modal.Root }
end
return Actions
