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
}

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

local function swing(target: Player, offset: Vector3, motion: string)
	local function ready()
		local character = player.Character
		local stamina = player:GetAttribute("CombatStamina")
		local camera = workspace.CurrentCamera
		return game:IsLoaded()
				and not player.PlayerGui:FindFirstChild("LoadingScreen")
				and camera
				and camera.ViewportSize.X > 1
				and character
				and character:GetAttribute("RightEquipped") == "wooden_sword"
				and character:GetAttribute("GuardPhase") == "Lowered"
				and character:GetAttribute("SwingLocked") ~= true
				and type(stamina) == "number"
				and stamina >= (sword.staminaCost or 0)
				and aligned(player, target, offset)
			or false
	end
	if not settled(ready, 12) then
		local a, b = root(player), root(target)
		local view = if a and b then tostring(a.CFrame:Inverse() * b.Position) else "not ready"
		error("No tap sent. Attacker sees target at " .. view)
	end

	if motion == "Run" or motion == "Jump" then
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
					(motion == "Jump" and current.Y >= 4)
					or (motion == "Run" and current.Z >= -10.5)
				then
					break
				end
			end
		until false
	end

	local hits = 0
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
	if motion == "Counter" then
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
			until button.Interactable and os.clock() - first >= 0.32 or os.clock() - first >= 0.46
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
	assert(observed == (hits > 0), "Immunity outline did not match confirmed hits")
	assert(not rim.Enabled, "Immunity outline remained after recovery")
	return hits
end

channel.OnClientEvent:Connect(function(target: Player?, offset: Vector3, motion: string)
	if not target then
		moveTarget(motion)
		return
	end
	local ok, result = pcall(swing, target, offset, motion)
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

local function run()
	local channel = Instance.new("RemoteEvent")
	channel.Name = "SwordTrial"
	channel.Parent = storage
	local ready: { Player } = {}
	local shooter: Player? = nil
	local feedback: number? = nil
	local failure: string? = nil
	channel.OnServerEvent:Connect(function(player, ok, result, motion)
		if result == "Ready" then
			table.insert(ready, player)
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
	local guardStarts = 0
	local guard = combat:WaitForChild("SetShieldGuard") :: RemoteEvent
	guard.OnServerEvent:Connect(function(player, request)
		if player == shooter and request.action == "Begin" then
			guardStarts += 1
		end
	end)
	local opener: number? = nil
	local openerYaw = 0
	local followUp: number? = nil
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
			elseif opener and request.previousSequence == opener then
				followUp = request.sequence
			end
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
		{ motion = "Still", distance = 7, hits = 0 },
		{ motion = "Run", distance = 16, hits = 1 },
		{ motion = "Jump", distance = 3.5, hits = 1 },
		{ motion = "Jump", distance = 8, hits = 0 },
		{ motion = "Still", distance = 4.5, side = 2.45, hits = 1 },
		{ motion = "Still", distance = 4.5, side = -2.45, hits = 1 },
		{ motion = "Drag", distance = 4.5, hits = 0 },
		{ motion = "Cancel", distance = 7, hits = 0 },
		{ motion = "Guard", distance = 7, hits = 0 },
		{ motion = "Counter", distance = 4.5, hits = 1 },
		{ motion = "Steer", distance = 4.5, hits = 1 },
		{ motion = "Chain", distance = 2.6, side = -3.6, hits = 1 },
	}
	for i, trial in trials do
		local offset = Vector3.new(trial.side or 0, 0, -trial.distance)
		-- Both clients get a first swing. Change lanes to avoid colliding with
		-- the other player's previous position while the new poses replicate.
		local attacker, target = ready[1], ready[2]
		if i == 2 then
			attacker, target = target, attacker
		end
		local origin = CFrame.new(((i - 1) % 4 - 1) * 12, -13, 0)
		local stable = false
		for _ = 1, 3 do
			place(attacker, origin)
			place(target, origin * CFrame.new(offset) * CFrame.Angles(0, math.pi, 0))
			stable = settled(function()
				return aligned(attacker, target, offset)
			end, 2)
			if stable then
				break
			end
		end
		assert(stable, "Setup failed on server. No tap sent")
		starts, reports, feedback, shooter = 0, 0, nil, attacker
		guardStarts = 0
		opener, followUp, reportedSequence = nil, nil, nil
		local character = assert(attacker.Character, "Attacker left the trial")
		local accepted = false
		local lock = character:GetAttributeChangedSignal("SwingLocked"):Connect(function()
			if character:GetAttribute("SwingLocked") then
				accepted = true
			end
		end)
		local steered = false
		local defender = assert(root(target), "Missing defender root")
		if trial.motion == "Steer" then
			channel:FireClient(target, nil, Vector3.zero, trial.motion)
		end
		channel:FireClient(attacker, target, offset, trial.motion)
		repeat
			task.wait()
			if trial.motion == "Steer" and defender.Position.Y > origin.Y + 1 then
				-- Measure before the skid or normal walking can move the avatar.
				local velocity = defender.AssemblyLinearVelocity
				steered = steered or (velocity.X > 4 and velocity.Z < -24)
			end
		until feedback ~= nil or failure
		lock:Disconnect()
		assert(not failure, "Trial " .. tostring(i) .. " " .. tostring(failure))
		local expected = trial.hits
		local expectedStarts = if trial.motion == "Drag"
			then 0
			elseif trial.motion == "Chain" then 2
			else 1
		local summary = string.format(
			"Trial %d    %s from %.1f studs    Starts %d    Reports %d    Confirmed hits %d",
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
		if trial.motion == "Chain" then
			assert(openerYaw == 0, "Wide target pulled the opener outside its aim cone")
			assert(
				followUp and reportedSequence == followUp,
				"Expected only the horizontal swipe to hit"
			)
		elseif trial.side then
			assert(openerYaw * trial.side < 0, "The opener did not turn toward the target")
		end
		table.insert(results, summary)
		-- The next placement must not overlap the defender's landing recovery.
		if expected > 0 then
			task.wait(2.5)
		end
	end
	return table.concat(results, "\n")
end

task.delay(100, function()
	test:EndTest("Timed out waiting for test clients")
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
