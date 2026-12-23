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

local function aligned(attacker: Player, target: Player, distance: number): boolean
	local a, b = root(attacker), root(target)
	if not a or not b then
		return false
	end
	local offset = a.CFrame:PointToObjectSpace(b.Position)
	return (offset + Vector3.zAxis * distance).Magnitude < 0.1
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

-- The pinned offline API declarations still return Object from CreateVirtualInput.
type TouchInput = {
	ScreenInsets: Enum.ScreenInsets,
	SendTouch: (TouchInput, number, Enum.UserInputState, Vector2) -> (),
}

local function moveTarget(motion: string)
	local character = assert(player.Character, "Missing target")
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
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

local function swing(target: Player, distance: number, motion: string)
	assert(input.TouchEnabled, "Select a phone in the device simulator")
	local function ready()
		local button = player.PlayerGui:FindFirstChild("PrimaryAttackButton", true)
		if not button or not button:IsA("ImageButton") then
			return false
		end
		local art = button:FindFirstChild("TouchArt")
		local parent = button.Parent
		return parent
				and parent:IsA("Frame")
				and parent.Visible
				and art
				and art:IsA("CanvasGroup")
				and art.GroupTransparency == 0
				and aligned(player, target, distance)
			or false
	end
	if not settled(ready, 6) then
		local a, b = root(player), root(target)
		local view = if a and b then tostring(a.CFrame:Inverse() * b.Position) else "not ready"
		error("No press sent. Attacker sees target at " .. view)
	end
	local button = player.PlayerGui:FindFirstChild("PrimaryAttackButton", true) :: ImageButton

	if motion ~= "Still" then
		channel:FireServer(true, "Move", motion)
		-- Base timing on the movement visible to the attacker, independent of ping.
		local deadline = os.clock() + 4
		repeat
			step:Wait()
			assert(os.clock() < deadline, "Target motion was not observed. No press sent")
			local a, b = root(player), root(target)
			if a and b then
				local offset = a.CFrame:PointToObjectSpace(b.Position)
				if
					(motion == "Jump" and offset.Y >= 4) or (motion == "Run" and offset.Z >= -10.5)
				then
					break
				end
			end
		until false
	end

	local hits = 0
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
	local point = button.AbsolutePosition + button.AbsoluteSize * 0.5
	touch:SendTouch(1, Enum.UserInputState.Begin, point)
	task.wait(0.08)
	touch:SendTouch(1, Enum.UserInputState.End, point)
	task.wait(1.5)
	connection:Disconnect()
	return hits
end

channel.OnClientEvent:Connect(function(target: Player?, distance: number, motion: string)
	if not target then
		moveTarget(motion)
		return
	end
	local ok, result = pcall(swing, target, distance, motion)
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
			channel:FireClient(target, nil, 0, motion)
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
	local start = combat:WaitForChild("StartAttack") :: RemoteEvent
	local report = combat:WaitForChild("ReportHit") :: RemoteEvent
	start.OnServerEvent:Connect(function(player)
		if player == shooter then
			starts += 1
		end
	end)
	report.OnServerEvent:Connect(function(player)
		if player == shooter then
			reports += 1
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
	local trials = {
		{ motion = "Still", distance = 4.5, hits = 1 },
		{ motion = "Still", distance = 4.5, hits = 1 },
		{ motion = "Still", distance = 7, hits = 0 },
		{ motion = "Run", distance = 16, hits = 1 },
		{ motion = "Jump", distance = 3.5, hits = 1 },
		{ motion = "Jump", distance = 8, hits = 0 },
	}
	for i, trial in trials do
		local distance = trial.distance
		-- Both clients get a first swing. Change lanes to avoid colliding with
		-- the other player's previous position while the new poses replicate.
		local attacker, target = ready[1], ready[2]
		if i == 2 then
			attacker, target = target, attacker
		end
		local origin = CFrame.new((i - 1) * 12, -13, 0)
		local stable = false
		for _ = 1, 3 do
			place(attacker, origin)
			place(target, origin * CFrame.new(0, 0, -distance) * CFrame.Angles(0, math.pi, 0))
			stable = settled(function()
				return aligned(attacker, target, distance)
			end, 2)
			if stable then
				break
			end
		end
		assert(stable, "Setup failed on server. No press sent")
		starts, reports, feedback, shooter = 0, 0, nil, attacker
		local character = assert(attacker.Character, "Attacker left the trial")
		local accepted = false
		local lock = character:GetAttributeChangedSignal("SwingLocked"):Connect(function()
			if character:GetAttribute("SwingLocked") then
				accepted = true
			end
		end)
		channel:FireClient(attacker, target, distance, trial.motion)
		repeat
			task.wait()
		until feedback ~= nil or failure
		lock:Disconnect()
		assert(not failure, "Trial " .. tostring(i) .. " " .. tostring(failure))
		assert(accepted, "No accepted swing in trial " .. tostring(i))
		local expected = trial.hits
		local summary = string.format(
			"Trial %d    %s from %.1f studs    Starts %d    Reports %d    Confirmed hits %d",
			i,
			trial.motion,
			distance,
			starts,
			reports,
			feedback or 0
		)
		assert(starts == 1 and reports == expected and feedback == expected, summary)
		table.insert(results, summary)
		-- The next placement must not overlap the defender's landing recovery.
		if expected > 0 then
			task.wait(2.5)
		end
	end
	return table.concat(results, "\n")
end

task.delay(75, function()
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
