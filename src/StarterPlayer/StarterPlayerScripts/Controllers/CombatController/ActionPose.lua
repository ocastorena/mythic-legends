--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ActionPose
-- R15 combat locomotion, sword accents and keyframed guard playback for all visible characters.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trove = require(ReplicatedStorage.Packages.Trove)
local SharedTypes = require(ReplicatedStorage.Shared.Types)
local Equipment = require(ReplicatedStorage.Shared.Configurations.Equipment)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local BladeTrail = require(script.Parent.BladeTrail)
local CombatMovement = require(script.Parent.CombatMovement)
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

local BODY = {
	"Waist",
	"Neck",
	"RightShoulder",
	"RightElbow",
	"RightWrist",
	"LeftShoulder",
	"LeftElbow",
	"LeftWrist",
	"Root",
	"LeftHip",
	"LeftKnee",
	"LeftAnkle",
	"RightHip",
	"RightKnee",
	"RightAnkle",
}

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

local function mounted(character: Model, side: string): boolean
	local hand = character:FindFirstChild(side .. "Hand")
	local motor = hand and hand:FindFirstChild(side .. "HandMotor")
	return motor ~= nil and motor:IsA("Motor6D") and motor.Part0 == hand and motor.Part1 ~= nil
end

local function measure(
	character: Model,
	humanoid: Humanoid,
	channels: { Channel }
): CombatMovement.Fit?
	local root = humanoid.RootPart
	local left, right = character:FindFirstChild("LeftFoot"), character:FindFirstChild("RightFoot")
	if
		#channels ~= #BODY
		or not root
		or not left
		or not left:IsA("BasePart")
		or not right
		or not right:IsA("BasePart")
	then
		return nil
	end
	local joints: CombatMovement.Skeleton = {}
	for _, ch in channels do
		local joint = ch.joint
		if joint:IsA("Motor6D") then
			joints[ch.name] = { parent = joint.C0, childInverse = joint.C1:Inverse() }
		else
			local a, b = joint.Attachment0, joint.Attachment1
			if not a or not b then
				return nil
			end
			joints[ch.name] = { parent = a.CFrame, childInverse = b.CFrame:Inverse() }
		end
	end
	local blade = EquipmentSelection.Resolve(character, "Right")
	local length = assert(sword.reachStuds, "Missing sword reach")
	if blade then
		local box = blade.hitbox
		length = (box.Position - blade.primaryPart.Position).Magnitude + box.Size.Z * 0.5
	end
	return CombatMovement.Fit(
		joints,
		humanoid.HipHeight + root.Size.Y * 0.5,
		left.Size,
		right.Size,
		length
	)
end

-- One owner restores the Animator's original samples for locomotion, guard
-- and all three cuts. Never restore one of our layers on top of another.
local function bindBody(owner: Trove.Trove, character: Model, humanoid: Humanoid)
	local channels: { Channel } = {}
	local measurements = owner:Extend()
	local fit: CombatMovement.Fit? = nil
	local dirty = true
	local function invalidate()
		dirty = true
	end
	local function changed(item: Instance)
		if
			item:IsA("Motor6D")
			or item:IsA("AnimationConstraint")
			or (item:IsA("Attachment") and string.match(item.Name, "RigAttachment$"))
		then
			invalidate()
		end
	end
	owner:Connect(character.DescendantAdded, changed)
	owner:Connect(character.DescendantRemoving, changed)
	owner:Connect(humanoid:GetPropertyChangedSignal("HipHeight"), invalidate)
	owner:Connect(humanoid:GetPropertyChangedSignal("RootPart"), invalidate)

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
	return function()
		if dirty then
			dirty = false
			measurements:Clean()
			table.clear(channels)
			for _, name in BODY do
				local joint = character:FindFirstChild(name, true)
				if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
					table.insert(
						channels,
						{ name = name, joint = joint, base = nil, applied = nil }
					)
					local part = joint.Parent
					if part and part:IsA("BasePart") then
						measurements:Connect(part:GetPropertyChangedSignal("Size"), invalidate)
					end
				end
			end
			fit = measure(character, humanoid, channels)
		end
		return channels, fit
	end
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
local function bindActions(
	owner: Trove.Trove,
	character: Model,
	animator: Animator
): ((AnimationTrack, Clip, SharedTypes.SwordMove?) -> ())?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	end
	local body = bindBody(owner, character, humanoid)
	local movement = CombatMovement.new()
	local base: Pose = {}
	local sample: ((number, AnimationTrack, CombatMovement.Fit?) -> ())? = nil
	local heel = 0
	local other: AnimationTrack? = nil
	local lastGuard: Pose = {}
	local lastCut: SharedTypes.SwordMove? = nil
	local pose: Pose = {}
	local from: Pose = {}
	local current: AnimationTrack? = nil
	local clip: Clip = "Swing"
	local started = 0
	local waiting = false

	local function play(nextTrack: AnimationTrack, nextClip: Clip, move: SharedTypes.SwordMove?)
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
		local swing = SwingAnimation.Begin(lastCut, move, pose, heel)
		heel = 0
		table.clear(lastGuard)
		table.clear(pose)
		lastCut = move
		local aimYaw = nextTrack:GetAttribute("SwordAimYaw")
		local reduced = nextClip == "Swing" and Motion.IsReduced()
		local plant = plantWeight(humanoid)
		-- Cover the short gap between a settled cut and the next buffered draw.
		local hold = if move == "Opener" or move == "Sweep" then 0.05 else 0
		local elapsed = 0
		local release: Pose? = nil
		local weapon = character:GetAttribute("RightEquipmentInstanceId")
		sample = function(dt: number, track: AnimationTrack, fit: CombatMovement.Fit?)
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
				sample = nil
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
				for name, frame in base do
					local start = if a then a[name] or frame else frame
					local finish = if b then b[name] or frame else frame
					local guardPose = if waiting
						then lastGuard[name] or frame
						else start:Lerp(finish, alpha)
					pose[name] = guardPose
					lastGuard[name] = guardPose
				end
				return
			end
			if not move then
				return
			end
			-- Keep the finish alive across a short gap between timing tracks. A
			-- later action replaces this cosmetic release immediately.
			if track.IsPlaying and track.Speed == 0 and pose.Root then
				-- Reuse the last solved frame throughout a confirmed hit pause.
				return
			end
			if not track.IsPlaying and not release then
				release = table.clone(pose)
			end
			for name, frame in base do
				pose[name] = frame
			end
			if release then
				-- Give a new stride or jump its legs back as movement resumes.
				local grounded = plantWeight(humanoid)
				elapsed += dt * (2 - grounded)
				local alpha = smooth((elapsed - hold) / 0.15)
				if alpha >= 1 then
					current = nil
					lastCut = nil
					sample = nil
					return
				end
				heel = SwingAnimation.Release(
					pose,
					release,
					alpha,
					grounded,
					fit,
					CombatMovement.Support(movement),
					swing.heel or 0
				)
				return
			end
			local t = track.TimePosition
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
			if track.Speed ~= 0 then
				plant += math.clamp(plantWeight(humanoid) - plant, -dt * 10, dt * 10)
			end
			SwingAnimation.Apply(
				swing,
				pose,
				move,
				t,
				fit,
				plant,
				reduced,
				if type(aimYaw) == "number" then aimYaw else 0,
				CombatMovement.Support(movement)
			)
			heel = swing.heel or 0
		end
	end

	local function observe(track: AnimationTrack)
		local priority = track.Priority
		if
			priority ~= Enum.AnimationPriority.Core
			and priority.Value >= Enum.AnimationPriority.Action.Value
			and not (track.Animation and clips[track.Animation.AnimationId])
		then
			other = track
		end
	end
	owner:Connect(animator.AnimationPlayed, observe)
	for _, track in animator:GetPlayingAnimationTracks() do
		observe(track)
	end

	owner:Connect(RunService.PreSimulation, function(dt: number)
		local root = humanoid.RootPart
		local track, apply = current, sample
		local ready = root and character:GetAttribute("CombatReady") == true and humanoid.Health > 0
		local paused = animator.EvaluationThrottled or humanoid.PlatformStand
		if not ready or paused then
			movement.weight = 0
			if track and apply then
				apply(dt, track, nil)
			end
			return
		end
		local channels, fit = body()
		if other and not other.IsPlaying and other.WeightCurrent <= 0.001 then
			other = nil
		end
		local grounded = humanoid:GetState() == Enum.HumanoidStateType.Running
		local right = mounted(character, "Right")
		local left = mounted(character, "Left")
		-- Animate the base through guard release. The replicated phase can
		-- still say Lowering after the client has finished its track.
		local locomotion = fit and grounded and (right or left) and not other
		if not locomotion then
			movement.weight = 0
			if not track then
				return
			end
		end
		table.clear(base)
		for _, ch in channels do
			base[ch.name] = ch.joint.Transform
		end
		if locomotion and fit and root then
			local velocity = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity)
			CombatMovement.Advance(movement, velocity, humanoid.WalkSpeed, dt)
			local weight = 1
			if track and clip == "Swing" and track.IsPlaying then
				weight = CombatMovement.DrawWeight(track.TimePosition)
			elseif track and clip == "Hold" then
				weight = 0
			end
			if weight > 0 then
				CombatMovement.Apply(movement, fit, base, Motion.IsReduced(), weight, right, left)
			end
		end
		if track and apply then
			apply(dt, track, fit)
		end
		writePose(channels, if current then pose else base)
	end)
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
		if not play then
			return
		end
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
