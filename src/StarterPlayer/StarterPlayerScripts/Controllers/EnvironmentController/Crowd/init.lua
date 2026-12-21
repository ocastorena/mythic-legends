--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/EnvironmentController/Crowd
-- Animate a rotating sample of visible fans with one local movement batch per tick.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trove = require(ReplicatedStorage.Packages.Trove)
local Motion = require(script.Parent.Parent.Parent.UI.Motion)
local Pose = require(script.Pose)
local Reactions = require(script.Reactions)

local Crowd = {}
local SCAN_INTERVAL = 0.2
local MAX_DISTANCE = 285
local lifetime = Trove.new()
local random = Random.new()
local active: { [Model]: Pose.Fan } = {}
local parts: { BasePart } = {}
local frames: { CFrame } = {}
local running = false

local function release(model: Model)
	local fan = active[model]
	if fan then
		Pose.restore(fan)
		active[model] = nil
	end
end

local function visible(model: Model, camera: Camera): boolean
	local torso = model.PrimaryPart
	if not torso then
		return false
	end
	local offset = camera.CFrame.Position - torso.Position
	if offset.Magnitude > MAX_DISTANCE or offset:Dot(torso.CFrame.LookVector) < 0 then
		return false
	end
	local _, onScreen = camera:WorldToViewportPoint(torso.Position)
	return onScreen
end

local function refresh(now: number, limit: number, reactions: Reactions.State)
	local camera = workspace.CurrentCamera
	local world = workspace:FindFirstChild("World")
	local arena = world and world:FindFirstChild("Arena")
	local visuals = arena and arena:FindFirstChild("Visuals")
	Reactions.scan(reactions, arena, now)
	if not camera or not visuals or Motion.IsReduced() then
		for model in active do
			release(model)
		end
		return
	end

	local count = 0
	for model in active do
		if count >= limit or not model:IsDescendantOf(visuals) or not visible(model, camera) then
			release(model)
		else
			count += 1
		end
	end
	if count >= limit then
		return
	end

	local candidates: { Model } = {}
	for _, section in visuals:GetChildren() do
		if not section.Name:match("^Spectators%d+$") then
			continue
		end
		for _, model in section:GetChildren() do
			if model:IsA("Model") and not active[model] and visible(model, camera) then
				table.insert(candidates, model)
			end
		end
	end
	-- Leave quiet groups in every view and stagger arrivals after camera cuts.
	local density = 0.6 + 0.4 * reactions.surge
	local target = math.min(limit, math.ceil((count + #candidates) * density))
	for _ = 1, math.min(target - count, math.ceil(limit / 5)) do
		local index = random:NextInteger(1, #candidates)
		local model = candidates[index]
		candidates[index] = candidates[#candidates]
		table.remove(candidates)
		local fan = Pose.create(model, now, random)
		if fan then
			active[model] = fan
		end
	end
end

local function draw(now: number, reactions: Reactions.State)
	for model, fan in active do
		if now >= fan.start + fan.duration or not model:IsDescendantOf(workspace) then
			release(model)
		else
			local energy = Reactions.energy(reactions, fan.waist.Position, now)
			Pose.draw(fan, now, parts, frames, energy)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(frames)
	end
end

function Crowd.Start()
	if running then
		return
	end
	running = true
	local reactions = Reactions.bind(lifetime)
	local lastMix = os.clock()
	local scan = SCAN_INTERVAL
	local elapsed = 0
	local interval = 1 / 24
	lifetime:Connect(RunService.Heartbeat, function(dt)
		scan += dt
		elapsed += dt
		local now = os.clock()
		if scan >= SCAN_INTERVAL then
			scan = 0
			local value = script.Parent.Quality:GetAttribute("AppliedMultiplier")
			local quality = if typeof(value) == "number" then value else 1
			interval = if quality < 0.6 then 1 / 15 else 1 / 24
			debug.profilebegin("ArenaCrowd.Select")
			refresh(now, math.round(80 * quality), reactions)
			debug.profileend()
		end
		if elapsed >= interval then
			elapsed %= interval
			debug.profilebegin("ArenaCrowd.Draw")
			Reactions.step(reactions, now, now - lastMix)
			lastMix = now
			draw(now, reactions)
			debug.profileend()
		end
	end)
end

function Crowd.Stop()
	running = false
	lifetime:Clean()
	for model in active do
		release(model)
	end
end

return Crowd
