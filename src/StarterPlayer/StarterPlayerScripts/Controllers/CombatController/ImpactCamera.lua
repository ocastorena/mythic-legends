--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ImpactCamera
-- Add the impulse after the follow camera runs. Never rotate the player's view.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VRService = game:GetService("VRService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local CombatRuntime = require(ReplicatedStorage.Shared.Configurations.CombatRuntime)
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

function ImpactCamera.Bind(owner: Trove.Trove): (Cue, Vector3, boolean) -> ()
	local Motion = require(script.Parent.Parent.Parent.UI.Motion)
	local active = owner:Extend()
	local state: State = {}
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

	return function(cue: Cue, direction: Vector3, defender: boolean)
		local camera = workspace.CurrentCamera
		if not camera or not enabled(camera) then
			cancel()
			return
		end
		ImpactCamera.Play(state, cue, direction, defender)
		if running then
			return
		end
		running = true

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
			running = false
		end)
		local priority = Enum.RenderPriority.Camera.Value
		active:BindToRenderStep("MythicCombatRestore", priority - 1, restore)
		active:BindToRenderStep("MythicCombatImpact", priority + 1, function(dt: number)
			if
				not (state.kick or state.launch)
				or workspace.CurrentCamera ~= camera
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
			local scale = math.min(1, (distance - 1) / 5)
			base = view
			camera.CFrame = view * CFrame.new(offset * scale)
			applied = camera.CFrame
			if fov ~= 0 then
				local current = camera.FieldOfView
				baseFov = current
				camera.FieldOfView = math.clamp(current + fov * scale, 1, 120)
				appliedFov = camera.FieldOfView
			end
		end)
	end
end

return table.freeze(ImpactCamera)
