--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/GuardShell
-- Show confirmed protection independently of the server's blade contact geometry.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local EquipmentCatalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local guard = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).guard
local ShieldPressure = require(ReplicatedStorage.Shared.ShieldPressure)
local Motion = require(script.Parent.Parent.Parent.UI.Motion)

local GuardShell = {}
local READY = Color3.fromRGB(83, 215, 255)
type Presentation = {
	shell: BasePart?,
	pulseAt: number,
	exhausted: number,
	refresh: () -> (),
}
local active: { [Model]: Presentation } = {}

function GuardShell.Impact(character: Model, reduced: boolean): BasePart?
	local state = active[character]
	if not state or not state.shell then
		return nil
	end
	if not reduced then
		state.pulseAt = os.clock()
	end
	return state.shell
end

-- Impact can beat both the attribute update and destruction of the contact
-- part. Retire only the confirmed guard, including a late-arriving shell.
function GuardShell.Exhaust(character: Model, sequence: number)
	local state = active[character]
	if state and sequence > state.exhausted then
		state.exhausted = sequence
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
	arc.Segments = 8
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
	for i = 1, 4 do
		local node = Instance.new("Attachment")
		node.Parent = rim
		nodes[i] = node
	end
	for i, node in nodes do
		arcs[i] = line(rim, node, nodes[i % 4 + 1])
	end
	local cracks = scope:Extend()
	local tips: { [Attachment]: Vector3 } = {}
	local pressure = 0
	local color = READY
	local lastRadius = 0
	local lastPunch = -1
	local visible = true
	local function update()
		local stamina = player:GetAttribute("CombatStamina")
		local maximum = player:GetAttribute("MaxCombatStamina")
		local finish = character:GetAttribute("LeftEquipmentFinishId")
		local item = EquipmentCatalog.Resolve(
			character:GetAttribute("LeftEquipped"),
			if finish == "" then nil else finish
		)
		local cost = item and item.profile.impactStaminaCost
		local minimum = item and item.profile.minimumGuardStamina
		local level = if type(stamina) == "number"
				and type(maximum) == "number"
				and type(cost) == "number"
				and type(minimum) == "number"
			then ShieldPressure.Level(stamina, maximum, cost, minimum)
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
					crack.Width0 = 0.17 - 0.025 * j
					crack.Width1 = if j == 4 then 0 else crack.Width0
					crack.Segments = 1
				end
				prev = node
			end
		end
	end
	scope:Connect(player:GetAttributeChangedSignal("CombatStamina"), update)
	scope:Connect(player:GetAttributeChangedSignal("MaxCombatStamina"), update)
	for _, name in { "LeftEquipped", "LeftEquipmentFinishId" } do
		scope:Connect(character:GetAttributeChangedSignal(name), update)
	end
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
			shell.Color = color:Lerp(Color3.new(1, 1, 1), 0.68 * punch)
			local tint = ColorSequence.new(shell.Color, shell.Color:Lerp(Color3.new(1, 1, 1), 0.65))
			for _, arc in arcs do
				arc.Width0 = 0.085 + pressure * 0.045 + punch * 0.12
				arc.Width1 = 0.035
				arc.Color = tint
			end
		end
		if not show then
			return
		end
		-- Draw the apparent outline of the sphere, tangent to the view.
		local depth = radius * radius / eye.Magnitude
		local r = math.sqrt(radius * radius - depth * depth) * (1 - (0.1 + pressure * 0.08) * punch)
		rim.WorldCFrame =
			CFrame.lookAlong(center + eye.Unit * depth, -eye.Unit, camera.CFrame.UpVector)
		if math.abs(lastRadius - r) < 0.005 then
			return
		end
		lastRadius = r
		for node, offset in tips do
			node.Position = offset * Vector3.new(r, r, radius - depth)
		end
		for i, arc in arcs do
			nodes[i].CFrame = CFrame.Angles(0, 0, math.pi * 0.5 * (i - 1)) * CFrame.new(0, -r, 0)
			arc.CurveSize0 = r * 0.552285
			arc.CurveSize1 = arc.CurveSize0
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
		-- Either the replicated flag or the contact part can arrive first.
		local bubble = character:FindFirstChild("ShieldBubble")
		local sequence = character:GetAttribute("GuardSequence")
		if
			character:GetAttribute("ShieldGuarding") ~= true
			or (state.exhausted > 0 and (type(sequence) ~= "number" or sequence <= state.exhausted))
			or not bubble
			or not bubble:IsA("BasePart")
		then
			current = nil
			state.shell = nil
			scope:Clean()
			return
		end
		if current == bubble then
			return
		end
		scope:Clean()
		current = bubble
		local shell = scope:Add(Instance.new("Part"))
		shell.Name = "GuardShell"
		shell.Shape = Enum.PartType.Ball
		shell.Color = READY
		shell.Material = Enum.Material.ForceField
		shell.Transparency = 0.48
		shell.CastShadow = false
		shell.CanCollide = false
		shell.CanTouch = false
		shell.CanQuery = false
		shell.Massless = true
		shell.CFrame = bubble.CFrame
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = bubble
		weld.Part1 = shell
		weld.Parent = shell
		local size = Vector3.one * guard.diameterStuds
		local reduced = Motion.IsReduced()
		shell.Size = if reduced then size else size * guard.shellStartFraction
		-- Keep the cosmetic sphere out of the avatar's immunity silhouette.
		-- The weld still follows the original, server-owned contact bubble.
		state.shell = shell
		shell.Parent = workspace
		bindRim(scope, character, shell, state)
		if not reduced then
			local info = TweenInfo.new(
				guard.shellExpansionSeconds,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			)
			-- A single bright edge settles as the field opens. No flash on reduced motion.
			shell.Transparency = 0.32
			local tween =
				scope:Add(TweenService:Create(shell, info, { Size = size, Transparency = 0.48 }))
			tween:Play()
		end
	end
	local function onChild(child: Instance)
		if child.Name == "ShieldBubble" then
			refresh()
		end
	end
	state = { shell = nil :: BasePart?, pulseAt = -math.huge, exhausted = 0, refresh = refresh }
	active[character] = state
	owner:Add(function()
		active[character] = nil
	end)
	owner:Connect(character.ChildAdded, onChild)
	owner:Connect(character.ChildRemoved, onChild)
	owner:Connect(character:GetAttributeChangedSignal("GuardSequence"), refresh)
	owner:Connect(character:GetAttributeChangedSignal("ShieldGuarding"), refresh)
	refresh()
end

return table.freeze(GuardShell)
