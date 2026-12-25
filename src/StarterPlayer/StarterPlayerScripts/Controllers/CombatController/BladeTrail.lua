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
local WIDTH: { [string]: number } = { Opener = 0.38, Sweep = 0.33, Finisher = 0.46, Slam = 0.68 }
local IVORY = Color3.fromRGB(255, 255, 234)
local BLUE = Color3.fromRGB(24, 103, 255)
local SKY = Color3.fromRGB(70, 221, 255)
local ICE = Color3.fromRGB(187, 247, 255)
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

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Grow from a fine tail into a broad crest. Leave some width at the moving
-- blade until it clears the cut, then pinch both ends to points. No sample
-- ages out during the swing, even on a long sweep or a paused track.
function BladeTrail.Taper(progress: number, head: number, fade: number): number
	local tail = smooth((progress - fade * 0.48) / 0.62)
	local leading = smooth((head - progress) / 0.32)
	local open = 0.52 * (1 - smooth((head - 0.65) / 0.35))
	return tail * (open + (1 - open) * leading) * (1 - smooth(fade))
end

-- Use the direction of travel for the Bézier handles. Project the blade onto
-- the perpendicular so the tip and the outer edge of the fill stay together.
local function tipFrame(samples: { Sample }, i: number, tip: Vector3, blade: Vector3): CFrame
	local grip = samples[i].grip
	local p = grip * tip
	local back = p - (samples[i - 1] or samples[i]).grip * tip
	local ahead = (samples[i + 1] or samples[i]).grip * tip - p
	local tangent = (if back.Magnitude > 0.001 then back.Unit else Vector3.zero)
		+ (if ahead.Magnitude > 0.001 then ahead.Unit else Vector3.zero)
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
	return function(i, frame, size, depth)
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
				beam.LightEmission = 0.32
				beam.LightInfluence = 0
				beam.Segments = 4
				beam.Transparency = NumberSequence.new(1 - opacity)
				local a = (i - 2) / tuning.segments
				local b = (i - 1) / tuning.segments
				beam.Color = ColorSequence.new(from:Lerp(to, a * a), from:Lerp(to, b * b))
				beam.Parent = root
				beams[i - 1] = beam
			end
		end
		node.WorldCFrame = frame - frame.UpVector * (inset * depth)
		-- The inside hairline follows a tighter curve than the tip. Set each
		-- interior handle from its own neighbors once both are available.
		if faceCamera and inset > 0 and i > 2 then
			local tangent = node.Position - nodes[i - 2].Position
			if tangent.Magnitude > 0.001 then
				nodes[i - 1].Axis = tangent.Unit
			end
		end
		local currentWidth = width * size
		if i > 1 then
			local beam = beams[i - 1]
			local curve = (node.Position - nodes[i - 1].Position).Magnitude / 3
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
	local slam = move == "Slam"
	local width = length * WIDTH[move]
	local blade = (outer - inner).Unit
	local bands: { Band } = {}
	if not reduced then
		table.insert(
			bands,
			band(
				root,
				if slam then length * 0.36 else width * 0.5,
				width,
				if localSwing then 0.65 else 0.48,
				if slam then GOLD else BLUE,
				if slam then IVORY else SKY,
				false
			)
		)
		if localSwing then
			table.insert(
				bands,
				band(
					root,
					if slam then length * 0.255 else width * 1.19,
					0.07,
					0.87,
					if slam then AMBER else SKY,
					IVORY,
					true
				)
			)
		end
	end
	table.insert(
		bands,
		band(
			root,
			0,
			if reduced then 0.1 elseif slam or move == "Finisher" then 0.2 else 0.16,
			0.98,
			if slam then IVORY else ICE,
			IVORY,
			true
		)
	)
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
		for i, sample in samples do
			local frame = tipFrame(samples, i, outer, blade)
			local progress = (sample.time - start) / (stop - start)
			local size = if slam
				then (if i == 1
					then 0
					else smooth(1 - (math.min(time, stop) + elapsed - sample.time) / fade))
				else BladeTrail.Taper(progress, head, elapsed / fade)
			local depth = if slam then 1 else size
			for _, draw in bands do
				draw(i, frame, size, depth)
			end
		end
		if not root.Parent then
			root.Parent = workspace.Terrain
		end
	end)
end

return table.freeze(BladeTrail)
