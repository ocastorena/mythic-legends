--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/Knockback
-- Presents a server-authorized launch with a short eased force curve and owned recovery.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local runtime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local landing = runtime.landing
local influenceSeconds = runtime.directionalInfluence.durationSeconds
local LaunchMotion = require(script.Parent.LaunchMotion)
local LandingRecovery = require(script.Parent.LandingRecovery)

local Knockback = {}

type ReactionState = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	supportPart: BasePart?,
	wasAutoRotate: boolean,
	wasPlatformStand: boolean,
	isCleaned: boolean,
	facing: CFrame,
	tasks: Trove.Trove,
	recovery: LandingRecovery.State,
	cancelInput: ("Interrupted" | "Timeout") -> (),
}

local activeStates: { [Model]: ReactionState } = {}

function Knockback.Phase(character: Model): LandingRecovery.Phase?
	local state = activeStates[character]
	return if state then state.recovery.phase else nil
end

local MAX_LAUNCH_SPEED = 140
local TAKEOFF_SPEED = 2
local GROUND_DISTANCE = 1.4
local MAX_LANDING_VERTICAL_SPEED = 12

local function getVerticalHalfExtent(part: BasePart): number
	local size = part.Size
	local cframe = part.CFrame
	return (
		math.abs(cframe.RightVector.Y) * size.X
		+ math.abs(cframe.UpVector.Y) * size.Y
		+ math.abs(cframe.LookVector.Y) * size.Z
	) * 0.5
end

local function isFiniteVector(vector: Vector3): boolean
	return vector.X == vector.X
		and vector.Y == vector.Y
		and vector.Z == vector.Z
		and vector.Magnitude < math.huge
end

local function groundParams(character: Model, root: BasePart): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	params.CollisionGroup = root.CollisionGroup
	params.IgnoreWater = true
	return params
end

local function hasGroundSupport(state: ReactionState, params: RaycastParams): boolean
	local part = state.supportPart or state.root
	local bottom = part.Position - Vector3.yAxis * math.max(0, getVerticalHalfExtent(part) - 0.05)
	local hit = workspace:Raycast(bottom, -Vector3.yAxis * GROUND_DISTANCE, params)
	return hit ~= nil and hit.Normal.Y > landing.minimumGroundNormalY
end

local function fixedFloor(
	state: ReactionState,
	params: RaycastParams,
	extra: number,
	offset: Vector3?
): RaycastResult?
	local root = state.root
	local reach = state.humanoid.HipHeight + root.Size.Y * 0.5 + landing.supportAllowanceStuds
	local origin = if offset then root.Position + offset else root.Position
	local hit = workspace:Raycast(origin, -Vector3.yAxis * (reach + extra), params)
	if hit and hit.Normal.Y > landing.minimumGroundNormalY and hit.Instance.Anchored then
		return hit
	end
	return nil
end

local function recover(state: ReactionState, outcome: "Landed" | "Interrupted" | "Timeout")
	if state.isCleaned then
		return
	end
	state.isCleaned = true
	state.tasks:Pop(coroutine.running())
	state.tasks:Destroy()
	if activeStates[state.character] == state then
		activeStates[state.character] = nil
	end
	if outcome ~= "Landed" then
		state.cancelInput(outcome)
	end
	if not (state.root.Parent and state.humanoid.Parent and state.humanoid.Health > 0) then
		return
	end
	state.root.AssemblyAngularVelocity = Vector3.zero
	local grounded = false
	if outcome == "Landed" then
		-- The skid can carry a player off a ledge during recovery. Never snap
		-- to a lower floor, the top of a nearby player, or an overhead obstacle.
		local floor = fixedFloor(state, groundParams(state.character, state.root), 0)
		if floor then
			grounded = true
			local position = Vector3.new(
				state.root.Position.X,
				floor.Position.Y + state.humanoid.HipHeight + state.root.Size.Y * 0.5,
				state.root.Position.Z
			)
			state.root.CFrame = CFrame.new(position) * state.facing
			state.root.AssemblyLinearVelocity = Vector3.zero
		end
	end
	local phase = state.character:GetAttribute("GuardPhase")
	if not state.humanoid.AutoRotate and (phase == nil or phase == "Lowered") then
		state.humanoid.AutoRotate = state.wasAutoRotate
	end
	local ownsPlatformStand = state.humanoid.PlatformStand
	if ownsPlatformStand then
		state.humanoid.PlatformStand = state.wasPlatformStand
	end
	if ownsPlatformStand and not state.wasPlatformStand then
		-- Standard controls already hold the latest thumbstick direction. Hand
		-- it back to the character motor without a second get-up delay or boost.
		state.humanoid:ChangeState(
			if grounded then Enum.HumanoidStateType.Running else Enum.HumanoidStateType.GettingUp
		)
	end
end

function Knockback.Apply(
	character: Model,
	launchVelocity: Vector3,
	takeoffFraction: number,
	facing: CFrame,
	durationSeconds: number,
	maximumReactionSeconds: number,
	landingRecoverySeconds: number,
	canInfluence: (Model) -> boolean,
	cancelInput: ("Interrupted" | "Timeout") -> (),
	onLanded: (boolean) -> ()
): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return false
	end
	if durationSeconds ~= durationSeconds or not isFiniteVector(launchVelocity) then
		return false
	end

	local previous = activeStates[character]
	if previous then
		recover(previous, "Interrupted")
	end
	local state: ReactionState = {
		character = character,
		humanoid = humanoid,
		root = root,
		supportPart = character:FindFirstChild("LowerTorso") :: BasePart?,
		wasAutoRotate = humanoid.AutoRotate,
		wasPlatformStand = humanoid.PlatformStand,
		isCleaned = false,
		facing = facing,
		tasks = Trove.new(),
		recovery = LandingRecovery.New(landingRecoverySeconds),
		cancelInput = cancelInput,
	}
	activeStates[character] = state

	humanoid.AutoRotate = false
	humanoid.PlatformStand = true
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)

	-- The shove ends before the skid. Keep the orientation constraint for
	-- the entire reaction so collisions and steering cannot turn the player.
	root.AssemblyAngularVelocity = Vector3.zero
	local attachment = state.tasks:Add(Instance.new("Attachment"))
	attachment.Name = "CombatLaunchAttachment"
	attachment.Parent = root
	local orientation = state.tasks:Add(Instance.new("AlignOrientation"))
	orientation.Name = "CombatLaunchFacing"
	orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orientation.Attachment0 = attachment
	orientation.RigidityEnabled = true
	orientation.CFrame = facing
	orientation.Parent = root

	local vectorForce = state.tasks:Add(Instance.new("VectorForce"))
	vectorForce.Name = "CombatLaunchForce"
	vectorForce.Attachment0 = attachment
	vectorForce.ApplyAtCenterOfMass = true
	vectorForce.RelativeTo = Enum.ActuatorRelativeTo.World
	vectorForce.Force = Vector3.zero
	vectorForce.Parent = root

	local desiredVelocity = if launchVelocity.Magnitude > MAX_LAUNCH_SPEED
		then launchVelocity.Unit * MAX_LAUNCH_SPEED
		else launchVelocity
	local forceDuration = math.clamp(durationSeconds, 0.08, 0.25)

	state.tasks:Add(task.defer(function()
		if activeStates[character] ~= state or state.isCleaned then
			return
		end
		local velocityDelta = Vector3.zero
		local elapsed = 0
		while
			elapsed < forceDuration
			and activeStates[character] == state
			and root.Parent
			and vectorForce.Parent
		do
			local simulationStep = RunService.PreSimulation:Wait()
			if simulationStep <= 0 then
				vectorForce.Force = Vector3.zero
				continue
			end
			if elapsed == 0 then
				local impulse, pulse = LaunchMotion.Takeoff(
					root.AssemblyLinearVelocity,
					desiredVelocity,
					takeoffFraction
				)
				if root.AssemblyMass < math.huge then
					root:ApplyImpulse(impulse * root.AssemblyMass)
				end
				velocityDelta = pulse
			end
			local change = LaunchMotion.LaunchStep(
				velocityDelta,
				root.AssemblyLinearVelocity.Y,
				desiredVelocity.Y,
				elapsed,
				forceDuration,
				simulationStep,
				workspace.Gravity
			)
			vectorForce.Force = change * (root.AssemblyMass / simulationStep)
			RunService.PostSimulation:Wait()
			elapsed += simulationStep
		end
		state.tasks:Remove(vectorForce)
		state.tasks:Pop(coroutine.running())
	end))

	local params = groundParams(character, root)
	local influenceElapsed = 0
	local heldView: CFrame? = nil
	local input = Vector3.zero
	-- Sample direction and view together after the standard controls and
	-- before the follow camera moves. Physics may step several times per render.
	state.tasks:BindToRenderStep(
		"MythicLaunchInput",
		Enum.RenderPriority.Input.Value + 1,
		function()
			if influenceElapsed >= influenceSeconds then
				return
			end
			local camera = workspace.CurrentCamera
			local speed = humanoid.WalkSpeed
			if not camera or speed <= 0 or not canInfluence(character) then
				input, heldView = Vector3.zero, nil
				return
			end
			-- Preserve analog travel without applying Water's walking slow.
			input, heldView = LaunchMotion.InfluenceInput(
				humanoid:GetMoveVelocity() / speed,
				camera.CFrame,
				heldView
			)
		end
	)

	state.tasks:Add(task.defer(function()
		local startedAt = os.clock()
		local tookOff = false
		local braking = false
		local recovery = state.recovery
		local notified = false
		while activeStates[character] == state and not state.isCleaned do
			local step = RunService.PreSimulation:Wait()
			local before = root.AssemblyLinearVelocity
			-- Support can register just before the boots touch. Keep the vertical
			-- brake through contact so an upright foot can't catch a floor seam
			-- at full speed. Recheck support in case the skid crosses a ledge.
			local settling = recovery.contactTime ~= nil and recovery.hard
			local falling = not recovery.contactTime and before.Y <= -landing.hardDescentSpeed
			if tookOff and not vectorForce.Parent and (settling or falling) then
				local drop = if settling
					then 0
					else -before.Y * step + 0.5 * workspace.Gravity * step * step
				local floor = fixedFloor(state, params, drop)
				braking = floor ~= nil
				if floor then
					local clearance = floor.Distance - humanoid.HipHeight - root.Size.Y * 0.5
					local speed =
						LandingRecovery.Descent(before.Y, clearance, step, workspace.Gravity)
					local scale = LandingRecovery.SkidScale(recovery, step)
					local slide = LaunchMotion.Skid(desiredVelocity, before, scale)
					if speed ~= before.Y or slide ~= before then
						root.AssemblyLinearVelocity = Vector3.new(slide.X, speed, slide.Z)
					end
				end
			end

			-- Remember held input during takeoff, but never steer the initial push.
			if not vectorForce.Parent and influenceElapsed < influenceSeconds and step > 0 then
				if
					not tookOff
					or braking
					or recovery.contactTime
					or (before.Y <= 0 and hasGroundSupport(state, params))
				then
					influenceElapsed = influenceSeconds
				else
					local change = LaunchMotion.InfluenceStep(
						desiredVelocity,
						before,
						input,
						influenceElapsed,
						step
					)
					if change.Magnitude > 0 and root.AssemblyMass < math.huge then
						root:ApplyImpulse(change * root.AssemblyMass)
					end
					influenceElapsed += step
				end
			end

			-- A predicted floor never counts as a landing by itself.
			local dt = RunService.PostSimulation:Wait()
			local velocity = root.AssemblyLinearVelocity
			if not tookOff then
				tookOff = velocity.Y >= TAKEOFF_SPEED or not hasGroundSupport(state, params)
			end
			-- A low recoil can be pinned under a ceiling or cross the entire
			-- takeoff between samples. Once the pulse has ended, let observed
			-- support start recovery even if we never saw upward velocity.
			if not vectorForce.Parent then
				local floor = fixedFloor(state, params, 0)
				-- During a skid the root can change vertical direction
				-- several times against the same floor. Only loss of support
				-- interrupts the timer. Check for a rebound before standing up.
				local descending = velocity.Y <= TAKEOFF_SPEED
				local supported = if floor
					then descending or braking or recovery.contactTime ~= nil
					else not braking
						and descending
						and velocity.Y >= -MAX_LANDING_VERTICAL_SPEED
						and hasGroundSupport(state, params)
				local drop = LandingRecovery.LookAhead(velocity.Y, workspace.Gravity)
				-- The defender may be moving onto a higher platform. Look ahead
				-- along the flight path for input only, never for braking or settling.
				local approaching = false
				if not supported and drop > 0 then
					local travel = Vector3.new(velocity.X, 0, velocity.Z) * landing.bufferSeconds
					approaching = fixedFloor(state, params, drop, travel) ~= nil
						or fixedFloor(state, params, drop) ~= nil
				end
				local wasLanding = recovery.phase == "Landing"
				local done = LandingRecovery.Step(
					recovery,
					dt,
					math.min(before.Y, velocity.Y),
					approaching,
					supported
				)
				if wasLanding and recovery.phase == "Flight" then
					cancelInput("Interrupted")
				end
				if supported and not notified then
					notified = true
					onLanded(recovery.hard)
				end
				if done and velocity.Y <= TAKEOFF_SPEED then
					recover(state, "Landed")
					return
				end
			end
			if os.clock() - startedAt >= math.max(0.1, maximumReactionSeconds) then
				recover(state, "Timeout")
				return
			end
		end
	end))
	return true
end

function Knockback.Clear(character: Model)
	local state = activeStates[character]
	if state then
		recover(state, "Interrupted")
	end
end

function Knockback.ClearAll()
	for character in activeStates do
		Knockback.Clear(character)
	end
end

return Knockback
