--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/GuardShell
-- A cosmetic field follows the root. Only the server creates a contact bubble.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local guard = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).guard
local ShieldPressure = require(ReplicatedStorage.Shared.ShieldPressure)

local GuardShell = {}
local READY = Color3.fromRGB(83, 215, 255)
local WHITE = Color3.new(1, 1, 1)
local SHELL_TRANSPARENCY = 0.68
type Presentation = {
	shell: BasePart?,
	pulseAt: number,
	push: Vector3,
	predicted: number?,
	retired: number,
	refresh: () -> (),
}
local active: { [Model]: Presentation } = {}

-- The local input owner supplies only an eligible Begin. Its existing release,
-- rejection and acknowledgement timeout paths withdraw an unconfirmed press.
function GuardShell.Predict(character: Model, sequence: number?)
	local state = active[character]
	if not state then
		return
	end
	if not sequence and state.predicted then
		-- A fast tap can finish before the server's first update arrives.
		state.retired = math.max(state.retired, state.predicted)
	end
	state.predicted = sequence
	state.refresh()
end

function GuardShell.Impact(character: Model, reduced: boolean, direction: Vector3): BasePart?
	local state = active[character]
	if not state or not state.shell then
		return nil
	end
	if not reduced then
		state.pulseAt = os.clock()
		state.push = direction
	end
	return state.shell
end

-- Impact can beat both the attribute update and destruction of the contact
-- part. Retire only the confirmed guard, including a late-arriving shell.
function GuardShell.Exhaust(character: Model, sequence: number)
	local state = active[character]
	if state and sequence > state.retired then
		state.retired = sequence
		state.refresh()
	end
end

local function line(rim: Attachment, a: Attachment, b: Attachment): Beam
	local arc = Instance.new("Beam")
	arc.Attachment0 = a
	arc.Attachment1 = b
	arc.FaceCamera = true
	arc.LightInfluence = 0
	arc.LightEmission = 0.24
	arc.Segments = 14
	arc.Parent = rim
	return arc
end

-- The rim can flex inside the field without changing either the shell or
-- the server's contact volume. Cracks warn even without color or motion.
local function bindRim(scope: Trove.Trove, character: Model, shell: Part, state: Presentation)
	local player = Players:GetPlayerFromCharacter(character)
	if not player then
		return
	end
	local rim = Instance.new("Attachment")
	rim.Name = "GuardRim"
	rim.Parent = shell
	local nodes: { Attachment } = {}
	local arcs: { Beam } = {}
	local halo: { Beam } = {}
	for i = 1, 4 do
		local node = Instance.new("Attachment")
		node.Parent = rim
		nodes[i] = node
	end
	for i, node in nodes do
		local nextNode = nodes[i % 4 + 1]
		arcs[i] = line(rim, node, nextNode)
		arcs[i].FaceCamera = false
		local glow = line(rim, node, nextNode)
		glow.FaceCamera = false
		glow.Transparency = NumberSequence.new(0.56)
		glow.LightEmission = 0.5
		halo[i] = glow
	end
	-- A short streak just inside the upper rim gives the shell a curved face.
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent = rim
	b.Parent = rim
	local glint = line(rim, a, b)
	glint.Width0 = 0.22
	glint.Width1 = 0
	glint.Transparency = NumberSequence.new(0.16)
	local cracks = scope:Extend()
	local tips: { [Attachment]: Vector3 } = {}
	local pressure = 0
	local color = READY
	local lastRadius = 0
	local lastPunch = -1
	local visible = true
	local function update()
		local strength = player:GetAttribute("ShieldStrength")
		local capacity = player:GetAttribute("MaxShieldStrength")
		local level = if type(strength) == "number" and type(capacity) == "number"
			then ShieldPressure.Level(strength, capacity)
			else 0
		if level == pressure then
			return
		end
		pressure = level
		color = ShieldPressure.Color(pressure) or READY
		lastRadius = 0
		lastPunch = -1
		cracks:Clean()
		table.clear(tips)
		if pressure == 0 then
			return
		end
		local branches = if pressure == 1 then 3 elseif pressure > 0.5 then 2 else 1
		for index, angle in { 151, 36, 279 } do
			if index > branches then
				break
			end
			local axis = CFrame.Angles(0, 0, math.rad(angle))
			local prev: Attachment? = nil
			for j, offset in
				{
					Vector3.new(1, 0, 0),
					Vector3.new(0.83, 0.07, 0.32),
					Vector3.new(0.79, -0.025, 0.42),
					Vector3.new(0.58, 0.06, 0.65),
				}
			do
				local node = cracks:Add(Instance.new("Attachment"))
				tips[node] = axis * offset
				node.Parent = rim
				if prev then
					local crack = cracks:Add(line(rim, prev, node))
					crack.Name = "GuardCrack"
					crack.Enabled = visible
					crack.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
					crack.Width0 = 0.21 - 0.032 * j
					crack.Width1 = if j == 4 then 0 else crack.Width0
					crack.Segments = 1
				end
				prev = node
			end
		end
	end
	scope:Connect(player:GetAttributeChangedSignal("ShieldStrength"), update)
	scope:Connect(player:GetAttributeChangedSignal("MaxShieldStrength"), update)
	update()
	state.pulseAt = -math.huge
	local function draw()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local center = shell.Position
		local eye = camera.CFrame.Position - center
		local radius = shell.Size.X * 0.5
		local show = eye.Magnitude > radius + 0.1 and eye.Magnitude < 140
		if show ~= visible then
			visible = show
			for _, child in rim:GetChildren() do
				if child:IsA("Beam") then
					child.Enabled = show
				end
			end
		end
		local t = math.min(1, (os.clock() - state.pulseAt) / guard.rippleOpenSeconds)
		local punch = (1 - t) ^ 2
		if punch ~= lastPunch then
			lastPunch = punch
			shell.Color = color:Lerp(WHITE, 0.75 * punch)
			local shade = if pressure == 0 then Color3.fromRGB(58, 105, 255) else color
			local tint = ColorSequence.new(shell.Color, shell.Color:Lerp(WHITE, 0.86))
			local edge = ColorSequence.new(shade, shell.Color)
			for i, arc in arcs do
				arc.Width0 = 0.12 + pressure * 0.04 + punch * 0.19
				arc.Width1 = arc.Width0
				arc.Color = tint
				halo[i].Width0 = 0.52 + punch * 0.34
				halo[i].Width1 = halo[i].Width0
				halo[i].Color = edge
			end
		end
		if not show then
			return
		end
		-- Draw the apparent outline of the sphere, tangent to the view.
		local depth = radius * radius / eye.Magnitude
		local r = math.sqrt(radius * radius - depth * depth) * (1 - 0.105 * punch)
		-- Let the struck side yield farther without moving the contact bubble.
		local deflection = state.push * (radius * 0.09 * punch)
		rim.WorldCFrame = CFrame.lookAlong(
			center + eye.Unit * depth + deflection,
			-eye.Unit,
			camera.CFrame.UpVector
		)
		if math.abs(lastRadius - r) < 0.005 then
			return
		end
		lastRadius = r
		for node, offset in tips do
			node.Position = offset * Vector3.new(r, r, radius - depth)
		end
		a.CFrame = CFrame.Angles(0, 0, math.rad(208)) * CFrame.new(0, -r * 0.89, r * 0.18)
		b.CFrame = CFrame.Angles(0, 0, math.rad(240)) * CFrame.new(0, -r * 0.89, r * 0.18)
		glint.CurveSize0 = 0.167 * r
		glint.CurveSize1 = glint.CurveSize0
		for i, arc in arcs do
			nodes[i].CFrame = CFrame.Angles(0, 0, math.pi * 0.5 * (i - 1)) * CFrame.new(0, -r, 0)
			arc.CurveSize0 = r * 0.552285
			arc.CurveSize1 = arc.CurveSize0
			halo[i].CurveSize0 = arc.CurveSize0
			halo[i].CurveSize1 = arc.CurveSize1
		end
	end
	draw()
	scope:Connect(RunService.PreRender, draw)
end

function GuardShell.Bind(owner: Trove.Trove, character: Model)
	local scope = owner:Extend()
	local current: BasePart? = nil
	local state: Presentation
	local function refresh()
		local root = character:FindFirstChild("HumanoidRootPart")
		local sequence = character:GetAttribute("GuardSequence")
		local confirmed = character:GetAttribute("ShieldGuarding") == true
			and type(sequence) == "number"
			and sequence > state.retired
		local predicted = state.predicted
		if predicted then
			if character:GetAttribute("GuardRejectedSequence") == predicted then
				state.retired = math.max(state.retired, predicted)
				state.predicted = nil
			elseif predicted <= state.retired or (confirmed and sequence == predicted) then
				state.predicted = nil
			end
		end
		if (not confirmed and not state.predicted) or not root or not root:IsA("BasePart") then
			current = nil
			state.shell = nil
			scope:Clean()
			return
		end
		if current == root then
			return
		end
		scope:Clean()
		current = root
		local shell = scope:Add(Instance.new("Part"))
		shell.Name = "GuardShell"
		shell.Shape = Enum.PartType.Ball
		shell.Color = READY
		shell.Material = Enum.Material.SmoothPlastic
		shell.Transparency = SHELL_TRANSPARENCY
		shell.CastShadow = false
		shell.CanCollide = false
		shell.CanTouch = false
		shell.CanQuery = false
		shell.Massless = true
		shell.CFrame = root.CFrame
		shell.Size = Vector3.one * guard.diameterStuds
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = shell
		weld.Parent = shell
		-- The root and server bubble share a center. Keep this same shell,
		-- including any ripple already on it, when the server confirms.
		state.shell = shell
		shell.Parent = workspace
		bindRim(scope, character, shell, state)
	end
	local function onChild(child: Instance)
		if child.Name == "HumanoidRootPart" then
			refresh()
		end
	end
	state = {
		shell = nil :: BasePart?,
		pulseAt = -math.huge,
		push = Vector3.zero,
		predicted = nil :: number?,
		retired = 0,
		refresh = refresh,
	}
	active[character] = state
	owner:Add(function()
		active[character] = nil
	end)
	owner:Connect(character.ChildAdded, onChild)
	owner:Connect(character.ChildRemoved, onChild)
	owner:Connect(character:GetAttributeChangedSignal("GuardSequence"), refresh)
	owner:Connect(character:GetAttributeChangedSignal("GuardRejectedSequence"), refresh)
	owner:Connect(character:GetAttributeChangedSignal("ShieldGuarding"), refresh)
	refresh()
end

return table.freeze(GuardShell)
