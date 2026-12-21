--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/MythlingTimerController

local MythlingTimerController = {}
local stopImpl: (() -> ())?
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local ClaimController = require(script.Parent.ClaimController)
local Celebration = require(script.Celebration)
local Journey = require(script.Journey)
local CaptureDisplay = require(script.Parent.Parent.UI.Components.CaptureDisplay)
local Types = require(ReplicatedStorage.Shared.Types)
local RIVAL_SETTLE_SECONDS = 0.12
local lifetime = Trove.new()
local isRunning = false
local generation = 0

function MythlingTimerController.Init(_context: unknown) end

local function rivalHead(sample: Types.ClaimUpdate): BasePart?
	local id = sample.rivalUserId
	if
		sample.mode ~= "Filling"
		or not sample.rivalInside
		or not id
		or id == Players.LocalPlayer.UserId
		or (sample.rivalProgress or 0) <= 0
	then
		return nil
	end
	local rival = Players:GetPlayerByUserId(id)
	local character = rival and rival.Character
	local head = character and character:FindFirstChild("Head")
	return if head and head:IsA("BasePart") and head:IsDescendantOf(workspace) then head else nil
end

function MythlingTimerController.Start()
	if isRunning then
		return
	end
	isRunning = true
	generation += 1
	local currentGeneration = generation
	local RunService = game:GetService("RunService")

	local runtimeFolder = workspace:WaitForChild("Runtime")
	local mythlingsFolder = runtimeFolder:WaitForChild("Mythlings")
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	if not isRunning or generation ~= currentGeneration then
		return
	end
	Celebration.Bind(lifetime, ReplicatedStorage.Network.World.Spawned)
	Journey.Bind(lifetime, mythlingsFolder)

	-- -- Helpers ---------------------------------------------------------------

	local function serverNow()
		-- better sync than os.time() on clients
		return workspace:GetServerTimeNow()
	end

	local function fmtSeconds(sec: number): string
		sec = math.max(0, math.floor(sec + 0.5))
		local m = math.floor(sec / 60)
		local s = sec % 60
		return string.format("%d:%02d", m, s)
	end

	-- tracked entries: { model = Model, gui = BillboardGui, label = TextLabel }
	type Timer = {
		gui: BillboardGui,
		label: TextLabel,
		lifetime: Trove.Trove,
		originalText: string,
		view: CaptureDisplay.View,
		originalEnabled: boolean,
		lastText: string?,
		lastEnabled: boolean?,
		finished: boolean?,
	}
	local tracked: { [Model]: Timer } = {}
	local activeTimer: Timer? = nil
	local marker: BillboardGui? = nil
	local target: BasePart? = nil
	local showAt = 0

	-- Clear the previous head immediately. Only reveal a stable server selection.
	local function mark(head: BasePart?, now: number)
		if target ~= head then
			if marker then
				lifetime:Remove(marker)
				marker = nil
			end
			target = head
			showAt = now + RIVAL_SETTLE_SECONDS
		elseif head and not marker and now >= showAt then
			marker = lifetime:Add(CaptureDisplay.CreateRivalMarker(playerGui, head))
		end
	end

	local function focus(entry: Timer?)
		if activeTimer == entry then
			return
		end
		if activeTimer then
			local now = serverNow()
			mark(nil, now)
			activeTimer.view.Update(nil, now)
		end
		activeTimer = entry
	end

	local function updateTimer(model: Model, entry: Timer, now: number)
		if entry.finished then
			return
		end
		local state = model:GetAttribute("State")
		local expireAt = model:GetAttribute("ExpireAt")
		-- The intermediate CLAIMED state can replicate together with ESCORT.
		if state == "CLAIMED" or state == "ESCORT" then
			entry.finished = true
			if activeTimer == entry then
				focus(nil)
			end
			entry.view.FadeOut(model:FindFirstChild("Zone"))
			return
		elseif state == "OVERTIME" then
			entry.label.Text = "Overtime"
			entry.gui.Enabled = true
		elseif state == "SPAWNED" and typeof(expireAt) == "number" then
			entry.label.Text = fmtSeconds(expireAt - now)
			entry.gui.Enabled = true
		else
			-- Prefill has not started its lifetime; ended contests have no timer.
			entry.gui.Enabled = false
		end
		entry.view.SetTime(entry.label.Text, state == "OVERTIME")
		entry.lastEnabled = entry.gui.Enabled
		entry.lastText = entry.label.Text
		if not entry.gui.Enabled and activeTimer == entry then
			focus(nil)
		end
	end

	local function tryAttach(model: Instance)
		if not model:IsA("Model") then
			return
		end
		if tracked[model] then
			return
		end

		local gui = model:FindFirstChild("MythlingExpireTimer")
		if not (gui and gui:IsA("BillboardGui")) then
			return
		end

		local label = gui:FindFirstChild("TimerLabel")
		if not (label and label:IsA("TextLabel")) then
			return
		end

		local entry: Timer = {
			gui = gui,
			label = label,
			lifetime = lifetime:Extend(),
			originalText = label.Text,
			view = CaptureDisplay.Mount(gui, label),
			originalEnabled = gui.Enabled,
		}
		tracked[model] = entry
		local function refresh()
			updateTimer(model, entry, serverNow())
		end
		entry.lifetime:Connect(model:GetAttributeChangedSignal("State"), refresh)
		entry.lifetime:Connect(model:GetAttributeChangedSignal("ExpireAt"), refresh)
		refresh()
	end

	local function detach(model: Instance)
		if not model:IsA("Model") then
			return
		end
		local entry = tracked[model]
		if entry then
			if activeTimer == entry then
				focus(nil)
			end
			entry.view.Destroy()
			lifetime:Remove(entry.lifetime)
			if entry.gui.Parent and entry.gui.Enabled == entry.lastEnabled then
				entry.gui.Enabled = entry.originalEnabled
			end
			if entry.label.Parent and entry.label.Text == entry.lastText then
				entry.label.Text = entry.originalText
			end
			tracked[model] = nil
		end
	end

	-- -- Initial scan + hooks --------------------------------------------------

	for _, child in ipairs(mythlingsFolder:GetChildren()) do
		tryAttach(child)
	end

	lifetime:Add(mythlingsFolder.ChildAdded:Connect(function(child)
		tryAttach(child)
	end))

	lifetime:Add(mythlingsFolder.ChildRemoved:Connect(function(child)
		detach(child)
	end))

	lifetime:Connect(mythlingsFolder.DescendantRemoving, function(desc: Instance)
		if desc.Name ~= "MythlingExpireTimer" and desc.Name ~= "TimerLabel" then
			return
		end
		local model = desc:FindFirstAncestorOfClass("Model")
		local entry = model and tracked[model]
		if model and entry and (desc == entry.gui or desc == entry.label) then
			detach(model)
		end
	end)

	-- Descendants and attributes may replicate after the model itself.
	lifetime:Add(mythlingsFolder.DescendantAdded:Connect(function(desc)
		-- Mounting the clock itself also adds descendants under the model.
		if desc.Name ~= "MythlingExpireTimer" and desc.Name ~= "TimerLabel" then
			return
		end
		local model = desc:FindFirstAncestorOfClass("Model")
		if model and model.Parent == mythlingsFolder then
			tryAttach(model)
		end
	end))

	-- -- Update loop (throttled) ----------------------------------------------

	local accumulator = 0
	local focusedId: string? = nil
	local UPDATE_HZ = 5 -- 5 times per second is plenty for a timer
	local UPDATE_DT = 1 / UPDATE_HZ

	lifetime:Add(RunService.RenderStepped:Connect(function(dt)
		accumulator += dt
		local sample = ClaimController.GetFocused()
		local id = if sample then sample.mythlingId else nil
		if not id and not focusedId and accumulator < UPDATE_DT then
			return
		end
		local now = serverNow()
		if accumulator >= UPDATE_DT or id ~= focusedId then
			accumulator = 0
			focusedId = id
			local selected: Timer? = nil
			for model, entry in tracked do
				if
					model.Parent ~= mythlingsFolder
					or entry.gui.Parent ~= model
					or entry.label.Parent ~= entry.gui
				then
					detach(model)
					if model.Parent == mythlingsFolder then
						tryAttach(model)
					end
				else
					updateTimer(model, entry, now)
					if
						id
						and not entry.finished
						and entry.gui.Enabled
						and model:GetAttribute("Id") == id
					then
						selected = entry
					end
				end
			end
			focus(selected)
		end
		local timer = activeTimer
		if timer and sample then
			mark(rivalHead(sample), now)
			timer.view.Update(sample, now)
		end
	end))
	stopImpl = function()
		focus(nil)
		lifetime:Clean()
		for model in tracked do
			detach(model)
		end
		table.clear(tracked)
	end
end

function MythlingTimerController.Stop()
	isRunning = false
	generation += 1
	if stopImpl then
		stopImpl()
		stopImpl = nil
	end
end

return MythlingTimerController
