--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ImpactCamera
-- Add the impulse after the follow camera runs. Never rotate the player's view.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VRService = game:GetService("VRService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local CombatRuntime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
local CombatFraming = require(script.Parent.CombatFraming)
local tuning = CombatRuntime.impactCamera

local ImpactCamera = {}

type Cue = CombatRuntime.CameraKick | "launch"
type Kick = {
	profile: typeof(tuning.kicks.hit),
	direction: Vector3,
	age: number,
}
type Launch = { direction: Vector3, defender: boolean, age: number }
export type State = { kick: Kick?, launch: Launch? }

-- Multiple confirmations can arrive in one frame. Keep the strongest impact
-- and open the view once, even if several targets take off at different times.
function ImpactCamera.Play(state: State, cue: Cue, direction: Vector3, defender: boolean)
	if cue == "launch" then
		if not state.launch or (defender and not state.launch.defender) then
			state.launch = { direction = direction, defender = defender, age = 0 }
		end
		return
	end
	local profile = tuning.kicks[cue]
	if not state.kick or profile.kickStuds > state.kick.profile.kickStuds then
		state.kick = {
			profile = profile,
			direction = if cue == "land" then Vector3.zero else direction,
			age = 0,
		}
	end
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

function ImpactCamera.Step(state: State, view: CFrame, dt: number): (Vector3, number)
	local offset = Vector3.zero
	local fov = 0
	local kick = state.kick
	if kick then
		local profile = kick.profile
		local t = kick.age / profile.durationSeconds
		local side = view.RightVector:Dot(kick.direction)
		local recoil = math.cos(2 * math.pi * t) * (1 - t) ^ 2
		-- A straight-on strike still dips the frame. A landing is purely vertical.
		offset = Vector3.new(-side, if kick.direction == Vector3.zero then -1 else -0.55, 0)
			* (profile.kickStuds * recoil)
		fov = -profile.zoomDegrees * (1 - smooth(t))
		kick.age += dt
		if kick.age >= profile.durationSeconds then
			state.kick = nil
		end
	end

	local launch = state.launch
	if launch then
		local profile = tuning.launch
		local rise = profile.riseSeconds
		local weight = if launch.age < rise
			then smooth(launch.age / rise)
			else 1 - smooth((launch.age - rise) / (profile.durationSeconds - rise))
		-- Lead a departing opponent. The defender's own follow camera is
		-- already moving with them, so let the frame trail them slightly.
		local side = view.RightVector:Dot(launch.direction)
		if launch.defender then
			weight *= profile.defenderScale
			side = -side
		end
		offset += Vector3.new(side * profile.leadStuds, profile.liftStuds, 0) * weight
		fov += profile.widenDegrees * weight
		launch.age += dt
		if launch.age >= profile.durationSeconds then
			state.launch = nil
		end
	end
	return offset, fov
end

local function scenery(): RaycastParams
	local params = RaycastParams.new()
	local characters = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	params.FilterDescendantsInstances = characters
	params.RespectCanCollide = true
	params.IgnoreWater = true
	return params
end

local function clearance(camera: Camera, offset: Vector3, params: RaycastParams): number
	if offset.Magnitude < 0.001 then
		return 1
	end
	local view = camera.CFrame
	local motion = view:VectorToWorldSpace(offset)
	local hit = workspace:Spherecast(view.Position, tuning.framing.clearanceStuds, motion, params)
	local limit = if hit then hit.Distance / motion.Magnitude else 1
	-- A sideways move past a corner can hide the player even on a clear path.
	local focus = camera.Focus.Position
	local function obstructed(fraction: number): boolean
		return workspace:Raycast(focus, view.Position + motion * fraction - focus, params) ~= nil
	end
	if not obstructed(limit) then
		return limit
	end
	local safe = 0
	for _ = 1, 4 do
		local mid = (safe + limit) * 0.5
		if obstructed(mid) then
			limit = mid
		else
			safe = mid
		end
	end
	return safe
end

function ImpactCamera.Bind(owner: Trove.Trove): (Cue, Vector3, boolean, Model?) -> ()
	local Motion = require(script.Parent.Parent.Parent.UI.Motion)
	local active = owner:Extend()
	local state: State = {}
	local frame: CombatFraming.State? = nil
	local running = false
	local function cancel()
		active:Clean()
	end
	owner:Connect(Players.LocalPlayer.CharacterRemoving, cancel)
	owner:Connect(workspace:GetPropertyChangedSignal("CurrentCamera"), cancel)

	local function enabled(camera: Camera): boolean
		return camera.CameraType ~= Enum.CameraType.Scriptable
			and not VRService.VREnabled
			and not Motion.IsReduced()
	end

	return function(cue: Cue, direction: Vector3, defender: boolean, opponent: Model?)
		local camera = workspace.CurrentCamera
		local character = Players.LocalPlayer.Character
		if not camera or not character or not enabled(camera) then
			cancel()
			return
		end
		ImpactCamera.Play(state, cue, direction, defender)
		if opponent then
			local current = frame or CombatFraming.new()
			CombatFraming.Contact(current, opponent, cue == "block" or cue == "exhausted", defender)
			frame = current
		end
		if running then
			return
		end
		running = true
		local params = scenery()
		local available = 1
		local startDistance = (camera.Focus.Position - camera.CFrame.Position).Magnitude

		local base: CFrame? = nil
		local applied: CFrame? = nil
		local baseFov: number? = nil
		local appliedFov: number? = nil
		local function restore()
			-- Respect an independent write to either property, including on teardown.
			if base and camera.CFrame == applied then
				camera.CFrame = base
			end
			if baseFov and camera.FieldOfView == appliedFov then
				camera.FieldOfView = baseFov
			end
			base, applied, baseFov, appliedFov = nil, nil, nil, nil
		end
		active:Add(function()
			restore()
			table.clear(state)
			frame = nil
			running = false
		end)
		local priority = Enum.RenderPriority.Camera.Value
		active:BindToRenderStep("MythicCombatRestore", priority - 1, restore)
		active:BindToRenderStep("MythicCombatImpact", priority + 1, function(dt: number)
			if
				not (state.kick or state.launch or frame)
				or workspace.CurrentCamera ~= camera
				or Players.LocalPlayer.Character ~= character
				or not camera.CameraSubject
				or not camera.CameraSubject:IsDescendantOf(character)
				or not enabled(camera)
			then
				cancel()
				return
			end
			local view = camera.CFrame
			local distance = (camera.Focus.Position - view.Position).Magnitude
			if distance <= 1 then
				cancel()
				return
			end
			local offset, fov = ImpactCamera.Step(state, view, dt)
			local current = frame
			if current then
				local pan, widen = CombatFraming.Step(current, character, camera, dt)
				offset += pan
				fov = math.min(tuning.framing.maxWidenDegrees, fov + widen)
				if current.age >= current.hold + tuning.framing.returnSeconds then
					frame = nil
				end
			end
			-- Yield to zooming in. Do not replace the distance the player just
			-- removed with an equal pullback to keep the opponent on screen.
			local scale = math.min(1, (distance - 1) / math.max(5, startDistance - 1))
			-- Stop before scenery immediately, ease out again when it clears.
			local free = clearance(camera, offset * scale, params)
			available = math.min(free, available + dt / tuning.framing.obstructionRecoverySeconds)
			base = view
			camera.CFrame = view * CFrame.new(offset * (scale * available))
			applied = camera.CFrame
			if fov ~= 0 then
				baseFov = camera.FieldOfView
				camera.FieldOfView = math.clamp(baseFov + fov * scale, 1, 120)
				appliedFov = camera.FieldOfView
			end
		end)
	end
end

return table.freeze(ImpactCamera)
