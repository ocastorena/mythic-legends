--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CombatController/BladeTrail
-- Client-only ribbons use the mounted blade's authored guard and tip.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Trove = require(ReplicatedStorage.Packages.Trove)
local EquipmentSelection = require(script.Parent.EquipmentSelection)

local BladeTrail = {}
local IVORY = Color3.fromRGB(255, 255, 232)
local HONEY = Color3.fromRGB(255, 187, 58)
local TAPER = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.35, 0.82),
	NumberSequenceKeypoint.new(1, 0),
})

function BladeTrail.Bind(owner: Trove.Trove, weapon: Model): (boolean) -> ()
	local source = weapon:FindFirstChild("Trail", true)
	if not source or not source:IsA("Trail") then
		return function() end
	end
	local guard, tip = source.Attachment0, source.Attachment1
	if weapon:GetAttribute("EquipmentId") ~= "wooden_sword" or not guard or not tip then
		owner:Add(function()
			source.Enabled = false
		end)
		return function(enabled: boolean)
			source.Enabled = enabled
		end
	end

	local function ribbon(from: number, duration: number, opacity: number, endColor: Color3): Trail
		local inner = owner:Add(Instance.new("Attachment"))
		inner.Name = "SlashAnchor"
		inner.Position = guard.Position:Lerp(tip.Position, from)
		inner.Parent = guard.Parent

		local trail = owner:Add(Instance.new("Trail"))
		trail.Name = "WoodenSlash"
		trail.Enabled = false
		trail.Attachment0 = inner
		trail.Attachment1 = tip
		trail.MinLength = 0.04
		trail.Lifetime = duration
		trail.WidthScale = TAPER
		trail.Color = ColorSequence.new(IVORY, endColor)
		trail.LightEmission = 0.35
		trail.LightInfluence = 0
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1 - opacity),
			NumberSequenceKeypoint.new(0.4, 1 - opacity * 0.78),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.Parent = source.Parent
		return trail
	end

	local sweep = ribbon(0.18, 0.14, 0.68, HONEY)
	local edge = ribbon(0.915, 0.175, 1, IVORY)
	return function(enabled: boolean)
		sweep.Enabled = enabled
		edge.Enabled = enabled
	end
end

-- Local swings use the input controller's contact window. Observers only
-- replay the visual markers and never run blade queries or send hits.
function BladeTrail.WatchMarkers(
	swing: Trove.Trove,
	character: Model,
	track: AnimationTrack,
	selection: EquipmentSelection.Selection
)
	local setEnabled = BladeTrail.Bind(swing, selection.model)
	local function open()
		if
			character:GetAttribute("CombatReady") == true
			and EquipmentSelection.IsCurrent(character, selection)
		then
			setEnabled(true)
		end
	end
	local function close()
		setEnabled(false)
	end
	swing:Connect(track:GetMarkerReachedSignal("TrailStart"), open)
	swing:Connect(track:GetMarkerReachedSignal("HitStart"), open)
	swing:Connect(track:GetMarkerReachedSignal("HitEnd"), close)
	swing:Connect(track:GetMarkerReachedSignal("TrailEnd"), close)
	swing:Connect(track.Stopped, close)
	swing:Connect(character:GetAttributeChangedSignal("CombatReady"), close)
end

return table.freeze(BladeTrail)
