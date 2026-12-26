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
local WHITE = Color3.fromRGB(255, 255, 255)
local FROST = Color3.fromRGB(192, 239, 255)
local BLUE = Color3.fromRGB(51, 153, 255)
local SKY = Color3.fromRGB(123, 227, 255)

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

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

-- The sweep carries a long, low crest. The finisher gathers its width
-- later, as the sword rises. Keep the blade end open until the cut clears.
function BladeTrail.Taper(
	progress: number,
	head: number,
	fade: number,
	move: SharedTypes.SwordMove
): number
	local shape = tuning.shapes[move]
	local crest = math.min(shape.crest, 0.075 + head * 0.76)
	local tail = smooth((progress - fade * 0.62) / crest)
	local leading = smooth((head - progress) / shape.point)
	local open = 0.92 * (1 - smooth((head - 0.76) / 0.24))
	return tail * (open + (1 - open) * leading) * (1 - smooth(fade))
end

-- A remote's animation clock can advance while the blade is held in place.
-- Repeated tips must share a tangent, even on the two ends of a hold.
local function neighbor(samples: { Sample }, i: number, tip: Vector3, step: number): Vector3
	local p = samples[i].grip * tip
	for j = i + step, if step == 1 then #samples else 1, step do
		local delta = samples[j].grip * tip - p
		if delta.Magnitude > 0.001 then
			return delta.Unit
		end
	end
	return Vector3.zero
end

-- Use the direction of travel for the Bézier handles. Project the blade onto
-- the perpendicular so the tip and the outer edge of the fill stay together.
function BladeTrail.TipFrame(samples: { Sample }, i: number, tip: Vector3, blade: Vector3): CFrame
	local grip = samples[i].grip
	local p = grip * tip
	local tangent = neighbor(samples, i, tip, 1) - neighbor(samples, i, tip, -1)
	local up = grip:VectorToWorldSpace(blade)
	local normal = tangent:Cross(up)
	if normal.Magnitude < 0.001 then
		normal = (if math.abs(up.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis):Cross(up)
		return CFrame.fromMatrix(p, up:Cross(normal.Unit), up, normal.Unit)
	end
	local x = tangent.Unit
	local z = normal.Unit
	return CFrame.fromMatrix(p, x, z:Cross(x), z)
end

type Band = (number, CFrame, number, number) -> ()

local function band(
	root: Attachment,
	inset: number,
	width: number,
	opacity: number,
	from: Color3,
	to: Color3,
	faceCamera: boolean
): Band
	local nodes: { Attachment } = {}
	local beams: { Beam } = {}
	local lastWidth = 0
	local alpha = NumberSequence.new(1 - opacity)
	return function(i, frame, size, fade)
		if fade > 0 and i == 1 then
			alpha = NumberSequence.new(1 - opacity * (1 - fade * fade))
		end
		local node = nodes[i]
		if not node then
			node = Instance.new("Attachment")
			node.Parent = root
			nodes[i] = node
			if i > 1 then
				local beam = Instance.new("Beam")
				beam.Name = if faceCamera then "SlashEdge" else "SlashSweep"
				beam.Attachment0 = nodes[i - 1]
				beam.Attachment1 = node
				beam.FaceCamera = faceCamera
				beam.LightEmission = if faceCamera then 0.32 else 0.14
				beam.LightInfluence = 0
				beam.Segments = 4
				beam.Transparency = alpha
				local a = (i - 2) / tuning.segments
				local b = (i - 1) / tuning.segments
				beam.Color = ColorSequence.new(from:Lerp(to, smooth(a)), from:Lerp(to, smooth(b)))
				beam.Parent = root
				beams[i - 1] = beam
			end
		end
		node.WorldCFrame = frame - frame.UpVector * (inset * size)
		local currentWidth = width * size
		if i > 1 then
			local beam = beams[i - 1]
			local curve = (node.Position - nodes[i - 1].Position).Magnitude / 3
			beam.Enabled = curve > 0.0003
			if fade > 0 then
				beam.Transparency = alpha
			end
			beam.CurveSize0 = curve
			beam.CurveSize1 = curve
			beam.Width0 = lastWidth
			beam.Width1 = currentWidth
		end
		lastWidth = currentWidth
	end
end

-- SwingSound and TrailStart share a frame on the opener. Keep sound and
-- ribbon on the same clock, including procedural cuts and unmarked clips.
function BladeTrail.Window(
	move: SharedTypes.SwordMove,
	profile: SharedTypes.EquipmentProfile
): (number, number)
	if move ~= "Opener" then
		return SwordSweep.Window(move)
	elseif profile.hitMarkers then
		return tuning.startSeconds, profile.hitMarkers.endSeconds
	end
	local start = profile.hitStartFallbackSeconds or defaults.hitStartFallbackSeconds
	return start, start + (profile.contactWindowSeconds or defaults.contactWindowSeconds)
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
	local start, stop = BladeTrail.Window(move, profile)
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
	local shape = tuning.shapes[move]
	local width = length * shape.width
	local blade = (outer - inner).Unit
	local bands: { Band } = {}
	-- Nest two crescents against the actual tip. The inside washes out to
	-- pale blue and the fine white edge stays visible looking along the arc.
	if not reduced then
		if localSwing then
			table.insert(bands, band(root, width * 0.5, width, 0.47, BLUE, SKY, false))
		end
		local core = width * shape.core
		table.insert(
			bands,
			band(root, core * 0.5, core, if localSwing then 0.94 else 0.7, FROST, WHITE, false)
		)
	end
	local edge = if reduced then 0.1 else shape.edgeStuds
	table.insert(bands, band(root, 0, edge, 0.98, FROST, WHITE, true))
	local samples: { Sample } = {}
	local travel: { number } = { 0 }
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
		if previousTime < stop then
			if time <= previousTime then
				return
			end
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
		local head = (samples[#samples].time - start) / (stop - start)
		-- Clip time still owns the endpoints. Distribute the width by actual
		-- travel so stationary samples never pinch or twist the inner rim.
		for i = 2, #samples do
			local segment = samples[i].grip * outer - samples[i - 1].grip * outer
			travel[i] = travel[i - 1] + segment.Magnitude
		end
		local distance = travel[#samples]
		if distance < 0.001 then
			return
		end
		local fraction = elapsed / fade
		for i = 1, #samples do
			local frame = BladeTrail.TipFrame(samples, i, outer, blade)
			local progress = head * (travel[i] / distance)
			local size = BladeTrail.Taper(progress, head, fraction, move)
			for _, draw in bands do
				draw(i, frame, size, fraction)
			end
		end
		if not root.Parent then
			root.Parent = workspace.Terrain
		end
	end)
end

return table.freeze(BladeTrail)
