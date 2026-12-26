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

local function strength(player: Player): number
	local value = player:GetAttribute("ShieldStrength")
	assert(type(value) == "number", "Missing Shield strength")
	return value
end
]==]

local clientSource = shared
	.. [==[
-- Set true in the Command Bar copy to drive the two real controller actions.
local gamepadTrial = false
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

local function tapScreen()
	local camera = assert(workspace.CurrentCamera, "Missing playfield camera")
	local point = camera.ViewportSize * Vector2.new(0.6, 0.4)
	touch:SendTouch(1, Enum.UserInputState.Begin, point)
	task.wait(0.045)
	touch:SendTouch(1, Enum.UserInputState.End, point)
end

-- Scriptable siblings exist only on the disposable clients. Keep the actual
-- hardware bindings in place and check their mappings before firing actions.
local function gamepadButton(name: string, key: Enum.KeyCode): InputBinding
	local context = storage:WaitForChild("CombatGamepad", 10)
	assert(context, "Missing controller input context")
	local action = context:FindFirstChild(name) :: InputAction
	local trigger = action:FindFirstChild("Trigger") :: InputBinding
	assert(trigger.KeyCode == key and action.Type == Enum.InputActionType.Bool, name)
	assert(trigger.ReleasedThreshold < trigger.PressedThreshold, "Overlapping thresholds")
	local binding = Instance.new("InputBinding")
	binding.Type = Enum.InputBindingType.Scriptable
	binding.Parent = action
	return binding
end

local swordButton: InputBinding? = nil
local shieldButton: InputBinding? = nil
local function tap()
	if swordButton then
		swordButton:Fire(true)
		task.wait(0.08)
		swordButton:Fire(false)
	else
		tapScreen()
	end
end

local function guardInput(id: number, state: Enum.UserInputState, position: Vector2)
	if shieldButton then
		shieldButton:Fire(state == Enum.UserInputState.Begin)
	else
		touch:SendTouch(id, state, position)
	end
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
	local ring = button.StrengthRing
	local function angle(): number
		local arc = if ring.Recovery.Left.Visible then ring.Recovery.Left else ring.Recovery.Right
		return arc.Arc.UIStroke.UIGradient.Rotation
	end
	local impacts, reactions = {}, {}
	local cuts = {}
	local startAttack = combat:WaitForChild("StartAttack") :: RemoteEvent
	startAttack.OnClientEvent:Connect(function(owner, _sequence, horizontal)
		if owner == character then
			table.insert(cuts, horizontal)
		end
	end)
	local body = root(player)
	impact.OnClientEvent:Connect(function(info)
		table.insert(impacts, info)
	end)
	reaction.OnClientEvent:Connect(function(info)
		table.insert(reactions, info)
	end)
	settled(function()
		return button.Parent.Visible
			and button.Interactable
			and player:GetAttribute("MaxShieldStrength") == 3
			and ring.Visible
			and #ring.Dividers:GetChildren() == 3
	end, "Shield button unavailable in Arena")
	local center = button.AbsolutePosition + button.AbsoluteSize / 2
	local startPosition = body.Position
	local maxDrift = 0
	local observer = step:Connect(function()
		local shift = (body.Position - startPosition) * Vector3.new(1, 0, 1)
		maxDrift = math.max(maxDrift, shift.Magnitude)
	end)
	guardInput(2, Enum.UserInputState.Begin, center)
	for count = 0, 3 do
		local broken = count == 3
		local travel = 0
		settled(function()
			return #impacts == count
				and #reactions == count
				and character:GetAttribute("ShieldGuarding") == not broken
				and warning.Visible == (count == 2)
				and math.floor(strength(player)) == 3 - count
				and ring.Visible
				and ring.Ready.Right.Visible == not broken
				and ring.Recovery.Left.Visible == (count < 2)
				and (
					not broken
					or character:GetAttribute("GuardPhase") == "Lowered"
						and not workspace:FindFirstChild("GuardShell")
				)
		end, "Wrong guard, impact count or touch warning after " .. count .. " blocks")
		if count > 0 then
			local hit, block = impacts[count], reactions[count]
			assert(
				hit.blocked and hit.targetCharacter == character and hit.hitId == block.hitId,
				"Expected one confirmed block"
			)
			assert(
				(hit.exhaustedBubbleSize ~= nil) == broken
					and (hit.exhaustedGuardSequence ~= nil) == broken,
				"Incorrect shatter cue"
			)
			assert(
				block.reactionType == "ShieldBlock" and block.launchVelocity == Vector3.zero
					and hit.launchVelocity == Vector3.zero,
				"Expected a stationary block"
			)
			task.wait(0.4)
			travel = maxDrift
			assert(travel < 0.1, "Block moved the defender " .. travel .. " studs")
			if broken then
				observer:Disconnect()
			end
		end
		if broken then
			-- Keep the original guard held and chain both cuts during recharge.
			settled(function()
				return not button.Interactable
					and not button.Pending.Visible
					and ring.Recovery.Right.Visible
					and angle() > 0
					and angle() < 120
					and strength(player) < 1
			end, "No partial ring while guard was unavailable")
			tap()
			task.wait(0.075)
			tap()
			-- Recovering the first charge must not raise again without a fresh press.
			settled(function()
				return character:GetAttribute("GuardPhase") == "Lowered"
					and button.Interactable
					and warning.Visible
					and not button.Pending.Visible
					and ring.Ready.Right.Visible
					and strength(player) >= 1
					and strength(player) < 2
			end, "Last-block warning did not return after recovery")
			assert(#cuts == 2 and not cuts[1] and cuts[2], "Missing accepted opener or sweep")
		end
		channel:FireServer(count, travel)
	end
	guardInput(2, Enum.UserInputState.End, center)
	task.wait(0.3)
	-- Press the outer recovery rim, outside the original shield icon.
	local rim = center + Vector2.new(button.AbsoluteSize.X / 2 - 3, 0)
	guardInput(3, Enum.UserInputState.Begin, rim)
	settled(function()
		return character:GetAttribute("ShieldGuarding") == true
			and warning.Visible
			and strength(player) >= 1
			and strength(player) < 2
	end, "Fresh press did not raise with one available block")
	local frozen = strength(player)
	task.wait(0.25)
	local frozenAngle = angle()
	task.wait(3.25)
	assert(
		character:GetAttribute("ShieldGuarding") == true
			and strength(player) == frozen
			and angle() == frozenAngle,
		"Holding guard changed Shield strength or ring progress"
	)
	guardInput(3, Enum.UserInputState.End, rim)
	settled(function()
		return character:GetAttribute("GuardPhase") == "Lowered"
			and strength(player) > frozen
			and strength(player) < 2
			and angle() > frozenAngle
	end, "Releasing did not resume partial recovery")
	settled(function()
		return strength(player) == 3
			and ring.Ready.Left.Visible
			and not warning.Visible
			and button.Interactable
	end, "Shield did not fully recharge")
	channel:FireServer(4, frozen)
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
	tapScreen()
	if gamepadTrial then
		swordButton = gamepadButton("Attack", Enum.KeyCode.ButtonR2)
		shieldButton = gamepadButton("Guard", Enum.KeyCode.ButtonL2)
	end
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
	local clientTravel, heldStrength = 0, 0
	local failure: string? = nil
	channel.OnServerEvent:Connect(function(player, result, travel)
		if type(result) == "string" then
			failure = result
		elseif result == -1 then
			table.insert(ready, player)
		elseif player == ready[2] then
			confirmed = result
			if confirmed == 4 then
				heldStrength = travel
			else
				clientTravel = travel
			end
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
	local instant = 0
	guard.OnServerEvent:Connect(function(player, request)
		if player == defender and request.action == "Begin" then
			starts += 1
			-- Observe after the production handler, without waiting for a marker or frame.
			task.defer(function()
				local bubble = character:FindFirstChild("ShieldBubble")
				if character:GetAttribute("GuardSequence") == request.sequence
					and character:GetAttribute("ShieldGuarding") == true
					and bubble and bubble:IsA("BasePart")
					and bubble.Size == Vector3.one * require(storage.Shared.Configurations.CombatRuntime).guard.diameterStuds
				then
					instant += 1
				end
			end)
		end
	end)
	local last = strength(defender)
	assert(last == 3, "Defender did not spawn with three charges")
	local loweredAt, firstCharge = 0, 0
	character:GetAttributeChangedSignal("GuardPhase"):Connect(function()
		if character:GetAttribute("GuardPhase") == "Lowered" and loweredAt == 0 then
			loweredAt = os.clock()
		end
	end)
	defender:GetAttributeChangedSignal("ShieldStrength"):Connect(function()
		local value = strength(defender)
		if value < last then
			table.insert(payments, value)
		elseif last < 1 and value >= 1 then
			firstCharge = os.clock() - loweredAt
		end
		last = value
	end)
	local emptySwings = 0
	local startAttack = combat:WaitForChild("StartAttack") :: RemoteEvent
	startAttack.OnServerEvent:Connect(function(player)
		if player == defender and strength(defender) < 1 then
			emptySwings += 1
		end
	end)
	local function waitForBlock(count: number)
		repeat
			task.wait()
			assert(not failure, failure or "")
		until confirmed == count
		assert(starts == 1 and #payments == count, "Unexpected guard or payment count")
		assert(instant == starts, "Protection or full-size contact waited past Begin")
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
	-- The final client response also checks recharge, well after immunity expires.
	local deadlines: { number } = {}
	character:GetAttributeChangedSignal("KnockbackImmuneUntil"):Connect(function()
		local deadline = character:GetAttribute("KnockbackImmuneUntil")
		if type(deadline) == "number" then
			table.insert(deadlines, deadline)
		end
	end)
	local before = b.Position
	for index = 1, 3 do
		progress = "block " .. index
		channel:FireClient(attacker, defender, index)
		waitForBlock(index)
		assert(payments[index] == 3 - index, "Expected one charge spent per block")
		assert(strength(attacker) == 3, "Attacking spent Shield strength")
		local untilTime = deadlines[index]
		assert(#deadlines == index and untilTime > (deadlines[index - 1] or 0), "No new immunity")
		settled(function()
			return workspace:GetServerTimeNow() >= untilTime and b.AssemblyLinearVelocity.Magnitude < 0.4
		end, "Defender did not settle after block")
		local distance = ((b.Position - before) * Vector3.new(1, 0, 1)).Magnitude
		local summary = string.format(
			"Block %d  Charges %d  Server drift %.3f studs  Max client drift %.3f studs",
			index,
			payments[index],
			distance,
			clientTravel
		)
		assert(distance < 0.1 and clientTravel < 0.1, summary)
		table.insert(results, summary)
		task.wait(0.55) -- Let the previous swing's chain window expire.
	end
	progress = "re-raise and recovery"
	repeat
		task.wait()
		assert(not failure, failure or "")
	until confirmed == 4
	assert(emptySwings == 2, "Expected two swings with an empty Shield, got " .. emptySwings)
	assert(starts == 2 and #payments == 3, "Auto-raised or spent a charge without a hit")
	assert(instant == starts, "Re-raise waited past Begin")
	assert(strength(defender) == 3, "Missing full recovery on server")
	assert(math.abs(firstCharge - 3) < 0.3, "Unexpected first recharge interval " .. firstCharge)
	table.insert(
		results,
		string.format(
			"Two swings at zero charges. One charge in %.2fs. Held at %.2f. Recharged to 3.",
			firstCharge,
			heldStrength
		)
	)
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
