--!strict
-- Studio Command Bar, Edit mode. Use the phone and latency setup for StudioSwordContact.
-- Temporary test scripts are outside the Rojo build and removed after the trial.

local runService = game:GetService("RunService")
assert(runService:IsStudio() and not runService:IsRunning(), "Run in Studio Edit mode")

local shared = [==[
--!strict
local players = game:GetService("Players")
local storage = game:GetService("ReplicatedStorage")
local combat = storage:WaitForChild("Network"):WaitForChild("Combat")
local step = game:GetService("RunService").PostSimulation
local offset = Vector3.new(0, 0, -4.5)

local function settled(check: () -> boolean, reason: string)
	local deadline, frames = os.clock() + 10, 0
	repeat
		step:Wait()
		frames = if check() then frames + 1 else 0
		assert(os.clock() < deadline, reason)
	until frames == 3
end

local function root(player: Player): BasePart
	local character = assert(player.Character, "Missing fighter")
	return character:WaitForChild("HumanoidRootPart") :: BasePart
end
]==]

local clientSource = shared
	.. [==[
local player = players.LocalPlayer
local channel = storage:WaitForChild("PressureTrial") :: RemoteEvent
local impact = combat:WaitForChild("Impact") :: RemoteEvent
local reaction = combat:WaitForChild("Reaction") :: RemoteEvent
type TouchInput = {
	ScreenInsets: Enum.ScreenInsets,
	SendTouch: (TouchInput, number, Enum.UserInputState, Vector2) -> (),
}
local input = game:GetService("UserInputService")
local touch = (input:CreateVirtualInput() :: unknown) :: TouchInput
touch.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
local guard = require(storage.Shared.Configurations.CombatRuntime).guard
local shades = { Color3.fromRGB(83, 215, 255), guard.wornColor, guard.criticalColor }

local function tap()
	local camera = assert(workspace.CurrentCamera, "Missing playfield camera")
	local point = camera.ViewportSize * Vector2.new(0.6, 0.4)
	touch:SendTouch(1, Enum.UserInputState.Begin, point)
	task.wait(0.045)
	touch:SendTouch(1, Enum.UserInputState.End, point)
end

local function attack(target: Player, block: number)
	local a, b = root(player), root(target)
	settled(function()
		local shell = workspace:FindFirstChild("GuardShell")
		if not shell or not shell:IsA("BasePart") or shell.Color ~= shades[block] then
			return false
		end
		local rim = shell:FindFirstChild("GuardRim")
		if not rim then
			return false
		end
		local cracks = 0
		for _, child in rim:GetChildren() do
			if child.Name == "GuardCrack" then
				cracks += 1
			end
		end
		return cracks == ({ 0, 3, 9 })[block]
			and (a.CFrame:PointToObjectSpace(b.Position) - offset).Magnitude < 0.1
			and a.CFrame.LookVector:Dot(b.CFrame.LookVector) < -0.99
			and a.AssemblyLinearVelocity.Magnitude < 0.4
			and b.AssemblyLinearVelocity.Magnitude < 0.4
	end, "Attacker did not see expected alignment and shell cracks before block " .. block)
	tap()
end

local function defend()
	local character = assert(player.Character, "Missing defender")
	local button = player.PlayerGui.CombatActionGui.CombatActions.SecondaryShieldButton
	local warning = button.TouchArt.Symbol.LastBlock
	local meter = player.PlayerGui.StaminaGui.StaminaMeter
	local impacts, reactions = {}, {}
	local body = root(player)
	impact.OnClientEvent:Connect(function(info)
		table.insert(impacts, info)
	end)
	reaction.OnClientEvent:Connect(function(info)
		table.insert(reactions, info)
	end)
	settled(function()
		return button.Parent.Visible and button.Interactable
	end, "Shield button unavailable in Arena")
	local center = button.AbsolutePosition + button.AbsoluteSize / 2
	local startZ = body.Position.Z
	touch:SendTouch(2, Enum.UserInputState.Begin, center)
	for count = 0, 3 do
		local broken = count == 3
		local travel = 0
		settled(function()
			return #impacts == count
				and #reactions == count
				and character:GetAttribute("ShieldGuarding") == not broken
				and warning.Visible == (count == 2)
				and meter.Visible
				and (count == 0 or broken or meter.Fill.BackgroundColor3 == shades[count + 1])
				and (
					not broken
					or character:GetAttribute("GuardPhase") == "Lowered"
						and not workspace:FindFirstChild("GuardShell")
				)
		end, "Wrong guard, impact count or touch warning after " .. count .. " blocks")
		if count > 0 then
			local hit, slide = impacts[count], reactions[count]
			assert(
				hit.blocked and hit.targetCharacter == character and hit.hitId == slide.hitId,
				"Expected one confirmed block"
			)
			assert(
				(hit.exhaustedBubbleSize ~= nil) == broken
					and (hit.exhaustedGuardSequence ~= nil) == broken,
				"Incorrect shatter cue"
			)
			assert(
				slide.reactionType == "ShieldSlide" and slide.launchVelocity.Y == 0,
				"Block launched the defender"
			)
			assert(
				math.abs(slide.launchVelocity.Magnitude - (28 + 4 * count)) < 0.01,
				"Unexpected slide velocity " .. tostring(slide.launchVelocity)
			)
			settled(function()
				return startZ - body.Position.Z > 1
					and not body:FindFirstChild("ShieldGroundSlide")
					and body.AssemblyLinearVelocity.Magnitude < 0.4
			end, "Local slide never settled")
			travel = startZ - body.Position.Z
			startZ = body.Position.Z
		end
		if broken then
			-- Regaining the minimum while still holding must not start another guard.
			settled(function()
				return character:GetAttribute("GuardPhase") == "Lowered"
					and button.Interactable
					and warning.Visible
					and not button.Pending.Visible
					and player:GetAttribute("CombatStamina") >= 30
			end, "Last-block warning did not return after recovery")
		end
		channel:FireServer(count, travel)
	end
	-- The final check above runs while the finger is still down.
	touch:SendTouch(2, Enum.UserInputState.End, center)
end

channel.OnClientEvent:Connect(function(target: Player?, block: number)
	local ok, message = pcall(function()
		if target then
			attack(target, block)
		else
			defend()
		end
	end)
	if not ok then
		channel:FireServer(tostring(message))
	end
end)
local ok, reason = pcall(function()
	local gui = player.PlayerGui:WaitForChild("CombatActionGui") :: ScreenGui
	settled(function()
		return game:IsLoaded() and not player.PlayerGui:FindFirstChild("LoadingScreen")
	end, "Client did not load")
	-- Wake touch outside the Arena. Simulated clients may need the first input to enable it.
	tap()
	settled(function()
		return gui.Enabled
	end, "Select a phone in Studio's device simulator")
end)
channel:FireServer(if ok then -1 else tostring(reason))
]==]

local serverSource = shared
	.. [==[
local test = game:GetService("StudioTestService")
if not game:GetService("RunService"):IsStudio() or test:GetTestArgs() ~= "PressureTrial" then
	return
end

local progress = "waiting for two touch clients"
local function run()
	local channel = Instance.new("RemoteEvent")
	channel.Name = "PressureTrial"
	channel.Parent = storage
	local ready: { Player } = {}
	local confirmed = -1
	local clientTravel = 0
	local failure: string? = nil
	channel.OnServerEvent:Connect(function(player, result, travel)
		if type(result) == "string" then
			failure = result
		elseif result == -1 then
			table.insert(ready, player)
		elseif player == ready[2] then
			confirmed = result
			clientTravel = travel
		end
	end)
	repeat
		task.wait()
	until #players:GetPlayers() == 2
	for _, player in players:GetPlayers() do
		repeat
			task.wait()
		until player.Character
			and player.Character:GetAttribute("LeftEquipped") == "wooden_shield"
			and player.Character:GetAttribute("RightEquipped") == "wooden_sword"
		script:WaitForChild("Observe"):Clone().Parent = player:WaitForChild("PlayerGui")
	end
	repeat
		task.wait()
		assert(not failure, failure or "")
	until #ready == 2

	local attacker, defender = ready[1], ready[2]
	local fighter = assert(attacker.Character, "Missing attacker")
	local character = assert(defender.Character, "Missing defender")
	local a, b = root(attacker), root(defender)
	local starts, payments = 0, {}
	local guard = combat:WaitForChild("SetShieldGuard") :: RemoteEvent
	guard.OnServerEvent:Connect(function(player, request)
		if player == defender and request.action == "Begin" then
			starts += 1
		end
	end)
	local last = 100
	defender:GetAttributeChangedSignal("CombatStamina"):Connect(function()
		local value = defender:GetAttribute("CombatStamina")
		if type(value) == "number" and value < last then
			table.insert(payments, value)
			last = value
		end
	end)
	local function waitForBlock(count: number)
		repeat
			task.wait()
			assert(not failure, failure or "")
		until confirmed == count
		assert(starts == 1 and #payments == count, "Unexpected guard or payment count")
	end

	progress = "raising Shield"
	local origin = CFrame.new(0, -13, 0)
	character:PivotTo(origin * CFrame.new(offset) * CFrame.Angles(0, math.pi, 0))
	fighter:PivotTo(origin)
	settled(function()
		return (a.CFrame:PointToObjectSpace(b.Position) - offset).Magnitude < 0.1
			and b.AssemblyLinearVelocity.Magnitude < 0.4
	end, "Players did not settle in Arena")
	channel:FireClient(defender, nil, 0)
	waitForBlock(0)
	local results = { string.format("Defender ping %.0f ms", defender:GetNetworkPing() * 1000) }
	local previousUntil = 0
	for index, expected in { 7.9, 8.9, 9.9 } do
		progress = "block " .. index
		local before = b.Position
		if index > 1 then
			-- Close the new gap without moving the defender or resetting their guard.
			fighter:PivotTo(CFrame.new(before - offset))
		end
		channel:FireClient(attacker, defender, index)
		waitForBlock(index)
		assert(payments[index] == 100 - 30 * index, "Wrong Stamina payment")
		local untilTime = character:GetAttribute("KnockbackImmuneUntil")
		assert(type(untilTime) == "number" and untilTime > previousUntil, "No new immunity")
		previousUntil = untilTime
		-- Physics snapshots can pause between packets even during an active slide.
		settled(function()
			return workspace:GetServerTimeNow() >= untilTime
				and b.AssemblyLinearVelocity.Magnitude < 0.4
				and math.abs(before.Z - b.Position.Z - clientTravel) < 0.15
		end, "Server did not converge on local travel of " .. clientTravel .. " studs")
		local distance = before.Z - b.Position.Z
		local summary = string.format(
			"Block %d  Stamina %d  Slide %.2f studs  Client %.2f studs",
			index,
			payments[index],
			distance,
			clientTravel
		)
		assert(math.abs(distance - expected) < 0.75, summary)
		table.insert(results, summary)
		task.wait(0.55) -- Let the previous swing's chain window expire.
	end
	return table.concat(results, "\n")
end

task.delay(60, function()
	test:EndTest("Timed out during " .. progress)
end)
local ok, result = pcall(run)
test:EndTest(if ok then "PASS\n" .. result else tostring(result))
]==]

local folder = workspace:FindFirstChild("Runtime")
assert(folder and not folder:FindFirstChild("PressureTrial"), "Check the development place")
local server = Instance.new("Script")
local ok, result = pcall(function()
	server.Name = "PressureTrial"
	server.Source = serverSource
	local client = Instance.new("LocalScript")
	client.Name = "Observe"
	client.Source = clientSource
	client.Parent = server
	server.Parent = folder
	return game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "PressureTrial")
end)
server:Destroy()
assert(ok and type(result) == "string" and string.sub(result, 1, 4) == "PASS", tostring(result))
print(result)
