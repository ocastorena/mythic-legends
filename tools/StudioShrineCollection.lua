--!strict
-- Run once in the Server Command Bar after spawning in solo Studio Play.
-- Stop Play to discard the six sample Shrines, their prompts and the mock Inventory.

local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsRunning() and run:IsServer(), "Use the Play server")
local scripts = game:GetService("ServerScriptService")
local source = scripts.Services.DataService.Source
assert(
	source:find("if isStudio then liveStore.Mock else liveStore", 1, true),
	"Check Studio storage"
)
local prototype = workspace:FindFirstChild("Stage3Prototype")
assert(
	prototype and prototype:GetAttribute("PrototypeId") == "ML-ShrineBridge-Review-01",
	"Open the Stage 3 review place"
)
assert(#game:GetService("Players"):GetPlayers() == 1, "Start a solo playtest")
assert(not scripts:FindFirstChild("ShrineCollectionTrial"), "Start a fresh playtest")

local serverSource = [==[
--!strict
local players = game:GetService("Players")
local storage = game:GetService("ReplicatedStorage")
local bases = require(storage.Shared.Configurations.Bases)
local data = require(game:GetService("ServerScriptService").Services.DataService)
local prototype = workspace.Stage3Prototype
local player = players:GetPlayers()[1]
local character = assert(player.Character, "Wait for spawn")
local base = workspace.Runtime.Bases[tostring(player.UserId)]
local elements = { "fire", "water", "earth", "air", "light", "dark" }
local start = prototype.ArenaApproach.ReviewStart.CFrame
player:RequestStreamAroundAsync(start.Position, 6)
assert(player.Character == character and #players:GetPlayers() == 1, "Player changed during setup")

-- Only the disposable player's runtime anchors move. The authored Base stays put.
local result = data.Update(player, "Prototype.ShrineCollection", function(draft)
	if next(draft.base.shrines) or draft.base.buildSlotUpgrades ~= 0 then
		return { ok = false, code = "UseEmptyBase" }
	end
	draft.base.buildSlotUpgrades = #bases.buildSlotGrants
	for index, element in elements do
		local id = "trialShrine" .. index
		draft.base.shrines[id] = {
			id = id,
			shrineId = element .. "_shrine",
			buildSlotId = index,
			level = 1,
			stored = 5,
			progress = 0,
			newWork = 0,
			workerIdsBySlot = {},
		}
	end
	return { ok = true }
end)
assert(result.ok, result.code or "Trial setup failed")
base:SetAttribute("UnlockedShrineSlots", #elements)
base:SetAttribute("UsedShrineSlots", #elements)
for index, element in elements do
	local slot = base.ShrineSlots["Slot" .. index]
	local target = prototype.ShrineSlots[slot.Name]
	slot.CFrame = target.CFrame
	slot.ShrinePromptAttachment.CFrame = target.ShrinePromptAttachment.CFrame
	slot:SetAttribute("ShrineDefinitionId", element .. "_shrine")
	slot:SetAttribute("ShrineInstanceId", "trialShrine" .. index)
	slot:SetAttribute("ShrineLevel", 1)
end
character:PivotTo(start + Vector3.new(0, 1.2, 0))
script.QuickCollection.Parent = player.PlayerGui
]==]

local clientSource = [==[
--!strict
local player = game:GetService("Players").LocalPlayer
local storage = game:GetService("ReplicatedStorage")
local http = game:GetService("HttpService")
local config = storage.Shared.Configurations
local interactions = require(config.ShrineInteractions)
local shrines = require(config.Shrines)
local scripts = player.PlayerScripts
local data = require(scripts.State.LocalData)
local modal = require(scripts.UI.State.ModalState)
local toast = require(scripts.UI.State.ToastBus)
local slots =
	workspace.Runtime.Bases:WaitForChild(tostring(player.UserId)):WaitForChild("ShrineSlots")
local endpoint = storage.Network.Production.CollectShrine
local busy = false
-- Give character replication a moment on entry without adding a hold to every tap.
local entrySeconds = 0.25

local function bind(slot: BasePart)
	local anchor = slot:WaitForChild(interactions.promptAttachmentName) :: Attachment
	local manage = anchor:WaitForChild("ManageShrine") :: ProximityPrompt
	local id = slot:GetAttribute("ShrineInstanceId")
	local key = slot:GetAttribute("ShrineDefinitionId")
	assert(type(id) == "string" and type(key) == "string", "Trial slot missing Shrine data")
	local definition = shrines[key]
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "QuickCollect"
	prompt.ObjectText = definition.displayName
	prompt.ActionText = "Collect"
	prompt.ClickablePrompt = true
	prompt.HoldDuration = 0
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonR1
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = interactions.interactionDistanceStuds

	-- Leave a gap between the 72-pixel native targets. Manage must not jump under a
	-- second tap when the basin empties. Its existing E / X hold stays unchanged.
	local originalOffset = manage.UIOffset
	local manageOffset = Vector2.new(0, 78)
	prompt.UIOffset = Vector2.new(0, -8)
	local shownAt: number? = nil
	local empty = false
	local function valid()
		return slot:GetAttribute("ShrineInstanceId") == id
			and slot:GetAttribute("ShrineDefinitionId") == key
	end
	local function refresh()
		prompt.Enabled = valid() and not empty and not modal.AnyOpen()
		manage.UIOffset = if valid() then manageOffset else originalOffset
	end
	local identity = slot:GetAttributeChangedSignal("ShrineInstanceId"):Connect(refresh)
	local kind = slot:GetAttributeChangedSignal("ShrineDefinitionId"):Connect(refresh)
	local unsubscribe = modal.OnChanged(refresh)
	prompt.Destroying:Connect(function()
		unsubscribe()
		identity:Disconnect()
		kind:Disconnect()
		if manage.Parent and manage.UIOffset == manageOffset then
			manage.UIOffset = originalOffset
		end
	end)
	prompt.PromptShown:Connect(function()
		shownAt = os.clock()
	end)
	prompt.PromptHidden:Connect(function()
		shownAt = nil
	end)
	prompt.Triggered:Connect(function()
		local entry = shownAt
		if not entry or busy or not prompt.Enabled or modal.AnyOpen() then
			return
		end
		busy = true
		local delaySeconds = entrySeconds - (os.clock() - entry)
		if delaySeconds > 0 then
			task.wait(delaySeconds)
		end
		local character = player.Character
		local root = character and character.PrimaryPart
		if
			not root
			or entry ~= shownAt
			or not valid()
			or modal.AnyOpen()
			or (root.Position - anchor.WorldPosition).Magnitude > prompt.MaxActivationDistance
		then
			busy = false
			return
		end
		local revision = data.Peek("transactionRevision")
		prompt.ActionText = "Collecting…"
		-- Omit quantity so the existing server transaction collects only what fits.
		local ok, result = pcall(function()
			return endpoint:InvokeServer({
				requestId = tostring(revision) .. ":" .. http:GenerateGUID(false),
				expectedRevision = revision,
				shrineInstanceId = id,
				expectedMaterialId = definition.materialId,
			})
		end)
		busy = false
		if not prompt.Parent or not valid() then
			return
		end
		prompt.ActionText = "Collect"
		local values = ok and result and result.ok and not result.replayed and result.values
		if
			values
			and values.shrineInstanceId == id
			and values.materialId == definition.materialId
			and type(values.collected) == "number"
			and values.collected > 0
			and type(values.remaining) == "number"
		then
			local unit = if values.collected == 1 then "Material" else "Materials"
			toast.Show(`+{values.collected} {definition.element} {unit}`)
			-- The trial has no workers, so an emptied basin stays empty.
			empty = values.remaining == 0
		elseif ok and result and result.code == "NothingToCollect" then
			empty = true
			toast.Show("Nothing ready to collect.")
		elseif ok and result and result.code == "InventoryFull" then
			toast.Show("Inventory full. Materials stayed in the Shrine.")
		else
			toast.Show("Collection unconfirmed. Check Inventory.")
		end
		refresh()
	end)
	prompt.Parent = anchor
end

for _, slot in slots:GetChildren() do
	if slot:IsA("BasePart") then
		bind(slot)
	end
end
]==]

local server = Instance.new("Script")
server.Name = "ShrineCollectionTrial"
server.Source = serverSource
local client = Instance.new("LocalScript")
client.Name = "QuickCollection"
client.Source = clientSource
client.Parent = server
server.Parent = scripts
