--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/VFX

local ActionPose = require(script.Parent.ActionPose)
local CombatRuntime =
	require(game:GetService("ReplicatedStorage").Shared.Configurations.CombatRuntime)
local SwordContact = require(game:GetService("ReplicatedStorage").Shared.SwordContact)
local landing = CombatRuntime.landing
local CombatAudio = require(script.Parent.CombatAudio)
local GuardFeedback = require(script.Parent.GuardFeedback)
local GuardShell = require(script.Parent.GuardShell)
local ImpactCamera = require(script.Parent.ImpactCamera)
local Motion = require(script.Parent.Parent.Parent.UI.Motion)
local ImpactBurst = require(script.Parent.ImpactBurst)
local LaunchAnimation = require(script.Parent.LaunchAnimation)
local LaunchDust = require(script.Parent.LaunchDust)
local HitFreeze = require(script.Parent.HitFreeze)
local ReactionPose = require(script.Parent.ReactionPose)

local VFX = {}
local stopImpl: (() -> ())?
local isRunning = false
local generation = 0

function VFX.Init(_context: unknown) end

function VFX.Start()
	if isRunning then
		return
	end
	isRunning = true
	generation += 1
	local currentGeneration = generation
	-- All effects are cosmetic; combatImpact carries only server-confirmed outcomes.

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")

	local Equipment = require(
		ReplicatedStorage:WaitForChild("Shared")
			:WaitForChild("Configurations")
			:WaitForChild("Equipment")
	)
	local PresentationBus = require(script.Parent.PresentationBus)
	local combatImpact = ReplicatedStorage:WaitForChild("Network")
		:WaitForChild("Combat")
		:WaitForChild("Impact") :: RemoteEvent
	local localPlayer = Players.LocalPlayer
	local Trove = require(ReplicatedStorage.Packages.Trove)
	local lifetime = Trove.new()
	if not isRunning or generation ~= currentGeneration then
		return
	end
	local cameraCue = ImpactCamera.Bind(lifetime)
	local play = CombatAudio.Bind(lifetime)
	local function schedule(seconds: number, callback: () -> ()): thread
		local scheduled = task.delay(seconds, function()
			if isRunning and generation == currentGeneration then
				callback()
			end
			lifetime:Pop(coroutine.running())
		end)
		lifetime:Add(scheduled)
		return scheduled
	end
	type Reaction = {
		scope: Trove.Trove,
		hitId: number,
		-- nil while airborne, false for a confirmed light landing.
		hardLanding: boolean?,
	}

	local reactions: { [Model]: Reaction } = {}
	local lastHits: { [Model]: number } = setmetatable({}, { __mode = "k" })
	local recent: { [number]: { position: Vector3, involved: boolean } } = {}
	local function overlapping(hitId: number, position: Vector3, involved: boolean): boolean
		local tuning = CombatRuntime.swordImpact
		local overlap = false
		for _, prior in recent do
			if
				(prior.involved or not involved)
				and (position - prior.position).Magnitude < tuning.overlapStuds
			then
				overlap = true
				break
			end
		end
		recent[hitId] = { position = position, involved = involved }
		schedule(tuning.overlapSeconds, function()
			recent[hitId] = nil
		end)
		return overlap
	end

	local function destroyAfter(instance: Instance, seconds: number)
		lifetime:Add(instance)
		schedule(seconds, function()
			lifetime:Remove(instance)
		end)
	end

	local function getEffectPart(character: Model): BasePart?
		for _, name in { "UpperTorso", "Torso", "HumanoidRootPart" } do
			local part = character:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				return part
			end
		end
		return nil
	end

	local function getShieldModel(character: Model): Model?
		local folder = character:FindFirstChild("EquippedEquipment")
		local shield = folder and folder:FindFirstChild("LeftEquipment")
		return if shield and shield:IsA("Model") then shield else nil
	end

	ActionPose.Observe(lifetime, function(move, source, localSwing)
		play(lifetime, move, source.Position, localSwing, 1, nil)
	end)

	local function showImpact(
		character: Model,
		attacker: Model?,
		part: BasePart?,
		point: Vector3?,
		hitId: number,
		planar: Vector3,
		slide: GuardFeedback.Slide?,
		involved: boolean,
		move: unknown
	)
		if slide then
			local shell = GuardShell.Impact(character, slide.reduced, planar.Unit)
			local shield = getShieldModel(character)
			local face = shield and shield:FindFirstChild("ShieldFace", true)
			if shell then
				part = shell
			elseif face and face:IsA("BasePart") then
				part = face
				point = nil
			end
		end
		if not part then
			return
		end

		local crowded = not slide and overlapping(hitId, point or part.Position, involved)
		ImpactBurst.Play(lifetime, part, attacker, slide, point, involved, planar, move, crowded)
		if not involved or Motion.IsReduced() then
			return
		end
		local blocked = slide ~= nil
		local profile = ImpactBurst.Profile(move)
		local flash = Instance.new("Highlight")
		flash.Name = if blocked then "ShieldImpactFlash" else "CombatHitFlash"
		flash.Adornee = if blocked then part else character
		flash.DepthMode = Enum.HighlightDepthMode.Occluded
		flash.FillColor = if blocked
			then Color3.fromRGB(85, 222, 255)
			else Color3.fromRGB(255, 169, 49)
		flash.FillTransparency = if blocked
			then 0.78
			elseif crowded then 0.82
			else profile.fillTransparency
		flash.OutlineColor = Color3.fromRGB(255, 251, 228)
		flash.OutlineTransparency = 0.1
		-- Impact and the deadline can replicate in either order within a frame.
		local outline = character:FindFirstChild("KnockbackImmunity")
		if outline and outline:IsA("Highlight") then
			outline.Enabled = false
		end
		flash.Parent = character
		destroyAfter(flash, if blocked then 0.105 else profile.flashSeconds)
	end

	local function startReaction(
		character: Model,
		hitId: number,
		slide: GuardFeedback.Slide?,
		duration: number,
		exhausted: boolean,
		planar: Vector3,
		involved: boolean,
		move: unknown
	)
		local root = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not humanoid or duration <= 0 then
			return
		end
		local old = reactions[character]
		if old then
			if hitId <= old.hitId then
				return
			end
			lifetime:Remove(old.scope)
		end
		local scope = lifetime:Extend()
		local state: Reaction = { scope = scope, hitId = hitId, hardLanding = nil }
		reactions[character] = state
		local function finish()
			if reactions[character] == state then
				reactions[character] = nil
				lifetime:Remove(scope)
			end
		end
		scope:Connect(character.Destroying, finish)
		scope:Connect(humanoid.Died, finish)
		if slide then
			-- Hold the guard through hit stop even if the last charge has
			-- already started the live avatar's lowering animation.
			local resumeAt = os.clock() + CombatRuntime.hitStop.blockSeconds
			local origin = root.Position
			local scuff = LaunchDust.StartSlide(
				lifetime,
				root,
				humanoid,
				planar.Unit,
				involved,
				slide.reduced
			)
			ReactionPose.Bind(scope, character, humanoid, root, slide, exhausted, nil)
			scope:Connect(RunService.Heartbeat, function(dt: number)
				if not root:IsDescendantOf(workspace) then
					finish()
					return
				end
				if os.clock() < resumeAt then
					return
				end
				if slide.elapsed < slide.duration then
					scuff()
				end
				local releasedAtRest = (
					exhausted or character:GetAttribute("ShieldGuarding") ~= true
				)
					and humanoid.MoveDirection.Magnitude < 0.01
					and humanoid.FloorMaterial ~= Enum.Material.Air
				if
					GuardFeedback.Advance(
						slide,
						dt,
						root.Position - origin,
						root.AssemblyLinearVelocity,
						planar,
						releasedAtRest
					)
				then
					finish()
				end
			end)
			return
		end
		local flight = LaunchAnimation.new(planar, Motion.IsReduced(), move)
		local short = flight.move ~= "Finisher"
		ReactionPose.Bind(scope, character, humanoid, root, nil, false, flight)
		local elapsed = 0
		local previous = root.Position
		local participant = if involved then localPlayer.Character else nil
		local localTarget = character == participant
		local landedAt: number? = nil
		local skidSeconds = Equipment.presentationDefaults.landingRecoverySeconds
		local dustDirection = planar.Unit
		local skid: ((Vector3) -> ())? = nil
		local trail: ((Vector3, Vector3) -> ())? = nil
		local stopTrail: (() -> ())? = nil
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		params.RespectCanCollide = true
		params.CollisionGroup = root.CollisionGroup
		params.IgnoreWater = true
		local timing = CombatRuntime.launchAnimation

		-- Observe this client's flight once for both the performance and the trail.
		-- A projected floor can guide the reach, but only real support raises dust.
		scope:Connect(RunService.Heartbeat, function(dt: number)
			elapsed += dt
			if not root:IsDescendantOf(workspace) or humanoid.Health <= 0 then
				finish()
				return
			end
			if landedAt then
				if elapsed - landedAt >= 1 then
					finish()
					return
				elseif not flight.posing then
					return
				end
			elseif elapsed >= duration then
				finish()
				return
			end

			local velocity = root.AssemblyLinearVelocity
			local step = dt
			if not localTarget and not short then
				step, velocity =
					LaunchAnimation.ObserveStep(flight, dt, root.Position - previous, velocity)
				previous = root.Position
			end
			if not short and not trail and state.hardLanding == nil then
				if not LaunchAnimation.HasLift(flight, velocity, humanoid.PlatformStand) then
					if elapsed > timing.takeoffTimeoutSeconds then
						finish()
					end
					return
				end
				trail, stopTrail =
					LaunchDust.Start(scope, root.Position, planar.Unit, involved, flight.reduced)
				play(scope, "launch", root, involved, hitId, nil)
				if participant and participant == localPlayer.Character then
					cameraCue("launch", planar.Unit, localTarget)
				end
			end
			local height = humanoid.HipHeight + root.Size.Y * 0.5
			local floor: RaycastResult? = nil
			if
				velocity.Y < 0
				or (short and elapsed >= timing.recoilSeconds)
				or flight.descentSpeed > 2
				or state.hardLanding ~= nil
				or landedAt
			then
				local reach = height
					+ (if landedAt then landing.supportAllowanceStuds else timing.lookAheadStuds)
				local hit = workspace:Raycast(root.Position, -Vector3.yAxis * reach, params)
				if
					hit
					and hit.Instance.Anchored
					and hit.Normal.Y > landing.minimumGroundNormalY
				then
					floor = hit
				end
			end
			local supported = if floor
					and floor.Distance <= height + landing.supportAllowanceStuds
				then floor
				else nil
			if landedAt then
				-- A skid can leave a ledge during recovery.
				flight.floorY = if supported then supported.Position.Y else nil
				if skid and supported and elapsed - landedAt < skidSeconds then
					skid(supported.Position)
				else
					skid = nil
				end
				return
			end
			-- Follow steering and keep the last heading if contact has braked the root.
			local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
			if horizontal.Magnitude > 2 then
				dustDirection = horizontal.Unit
			end
			LaunchAnimation.Advance(
				flight,
				step,
				velocity.Y,
				if floor then floor.Distance - height else nil,
				workspace.Gravity
			)
			-- Honor the defender's pre-brake simulation sample, even when
			-- presentation updates skip the frame of maximum descent.
			if
				(not localTarget or state.hardLanding ~= nil or not humanoid.PlatformStand)
				and LaunchAnimation.TouchDown(
					flight,
					velocity.Y,
					if supported then supported.Position.Y else nil,
					state.hardLanding
				)
			then
				landedAt = elapsed
				if stopTrail then
					stopTrail()
				end
				if not supported or (short and not flight.hardLanding) then
					return
				end
				skid = LaunchDust.Land(
					scope,
					supported,
					dustDirection,
					involved,
					flight.reduced,
					flight.hardLanding
				)
				play(
					scope,
					if flight.hardLanding then "land" else "softLand",
					supported.Position,
					involved,
					hitId,
					nil
				)
				if character == localPlayer.Character and flight.hardLanding then
					cameraCue("land", planar.Unit, true)
				end
			elseif trail then
				trail(root.Position, dustDirection)
			end
		end)
	end

	lifetime:Connect(
		PresentationBus.GetEvent(),
		function(
			action: string,
			character: Model,
			soundId: unknown,
			value: unknown,
			detail: unknown
		)
			if action == "Landed" then
				local state = reactions[character]
				if state and state.hitId == value and type(detail) == "boolean" then
					state.hardLanding = detail
				end
			elseif action == "ImmuneContact" and typeof(detail) == "Vector3" then
				ImpactBurst.Glance(lifetime, detail)
			elseif action == "LocalContact" and typeof(value) == "Vector3" then
				ImpactBurst.Glint(lifetime, value)
				play(lifetime, "contact", value, true, 1, soundId)
			end
		end
	)

	lifetime:Add(combatImpact.OnClientEvent:Connect(function(rawPayload: unknown)
		if type(rawPayload) ~= "table" then
			return
		end
		local payload = rawPayload :: { [string]: unknown }
		local target = type(payload.targetUserId) == "number"
			and Players:GetPlayerByUserId(payload.targetUserId)
		local character = target and target.Character
		local hitId = payload.hitId
		local launch = payload.launchVelocity
		if
			not character
			or type(hitId) ~= "number"
			or hitId <= (lastHits[character] or 0)
			or payload.targetCharacter ~= character
			or typeof(launch) ~= "Vector3"
		then
			return
		end
		local planar = Vector3.new(launch.X, 0, launch.Z)
		if planar.Magnitude <= 0.001 then
			return
		end
		lastHits[character] = hitId
		-- One complete cue per accepted hit ID, even if guard changed in transit.
		local attacker = if type(payload.attackerUserId) == "number"
			then Players:GetPlayerByUserId(payload.attackerUserId)
			else nil
		local blocked = payload.blocked == true
		local pause = HitFreeze.Duration(payload.move, blocked)
		-- Resolve once in this viewer's pose. Do not drag the burst or sound
		-- along with the limb when the defender launches.
		local contact = SwordContact.Validate(character, payload.contact, blocked)
		local part = if contact then contact.part else getEffectPart(character)
		local point = if contact then SwordContact.Position(contact) else nil
		local involved = target == localPlayer or attacker == localPlayer
		if attacker == localPlayer then
			PresentationBus.Fire(
				"SwingImpact",
				character,
				payload.sequence,
				payload.targetUserId,
				pause
			)
		end
		local diameter = payload.exhaustedBubbleSize
		local exhausted = blocked and type(diameter) == "number" and diameter > 0
		local sequence = payload.exhaustedGuardSequence
		if exhausted and type(sequence) == "number" then
			GuardShell.Exhaust(character, sequence)
		end
		local slide = if blocked
			then GuardFeedback.new(
				Equipment.presentationDefaults.slideDurationSeconds,
				Motion.IsReduced()
			)
			else nil
		local root = character:FindFirstChild("HumanoidRootPart")
		if exhausted and root and root:IsA("BasePart") and type(diameter) == "number" then
			ImpactBurst.Exhaust(lifetime, root.Position, diameter, involved, planar.Unit)
		else
			showImpact(
				character,
				if attacker then attacker.Character else nil,
				part,
				point,
				hitId,
				planar,
				slide,
				involved,
				payload.move
			)
		end
		local cue = CombatAudio.Impact(payload.move, blocked, exhausted)
		if involved then
			local defending = target == localPlayer
			local opponent = if defending then attacker and attacker.Character else character
			cameraCue(cue, planar.Unit, defending, opponent)
		end
		-- Owners pause their own physics. Show the held pose on other clients
		-- immediately, without waiting for a round trip of movement replication.
		if target ~= localPlayer then
			HitFreeze.Pose(lifetime, character, pause)
		end
		if attacker and attacker ~= localPlayer and attacker.Character then
			HitFreeze.Pose(lifetime, attacker.Character, pause)
		end
		local duration = payload.airTrailSeconds
		if slide then
			startReaction(
				character,
				hitId,
				slide,
				slide.duration,
				exhausted,
				planar,
				involved,
				payload.move
			)
		elseif type(duration) == "number" then
			schedule(pause, function()
				if target and target.Character == character and lastHits[character] == hitId then
					startReaction(
						character,
						hitId,
						nil,
						duration,
						false,
						planar,
						involved,
						payload.move
					)
				end
			end)
		end
		if part then
			play(lifetime, cue, point or part.Position, involved, hitId, payload.impactSoundId)
		end
	end))

	stopImpl = function()
		lifetime:Destroy()
		table.clear(reactions)
	end
end

function VFX.Stop()
	isRunning = false
	generation += 1
	if stopImpl then
		stopImpl()
		stopImpl = nil
	end
end

return VFX
