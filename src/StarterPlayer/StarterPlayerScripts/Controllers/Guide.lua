--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/Guide

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Types = require(script.Parent.Parent.Types)
local MenuState = require(script.Parent.Parent.UI.State.MenuState)
local ToastBus = require(script.Parent.Parent.UI.State.ToastBus)
local GuideObjective = require(script.Parent.GuideObjective)
local GuideWild = require(script.Parent.GuideWild)

local Guide = {}
export type Session = {
	Bind: ((GuideObjective.Objective?) -> ()) -> (),
	SetDismissed: (boolean) -> (),
}

local function rivalPositions(): { Vector3 }
	local positions: { Vector3 } = {}
	for _, rival in Players:GetPlayers() do
		local character = rival.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if rival ~= Players.LocalPlayer and root and root:IsA("BasePart") then
			table.insert(positions, root.Position)
		end
	end
	return positions
end

function Guide.new(owner: Trove.Trove, data: Types.LocalDataApi, requestSnapshot: () -> ()): Session
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage.Network.State.SetGuideDismissed
	local wild = workspace:WaitForChild("Runtime"):WaitForChild("Mythlings")
	local active = owner:Extend()
	local pending = false
	local alive = true
	owner:Add(function()
		alive = false
	end)

	local function setDismissed(dismiss: boolean)
		if pending or not alive then
			return
		end
		pending = true
		local ok, saved = pcall(function()
			return remote:InvokeServer(dismiss)
		end)
		pending = false
		if not alive then
			return
		end
		if not ok or not saved then
			ToastBus.Show("Couldn’t update the guide. Try again.")
		elseif dismiss then
			ToastBus.Show("Guide hidden. Choose ? in Inventory to reopen it.")
		elseif MenuState.GetActiveName() == "Inventory" then
			MenuState.Close("Inventory")
		end
	end

	local function bind(render: (GuideObjective.Objective?) -> ())
		local enabled = false
		local function sync()
			local show = data.Peek("guideStatus") == "active"
			if enabled == show then
				return
			end
			enabled = show
			active:Clean()
			if not show then
				render(nil)
				return
			end

			local characterScope = active:Extend()
			local models: { [Instance]: Trove.Trove } = {}
			local queued: thread? = nil
			local rollover = active:Extend()
			local refreshAt: number? = nil
			local previous: Model? = nil
			local function update()
				if queued then
					active:Pop(queued)
					queued = nil
				end
				local character = player.Character
				local inside = character ~= nil and character:GetAttribute("CombatReady") == true
				local candidates = if inside and character
					then GuideWild.List(
						wild,
						character:GetPivot().Position,
						rivalPositions(),
						previous
					)
					else {}
				local objective = GuideObjective.Resolve(data.Peek, inside, candidates)
				local target = if objective then objective.destination else nil
				previous = if target and target.kind == "Mythling" then target.model else nil
				render(objective)
				-- A sold-out recommendation needs one fresh snapshot at the shared reset.
				local deadline = if objective then objective.refreshAt else nil
				if deadline ~= refreshAt then
					rollover:Clean()
					refreshAt = deadline
					if deadline then
						rollover:Add(
							task.delay(
								math.max(0, deadline - workspace:GetServerTimeNow()) + 1,
								requestSnapshot
							)
						)
					end
				end
			end

			-- A State packet can change several keys. Read them together after ingestion.
			local function schedule()
				if not queued then
					queued = active:Add(task.defer(update))
				end
			end
			local function attach(character: Model)
				characterScope:Clean()
				previous = nil
				characterScope:Connect(character:GetAttributeChangedSignal("CombatReady"), schedule)
				schedule()
			end
			local function zoneChanged(child: Instance)
				if child.Name == "Zone" then
					schedule()
				end
			end
			local function track(model: Instance)
				if model:IsA("Model") and not models[model] then
					local listeners = active:Extend()
					models[model] = listeners
					for _, key in { "State", "CaptureReady", "MythlingTypeId", "Contested" } do
						listeners:Connect(model:GetAttributeChangedSignal(key), schedule)
					end
					listeners:Connect(model.ChildAdded, zoneChanged)
					listeners:Connect(model.ChildRemoved, zoneChanged)
					schedule()
				end
			end
			active:Connect(data.OnStateChanged, schedule)
			active:Connect(player.CharacterAdded, attach)
			if player.Character then
				attach(player.Character)
			end
			active:Connect(wild.ChildAdded, track)
			active:Connect(wild.ChildRemoved, function(model)
				if models[model] then
					active:Remove(models[model])
					models[model] = nil
					schedule()
				end
			end)
			for _, model in wild:GetChildren() do
				track(model)
			end
			schedule()
		end
		owner:Connect(data.OnStateChanged, function(key: string)
			if key == "guideStatus" then
				sync()
			end
		end)
		sync()
	end

	return { Bind = bind, SetDismissed = setDismissed }
end

return table.freeze(Guide)
