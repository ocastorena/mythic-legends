--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/HitFreeze
-- Only the owner holds physics. Keep the rig animated by the normal controller
-- and leave collision groups, ownership, input and server clocks alone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)

local HitFreeze = {}
type Hold = { character: Model, receiving: boolean, cancel: () -> () }
local current: Hold? = nil

function HitFreeze.Duration(move: unknown, blocked: boolean): number
	if not blocked and (move == "Opener" or move == "Sweep" or move == "Finisher") then
		return runtime.swordReaction[move].pauseSeconds
	end
	return runtime.hitStop.blockSeconds
end

function HitFreeze.Active(character: Model): boolean
	return current ~= nil and current.character == character
end

function HitFreeze.Receiving(character: Model): boolean
	return current ~= nil and current.character == character and current.receiving
end

local function pauseAnimation(scope: Trove.Trove, humanoid: Humanoid)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local speeds: { [AnimationTrack]: number } = {}
	for _, track in animator:GetPlayingAnimationTracks() do
		if track.IsPlaying and track.Speed ~= 0 then
			speeds[track] = track.Speed
			track:AdjustSpeed(0)
		end
	end
	scope:Add(function()
		for track, speed in speeds do
			if track.IsPlaying and track.Speed == 0 then
				track:AdjustSpeed(speed)
			end
		end
	end)
end

-- Choose the nearest frame boundary. Otherwise a 49.9 ms sample can hold
-- for a fourth frame at 60 Hz. Limit rounding on slower devices.
local function releaseDue(deadline: number, dt: number, duration: number): boolean
	return deadline - os.clock() <= math.min(dt * 0.5, duration / 8)
end

-- Hold the last displayed pose, including procedural joints and locomotion.
-- Never pause a remote Animator or apply a constraint to somebody else's root.
function HitFreeze.Pose(owner: Trove.Trove, character: Model, duration: number)
	local scope = owner:Extend()
	local pose: { [Motor6D | AnimationConstraint]: CFrame } = {}
	for _, joint in character:GetDescendants() do
		if joint:IsA("Motor6D") or joint:IsA("AnimationConstraint") then
			pose[joint] = joint.Transform
		end
	end
	local deadline = os.clock() + duration
	scope:Connect(RunService.PreSimulation, function(dt: number)
		if releaseDue(deadline, dt, duration) or not character:IsDescendantOf(workspace) then
			owner:Remove(scope)
			return
		end
		for joint, transform in pose do
			if joint.Parent then
				joint.Transform = transform
			end
		end
	end)
end

-- A received reaction takes priority over a simultaneous swing confirmation.
-- The callback runs only on normal release, never on death, teardown or replacement.
function HitFreeze.Hold(
	owner: Trove.Trove,
	character: Model,
	duration: number,
	onRelease: (() -> ())?
): boolean
	local previous = current
	if previous then
		if not onRelease then
			return false
		end
		previous.cancel()
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if
		not humanoid
		or not root
		or not root:IsA("BasePart")
		or root.Anchored
		or humanoid.Health <= 0
		or character ~= Players.LocalPlayer.Character
	then
		return false
	end

	local scope = owner:Extend()
	local function cancel()
		owner:Remove(scope)
	end
	local hold = { character = character, receiving = onRelease ~= nil, cancel = cancel }
	current = hold
	local velocity = root.AssemblyLinearVelocity
	local spin = root.AssemblyAngularVelocity
	local attachment = scope:Add(Instance.new("Attachment"))
	attachment.Name = "CombatFreezeAttachment"
	attachment.Parent = root
	local lock = scope:Add(Instance.new("LinearVelocity"))
	lock.Name = "CombatHitFreeze"
	lock.Attachment0 = attachment
	lock.RelativeTo = Enum.ActuatorRelativeTo.World
	lock.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lock.VectorVelocity = Vector3.zero
	lock.ForceLimitsEnabled = false
	lock.Parent = root
	local rotation = scope:Add(Instance.new("AngularVelocity"))
	rotation.Name = "CombatFreezeRotation"
	rotation.Attachment0 = attachment
	rotation.RelativeTo = Enum.ActuatorRelativeTo.World
	rotation.AngularVelocity = Vector3.zero
	rotation.MaxTorque = math.huge
	rotation.Parent = root
	pauseAnimation(scope, humanoid)
	HitFreeze.Pose(scope, character, duration)
	scope:Add(function()
		if current ~= hold then
			return
		end
		current = nil
		if
			root.Parent == character
			and not root.Anchored
			and humanoid.Health > 0
			and character == Players.LocalPlayer.Character
		then
			-- Preserve the attacker's running or jumping momentum across the pause.
			root.AssemblyLinearVelocity = velocity
			root.AssemblyAngularVelocity = spin
		end
	end)
	-- Release before Animator evaluation so the very next frame moves again.
	local deadline = os.clock() + duration
	scope:Connect(RunService.PreAnimation, function(dt: number)
		if current ~= hold then
			return
		end
		if
			humanoid.Health <= 0
			or root.Parent ~= character
			or character ~= Players.LocalPlayer.Character
		then
			cancel()
		elseif releaseDue(deadline, dt, duration) then
			cancel()
			if onRelease then
				onRelease()
			end
		end
	end)
	return true
end

return table.freeze(HitFreeze)
