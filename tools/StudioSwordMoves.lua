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

local function aligned(attacker: Player, target: Player, offset: Vector3): boolean
	local a, b = root(attacker), root(target)
	return (a.CFrame:PointToObjectSpace(b.Position) - offset).Magnitude < 0.1
		and a.AssemblyLinearVelocity.Magnitude < 0.4
		and b.AssemblyLinearVelocity.Magnitude < 0.4
end

local function strength(player: Player): number
	local value = player:GetAttribute("ShieldStrength")
	assert(type(value) == "number", "Missing Shield strength")
	return value
end
]==]

local clientSource = shared
	.. [==[
local player = players.LocalPlayer
local channel = storage:WaitForChild("SwordMovesTrial") :: RemoteEvent
local impact = combat:WaitForChild("Impact") :: RemoteEvent
local reaction = combat:WaitForChild("Reaction") :: RemoteEvent
type TouchInput = {
	ScreenInsets: Enum.ScreenInsets,
	SendTouch: (TouchInput, number, Enum.UserInputState, Vector2) -> (),
}
local input = game:GetService("UserInputService")
local touch = (input:CreateVirtualInput() :: unknown) :: TouchInput
touch.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
local gamepadTrial = false
local trigger: InputBinding? = nil
local function pressAttack()
	if trigger then
		trigger:Fire(true)
		task.wait(0.075)
		trigger:Fire(false)
		return
	end
	local camera = assert(workspace.CurrentCamera, "Missing playfield camera")
	local point = camera.ViewportSize * Vector2.new(0.6, 0.4)
	touch:SendTouch(1, Enum.UserInputState.Begin, point)
	task.wait(0.045)
	touch:SendTouch(1, Enum.UserInputState.End, point)
end

-- Relay both ends of the same confirmed impact. Neither client fabricates hit reports.
local start = combat:WaitForChild("StartAttack") :: RemoteEvent
local moves: { string } = {}
local sequence = 0

-- The four cuts share an asset. Match tracks to accepted moves in start order
-- and sample before follow-through easing or a confirmed hit can pause them.
local runtime = require(storage.Shared.Configurations.CombatRuntime)
local profiles = require(storage.Shared.Configurations.Equipment).profiles
local shield = profiles.wooden_shield
type Playback = { track: AnimationTrack, startedAt: number, draw: number?, cut: number? }
local playback: { Playback } = {}
local raiseSpeed, holdSpeed = 0, 0
local function watchPlayback()
	local character = assert(player.Character, "Missing fighter")
	local animator = character:WaitForChild("Humanoid"):WaitForChild("Animator") :: Animator
	animator.AnimationPlayed:Connect(function(track)
		local id = track.Animation and track.Animation.AnimationId
		if id == profiles.wooden_sword.animationId then
			table.insert(playback, { track = track, startedAt = os.clock() })
		elseif id == shield.raiseAnimationId then
			raiseSpeed = track.Speed
		elseif id == shield.holdAnimationId then
			holdSpeed = track.Speed
		end
	end)
	game:GetService("RunService").PreAnimation:Connect(function()
		local sample = playback[#playback]
		if not sample or sample.cut or not sample.track.IsPlaying or sample.track.Speed == 0 then
			return
		end
		if sample.track.TimePosition < runtime.swordOpener.drawEndSeconds then
			sample.draw = sample.track.Speed
		else
			sample.cut = sample.track.Speed
		end
	end)
end

local function verifyPlayback()
	local speed = runtime.swordPlaybackSpeed
	assert(#playback == #moves, "Expected one clip per accepted attack")
	for i, move in moves do
		local draw = if move == "Opener" then speed * runtime.swordOpener.drawSpeed else speed
		local sample = playback[i]
		local observed = move .. " draw " .. tostring(sample.draw) .. " cut " .. tostring(sample.cut)
		assert(sample.draw and math.abs(sample.draw - draw) < 0.001, observed)
		assert(sample.cut and math.abs(sample.cut - speed) < 0.001, observed)
	end
end

-- Each client observes its own physics. Replicated positions can stay still
-- between network updates even while the owner is moving.
local function watchFreeze()
	local body = root(player)
	local hand = assert(player.Character, "Missing owner"):WaitForChild("RightHand") :: BasePart
	local started: number? = nil
	local released: number? = nil
	local origin, pose = Vector3.zero, Vector3.zero
	local frames, drift, handDrift = 0, 0, 0
	local simulate = false
	game:GetService("RunService").PreSimulation:Connect(function()
		simulate = started ~= nil
	end)
	step:Connect(function()
		if not simulate or not started then
			return
		end
		local relative = body.CFrame:PointToObjectSpace(hand.Position)
		if frames == 0 then
			origin, pose = body.Position, relative
		end
		frames += 1
		drift = math.max(drift, (body.Position - origin).Magnitude)
		handDrift = math.max(handDrift, (relative - pose).Magnitude)
	end)
	body.ChildRemoved:Connect(function(child)
		if child.Name == "CombatHitFreeze" and started then
			local elapsed = os.clock() - started
			started, released = nil, os.clock()
			channel:FireServer("Release", {
				seconds = elapsed,
				frames = frames,
				drift = drift,
				handDrift = handDrift,
			})
		end
	end)
	body.ChildAdded:Connect(function(child)
		if child.Name == "CombatHitFreeze" and child:IsA("LinearVelocity") then
			started, released = os.clock(), nil
			frames, drift, handDrift = 0, 0, 0
			channel:FireServer("Freeze")
		elseif child.Name == "CombatLaunchForce" or child.Name == "ShieldGroundSlide" then
			if started or not released or os.clock() - released > 0.15 then
				channel:FireServer("Error", "Reaction did not follow a freeze release")
				return
			end
			local position = body.Position
			local deadline = os.clock() + 0.5
			repeat
				step:Wait()
			until (body.Position - position).Magnitude > 0.5 or os.clock() > deadline
			if (body.Position - position).Magnitude > 0.5 then
				channel:FireServer("Moved", child.Name)
			end
		end
	end)
end

workspace.ChildAdded:Connect(function(child)
	if child.Name == "SlamLanding" then
		channel:FireServer("Error", "Unexpected slam ground effect on " .. player.Name)
	end
end)
start.OnClientEvent:Connect(function(owner, accepted, _followUp, _unlockAt, move)
	if owner == player.Character then
		table.insert(moves, move or "?")
		sequence = accepted
	end
end)
impact.OnClientEvent:Connect(function(info)
	if info.kind == "SlamLanding" and info.character == player.Character then
		channel:FireServer("Land", info)
	elseif info.attackerUserId == player.UserId then
		channel:FireServer("Impact", info)
	end
end)
reaction.OnClientEvent:Connect(function(info)
	channel:FireServer("Reaction", info)
end)

local function attack(target: Player, move: string, offset: Vector3)
	local character = assert(player.Character, "Missing attacker")
	local body = root(player)
	settled(function()
		return character:GetAttribute("CombatReady") == true
			and character:GetAttribute("GuardPhase") == "Lowered"
			and character:GetAttribute("SwingLocked") ~= true
			and aligned(player, target, offset)
	end, "Attacker did not see the starting pose")
	table.clear(moves)
	table.clear(playback)
	if move == "Finisher" then
		-- Face away through both contact windows. Only the third cut can connect.
		pressAttack()
		task.wait(0.075)
		pressAttack()
		settled(function()
			return #moves >= 2
		end, "No accepted sweep")
		-- Queue the finisher before turning so the tap duration cannot delay it.
		pressAttack()
		local sweepEnd = runtime.swordChain.sweepEndSeconds / runtime.swordPlaybackSpeed
		task.wait(math.max(0, playback[2].startedAt + sweepEnd + 0.02 - os.clock()))
		body.CFrame = CFrame.new(body.Position)
	elseif move == "Slam" or move == "LinkedSlam" then
		if move == "LinkedSlam" then
			pressAttack()
			task.wait(0.38)
		end
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		local ground = body.Position.Y
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		local deadline = os.clock() + 1
		repeat
			step:Wait()
			assert(os.clock() < deadline, "Jump failed")
		until humanoid.FloorMaterial == Enum.Material.Air and body.Position.Y > ground + 0.5
		task.wait(0.13)
		assert(humanoid.FloorMaterial == Enum.Material.Air, "Landed before tap")
	end
	if move ~= "Finisher" then
		pressAttack()
	end
	-- Include landing, possible duplicate confirmations and the full chain window.
	task.wait(1.45)
	verifyPlayback()
	local cadence = ""
	if move == "Finisher" then
		for i = 2, 3 do
			local interval = playback[i].startedAt - playback[i - 1].startedAt
			cadence ..= string.format("  %.0f ms", interval * 1000)
		end
	end
	channel:FireServer("Done", table.concat(moves, "/"), sequence, cadence)
end

channel.OnClientEvent:Connect(function(target: Player?, move: string, offset: Vector3)
	local ok, reason = pcall(function()
		if target then
			attack(target, move, offset)
		else
			local gui = player.PlayerGui:WaitForChild("CombatActionGui")
			local actions = gui:WaitForChild("CombatActions") :: GuiObject
			local button = actions:WaitForChild("SecondaryShieldButton") :: GuiButton
			settled(function()
				return actions.Visible and button.Interactable and strength(player) == 3
			end, "Shield button unavailable")
			local center = button.AbsolutePosition + button.AbsoluteSize / 2
			touch:SendTouch(2, Enum.UserInputState.Begin, center)
			settled(function()
				return raiseSpeed > 0 and holdSpeed > 0
			end, "Missing Shield animation")
			local expected = runtime.guard.raiseMarkerSeconds / assert(shield.raiseSeconds, "Missing raise time")
			assert(math.abs(raiseSpeed - expected) < 0.001 and holdSpeed == 1, "Shield playback changed")
			channel:FireServer("GuardReady")
		end
	end)
	if not ok then
		channel:FireServer("Error", tostring(reason))
	end
end)
local ok, reason = pcall(function()
	local gui = player.PlayerGui:WaitForChild("CombatActionGui") :: ScreenGui
	settled(function()
		return game:IsLoaded() and not player.PlayerGui:FindFirstChild("LoadingScreen")
	end, "Client did not load")
	-- Wake touch outside the Arena. Simulated clients may need the first input to enable it.
	pressAttack()
	settled(function()
		return gui.Enabled
	end, "Select a phone in Studio's device simulator")
	watchFreeze()
	watchPlayback()
	if gamepadTrial then
		-- Drive the live attack action without replacing its real trigger binding.
		local action = storage:WaitForChild("CombatGamepad"):WaitForChild("Attack") :: InputAction
		local hardware = action:WaitForChild("Trigger") :: InputBinding
		assert(hardware.KeyCode == Enum.KeyCode.ButtonR2, "Wrong controller attack binding")
		local binding = Instance.new("InputBinding")
		binding.Type = Enum.InputBindingType.Scriptable
		binding.Parent = action
		trigger = binding
	end
end)
channel:FireServer(if ok then "Ready" else "Error", tostring(reason))
]==]

local serverSource = shared
	.. [==[
local test = game:GetService("StudioTestService")
if not game:GetService("RunService"):IsStudio() or test:GetTestArgs() ~= "SwordMovesTrial" then
	return
end

local progress = "waiting for two touch clients"
local function run()
	local channel = Instance.new("RemoteEvent")
	channel.Name = "SwordMovesTrial"
	channel.Parent = storage
	local ready: { Player } = {}
	local failure: string? = nil
	local accepted: string? = nil
	local cadence = ""
	local guardReady = false
	local sequence = 0
	local hits, reactions, landings = {}, {}, {}
	local freezes: { [Player]: number } = {}
	type Release = { seconds: number, frames: number, drift: number, handDrift: number }
	local releases: { [Player]: Release } = {}
	local movement: { string } = {}
	channel.OnServerEvent:Connect(function(player, event, value, last, intervals)
		if event == "Error" then
			failure = value
		elseif event == "Ready" then
			table.insert(ready, player)
		elseif event == "Done" and player == ready[1] then
			accepted, sequence, cadence = value, last, intervals
		elseif event == "GuardReady" and player == ready[2] then
			guardReady = true
		elseif event == "Impact" and player == ready[1] then
			table.insert(hits, value)
		elseif event == "Land" and player == ready[1] then
			table.insert(landings, value)
		elseif event == "Reaction" and player == ready[2] then
			table.insert(reactions, value)
		elseif event == "Freeze" then
			freezes[player] = (freezes[player] or 0) + 1
		elseif event == "Release" then
			releases[player] = value
		elseif event == "Moved" and player == ready[2] then
			table.insert(movement, value)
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
	local start = combat:WaitForChild("StartAttack") :: RemoteEvent
	local report = combat:WaitForChild("ReportHit") :: RemoteEvent
	local starts, reports = {}, {}
	start.OnServerEvent:Connect(function(player, request)
		if player == attacker then
			table.insert(starts, request)
		end
	end)
	report.OnServerEvent:Connect(function(player, request)
		if player == attacker then
			table.insert(reports, request)
		end
	end)

	local results = { string.format("Attacker ping %.0f ms", attacker:GetNetworkPing() * 1000) }
	local seconds = require(storage.Shared.Configurations.CombatRuntime).hitStop.durationSeconds
	assert(seconds == 0.05, "Expected a shared 50 ms freeze")
	local trials = {
		{ move = "Opener", distance = 4, away = false, hits = 1, block = 0 },
		{ move = "Finisher", distance = 4, away = true, hits = 1, block = 0 },
		{ move = "Slam", distance = 4, away = false, hits = 1, block = 0 },
		-- Behind the attacker, only the landing can connect.
		{ move = "Slam", distance = 4, away = true, hits = 1, block = 0 },
		{ move = "LinkedSlam", distance = 4, away = true, hits = 1, block = 0 },
		{ move = "Slam", distance = 5.5, away = true, hits = 0, block = 0 },
		{ move = "Finisher", distance = 4, away = true, hits = 1, block = 1 },
		{ move = "Slam", distance = 4, away = true, hits = 1, block = 2 },
	}
	for index, trial in trials do
		progress = index .. " " .. trial.move
		local origin = CFrame.new(((index - 1) % 4 - 1) * 12, -13, 0)
		local offset = Vector3.zAxis * (if trial.away then trial.distance else -trial.distance)
		local reverse = CFrame.Angles(0, math.pi, 0)
		settled(function()
			local expiry = character:GetAttribute("KnockbackImmuneUntil")
			return (type(expiry) ~= "number" or workspace:GetServerTimeNow() > expiry)
				and b.AssemblyLinearVelocity.Magnitude < 0.4
				and a.AssemblyLinearVelocity.Magnitude < 0.4
		end, "Prior reaction did not finish")
		character:PivotTo(origin * CFrame.new(0, 0, -trial.distance) * reverse)
		fighter:PivotTo(if trial.away then origin * reverse else origin)
		settled(function()
			return aligned(attacker, defender, offset)
		end, "Server did not see the starting pose")
		if trial.block == 1 then
			channel:FireClient(defender, nil, "Guard", offset)
			settled(function()
				assert(not failure, failure or "")
				return guardReady and character:GetAttribute("ShieldGuarding") == true
			end, "Defender did not raise guard")
		end
		accepted = nil
		table.clear(freezes)
		table.clear(releases)
		table.clear(movement)
		table.clear(hits)
		table.clear(landings)
		table.clear(reactions)
		table.clear(starts)
		table.clear(reports)
		channel:FireClient(attacker, defender, trial.move, offset)
		repeat
			task.wait()
			assert(not failure, failure or "")
		until accepted ~= nil
		local slam = trial.move == "Slam" or trial.move == "LinkedSlam"
		local expected = if trial.move == "Finisher" then "Opener/Sweep/Finisher"
			elseif trial.move == "LinkedSlam" then "Opener/Slam" else trial.move
		local summary = string.format(
			"%s at %.1f (%s)  %d starts  %d reports  %d impacts  %d reactions  %d charges",
			tostring(accepted),
			trial.distance,
			if trial.away then "turned away" else "front",
			#starts,
			#reports,
			#hits,
			#reactions,
			strength(defender)
		)
		table.insert(results, summary .. cadence)
		assert(#landings == (if slam then 1 else 0), summary .. "  Landings " .. #landings)
		if landings[1] then
			assert(landings[1].sequence == sequence, summary)
			summary ..= "  Landing " .. tostring(landings[1].position) .. "  Defender " .. tostring(b.Position)
		end
		assert(accepted == expected and #starts == #string.split(expected, "/"), summary)
		assert(starts[#starts].sequence == sequence, summary)
		for i = 2, #starts do
			assert(starts[i].previousSequence == starts[i - 1].sequence, summary)
		end
		assert(#hits == trial.hits and #reactions == trial.hits, summary)
		for _, player in { attacker, defender } do
			local role = if player == attacker then "Attacker" else "Defender"
			assert((freezes[player] or 0) == trial.hits, role .. " freeze count. " .. summary)
			if trial.hits == 1 then
				local pause = assert(releases[player], role .. " still frozen. " .. summary)
				local measured = string.format(
					"%s %.1f ms, %d frames, root %.3f, hand %.3f",
					role, pause.seconds * 1000, pause.frames, pause.drift, pause.handDrift
				)
				-- Simulated clients can cross the deadline between frames.
				assert(pause.seconds >= seconds - 0.01 and pause.seconds < seconds + 0.06, measured)
				assert(pause.frames >= 1 and pause.drift < 0.1 and pause.handDrift < 0.1, measured)
				results[#results] ..= string.format("  %s %.1f ms (%d frames)", role, pause.seconds * 1000, pause.frames)
			end
		end
		assert(#movement == trial.hits, "Post-freeze movement count. " .. summary)
		assert(strength(attacker) == 3 and strength(defender) == 3 - trial.block, summary)
		if slam and trial.away then
			assert(#reports == 0, "Unexpected blade report behind attacker. " .. summary)
		else
			assert(#reports == 1 and reports[1].sequence == sequence, summary)
		end
		if trial.hits == 1 then
			local hit, reaction = hits[1], reactions[1]
			local blocked = trial.block > 0
			assert(movement[1] == (if blocked then "ShieldGroundSlide" else "CombatLaunchForce"), summary)
			assert(
				hit.sequence == sequence and hit.hitId == reaction.hitId
					and hit.targetUserId == defender.UserId and hit.targetCharacter == character
					and reaction.character == character and hit.blocked == blocked,
				summary
			)
			local velocity = if blocked then Vector3.new(0, 0, -(28 + 4 * trial.block))
				else Vector3.new(0, 48, -36)
			assert(
				reaction.reactionType == (if blocked then "ShieldSlide" else "Launch")
					and (reaction.launchVelocity - velocity).Magnitude < 0.15
					and reaction.launchVelocity == hit.launchVelocity,
				summary .. "  Unexpected velocity " .. tostring(reaction.launchVelocity)
			)
			results[#results] ..= "  " .. reaction.reactionType .. " " .. tostring(hit.launchVelocity)
		end
	end
	return table.concat(results, "\n")
end

task.delay(60, function()
	test:EndTest("Timed out during " .. progress)
end)
local ok, result = pcall(run)
test:EndTest(if ok then "PASS\n" .. result else progress .. "  " .. tostring(result))
]==]

local folder = workspace:FindFirstChild("Runtime")
assert(folder and not folder:FindFirstChild("SwordMovesTrial"), "Check the development place")
local server = Instance.new("Script")
local ok, result = pcall(function()
	server.Name = "SwordMovesTrial"
	server.Source = serverSource
	local client = Instance.new("LocalScript")
	client.Name = "Observe"
	client.Source = clientSource
	client.Parent = server
	server.Parent = folder
	return game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "SwordMovesTrial")
end)
server:Destroy()
assert(ok and type(result) == "string" and string.sub(result, 1, 4) == "PASS", tostring(result))
print(result)
