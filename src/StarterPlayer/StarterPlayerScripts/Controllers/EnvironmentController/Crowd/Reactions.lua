--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/EnvironmentController/Crowd/Reactions
-- One audience mix for the Arena. Concurrent rings share a swell and a victory voice.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Trove = require(ReplicatedStorage.Packages.Trove)

local Reactions = {}
export type State = {
	murmur: AudioPlayer,
	cheering: AudioPlayer,
	victory: AudioPlayer,
	attendance: number,
	contestSince: number?,
	pressure: number,
	surge: number,
	impactAt: number,
	impactPosition: Vector3,
	winAt: number,
}

local function track(
	output: AudioDeviceOutput,
	name: string,
	id: string,
	loop: boolean
): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Volume = 0
	player.Looping = loop
	player.Asset = "rbxassetid://" .. id
	player.AutoLoad = true
	player.Parent = output
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = output
	wire.Parent = player
	return player
end

function Reactions.bind(lifetime: Trove.Trove): State
	local output = lifetime:Add(Instance.new("AudioDeviceOutput"))
	output.Name = "ArenaCrowd"
	output.Player = Players.LocalPlayer
	output.Parent = SoundService
	-- Pro Sound Effects, Creator Store. The victory recording starts with a short rise
	-- that leaves the attack of the existing capture chime clear.
	local state: State = {
		murmur = track(output, "Murmur", "9119996106", true),
		cheering = track(output, "Cheering", "9112766176", true),
		victory = track(output, "Victory", "9120974378", false),
		attendance = 0,
		contestSince = nil,
		pressure = 0,
		surge = 0,
		impactAt = -math.huge,
		impactPosition = Vector3.zero,
		winAt = -math.huge,
	}
	local network = ReplicatedStorage.Network
	lifetime:Connect(network.Combat.Impact.OnClientEvent, function(raw: unknown)
		if type(raw) ~= "table" then
			return
		end
		local payload = raw :: { [string]: unknown }
		local target = payload.targetCharacter
		local now = os.clock()
		if
			payload.blocked ~= false
			or typeof(target) ~= "Instance"
			or not target:IsA("Model")
			or not target:IsDescendantOf(workspace)
			or now - state.impactAt < 1.35
			or now - state.winAt < 2.7
		then
			return
		end
		state.impactAt = now
		state.impactPosition = target:GetPivot().Position
	end)
	lifetime:Connect(network.World.Spawned.OnClientEvent, function(verb: string, raw: unknown)
		if verb ~= "Claimed" or type(raw) ~= "table" then
			return
		end
		local now = os.clock()
		if now - state.winAt < 3.5 then
			return
		end
		state.winAt = now
		state.impactAt = -math.huge
		if state.attendance > 0 and state.victory.IsReady and not state.victory.IsPlaying then
			state.victory.TimePosition = 0
			state.victory:Play()
		end
	end)
	return state
end

function Reactions.scan(state: State, arena: Instance?, now: number)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local markers = arena and arena:FindFirstChild("Markers")
	local bounds = markers and markers:FindFirstChild("Bounds")
	state.attendance = 0
	if root and root:IsA("BasePart") and bounds and bounds:IsA("BasePart") then
		local distance = (root.Position - bounds.Position).Magnitude
		local edge = bounds.Size.X * 0.5
		state.attendance = math.clamp((edge + 65 - distance) / 65, 0, 1)
	end

	local runtime = workspace:FindFirstChild("Runtime")
	local models = runtime and runtime:FindFirstChild("Mythlings")
	local contested, overtime = false, false
	if models then
		for _, model in models:GetChildren() do
			if model:GetAttribute("CaptureReady") then
				contested = contested or model:GetAttribute("Contested") == true
				overtime = overtime or model:GetAttribute("State") == "OVERTIME"
			end
		end
	end
	state.contestSince = if contested then state.contestSince or now else nil
	local buildup = if state.contestSince then math.min((now - state.contestSince) / 6, 1) else 0
	state.pressure = if overtime then 0.72 elseif contested then 0.23 + buildup * 0.27 else 0
end

local function mix(player: AudioPlayer, volume: number, dt: number)
	local rate = if volume > player.Volume then 8 else 4
	local nextVolume = volume + (player.Volume - volume) * math.exp(-rate * dt)
	if nextVolume < 0.0005 and volume == 0 then
		player.Volume = 0
		if player.IsPlaying then
			player:Stop()
		end
	else
		player.Volume = nextVolume
		if player.Looping and not player.IsPlaying and player.IsReady then
			player:Play()
		end
	end
end

function Reactions.step(state: State, now: number, dt: number)
	local win = math.clamp((state.winAt + 3.2 - now) / 1.3, 0, 1)
	local hit = math.clamp((state.impactAt + 1.15 - now) / 0.85, 0, 1)
	local intensity = math.max(win, state.pressure)
	state.surge += (intensity - state.surge) * (1 - math.exp(-dt * 5))
	local level = state.attendance
	mix(state.murmur, level * 0.55 * (1 - intensity * 0.7), dt)
	local cheers = math.max(state.pressure, 0.57 * hit) * (1 - win * 0.85)
	mix(state.cheering, level * 0.13 * cheers, dt)
	mix(state.victory, level * 0.14, dt)
end

function Reactions.energy(state: State, position: Vector3, now: number): number
	-- A hit elicits a short response from a pocket of nearby seats.
	local age = now - state.impactAt
	if age < 1.3 then
		local distance = (position - state.impactPosition).Magnitude
		local ripple = math.clamp((age - distance / 800) * 5, 0, 1)
		local reach = math.clamp((205 - distance) / 95, 0, 1)
		return math.max(state.surge, ripple * reach * math.min(1, (1.3 - age) * 2))
	end
	return state.surge
end

return table.freeze(Reactions)
