--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/BladeTrail
-- Sample the mounted blade after the welds move. Only Input can report contact.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Trove = require(ReplicatedStorage.Packages.Trove)
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local EquipmentSelection = require(script.Parent.EquipmentSelection)
local SwordSweep = require(script.Parent.SwordSweep)
local CombatRuntime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local defaults = require(ReplicatedStorage.Shared.Configurations.Equipment).presentationDefaults
local tuning = CombatRuntime.bladeTrail

local BladeTrail = {}
local IVORY = Color3.fromRGB(255, 255, 234)
local GOLD = Color3.fromRGB(255, 196, 42)
local AMBER = Color3.fromRGB(255, 110, 16)

export type Sample = { time: number, grip: CFrame }

-- Bound the number of spans independently of frame rate. While crossing
-- a span its moving endpoint is replaced, then fixed at the exact clip time.
function BladeTrail.Sample(
	samples: { Sample },
	startTime: number,
	endTime: number,
	before: number,
	after: number,
	from: CFrame,
	to: CFrame
)
	if after <= before or after < startTime or before >= endTime then
		return
	end
	for i = 0, tuning.segments do
		local t = math.min(after, startTime + (endTime - startTime) * (i / tuning.segments))
		if t >= before then
			local alpha = (t - before) / (after - before)
			samples[i + 1] = { time = t, grip = from:Lerp(to, alpha) }
		end
		if t >= after then
			break
		end
	end
end

-- Both endpoints are expressed in grip space, even if the attachments
-- live on different parts. The outline runs through the actual tip samples.
local function band(
	root: Attachment,
	guard: Vector3,
	tip: Vector3,
	fraction: number,
	width: number,
	opacity: number,
	color: Color3,
	faceCamera: boolean
): ({ Sample }, number, number, number) -> ()
	local nodes: { Attachment } = {}
	local beams: { Beam } = {}
	local at = guard:Lerp(tip, fraction)
	local blade = (tip - guard).Unit
	local function extend(i: number)
		local node = Instance.new("Attachment")
		node.Parent = root
		nodes[i] = node
		if i == 1 then
			return
		end
		local beam = Instance.new("Beam")
		beam.Name = if faceCamera then "SlashEdge" else "SlashSweep"
		beam.Attachment0 = nodes[i - 1]
		beam.Attachment1 = node
		beam.FaceCamera = faceCamera
		beam.LightEmission = 0.32
		beam.LightInfluence = 0
		beam.Segments = 4
		beam.Transparency = NumberSequence.new(1 - opacity)
		local a = (i - 2) / tuning.segments
		local b = (i - 1) / tuning.segments
		beam.Color = ColorSequence.new(color:Lerp(IVORY, a * a), color:Lerp(IVORY, b * b))
		beam.Parent = root
		beams[i - 1] = beam
	end

	return function(samples, time, fade, firstChanged)
		-- Only the new head and its neighboring tangent change. During the
		-- fade all the points stay put and only the widths need updating.
		for i = firstChanged, #samples do
			local sample = samples[i]
			if not nodes[i] then
				extend(i)
			end
			local location = sample.grip * at
			local prev = samples[i - 1] or sample
			local nextSample = samples[i + 1] or sample
			local tangent = nextSample.grip * at - prev.grip * at
			local direction = sample.grip:VectorToWorldSpace(blade)
			local normal = tangent:Cross(direction)
			if normal.Magnitude > 0.001 then
				local axis = tangent.Unit
				nodes[i].WorldCFrame =
					CFrame.fromMatrix(location, axis, normal.Unit:Cross(axis), normal.Unit)
			else
				nodes[i].WorldPosition = location
			end
			if i > 1 then
				local curve = (location - prev.grip * at).Magnitude / 3
				beams[i - 1].CurveSize0 = curve
				beams[i - 1].CurveSize1 = curve
			end
		end
		local tail = 0
		for i, beam in beams do
			local life = math.clamp(1 - (time - samples[i + 1].time) / fade, 0, 1)
			beam.Width0 = tail
			tail = width * life * life * (3 - 2 * life)
			beam.Width1 = tail
		end
	end
end

function BladeTrail.Watch(
	owner: Trove.Trove,
	character: Model,
	track: AnimationTrack,
	selection: EquipmentSelection.Selection,
	move: SharedTypes.SwordMove
)
	local source = selection.model:FindFirstChild("Trail", true)
	if not source or not source:IsA("Trail") then
		return
	end
	local profile = selection.item.profile
	local guard, tip = source.Attachment0, source.Attachment1
	local markers = profile.hitMarkers
	local body = character:FindFirstChild("HumanoidRootPart")
	if not body or not body:IsA("BasePart") then
		return
	end
	local scope = owner:Extend()
	local function finish()
		owner:Remove(scope)
	end
	scope:Connect(track.Stopped, finish)
	scope:Connect(character:GetAttributeChangedSignal("CombatReady"), finish)
	local start: number
	local stop: number
	if move ~= "Opener" then
		start, stop = SwordSweep.Window(move)
	elseif markers then
		start, stop = tuning.startSeconds, markers.endSeconds
	else
		start = profile.hitStartFallbackSeconds or defaults.hitStartFallbackSeconds
		stop = start + (profile.contactWindowSeconds or defaults.contactWindowSeconds)
	end
	if not markers or not guard or not tip then
		-- Unmarked models retain their authored ribbon.
		scope:Add(function()
			source.Enabled = false
		end)
		scope:Connect(RunService.PostSimulation, function()
			if
				track.TimePosition >= stop or not EquipmentSelection.IsCurrent(character, selection)
			then
				finish()
			elseif track.TimePosition >= start then
				source.Enabled = true
			end
		end)
		return
	end

	local grip = selection.primaryPart
	local previous = grip.CFrame
	local inner = previous:PointToObjectSpace(guard.WorldPosition)
	local outer = previous:PointToObjectSpace(tip.WorldPosition)
	local length = (outer - inner).Magnitude
	local previousTime = track.TimePosition
	start = math.max(start, previousTime)
	if length < 0.01 or start >= stop then
		finish()
		return
	end
	local reduced = require(script.Parent.Parent.Parent.UI.Motion).IsReduced()
	local fade = if reduced then tuning.reducedFadeSeconds else tuning.fadeSeconds
	local root = scope:Add(Instance.new("Attachment"))
	root.Name = "WoodenSlash"
	local localSwing = character == Players.LocalPlayer.Character
	local sweep = if reduced
		then nil
		else band(
			root,
			inner,
			outer,
			0.64,
			length * 0.68,
			if localSwing then 0.68 else 0.5,
			GOLD,
			false
		)
	local edge = band(root, inner, outer, 1, if reduced then 0.1 else 0.2, 0.98, IVORY, true)
	local streak = if reduced or not localSwing
		then nil
		else band(root, inner, outer, 0.745, 0.07, 0.87, AMBER, true)
	local samples: { Sample } = {}
	local elapsed = 0
	local lastPosition = body.Position
	scope:Connect(RunService.PostSimulation, function(dt: number)
		if
			not track.IsPlaying
			or not character:IsDescendantOf(workspace)
			or character:GetAttribute("CombatReady") ~= true
			or not EquipmentSelection.IsCurrent(character, selection)
			or (body.Position - lastPosition).Magnitude > CombatRuntime.maxContactStepStuds
		then
			finish()
			return
		end
		lastPosition = body.Position
		local current = grip.CFrame
		local time = track.TimePosition
		local firstChanged = #samples + 1
		if previousTime < stop then
			firstChanged = math.max(1, #samples - 1)
			BladeTrail.Sample(samples, start, stop, previousTime, time, previous, current)
			previousTime, previous = time, current
		else
			-- Let the arc dissipate in world space during hit-stop. A moving
			-- attacker cannot draw a second stroke with the frozen blade.
			elapsed += dt * CombatRuntime.swordPlaybackSpeed
		end
		if elapsed >= fade then
			finish()
			return
		end
		if #samples < 2 then
			return
		end
		local clock = math.min(time, stop) + elapsed
		if sweep then
			sweep(samples, clock, fade, firstChanged)
		end
		if streak then
			streak(samples, clock, fade, firstChanged)
		end
		edge(samples, clock, fade, firstChanged)
		if not root.Parent then
			root.Parent = workspace.Terrain
		end
	end)
end

return table.freeze(BladeTrail)
