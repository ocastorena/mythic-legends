--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ImmunityFeedback
-- A shared deadline keeps the pulse and fade in phase even on late observers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local tuning = require(ReplicatedStorage.Shared.Configurations.CombatRuntime).immunityFeedback

local ImmunityFeedback = {}

function ImmunityFeedback.Opacity(remaining: number, reduced: boolean): number
	local fade = math.clamp(remaining / tuning.fadeSeconds, 0, 1)
	local pulse = if reduced then 0 else math.cos(2 * math.pi * remaining / tuning.pulseSeconds)
	return (0.69 + 0.23 * pulse) * fade
end

function ImmunityFeedback.Bind(owner: Trove.Trove, character: Model)
	local Motion = require(script.Parent.Parent.Parent.UI.Motion)
	-- Keep one outline per avatar so the pose can take it over even before
	-- the deadline replicates. Idle avatars do no per-frame work.
	local outline = owner:Add(Instance.new("Highlight"))
	outline.Name = "KnockbackImmunity"
	outline.Enabled = false
	outline.Adornee = character
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.OutlineColor = Color3.fromRGB(245, 248, 255)
	outline.FillColor = Color3.fromRGB(202, 198, 255)
	outline.Parent = character

	local active = owner:Extend()
	local function refresh()
		active:Clean()
		outline.Enabled = false
		local deadline = character:GetAttribute("KnockbackImmuneUntil")
		if type(deadline) ~= "number" or deadline <= workspace:GetServerTimeNow() then
			return
		end
		local reduced = Motion.IsReduced()
		local function draw()
			local opacity =
				ImmunityFeedback.Opacity(deadline - workspace:GetServerTimeNow(), reduced)
			if opacity <= 0 then
				outline.Enabled = false
				active:Clean()
				return
			end
			-- Let the confirmed gold strike or blue Shield flash read first.
			outline.Enabled = not character:FindFirstChild("CombatHitFlash")
				and not character:FindFirstChild("ShieldImpactFlash")
			outline.OutlineTransparency = 1 - opacity
			outline.FillTransparency = 1 - 0.11 * opacity
		end
		-- Background clients may render much less often than they simulate.
		-- Retire the rim on the same clock used for blade eligibility.
		active:Connect(RunService.PreAnimation, draw)
		draw()
	end
	owner:Connect(character:GetAttributeChangedSignal("KnockbackImmuneUntil"), refresh)
	refresh()
end

return table.freeze(ImmunityFeedback)
