--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ImpactCamera
-- One local impulse at a time. Restore only the camera sample this controller wrote.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Trove = require(game:GetService("ReplicatedStorage").Packages.Trove)
local Motion = require(script.Parent.Parent.Parent.UI.Motion)

local ImpactCamera = {}

local BEFORE = "MythicCombatRestore"
local AFTER = "MythicCombatImpact"

function ImpactCamera.Bind(owner: Trove.Trove): (number, number) -> ()
	local active = owner:Extend()
	local player = Players.LocalPlayer
	owner:Connect(player.CharacterRemoving, function()
		active:Clean()
	end)
	return function(strength: number, duration: number)
		active:Clean()
		local camera = workspace.CurrentCamera
		if
			not camera
			or camera.CameraType == Enum.CameraType.Scriptable
			or Motion.IsReduced()
			or game:GetService("VRService").VREnabled
		then
			return
		end
		local base: CFrame? = nil
		local applied: CFrame? = nil
		local function restore()
			if base and camera.CFrame == applied then
				camera.CFrame = base
			end
			base, applied = nil, nil
		end
		local elapsed = 0
		active:Add(function()
			RunService:UnbindFromRenderStep(BEFORE)
			RunService:UnbindFromRenderStep(AFTER)
			restore()
		end)
		RunService:BindToRenderStep(BEFORE, Enum.RenderPriority.Camera.Value - 1, restore)
		RunService:BindToRenderStep(
			AFTER,
			Enum.RenderPriority.Camera.Value + 1,
			function(dt: number)
				if
					workspace.CurrentCamera ~= camera
					or camera.CameraType == Enum.CameraType.Scriptable
					or elapsed >= duration
					or Motion.IsReduced()
				then
					active:Clean()
					return
				end
				local t = elapsed / duration
				local push = strength * (1 - t) ^ 2
				local phase = t * math.pi * 3
				local offset = Vector3.new(
					math.sin(phase) * 0.36,
					-math.cos(phase),
					math.cos(phase) * 0.45
				) * push
				base = camera.CFrame
				camera.CFrame = camera.CFrame * CFrame.new(offset)
				applied = camera.CFrame
				elapsed += dt
			end
		)
	end
end

return table.freeze(ImpactCamera)
