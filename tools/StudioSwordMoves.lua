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
local gamepadTrial = false
local touch: TouchInput? = nil
local trigger: InputBinding? = nil

local function gamepadBinding(name: string, key: Enum.KeyCode): InputBinding
	local action = storage:WaitForChild("CombatGamepad"):WaitForChild(name) :: InputAction
	local hardware = action:WaitForChild("Trigger") :: InputBinding
	assert(hardware.KeyCode == key, "Wrong controller binding for " .. name)
	local binding = Instance.new("InputBinding")
	binding.Type = Enum.InputBindingType.Scriptable
	binding.Parent = action
	return binding
end

-- Record the input edge that attacks, before the trigger hold or on touch lift.
local function pressAttack(): number
	if trigger then
		local pressed = os.clock()
		trigger:Fire(true)
		task.wait(0.075)
		trigger:Fire(false)
		return pressed
	end
	local camera = assert(workspace.CurrentCamera, "Missing playfield camera")
	local point = camera.ViewportSize * Vector2.new(0.6, 0.4)
	local finger = assert(touch, "Touch input unavailable")
	finger:SendTouch(1, Enum.UserInputState.Begin, point)
	task.wait(0.045)
	finger:SendTouch(1, Enum.UserInputState.End, point)
	return os.clock()
end

-- Relay both ends of the same confirmed impact. Neither client fabricates hit reports.
local start = combat:WaitForChild("StartAttack") :: RemoteEvent
local moves: { string } = {}
local sequence = 0

-- The three cuts share an asset. Match tracks to accepted moves in start order
-- and sample before follow-through easing or a confirmed hit can pause them.
local runtime = require(storage.Shared.Configurations.CombatRuntime)
local equipment = require(storage.Shared.Configurations.Equipment)
local profiles = equipment.profiles
local shield = profiles.wooden_shield
type Stamp = { time: number, frame: number, position: number }
type Playback = {
	track: AnimationTrack,
	startedAt: number,
	airborne: boolean,
	draw: number?,
	cut: number?,
	contact: { swing: number, target: Model, sample: Stamp, waitSeconds: number }?,
	confirmed: Stamp?,
	frozen: Stamp?,
}
local playback: { Playback } = {}
local frame = 0
local function stamp(sample: Playback): Stamp
	return { time = os.clock(), frame = frame, position = sample.track.TimePosition }
end

local raiseSpeed, holdSpeed = 0, 0
local function watchPlayback()
	local character = assert(player.Character, "Missing fighter")
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local animator = humanoid:WaitForChild("Animator") :: Animator
	animator.AnimationPlayed:Connect(function(track)
		local id = track.Animation and track.Animation.AnimationId
		if id == profiles.wooden_sword.animationId then
			table.insert(playback, {
				track = track,
				startedAt = os.clock(),
				airborne = humanoid.FloorMaterial == Enum.Material.Air,
			})
		elseif id == shield.raiseAnimationId then
			raiseSpeed = track.Speed
		elseif id == shield.holdAnimationId then
			holdSpeed = track.Speed
		end
	end)
	local controller = player.PlayerScripts.Controllers.CombatController
	local PresentationBus = require(controller.PresentationBus)
	local HitStop = require(controller.HitStop)
	PresentationBus.GetEvent():Connect(function(action, target, swing)
		if action ~= "LocalContact" then
			return
		end
		local sample = playback[#playback]
		if not sample or sample.contact or type(swing) ~= "number" then
			channel:FireServer("Error", "Unexpected or duplicate local contact")
			return
		end
		sample.contact = {
			swing = swing,
			target = target,
			sample = stamp(sample),
			waitSeconds = HitStop.WaitSeconds(player:GetNetworkPing()),
		}
	end)
	game:GetService("RunService").PreAnimation:Connect(function(dt)
		frame += 1
		local sample = playback[#playback]
		if not sample or sample.cut or not sample.track.IsPlaying or sample.track.Speed == 0 then
			return
		end
		local drawEnd = runtime.swordOpener.drawEndSeconds
		local t = sample.track.TimePosition
		if t < drawEnd then
			sample.draw = sample.track.Speed
		end
		-- A linked cut can touch on its first active frame. Sample the speed
		-- entering that frame, before contact can ease the track.
		if t >= drawEnd or (#playback > 1 and t + dt * sample.track.Speed >= drawEnd) then
			sample.cut = sample.track.Speed
		end
	end)
end

local function verifyPlayback(): string
	local speed = runtime.swordPlaybackSpeed
	local timing = ""
	assert(#playback == #moves, "Expected one clip per accepted attack")
	for i, move in moves do
		local draw = if move == "Opener" then speed * runtime.swordOpener.drawSpeed else speed
		local sample = playback[i]
		local observed = move .. " draw " .. tostring(sample.draw) .. " cut " .. tostring(sample.cut)
		assert(sample.draw and math.abs(sample.draw - draw) < 0.001, observed)
		assert(sample.cut and math.abs(sample.cut - speed) < 0.001, observed)
		local contact, confirmed, frozen = sample.contact, sample.confirmed, sample.frozen
		if contact or confirmed or frozen then
			assert(
				contact and confirmed and frozen,
				move .. " missing contact, confirmation or freeze"
			)
			local first = contact.sample
			local elapsed = confirmed.time - first.time
			local detail = string.format(
				"  %s reply %.0f ms  freeze %+.1f ms  clip %.3f to %.3f",
				move,
				elapsed * 1000,
				(frozen.time - confirmed.time) * 1000,
				first.position,
				frozen.position
			)
			-- Compare frames because deferred callbacks can arrive in either
			-- order within the same animation step.
			assert(
				first.time <= confirmed.time and frozen.frame >= confirmed.frame,
				"Early freeze." .. detail
			)
			assert(frozen.frame <= confirmed.frame + 2, "Late freeze." .. detail)
			assert(frozen.position >= first.position, "Clip rewound." .. detail)
			-- One isolated target. Allow one 30 Hz frame of scheduling variance.
			if elapsed < contact.waitSeconds then
				local limit = speed * (elapsed * runtime.hitStop.pendingSpeed + 1 / 30)
				assert(frozen.position - first.position <= limit, "Blade overran contact." .. detail)
			end
			if confirmed.frame > first.frame + 1 then
				assert(
					frozen.position > first.position,
					"Clip stopped before confirmation." .. detail
				)
			end
			timing ..= detail
		end
	end
	return timing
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
			local sample = playback[#playback]
			if sample then
				sample.frozen = stamp(sample)
			end
			channel:FireServer("Freeze")
		elseif child.Name == "ShieldGroundSlide" then
			channel:FireServer("Error", "A Shield block applied a slide force")
		elseif child.Name == "CombatLaunchForce" then
			if started or not released or os.clock() - released > 0.15 then
				channel:FireServer("Error", "Reaction did not follow a freeze release")
				return
			end
			-- A setup hit can end in less than half a stud. Check actual
			-- horizontal travel before the next pause can move the body.
			local z = body.Position.Z
			local deadline = os.clock() + 0.5
			repeat
				step:Wait()
			until z - body.Position.Z > 0.06 or not child.Parent or os.clock() > deadline
			if z - body.Position.Z > 0.06 then
				channel:FireServer("Moved", child.Name)
			end
		end
	end)
end

start.OnClientEvent:Connect(function(owner, accepted, _followUp, _unlockAt, move)
	if owner == player.Character then
		table.insert(moves, move or "?")
		sequence = accepted
	end
end)
impact.OnClientEvent:Connect(function(info)
	if info.attackerUserId == player.UserId then
		local sample = playback[#playback]
		local contact = sample and sample.contact
		if
			not contact
			or info.sequence ~= contact.swing
			or info.targetCharacter ~= contact.target
		then
			channel:FireServer("Error", "Impact did not match the reported swing and character")
			return
		end
		sample.confirmed = stamp(sample)
	end
	-- Count every broadcast on the attacker's client. A landing must be silent.
	channel:FireServer("Impact", info)
end)
reaction.OnClientEvent:Connect(function(info)
	channel:FireServer("Reaction", info)
end)

local function jumpAttack(character: Model, body: BasePart)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local ground = body.Position.Y
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	local deadline = os.clock() + 1
	repeat
		step:Wait()
		assert(os.clock() < deadline, "Jump failed")
	until humanoid.FloorMaterial == Enum.Material.Air and body.Position.Y > ground + 0.5

	-- Sample the owner's motion from takeoff until landing. A cut can change
	-- the pose but must not accelerate the fall or wait for ground contact.
	local nextCut = #playback + 1
	local rise = body.AssemblyLinearVelocity.Y
	local started = os.clock()
	pressAttack()
	repeat
		step:Wait()
		local speed = body.AssemblyLinearVelocity.Y
		-- Allow one 30 Hz frame between the simulation and wall clocks.
		local minimum = rise - workspace.Gravity * (os.clock() - started + 1 / 30)
		assert(speed >= minimum, "Sword attack accelerated the fall")
		assert(os.clock() < deadline, "Jump did not land")
	until humanoid.FloorMaterial ~= Enum.Material.Air
	assert(playback[nextCut] and playback[nextCut].airborne, "Cut did not start during the jump")
end

local function attack(target: Player, move: string, offset: Vector3, jumping: boolean)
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
	if move == "Sweep" then
		-- Keep facing away during the opener. Only a grounded sweep turns to hit.
		pressAttack()
		task.wait(0.38)
		if not jumping then
			body.CFrame = CFrame.new(body.Position)
		end
	end
	if jumping then
		jumpAttack(character, body)
	elseif move == "Finisher" or move == "Combo" then
		if move == "Combo" then
			-- Space taps 125 ms apart, counting the duration of each press.
			local first = os.clock()
			local last = pressAttack()
			for i = 1, 2 do
				task.wait(math.max(0, first + i * 0.125 - os.clock()))
				last = pressAttack()
			end
			assert(not playback[2] or last < playback[2].startedAt, "Third tap missed the opener")
		else
			pressAttack()
			task.wait(0.075)
			pressAttack()
			settled(function()
				return #moves >= 2
			end, "No accepted sweep")
			-- Queue the finisher before any turn so the tap duration cannot delay it.
			pressAttack()
			local sweepEnd = runtime.swordChain.sweepEndSeconds / runtime.swordPlaybackSpeed
			task.wait(math.max(0, playback[2].startedAt + sweepEnd + 0.02 - os.clock()))
			body.CFrame = CFrame.new(body.Position)
		end
		settled(function()
			return #moves >= 3
		end, "No accepted finisher")
	else
		pressAttack()
	end
	-- Include landing, possible duplicate confirmations and the full chain window.
	task.wait(1.45)
	local timing = verifyPlayback()
	local cadence = ""
	if move == "Finisher" or move == "Combo" then
		for i = 2, 3 do
			local interval = playback[i].startedAt - playback[i - 1].startedAt
			cadence ..= string.format("  %.0f ms", interval * 1000)
		end
	end
	channel:FireServer("Done", table.concat(moves, "/"), sequence, cadence .. timing)
end

channel.OnClientEvent:Connect(function(target: Player?, move: string, offset: Vector3, jump: boolean?)
	local ok, reason = pcall(function()
		if target then
			attack(target, move, offset, jump == true)
		else
			if gamepadTrial then
				gamepadBinding("Guard", Enum.KeyCode.ButtonL2):Fire(true)
			else
				local gui = player.PlayerGui:WaitForChild("CombatActionGui")
				local actions = gui:WaitForChild("CombatActions") :: GuiObject
				local button = actions:WaitForChild("SecondaryShieldButton") :: GuiButton
				settled(function()
					return actions.Visible and button.Interactable and strength(player) == 3
				end, "Shield button unavailable")
				local center = button.AbsolutePosition + button.AbsoluteSize / 2
				local finger = assert(touch, "Touch input unavailable")
				finger:SendTouch(2, Enum.UserInputState.Begin, center)
			end
			settled(function()
				return raiseSpeed > 0 and holdSpeed > 0
			end, "Missing Shield animation")
			local expected = runtime.guard.raiseMarkerSeconds / equipment.presentationDefaults.raiseSeconds
			assert(math.abs(raiseSpeed - expected) < 0.001 and holdSpeed == 1, "Shield playback changed")
			channel:FireServer("GuardReady")
		end
	end)
	if not ok then
		channel:FireServer("Error", tostring(reason))
	end
end)
local ok, reason = pcall(function()
	settled(function()
		return game:IsLoaded() and not player.PlayerGui:FindFirstChild("LoadingScreen")
	end, "Client did not load")
	if gamepadTrial then
		trigger = gamepadBinding("Attack", Enum.KeyCode.ButtonR2)
	else
		local gui = player.PlayerGui:WaitForChild("CombatActionGui") :: ScreenGui
		local input = game:GetService("UserInputService")
		local finger = (input:CreateVirtualInput() :: unknown) :: TouchInput
		assert(finger, "Virtual touch unavailable. Select a phone or enable gamepadTrial")
		finger.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
		touch = finger
		-- Wake touch outside the Arena. Simulated clients may need the first input to enable it.
		pressAttack()
		settled(function()
			return gui.Enabled
		end, "Select a phone in Studio's device simulator")
	end
	watchFreeze()
	watchPlayback()
end)
channel:FireServer(if ok then "Ready" else "Error", tostring(reason))
]==]

local serverSource = shared
	.. [==[
local test = game:GetService("StudioTestService")
if not game:GetService("RunService"):IsStudio() or test:GetTestArgs() ~= "SwordMovesTrial" then
	return
end

local progress = "waiting for two clients"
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
	local Types = require(storage.Shared.Types)
	type ObservedImpact = {
		sequence: number,
		move: Types.SwordMove,
		hitId: number,
		targetUserId: number,
		targetCharacter: Model,
		blocked: boolean,
		launchVelocity: Vector3,
	}
	local hits: { ObservedImpact } = {}
	local reactions: { Types.CombatReaction } = {}
	local freezes: { [Player]: number } = {}
	type Release = { seconds: number, frames: number, drift: number, handDrift: number }
	local releases: { [Player]: { Release } } = {}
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
		elseif event == "Reaction" and player == ready[2] then
			table.insert(reactions, value)
		elseif event == "Freeze" then
			freezes[player] = (freezes[player] or 0) + 1
		elseif event == "Release" then
			releases[player] = releases[player] or {}
			table.insert(releases[player], value)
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
	local runtime = require(storage.Shared.Configurations.CombatRuntime)
	local sword = require(storage.Shared.Configurations.Equipment).profiles.wooden_sword
	local lift = assert(sword.verticalKnockback, "Missing sword lift")
	local planar = assert(sword.planarKnockback, "Missing sword knockback")
	local control = assert(sword.launchControlSeconds, "Missing sword launch duration")
	local recovery = assert(sword.landingRecoverySeconds, "Missing sword landing duration")
	type Trial = {
		move: string,
		distance: number,
		away: boolean,
		hits: number,
		jump: boolean?,
		guard: boolean?,
	}
	local trials: { Trial } = {
		{ move = "Opener", distance = 4, away = false, hits = 1 },
		{ move = "Sweep", distance = 4, away = true, hits = 1 },
		{ move = "Finisher", distance = 4, away = true, hits = 1 },
		{ move = "Combo", distance = 4, away = false, hits = 3 },
		-- Leave room for the forward hand. This checks a clear miss, not maximum reach.
		{ move = "Opener", distance = 10, away = false, hits = 0 },
		-- A nearby fighter behind the attacker must be safe on landing, even under guard.
		{ move = "Opener", distance = 4, away = true, hits = 0, jump = true },
		{ move = "Sweep", distance = 4, away = true, hits = 0, jump = true, guard = true },
		{ move = "Finisher", distance = 4, away = true, hits = 1, guard = true },
		{ move = "Opener", distance = 4, away = false, hits = 1, guard = true },
	}
	local blocks = 0
	for index, trial in trials do
		progress = index .. (if trial.jump then " jumping " else " ") .. trial.move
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
		if trial.guard and not guardReady then
			channel:FireClient(defender, nil, "Guard", offset)
			settled(function()
				assert(not failure, failure or "")
				return guardReady and character:GetAttribute("ShieldGuarding") == true
			end, "Defender did not raise guard")
		end
		local before = b.Position
		accepted = nil
		table.clear(freezes)
		table.clear(releases)
		table.clear(movement)
		table.clear(hits)
		table.clear(reactions)
		table.clear(starts)
		table.clear(reports)
		channel:FireClient(attacker, defender, trial.move, offset, trial.jump)
		repeat
			task.wait()
			assert(not failure, failure or "")
		until accepted ~= nil
		local expected = if trial.move == "Finisher" or trial.move == "Combo" then "Opener/Sweep/Finisher"
			elseif trial.move == "Sweep" then "Opener/Sweep" else "Opener"
		local summary = string.format(
			"%s at %.1f (%s)  %d starts  %d reports  %d impacts  %d reactions  %d charges",
			tostring(accepted),
			trial.distance,
			if trial.jump then "jump facing away" elseif trial.away then "turned to hit" else "front",
			#starts,
			#reports,
			#hits,
			#reactions,
			strength(defender)
		)
		table.insert(results, summary .. cadence)
		local order = string.split(expected, "/")
		assert(accepted == expected and #starts == #order, summary)
		assert(starts[#starts].sequence == sequence, summary)
		for i = 2, #starts do
			assert(starts[i].previousSequence == starts[i - 1].sequence, summary)
		end
		assert(#reports == trial.hits and #hits == trial.hits and #reactions == trial.hits, summary)
		for _, player in { attacker, defender } do
			local role = if player == attacker then "Attacker" else "Defender"
			assert((freezes[player] or 0) == trial.hits, role .. " freeze count. " .. summary)
			assert(#(releases[player] or {}) == trial.hits, role .. " still frozen. " .. summary)
		end
		assert(#movement == (if trial.guard then 0 else trial.hits), "Post-freeze movement count. " .. summary)
		if trial.guard then
			local travel = (b.Position - before) * Vector3.new(1, 0, 1)
			assert(travel.Magnitude < 0.1, "Block moved the defender. " .. summary)
			assert(character:GetAttribute("ShieldGuarding") == true, "Guard dropped. " .. summary)
			blocks += trial.hits
		end
		assert(strength(attacker) == 3 and strength(defender) == 3 - blocks, summary)
		for i, hit in hits do
			-- Isolated hits always come from the last input. In the combo
			-- each input must earn its own report, reaction and pair of pauses.
			local cut = #starts - trial.hits + i
			local move, reaction = hit.move, reactions[i]
			assert(move == order[cut] and reaction.move == move, summary)
			local tuning = runtime.swordReaction[move]
			local blocked = trial.guard == true
			assert(reports[i].sequence == starts[cut].sequence, summary)
			assert(blocked or movement[i] == "CombatLaunchForce", summary)
			assert(
				hit.sequence == reports[i].sequence and hit.hitId == reaction.hitId
					and (i == 1 or hit.hitId > hits[i - 1].hitId)
					and hit.targetUserId == defender.UserId and hit.targetCharacter == character
					and reaction.character == character and hit.blocked == blocked,
				summary
			)
			local velocity = if blocked then Vector3.zero
				else Vector3.new(0, lift * tuning.liftScale, -planar * tuning.planarScale)
			if not blocked then
				assert(math.abs(reaction.controlSeconds - control * tuning.controlScale) < 0.001, summary)
				assert(math.abs(reaction.landingRecoverySeconds - recovery * tuning.recoveryScale) < 0.001, summary)
			end
			assert(
				reaction.reactionType == (if blocked then "ShieldBlock" else "Launch")
					and (reaction.launchVelocity - velocity).Magnitude < 0.15
					and reaction.launchVelocity == hit.launchVelocity,
				summary .. "  Unexpected velocity " .. tostring(reaction.launchVelocity)
			)
			results[#results] ..= "  " .. move .. " " .. reaction.reactionType .. " " .. tostring(hit.launchVelocity)
			local seconds = if blocked then runtime.hitStop.blockSeconds else tuning.pauseSeconds
			for _, player in { attacker, defender } do
				local role = if player == attacker then "Attacker" else "Defender"
				local pause = releases[player][i]
				local measured = string.format(
					"%s %s %.1f ms (expected %.1f), %d frames, root %.3f, hand %.3f",
					role, move, pause.seconds * 1000, seconds * 1000, pause.frames, pause.drift, pause.handDrift
				)
				-- Simulated clients can cross the deadline between frames.
				assert(pause.seconds >= seconds - 0.01 and pause.seconds < seconds + 0.06, measured)
				assert(pause.frames >= 1 and pause.drift < 0.1 and pause.handDrift < 0.1, measured)
				results[#results] ..= string.format("  %s %.1f ms (%d frames)", role, pause.seconds * 1000, pause.frames)
			end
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
