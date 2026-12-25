--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ActionPose
-- R15 carry, sword accents and keyframed guard playback for all visible characters.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trove = require(ReplicatedStorage.Packages.Trove)
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local Equipment = require(ReplicatedStorage.Shared.Configurations.Equipment)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local BladeTrail = require(script.Parent.BladeTrail)
local EquipmentSelection = require(script.Parent.EquipmentSelection)
local GuardAnimation = require(script.Parent.GuardAnimation)
local GuardShell = require(script.Parent.GuardShell)
local ImmunityFeedback = require(script.Parent.ImmunityFeedback)
local Motion = require(script.Parent.Parent.Parent.UI.Motion)
local PresentationBus = require(script.Parent.PresentationBus)
local SwingAnimation = require(script.Parent.SwingAnimation)
local SwordSweep = require(script.Parent.SwordSweep)

type Clip = "Swing" | "Raise" | "Hold" | "Lower"
type Pose = { [string]: CFrame }
type Channel =
	{ name: string, joint: AnimationConstraint | Motor6D, base: CFrame?, applied: CFrame? }

local ActionPose = {}
local sword = Equipment.profiles.wooden_sword
local shield = Equipment.profiles.wooden_shield
local clips: { [string]: Clip } = {
	[sword.animationId :: string] = "Swing",
	[shield.raiseAnimationId :: string] = "Raise",
	[shield.holdAnimationId :: string] = "Hold",
	[shield.lowerAnimationId :: string] = "Lower",
}

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Keep a little of the avatar's own stride, including the timing of each footfall.
local CARRY: Pose = {
	RightShoulder = turn(7, 0, 12),
	RightElbow = turn(17, 0, 0),
	RightWrist = turn(-6, 0, 0),
	LeftShoulder = turn(10, 0, -13),
	LeftElbow = turn(18, 0, 0),
	LeftWrist = CFrame.identity,
}
local STRIDE_FRACTION = 0.14
local CARRY_BLEND_SECONDS = 0.13
local LOWER_BODY =
	{ "Root", "LeftHip", "LeftKnee", "LeftAnkle", "RightHip", "RightKnee", "RightAnkle" }

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

local function bindChannels(owner: Trove.Trove, character: Model, names: { string }): { Channel }
	local channels: { Channel } = {}
	for _, name in names do
		local joint = character:FindFirstChild(name, true)
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
			table.insert(channels, { name = name, joint = joint, base = nil, applied = nil })
		end
	end
	-- Restore prior samples before the animator evaluates. Unkeyed limbs must
	-- not accumulate offsets, even during a long guard or interrupted transition.
	local function restore()
		for _, ch in channels do
			if ch.base and ch.joint.Parent and ch.joint.Transform == ch.applied then
				ch.joint.Transform = ch.base
			end
			ch.base = nil
			ch.applied = nil
		end
	end
	owner:Add(restore)
	owner:Connect(RunService.PreAnimation, restore)
	return channels
end

local function bindCarry(owner: Trove.Trove, character: Model, animator: Animator)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	-- AnimationPlayed catches predicted actions before the replicated locks arrive.
	local action: AnimationTrack? = nil
	local function observe(track: AnimationTrack)
		local priority = track.Priority
		if
			(
				priority ~= Enum.AnimationPriority.Core
				and priority.Value >= Enum.AnimationPriority.Action.Value
			) or (track.Animation and clips[track.Animation.AnimationId])
		then
			action = track
		end
	end
	owner:Connect(animator.AnimationPlayed, observe)
	for _, track in animator:GetPlayingAnimationTracks() do
		observe(track)
	end

	local function bindArm(side: string)
		local scope = owner:Extend()
		local channels: { Channel } = {}
		local names = { side .. "Shoulder", side .. "Elbow", side .. "Wrist" }
		local handName, motorName = side .. "Hand", side .. "HandMotor"
		return function(alpha: number)
			local hand = character:FindFirstChild(handName)
			local motor = hand and hand:FindFirstChild(motorName)
			if not motor or not motor:IsA("Motor6D") or motor.Part0 ~= hand or not motor.Part1 then
				return
			end
			if #channels < #names then
				scope:Clean()
				channels = bindChannels(scope, character, names)
			end
			for _, ch in channels do
				local joint = ch.joint
				if not joint:IsDescendantOf(character) then
					scope:Clean()
					table.clear(channels)
					return
				end
				local base = joint.Transform
				ch.base = base
				joint.Transform = base:Lerp(CFrame.new(base.Position) * CARRY[ch.name], alpha)
				ch.applied = joint.Transform
			end
		end
	end
	local right, left = bindArm("Right"), bindArm("Left")
	local weight = 0
	owner:Connect(RunService.PreSimulation, function(dt: number)
		local root = humanoid.RootPart
		-- Stopped tracks can still contribute while their last key fades out.
		if action and not action.IsPlaying and action.WeightCurrent <= 0.001 then
			action = nil
		end
		if
			not root
			or animator.EvaluationThrottled
			or humanoid.Health <= 0
			or character:GetAttribute("CombatReady") ~= true
			or character:GetAttribute("GuardPhase") ~= "Lowered"
			or humanoid:GetState() ~= Enum.HumanoidStateType.Running
		then
			weight = 0
			return
		end
		local v = root.AssemblyLinearVelocity
		local moving = v.X * v.X + v.Z * v.Z > 0.25
		local step = (if moving then dt else -dt) / CARRY_BLEND_SECONDS
		weight = math.clamp(weight + step, 0, 1)
		if weight == 0 then
			return
		end
		-- Follow the action's crossfade so the underlying run never flashes through.
		-- Leave the blade path entirely alone between wind-up and follow-through.
		local alpha = smooth(weight) * (1 - STRIDE_FRACTION)
		if action then
			local animation = action.Animation
			local clip = animation and clips[animation.AnimationId]
			if clip ~= "Swing" and clip ~= "Raise" then
				return
			end
			if clip == "Swing" and action.TimePosition >= 0.1 and action.TimePosition < 0.50 then
				return
			end
			alpha *= 1 - math.clamp(action.WeightCurrent, 0, 1)
		elseif character:GetAttribute("SwingLocked") == true then
			return
		end
		if alpha > 0 then
			right(alpha)
			left(alpha)
		end
	end)
end

local function findJoint(channels: { Channel }, name: string): (AnimationConstraint | Motor6D)?
	for _, ch in channels do
		if ch.name == name then
			return ch.joint
		end
	end
	return nil
end

local function pelvisBridge(channels: { Channel }): CFrame?
	local root = findJoint(channels, "Root")
	local waist = findJoint(channels, "Waist")
	if not root or not waist then
		return nil
	end
	if root:IsA("AnimationConstraint") and waist:IsA("AnimationConstraint") then
		local lower, upper = root.Attachment1, waist.Attachment0
		if lower and upper and lower.Parent == upper.Parent then
			return lower.CFrame:Inverse() * upper.CFrame
		end
	elseif root:IsA("Motor6D") and waist:IsA("Motor6D") and root.Part1 == waist.Part0 then
		return root.C1:Inverse() * waist.C0
	end
	return nil
end

local function plantWeight(humanoid: Humanoid): number
	local root = humanoid.RootPart
	if not root or humanoid:GetState() ~= Enum.HumanoidStateType.Running then
		return 0
	end
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	-- Leave the footfalls to locomotion when running through a cut.
	return 1 - 0.85 * smooth(speed / math.max(humanoid.WalkSpeed, 1))
end

local function writePose(channels: { Channel }, pose: Pose)
	for _, ch in channels do
		local joint = ch.joint
		if joint.Parent and pose[ch.name] then
			ch.base = joint.Transform
			joint.Transform = pose[ch.name]
			ch.applied = joint.Transform
		end
	end
end

-- Keep a single joint writer across Raise → Hold → Lower. Marker callbacks can
-- switch tracks between Animator evaluation and PreSimulation on the same frame.
local function bindActions(owner: Trove.Trove, character: Model, animator: Animator)
	local active = owner:Extend()
	local lastGuard: Pose = {}
	local lastCut: SharedTypes.SwordMove? = nil
	local pose: Pose = {}
	local from: Pose = {}
	local current: AnimationTrack? = nil
	local clip: Clip = "Swing"
	local started = 0
	local waiting = false

	local function play(nextTrack: AnimationTrack, nextClip: Clip, move: SharedTypes.SwordMove?)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
			return
		end
		local continuing = current ~= nil and clip ~= "Swing" and nextClip ~= "Swing"
		current = nextTrack
		clip = nextClip
		started = os.clock()
		waiting = false
		if nextClip == "Lower" then
			from = table.clone(lastGuard)
		end
		if continuing then
			return
		end
		local swing = SwingAnimation.Begin(lastCut, move, pose)
		active:Clean()
		table.clear(lastGuard)
		table.clear(pose)
		lastCut = move
		local names = {
			"Waist",
			"Neck",
			"RightShoulder",
			"RightElbow",
			"RightWrist",
			"LeftShoulder",
			"LeftElbow",
			"LeftWrist",
		}
		local aimYaw = nextTrack:GetAttribute("SwordAimYaw")
		local reduced = nextClip == "Swing" and Motion.IsReduced()
		if move ~= "Slam" then
			for _, name in LOWER_BODY do
				table.insert(names, name)
			end
		end
		local channels = bindChannels(active, character, names)
		local bridge = if move and move ~= "Slam" then pelvisBridge(channels) else nil
		local plant = plantWeight(humanoid)
		-- Cover the short gap between a settled cut and the next buffered draw.
		local hold = if move == "Opener" or move == "Sweep" then 0.05 else 0
		local elapsed = 0
		local release: Pose? = nil
		local weapon = character:GetAttribute("RightEquipmentInstanceId")
		active:Connect(RunService.PreSimulation, function(dt: number)
			local track = current
			if not track then
				return
			end
			local paused = animator.EvaluationThrottled or humanoid.PlatformStand
			if
				character:GetAttribute("CombatReady") ~= true
				or not character:IsDescendantOf(workspace)
				or humanoid.Health <= 0
				or (move and character:GetAttribute("RightEquipmentInstanceId") ~= weapon)
				or (
					not track.IsPlaying
					and (
						(clip == "Swing" and (not swing.endSample or paused))
						or clip == "Lower"
						or waiting
					)
				)
			then
				current = nil
				lastCut = nil
				active:Clean()
				return
			end
			if paused then
				return
			end
			if clip ~= "Swing" then
				local age = os.clock() - started
				local a, b, alpha = GuardAnimation.Sample(clip, track.TimePosition, age, from)
				-- Cover one frame if the outgoing track stopped before AnimationPlayed.
				waiting = not track.IsPlaying
				for _, ch in channels do
					local joint = ch.joint
					if not joint.Parent then
						continue
					end
					local base = joint.Transform
					local start = if a then a[ch.name] or base else base
					local finish = if b then b[ch.name] or base else base
					local guardPose = if waiting
						then lastGuard[ch.name] or base
						else start:Lerp(finish, alpha)
					ch.base = base
					joint.Transform = guardPose
					ch.applied = joint.Transform
					lastGuard[ch.name] = guardPose
				end
				return
			end
			if not move then
				return
			end
			-- Keep the finish alive across a short gap between timing tracks. A
			-- later action replaces this cosmetic release immediately.
			if not track.IsPlaying then
				local finish = release or table.clone(pose)
				release = finish
				-- Give a new stride or jump its legs back as movement resumes.
				elapsed += dt * (2 - plantWeight(humanoid))
				local alpha = smooth((elapsed - hold) / 0.15)
				if alpha >= 1 then
					current = nil
					lastCut = nil
					active:Clean()
					return
				end
				for _, ch in channels do
					local held = finish[ch.name]
					if held then
						pose[ch.name] = held:Lerp(ch.joint.Transform, alpha)
					end
				end
				writePose(channels, pose)
				return
			end
			local t = track.TimePosition
			for _, ch in channels do
				pose[ch.name] = ch.joint.Transform
			end
			if move == "Opener" then
				-- Observers can receive the aim correction slightly after the track.
				if aimYaw == nil and t < runtime.bladeTrail.startSeconds then
					local sent = character:GetAttribute("SwordAimAt")
					if
						type(sent) == "number"
						and workspace:GetServerTimeNow() - sent
							< runtime.swordOpener.observerMaxAgeSeconds
					then
						aimYaw = character:GetAttribute("SwordAimYaw")
					end
				end
			end
			if move ~= "Slam" and track.Speed ~= 0 then
				plant += math.clamp(plantWeight(humanoid) - plant, -dt * 10, dt * 10)
			end
			SwingAnimation.Apply(
				swing,
				pose,
				move,
				t,
				bridge,
				plant,
				reduced,
				if type(aimYaw) == "number" then aimYaw else 0
			)
			writePose(channels, pose)
		end)
	end
	return play
end

type PlaySwing = (move: SharedTypes.SwordMove, source: BasePart, localSwing: boolean) -> ()

-- The same track drives the owner's swish and the quieter one heard nearby.
-- Listen independently of the trail so a missing ribbon cannot silence a cut.
local function watchSwing(
	owner: Trove.Trove,
	track: AnimationTrack,
	selection: EquipmentSelection.Selection,
	move: SharedTypes.SwordMove,
	playSwing: PlaySwing
)
	local character = selection.character
	local localSwing = character == Players.LocalPlayer.Character
	local profile = selection.item.profile
	local start, stop = BladeTrail.Window(move, profile)
	if track.TimePosition >= stop then
		return
	end
	local scope = owner:Extend()
	local function sound()
		-- Only one of the marker or clock fallback can consume this watch.
		if
			owner:Remove(scope)
			and track.IsPlaying
			and character:GetAttribute("CombatReady") == true
			and EquipmentSelection.IsCurrent(character, selection)
		then
			playSwing(move, selection.primaryPart, localSwing)
		end
	end
	scope:Connect(track.Stopped, function()
		owner:Remove(scope)
	end)
	if move == "Opener" and profile.hitMarkers then
		scope:Connect(track:GetMarkerReachedSignal("SwingSound"), sound)
	end
	scope:Connect(RunService.PostSimulation, function()
		if track.TimePosition >= start then
			sound()
		end
	end)
end

local function observeCharacter(owner: Trove.Trove, character: Model, playSwing: PlaySwing)
	GuardShell.Bind(owner, character)
	ImmunityFeedback.Bind(owner, character)
	local swing = owner:Extend()
	local pose = owner:Extend()
	local function observeAnimator(animator: Instance)
		if not animator:IsA("Animator") then
			return
		end
		local play = bindActions(pose, character, animator)
		local carry = owner:Extend()
		bindCarry(carry, character, animator)
		local function observeTrack(track: AnimationTrack)
			local animation = track.Animation
			if not animation then
				return
			end
			local clip = clips[animation.AnimationId]
			if not clip then
				return
			end
			local selection =
				EquipmentSelection.Resolve(character, if clip == "Swing" then "Right" else "Left")
			if
				not selection
				or selection.item.definitionId
					~= (if clip == "Swing" then "wooden_sword" else "wooden_shield")
			then
				return
			end
			local move = if clip == "Swing" then SwordSweep.Move(track.WeightTarget) else nil
			if clip == "Swing" or clip == "Raise" then
				PresentationBus.Fire("ActionStarted", character)
			end
			play(track, clip, move)
			if move then
				swing:Clean()
				watchSwing(swing, track, selection, move, playSwing)
				if character ~= Players.LocalPlayer.Character then
					BladeTrail.Watch(swing, character, track, selection, move)
				end
			end
		end
		local connection = owner:Connect(animator.AnimationPlayed, observeTrack)
		for _, track in animator:GetPlayingAnimationTracks() do
			if track.IsPlaying then
				observeTrack(track)
			end
		end
		owner:Connect(animator.Destroying, function()
			owner:Remove(carry)
			owner:Remove(connection)
			pose:Clean()
			swing:Clean()
		end)
	end
	owner:Connect(character.DescendantAdded, observeAnimator)
	local animator = character:FindFirstChildWhichIsA("Animator", true)
	if animator then
		observeAnimator(animator)
	end
end

function ActionPose.Observe(owner: Trove.Trove, playSwing: PlaySwing)
	local players: { [Player]: Trove.Trove } = {}
	local function join(player: Player)
		if players[player] then
			return
		end
		local scope = owner:Extend()
		players[player] = scope
		local avatar = scope:Extend()
		local function bind(character: Model)
			avatar:Clean()
			observeCharacter(avatar, character, playSwing)
		end
		scope:Connect(player.CharacterAdded, bind)
		scope:Connect(player.CharacterRemoving, function()
			avatar:Clean()
		end)
		if player.Character then
			bind(player.Character)
		end
	end
	owner:Connect(Players.PlayerAdded, join)
	owner:Connect(Players.PlayerRemoving, function(player: Player)
		local scope = players[player]
		if scope then
			players[player] = nil
			owner:Remove(scope)
		end
	end)
	for _, player in Players:GetPlayers() do
		join(player)
	end
end

return table.freeze(ActionPose)
