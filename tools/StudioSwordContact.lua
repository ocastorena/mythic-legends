--!strict
-- Studio Command Bar (Edit mode only). See README for the touch simulator setup.
-- Neither this runner nor its temporary scripts are mapped into a Rojo build.

local runService = game:GetService("RunService")
assert(runService:IsStudio() and not runService:IsRunning(), "Run in Studio Edit mode")

-- A teleport can be visible on the server long before the attacker sees it.
-- Both sides must independently observe the same stationary, facing setup.
local shared = [==[
--!strict
local players = game:GetService("Players")
local storage = game:GetService("ReplicatedStorage")
local combat = storage:WaitForChild("Network"):WaitForChild("Combat")
local step = game:GetService("RunService").PostSimulation

local function needsFinisher(motion: string): boolean
	return motion == "Steer" or motion:sub(1, 4) == "Land"
end

local function root(player: Player): BasePart?
	local model = player.Character
	local part = model and model:FindFirstChild("HumanoidRootPart")
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if
		model
		and model:GetAttribute("CombatReady")
		and model:FindFirstChild("UpperTorso")
		and humanoid
		and not humanoid.PlatformStand
		and part
		and part:IsA("BasePart")
		and part:IsDescendantOf(workspace)
	then
		return part
	end
	return nil
end

local function aligned(attacker: Player, target: Player, expected: Vector3): boolean
	local a, b = root(attacker), root(target)
	if not a or not b then
		return false
	end
	local offset = a.CFrame:PointToObjectSpace(b.Position)
	return (offset - expected).Magnitude < 0.1
		and a.CFrame.LookVector:Dot(b.CFrame.LookVector) < -0.99
		and a.AssemblyLinearVelocity.Magnitude < 0.4
		and b.AssemblyLinearVelocity.Magnitude < 0.4
end

local function settled(check: () -> boolean, timeout: number): boolean
	local deadline, frames = os.clock() + timeout, 0
	repeat
		step:Wait()
		frames = if check() then frames + 1 else 0
	until frames == 3 or os.clock() >= deadline
	return frames == 3
end
]==]

local clientSource = shared
	.. [==[
local input = game:GetService("UserInputService")
local player = players.LocalPlayer
local channel = storage:WaitForChild("SwordTrial") :: RemoteEvent
local impact = combat:WaitForChild("Impact") :: RemoteEvent
local chain = require(storage.Shared.Configurations.CombatRuntime).swordChain
local sword = require(storage.Shared.Configurations.Equipment).profiles.wooden_sword

-- The pinned offline API declarations still return Object from CreateVirtualInput.
type TouchInput = {
	ScreenInsets: Enum.ScreenInsets,
	SendTouch: (TouchInput, number, Enum.UserInputState, Vector2) -> (),
	SendKey: (TouchInput, boolean, Enum.KeyCode) -> (),
}

-- Measure local controls on the defender. Server receipt time includes network
-- delay, so it cannot tell whether a predicted swing or raise started in flight.
local function landing(motion: string): string
	local character = assert(player.Character, "Missing defender")
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local animator = humanoid:WaitForChild("Animator") :: Animator
	local part = character:WaitForChild("HumanoidRootPart") :: BasePart
	local camera = assert(workspace.CurrentCamera, "Missing defender camera")
	local touch = (input:CreateVirtualInput() :: unknown) :: TouchInput
	touch.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local timeout = os.clock() + 16
	repeat
		step:Wait()
		assert(os.clock() < timeout, "Defender never launched")
	until humanoid.PlatformStand
	local shield = require(storage.Shared.Configurations.Equipment).profiles.wooden_shield
	local button = player.PlayerGui.CombatActionGui.CombatActions.SecondaryShieldButton
	local restored, animated = 0, 0
	local light = motion == "LandLight"
	local expectsAttack = motion == "LandAttack" or light
	local bus = require(player.PlayerScripts.Controllers.CombatController.PresentationBus)
	local hard, contact, landings = nil, 0, 0
	local landed = bus.GetEvent():Connect(function(action, target, _, _id, severity)
		if action == "Landed" and target == character then
			landings += 1
			hard, contact = severity, os.clock()
		end
	end)
	local release = humanoid:GetPropertyChangedSignal("PlatformStand"):Connect(function()
		if not humanoid.PlatformStand then
			restored = os.clock()
		end
	end)
	local played = animator.AnimationPlayed:Connect(function(track)
		local id = track.Animation and track.Animation.AnimationId
		if animated == 0 and (id == sword.animationId or id == shield.raiseAnimationId) then
			animated = os.clock()
		end
	end)

	local stick = camera.ViewportSize * Vector2.new(0.16, 0.68)
	local drag = stick + Vector2.new(72, 0)
	-- Multiplayer test clients may accept virtual taps without spawning a thumbstick.
	-- In that case a second playfield finger would correctly cancel the attack tap.
	local keyboard = expectsAttack
		and not input.TouchEnabled
		and not player.PlayerGui:FindFirstChild("TouchGui")
	if keyboard then
		touch:SendKey(true, Enum.KeyCode.D)
	elseif expectsAttack then
		touch:SendTouch(3, Enum.UserInputState.Begin, stick)
		step:Wait()
		touch:SendTouch(3, Enum.UserInputState.Change, drag)
	end
	-- Wait for the actual arc. A fixed time after the attack would drift with ping.
	-- Start both Shield holds on ascent, well before the late attack window.
	local early = motion == "LandEarly" or motion == "LandGuard" or motion == "LandCancel"
	repeat
		step:Wait()
		assert(humanoid.PlatformStand and os.clock() < timeout, "Missed the launch input window")
	until (early and part.AssemblyLinearVelocity.Y > 20)
		or (not early and part.AssemblyLinearVelocity.Y < (if light then -12 else -34))
	local requestTime = os.clock()
	local expectsGuard = motion == "LandGuard" or motion == "LandPriority"
	local center = button.AbsolutePosition + button.AbsoluteSize / 2
	if motion == "LandEarly" or expectsAttack or motion == "LandPriority" then
		local point = camera.ViewportSize * Vector2.new(0.6, 0.4)
		touch:SendTouch(1, Enum.UserInputState.Begin, point)
		task.wait(0.04)
		touch:SendTouch(1, Enum.UserInputState.End, point)
		step:Wait()
		assert(humanoid.PlatformStand, "Test tap missed recovery")
	end
	if expectsGuard or motion == "LandCancel" then
		touch:SendTouch(2, Enum.UserInputState.Begin, center)
		repeat
			step:Wait()
		until button.Pending.Visible or not humanoid.PlatformStand or os.clock() - requestTime > 0.6
		assert(humanoid.PlatformStand and button.Pending.Visible, "Missing buffered Shield ring")
		if not expectsGuard then
			touch:SendTouch(2, Enum.UserInputState.End, center)
		end
	end
	local walked, protected, swung = 0, false, false
	repeat
		step:Wait()
		assert(os.clock() - requestTime < 3, "Landing did not restore control")
		swung = swung or character:GetAttribute("SwingLocked") == true
		protected = protected or character:GetAttribute("ShieldGuarding") == true
		if expectsAttack and restored > 0 and walked == 0 then
			local along = part.AssemblyLinearVelocity:Dot(humanoid.MoveDirection)
			if along > 0.5 * humanoid.WalkSpeed then
				walked = os.clock()
			end
		end
	until restored > 0 and os.clock() - restored > (if expectsGuard then 1.6 else 0.85)
	if keyboard then
		touch:SendKey(false, Enum.KeyCode.D)
	elseif expectsAttack then
		touch:SendTouch(3, Enum.UserInputState.End, drag)
	elseif expectsGuard then
		assert(character:GetAttribute("ShieldGuarding") == true, "Held Shield lowered before release")
		touch:SendTouch(2, Enum.UserInputState.End, center)
		assert(settled(function()
			return not button.Pending.Visible
		end, 0.25), "Shield stayed pending after release")
	end
	release:Disconnect()
	played:Disconnect()
	landed:Disconnect()
	local expected = expectsAttack or expectsGuard
	local summary = string.format(
		"%s  Ping %.0f ms  Input %.0f ms before control  Recovery %.0f ms  Action %s",
		motion,
		player:GetNetworkPing() * 1000,
		(restored - requestTime) * 1000,
		(restored - contact) * 1000,
		if animated > 0 then string.format("%+.0f ms", (animated - restored) * 1000) else "none"
	)
	assert(landings == 1 and hard == (not light), summary .. " (impact strength or count)")
	assert(restored - contact < (if light then 0.19 else 0.33), summary .. " (slow recovery)")
	assert((animated > 0) == expected and (not expected or animated >= restored), summary .. " (local animation)")
	assert(not expected or animated - restored < 0.15, summary .. " (late action)")
	assert(swung == expectsAttack and protected == expectsGuard, summary .. " (server action)")
	if expectsAttack then
		assert(walked > 0 and walked - restored < 0.35, "Held direction did not restore movement")
		summary ..= string.format(
			"  Walking (%s) %+.0f ms",
			if keyboard then "key" else "stick",
			(walked - restored) * 1000
		)
	end
	assert(settled(function()
		return character:GetAttribute("GuardPhase") == "Lowered" and not button.Pending.Visible
	end, 1.5), "Shield did not clear after landing")
	return summary
end

local function moveTarget(motion: string)
	local character = assert(player.Character, "Missing target")
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	if motion == "Steer" then
		-- Use the real dynamic thumbstick. Start on the confirmed reaction
		-- so network delay cannot turn the drag into a pre-hit sidestep.
		local reaction = combat:WaitForChild("Reaction") :: RemoteEvent
		reaction.OnClientEvent:Once(function()
			local camera = assert(workspace.CurrentCamera, "Missing defender camera")
			local view = camera.CFrame.LookVector
			local forward = Vector3.new(view.X, 0, view.Z).Unit
			local right = forward:Cross(Vector3.yAxis)
			local start = camera.ViewportSize * Vector2.new(0.16, 0.68)
			local finish = start + Vector2.new(right.X, -forward.X) * 72
			local touch = (input:CreateVirtualInput() :: unknown) :: TouchInput
			touch.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
			touch:SendTouch(3, Enum.UserInputState.Begin, start)
			step:Wait()
			touch:SendTouch(3, Enum.UserInputState.Change, finish)
			task.wait(0.46)
			touch:SendTouch(3, Enum.UserInputState.End, finish)
		end)
		return
	end
	if motion == "Jump" then
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		return
	end

	-- Move after the default controls so their idle input cannot cancel the run.
	local service = game:GetService("RunService")
	local deadline = os.clock() + 1
	service:BindToRenderStep("SwordTrialRun", Enum.RenderPriority.Input.Value + 1, function()
		if humanoid.PlatformStand or os.clock() >= deadline then
			service:UnbindFromRenderStep("SwordTrialRun")
			humanoid:Move(Vector3.zero)
		else
			humanoid:Move(Vector3.zAxis, false)
		end
	end)
end

local function swing(target: Player, offset: Vector3, motion: string, expectedHits: number)
	local function ready()
		local character = player.Character
		local camera = workspace.CurrentCamera
		return game:IsLoaded()
				and not player.PlayerGui:FindFirstChild("LoadingScreen")
				and camera
				and camera.ViewportSize.X > 1
				and character
				and character:GetAttribute("RightEquipped") == "wooden_sword"
				and character:GetAttribute("GuardPhase") == "Lowered"
				and character:GetAttribute("SwingLocked") ~= true
				and aligned(player, target, offset)
			or false
	end
	if not settled(ready, 12) then
		local a, b = root(player), root(target)
		local view = if a and b then tostring(a.CFrame:Inverse() * b.Position) else "not ready"
		error("No tap sent. Attacker sees target at " .. view)
	end

	if motion == "Run" or motion == "RunEarly" or motion == "Jump" then
		channel:FireServer(true, "Move", motion)
		-- Base timing on the movement visible to the attacker, independent of ping.
		local deadline = os.clock() + 4
		repeat
			step:Wait()
			assert(os.clock() < deadline, "Target motion was not observed. No tap sent")
			local a, b = root(player), root(target)
			if a and b then
				local current = a.CFrame:PointToObjectSpace(b.Position)
				if
					-- Meet the falling player while still airborne. Tapping
					-- on ascent now puts the whole cut below the jump apex.
					(motion == "Jump" and current.Y >= 4 and b.AssemblyLinearVelocity.Y < -2)
					-- Keep both cases clear of the borderline where a network
					-- update can put the runner's leading limb on either side.
					or (motion == "RunEarly" and current.Z >= -12.5)
					or (motion == "Run" and current.Z >= -7.5)
				then
					break
				end
			end
		until false
	end

	local hits = 0
	local confirmedMove: string? = nil
	local observed = false
	local defender = assert(target.Character, "Missing target character")
	local rim = defender:FindFirstChild("KnockbackImmunity")
	assert(rim and rim:IsA("Highlight"), "Missing target immunity outline")
	-- A simulated client can report TouchEnabled=false until its first real input.
	local touched = false
	local firstTouch = input.TouchStarted:Once(function()
		touched = true
	end)
	local monitor = step:Connect(function()
		local deadline = defender:GetAttribute("KnockbackImmuneUntil")
		if rim.Enabled and type(deadline) == "number" and workspace:GetServerTimeNow() < deadline then
			observed = true
		end
	end)
	local connection = impact.OnClientEvent:Connect(function(info)
		if
			info.attackerUserId == player.UserId
			and info.targetCharacter == target.Character
			and not info.blocked
		then
			hits += 1
			confirmedMove = info.move
		end
	end)
	local touch = (input:CreateVirtualInput() :: unknown) :: TouchInput
	touch.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local camera = assert(workspace.CurrentCamera, "Missing playfield camera")
	local point = camera.ViewportSize * Vector2.new(0.6, 0.4)
	local function tap()
		touch:SendTouch(1, Enum.UserInputState.Begin, point)
		task.wait(0.045)
		touch:SendTouch(1, Enum.UserInputState.End, point)
		return os.clock()
	end
	if needsFinisher(motion) then
		-- Keep the defender still through two misses. Only the full launch
		-- should trigger steering, the descent input or the raised floor test.
		local body = assert(root(player), "Missing attacker")
		local facing = body.CFrame.Rotation
		local duration = assert(sword.swingDurationSeconds, "Missing swing duration")
		body.CFrame *= CFrame.Angles(0, math.pi, 0)
		for _ = 1, 2 do
			tap()
			task.wait(duration)
		end
		body.CFrame = CFrame.new(body.Position) * facing
		tap()
	elseif motion == "Counter" then
		local button = player.PlayerGui.CombatActionGui.CombatActions.SecondaryShieldButton
		local center = button.AbsolutePosition + button.AbsoluteSize / 2
		local character = assert(player.Character, "Missing guard character")
		touch:SendTouch(2, Enum.UserInputState.Begin, center)
		local protected = settled(function()
			return character:GetAttribute("ShieldGuarding") == true
		end, 1.6)
		local released = false
		local listener = input.TouchEnded:Connect(function()
			released = true
		end)
		touch:SendTouch(2, Enum.UserInputState.End, center)
		-- Tap as soon as the release is delivered, before the server confirms lowering.
		local deadline = os.clock() + 0.3
		repeat
			step:Wait()
		until released or os.clock() > deadline
		listener:Disconnect()
		assert(protected, "Shield did not raise before counterattack")
		assert(released and character:GetAttribute("ShieldGuarding"), "Missed the Shield recovery window")
		tap()
	elseif motion == "Drag" then
		-- Return to the origin to catch recognizers that check only the release point.
		-- Background test clients can batch both moves into a single input frame.
		local moved = false
		local drag = input.TouchMoved:Connect(function(finger)
			if finger.Position.X > point.X + 30 then
				moved = true
			end
		end)
		touch:SendTouch(1, Enum.UserInputState.Begin, point)
		task.wait(0.04)
		touch:SendTouch(1, Enum.UserInputState.Change, point + Vector2.new(60, 0))
		local deadline = os.clock() + 0.12
		repeat
			step:Wait()
		until moved or os.clock() >= deadline
		drag:Disconnect()
		touch:SendTouch(1, Enum.UserInputState.Change, point)
		task.wait(0.04)
		touch:SendTouch(1, Enum.UserInputState.End, point)
		assert(moved, "Studio did not deliver the outward touch move. Retry the drag trial")
	else
		local first = tap()
		if motion == "Chain" or motion == "Guard" then
			-- A second tap can start immediately after the first one lifts.
			task.wait(0.075)
			local elapsed = tap() - first
			assert(elapsed < chain.followUpSeconds, "Second tap missed the input buffer. Retry")
		end
		if motion == "Guard" or motion == "Cancel" then
			-- Send a real button press while the opener is locked. The queued swipe
			-- must never start, and an early release must send no guard request.
			local button = player.PlayerGui.CombatActionGui.CombatActions.SecondaryShieldButton
			local center = button.AbsolutePosition + button.AbsoluteSize / 2
			local character = assert(player.Character, "Missing guard character")
			repeat
				step:Wait()
			until button.Interactable and os.clock() - first >= 0.25
				or os.clock() - first >= chain.followUpSeconds - 0.04
			touch:SendTouch(2, Enum.UserInputState.Begin, center)
			local queued = settled(function()
				return button.Pending.Visible and character:GetAttribute("SwingLocked") == true
			end, 0.23)
			local protected = false
			if motion == "Guard" and queued then
				protected = settled(function()
					return character:GetAttribute("ShieldGuarding") == true and not button.Pending.Visible
				end, 1.6)
			end
			touch:SendTouch(2, Enum.UserInputState.End, center)
			assert(queued, "Shield did not show a pending hold during recovery")
			assert(motion == "Cancel" or protected, "Held Shield did not raise after recovery")
		end
	end
	task.wait(1.5)
	-- Under mobile delay the contact reply and immunity attribute can arrive
	-- in separate packets, especially after waiting for a guard to lower.
	if expectedHits > 0 and (hits < expectedHits or not observed) then
		settled(function()
			return hits >= expectedHits and observed
		end, 1)
	end
	-- The linked swipe can land late in this observation window. Check the
	-- first complete simulation step after its actual server deadline.
	local expires = defender:GetAttribute("KnockbackImmuneUntil")
	if hits > 0 and type(expires) == "number" then
		local remaining = expires - workspace:GetServerTimeNow()
		if remaining > 0 then
			task.wait(remaining)
		end
		step:Wait()
	end
	connection:Disconnect()
	monitor:Disconnect()
	firstTouch:Disconnect()
	assert(touched, "No touch delivered. Select a phone in the device simulator")
	if needsFinisher(motion) then
		assert(hits == 1 and confirmedMove == "Finisher", "Expected only the finisher to connect")
	end
	assert(observed == (hits > 0), "Immunity outline did not match confirmed hits")
	assert(not rim.Enabled, "Immunity outline remained after recovery")
	return hits
end

channel.OnClientEvent:Connect(function(target: Player?, offset: Vector3, motion: string, expectedHits: number?)
	if not target then
		if motion:sub(1, 4) == "Land" then
			local ok, result = pcall(landing, motion)
			channel:FireServer(ok, "Landing", result)
			return
		end
		moveTarget(motion)
		return
	end
	local ok, result = pcall(swing, target, offset, motion, expectedHits or 0)
	channel:FireServer(ok, result)
end)
channel:FireServer(true, "Ready")
]==]

local serverSource = shared
	.. [==[
local test = game:GetService("StudioTestService")
if not game:GetService("RunService"):IsStudio() or test:GetTestArgs() ~= "SwordTrial" then
	return
end

local progress = "waiting for clients"
local function run()
	local channel = Instance.new("RemoteEvent")
	channel.Name = "SwordTrial"
	channel.Parent = storage
	local ready: { Player } = {}
	local shooter: Player? = nil
	local feedback: number? = nil
	local landingResult: string? = nil
	local failure: string? = nil
	channel.OnServerEvent:Connect(function(player, ok, result, motion)
		if result == "Ready" then
			table.insert(ready, player)
		elseif result == "Landing" and player ~= shooter then
			if ok then
				landingResult = motion
			else
				failure = tostring(motion)
			end
		elseif result == "Move" and player == shooter then
			local target = if player == ready[1] then ready[2] else ready[1]
			channel:FireClient(target, nil, Vector3.zero, motion)
		elseif player == shooter then
			if ok then
				feedback = result
			else
				failure = tostring(result)
			end
		end
	end)
	repeat
		task.wait()
	until #players:GetPlayers() == 2
	for _, player in players:GetPlayers() do
		repeat
			task.wait()
		until player.Character and player.Character:GetAttribute("RightEquipped") == "wooden_sword"
		script:WaitForChild("Observe"):Clone().Parent = player:WaitForChild("PlayerGui")
	end
	repeat
		task.wait()
	until #ready == 2

	local starts, reports = 0, 0
	local defenderSwings, defenderGuards = 0, 0
	local guardStarts = 0
	local guard = combat:WaitForChild("SetShieldGuard") :: RemoteEvent
	guard.OnServerEvent:Connect(function(player, request)
		if player == shooter and request.action == "Begin" then
			guardStarts += 1
		elseif player ~= shooter and request.action == "Begin" then
			defenderGuards += 1
		end
	end)
	local opener: number? = nil
	local openerYaw = 0
	local followUp: number? = nil
	local finisher: number? = nil
	local reportedSequence: number? = nil
	local start = combat:WaitForChild("StartAttack") :: RemoteEvent
	local report = combat:WaitForChild("ReportHit") :: RemoteEvent
	start.OnServerEvent:Connect(function(player, request)
		if player == shooter then
			local character = player.Character
			if not character or character:GetAttribute("GuardPhase") ~= "Lowered"
				or character:GetAttribute("ShieldGuarding") then
				failure = "Attack requested before the Shield finished lowering"
			end
			starts += 1
			if starts == 1 then
				opener = request.sequence
				openerYaw = request.aimYaw or 0
			elseif starts == 2 and opener and request.previousSequence == opener then
				followUp = request.sequence
			elseif starts == 3 and followUp and request.previousSequence == followUp then
				finisher = request.sequence
			end
		else
			defenderSwings += 1
		end
	end)
	report.OnServerEvent:Connect(function(player, contact)
		if player == shooter then
			reports += 1
			reportedSequence = contact.sequence
		end
	end)
	local function place(player: Player, pose: CFrame)
		local character = assert(player.Character, "Missing test character")
		local part = character:WaitForChild("HumanoidRootPart") :: BasePart
		part.AssemblyAngularVelocity = Vector3.zero
		part.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(pose)
	end
	local results = {}
	local trials: { { motion: string, distance: number, hits: number, side: number? } } = {
		{ motion = "Still", distance = 4.5, hits = 1 },
		{ motion = "Still", distance = 4.5, hits = 1 },
		-- Leave room for the defender's forward lean in the combat stance.
		{ motion = "Still", distance = 10, hits = 0 },
		{ motion = "RunEarly", distance = 16, hits = 0 },
		{ motion = "Run", distance = 16, hits = 1 },
		{ motion = "Jump", distance = 3.5, hits = 1 },
		{ motion = "Jump", distance = 8, hits = 0 },
		{ motion = "Still", distance = 4.5, side = 2.45, hits = 1 },
		{ motion = "Still", distance = 4.5, side = -2.45, hits = 1 },
		{ motion = "Drag", distance = 4.5, hits = 0 },
		{ motion = "Cancel", distance = 10, hits = 0 },
		{ motion = "Guard", distance = 10, hits = 0 },
		{ motion = "Counter", distance = 4.5, hits = 1 },
		{ motion = "Steer", distance = 4.5, hits = 1 },
		{ motion = "Chain", distance = 2.6, side = -3.6, hits = 1 },
		{ motion = "LandAttack", distance = 4.5, hits = 1 },
		{ motion = "LandGuard", distance = 4.5, hits = 1 },
		{ motion = "LandCancel", distance = 4.5, hits = 1 },
		{ motion = "LandEarly", distance = 4.5, hits = 1 },
		{ motion = "LandPriority", distance = 4.5, hits = 1 },
		{ motion = "LandLight", distance = 4.5, hits = 1 },
	}
	-- Run the two groups separately to stay below Studio's multiplayer timeout.
	local landingsOnly = false
	for i, trial in trials do
		local landingTrial = trial.motion:sub(1, 4) == "Land"
		if landingsOnly ~= landingTrial then
			continue
		end
		progress = trial.motion
		local offset = Vector3.new(trial.side or 0, 0, -trial.distance)
		-- Both clients get a first swing. Change lanes to avoid colliding with
		-- the other player's previous position while the new poses replicate.
		local attacker, target = ready[1], ready[2]
		if i == 2 then
			attacker, target = target, attacker
		end
		local origin = CFrame.new(((i - 1) % 4 - 1) * 12, -13, 0)
		if trial.motion == "LandLight" then
			-- Intercept the normal launch just after its apex. This platform
			-- exists only in the disposable test server.
			local platform = Instance.new("Part")
			platform.Name = "RaisedFloor"
			platform.Anchored = true
			platform.Size = Vector3.new(45, 1, 35)
			platform.Position = origin.Position + Vector3.new(0, 2.8, -35)
			platform.Parent = script
		end
		local stable = false
		for _ = 1, 3 do
			place(attacker, origin)
			place(target, origin * CFrame.new(offset) * CFrame.Angles(0, math.pi, 0))
			stable = settled(function()
				-- Both rigs can appear motionless at the teleport height
				-- before the owners have simulated the drop to the Arena.
				local body = root(attacker)
				return body ~= nil and body.Position.Y < origin.Y - 0.5 and aligned(attacker, target, offset)
			end, 2)
			if stable then
				break
			end
		end
		assert(stable, "Setup failed on server. No tap sent")
		starts, reports, feedback, shooter = 0, 0, nil, attacker
		defenderSwings, defenderGuards, landingResult = 0, 0, nil
		guardStarts = 0
		opener, followUp, finisher, reportedSequence = nil, nil, nil, nil
		local character = assert(attacker.Character, "Attacker left the trial")
		local accepted = false
		local lock = character:GetAttributeChangedSignal("SwingLocked"):Connect(function()
			if character:GetAttribute("SwingLocked") then
				accepted = true
			end
		end)
		local steered = false
		local defender = assert(root(target), "Missing defender root")
		if needsFinisher(trial.motion) then
			channel:FireClient(target, nil, Vector3.zero, trial.motion)
		end
		channel:FireClient(attacker, target, offset, trial.motion, trial.hits)
		repeat
			task.wait()
			if trial.motion == "Steer" and defender.Position.Y > origin.Y + 1 then
				-- Measure before the skid or normal walking can move the avatar.
				local velocity = defender.AssemblyLinearVelocity
				steered = steered or (velocity.X > 4 and velocity.Z < -24)
			end
		until (feedback ~= nil and (not landingTrial or landingResult ~= nil)) or failure
		lock:Disconnect()
		assert(not failure, "Trial " .. tostring(i) .. " " .. tostring(failure))
		local expected = trial.hits
		local expectedStarts = if trial.motion == "Drag"
			then 0
			elseif trial.motion == "Chain" then 2
			elseif needsFinisher(trial.motion) then 3
			else 1
		local summary = string.format(
			"%d %s %.1f studs  Starts %d  Reports %d  Hits %d",
			i,
			trial.motion,
			offset.Magnitude,
			starts,
			reports,
			feedback or 0
		)
		assert(accepted == (expectedStarts > 0), summary)
		assert(trial.motion ~= "Steer" or steered, "No sideways launch with forward momentum")
		local usesShield = trial.motion == "Guard" or trial.motion == "Counter"
		assert(guardStarts == (if usesShield then 1 else 0), summary)
		assert(character:GetAttribute("GuardPhase") == "Lowered", "Shield stayed up after release")
		assert(starts == expectedStarts and reports == expected and feedback == expected, summary)
		local landingAttack = trial.motion == "LandAttack" or trial.motion == "LandLight"
		assert(defenderSwings == (if landingAttack then 1 else 0), "Unexpected defender swing count")
		local landingGuard = trial.motion == "LandGuard" or trial.motion == "LandPriority"
		assert(defenderGuards == (if landingGuard then 1 else 0), "Unexpected defender guard count")
		if needsFinisher(trial.motion) then
			assert(finisher and reportedSequence == finisher, "Missing linked finisher report")
		elseif trial.motion == "Chain" then
			assert(openerYaw == 0, "Wide target pulled the opener outside its aim cone")
			assert(
				followUp and reportedSequence == followUp,
				"Expected only the horizontal swipe to hit"
			)
		elseif trial.side then
			assert(openerYaw * trial.side < 0, "The opener did not turn toward the target")
		end
		table.insert(results, summary)
		if landingResult then
			table.insert(results, landingResult)
		end
		-- The next placement must not overlap the defender's landing recovery.
		if expected > 0 then
			assert(settled(function()
				local recovered = root(target)
				return recovered ~= nil and recovered.AssemblyLinearVelocity.Magnitude < 0.4
			end, 4), "Defender did not come to rest after " .. trial.motion)
		end
	end
	return table.concat(results, "\n")
end

task.delay(105, function()
	test:EndTest("Timed out during " .. progress)
end)
local ok, result = pcall(run)
test:EndTest(if ok then "PASS\n" .. result else tostring(result))
]==]

local folder = workspace:FindFirstChild("Runtime")
assert(
	folder and not folder:FindFirstChild("SwordTrial"),
	"Check the Mythic Legends development place"
)
local server = Instance.new("Script")
local ok, result = pcall(function()
	server.Name = "SwordTrial"
	server.Source = serverSource
	local client = Instance.new("LocalScript")
	client.Name = "Observe"
	client.Source = clientSource
	client.Parent = server
	server.Parent = folder
	return game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "SwordTrial")
end)
server:Destroy()
assert(ok and type(result) == "string" and string.sub(result, 1, 4) == "PASS", tostring(result))
print(result)
