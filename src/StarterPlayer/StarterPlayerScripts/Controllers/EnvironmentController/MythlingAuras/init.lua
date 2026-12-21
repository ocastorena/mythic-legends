--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/EnvironmentController/MythlingAuras
-- Keep distant world timers legible. Share one update loop across nearby creatures.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Forms = require(ReplicatedStorage.Shared.Configurations.MythlingForms)
local Motion = require(script.Parent.Parent.Parent.UI.Motion)
local Effects = require(script.Effects)

local MythlingAuras = {}
local TAG = "MythlingAura"
local lifetime = Trove.new()
local active: { [Instance]: Effects.View } = {}
local running = false

local function remove(model: Instance)
	local view = active[model]
	if view then
		active[model] = nil
		view.destroy()
	end
end

local function refresh()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local multiplier = script.Parent.Quality:GetAttribute("AppliedMultiplier")
	local quality = if typeof(multiplier) == "number" then multiplier else 1
	local reduced = Motion.IsReduced()
	for _, model in CollectionService:GetTagged(TAG) do
		local root = if model:IsA("Model") then model.PrimaryPart else nil
		local id = model:GetAttribute("MythlingTypeId")
		local form = if typeof(id) == "string" then Forms[id] else nil
		if not root or not form or not root:IsDescendantOf(workspace) then
			remove(model)
			continue
		end
		local view = active[model]
		local distance = (camera.CFrame.Position - root.Position).Magnitude
		-- Hysteresis prevents repeated remounts along either distance boundary.
		if distance > (if view then 120 else 110) then
			remove(model)
			continue
		end
		local detailed = not reduced and distance <= (if view and view.detailed then 76 else 68)
		if
			not view
			or view.root ~= root
			or view.detailed ~= detailed
			or view.quality ~= quality
		then
			remove(model)
			active[model] = Effects.Create(root, form.element, detailed, quality)
		end
	end
end

function MythlingAuras.Start()
	if running then
		return
	end
	running = true
	lifetime:Connect(CollectionService:GetInstanceRemovedSignal(TAG), remove)
	local scan = 0
	local animate = 0
	lifetime:Connect(RunService.Heartbeat, function(dt)
		scan += dt
		animate += dt
		if scan >= 0.25 then
			scan = 0
			refresh()
		end
		if animate >= 1 / 30 then
			animate = 0
			local now = os.clock()
			for _, view in active do
				if view.update then
					view.update(now)
				end
			end
		end
	end)
	refresh()
end

function MythlingAuras.Stop()
	running = false
	lifetime:Clean()
	for model in active do
		remove(model)
	end
end

return MythlingAuras
