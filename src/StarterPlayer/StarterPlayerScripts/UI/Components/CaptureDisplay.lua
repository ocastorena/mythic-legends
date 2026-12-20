--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Components/CaptureDisplay
-- Each world timer owns a clock face. Only the focused clock needs arc geometry.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(script.Parent.Parent.Theme)
local CaptureDisplay = {}

export type View = {
	SetTime: (string, boolean) -> (),
	Update: (Types.ClaimUpdate?, number) -> (),
	Destroy: () -> (),
}

local CLOCK_SIZE = UDim2.new(3.6, 10, 3.6, 10)
local RING_WIDTH = 0.08 -- fraction of the clock diameter
local INNER_DIAMETER = 1 - 2 * RING_WIDTH
local CENTER_DIAMETER = INNER_DIAMETER - 2 * RING_WIDTH
local FACE = Color3.fromHex("232832")
local TRACK = Color3.fromHex("424959")
local MASK = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.493, 0),
	NumberSequenceKeypoint.new(0.507, 1),
	NumberSequenceKeypoint.new(1, 1),
})

local function circle(parent: Instance, name: string, size: number, color: Color3, layer: number)
	local disc = Instance.new("Frame")
	disc.Name = name
	disc.BackgroundColor3 = color
	disc.BorderSizePixel = 0
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromScale(size, size)
	disc.ZIndex = layer
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = disc
	disc.Parent = parent
	return disc
end

-- Clip each rotating mask to its half of the clock. The right half fills first,
-- then the left, so both meters run clockwise from twelve o'clock.
local function half(track: Frame, color: Color3, left: boolean)
	local clip = Instance.new("Frame")
	clip.Name = if left then "Left" else "Right"
	clip.BackgroundTransparency = 1
	clip.Position = UDim2.fromScale(if left then 0 else 0.5, 0)
	clip.Size = UDim2.fromScale(0.5, 1)
	clip.ClipsDescendants = true
	clip.Parent = track
	local arc = circle(clip, "Arc", 1, color, 1)
	arc.Size = UDim2.fromScale(2, 1)
	arc.Position = UDim2.fromScale(if left then 1 else 0, 0.5)
	local mask = Instance.new("UIGradient")
	mask.Transparency = MASK
	mask.Parent = arc
	local startAngle = if left then 180 else 0
	return function(angle: number)
		-- Hide empty halves completely so the soft edge cannot bleed across the seam.
		clip.Visible = angle > startAngle
		mask.Enabled = angle < startAngle + 180
		mask.Rotation = math.clamp(angle, startAngle, startAngle + 180)
	end
end

local function ring(parent: Frame, name: string, size: number, color: Color3, layer: number)
	local track = circle(parent, name, size, TRACK, layer)
	local right = half(track, color, false)
	local left = half(track, color, true)
	return track,
		function(progress: number)
			-- Never complete a ring speculatively. The server closes a won contest.
			local angle = math.clamp(progress, 0, 99) * 3.6
			right(angle)
			left(angle)
		end
end

local function addRings(dial: Frame)
	local outer, playerProgress = ring(dial, "PlayerRing", 1, Theme.accent.green, 2)
	local inner, rivalProgress = ring(dial, "RivalRing", INNER_DIAMETER, Theme.accent.red, 3)
	local face = circle(dial, "Center", CENTER_DIAMETER, FACE, 4)
	local full = Instance.new("TextLabel")
	full.Name = "Full"
	full.Text = "Inventory full"
	full.BackgroundTransparency = 1
	full.TextScaled = true
	full.Font = Enum.Font.FredokaOne
	full.TextColor3 = Theme.accent.gold
	full.Size = UDim2.fromScale(0.48, 0.13)
	full.Position = UDim2.fromScale(0.26, 0.57)
	full.ZIndex = 6
	full.Parent = dial

	return {
		Draw = function(sample: Types.ClaimUpdate, now: number)
			local elapsed = math.max(0, now - sample.sampledAt)
			local gained = elapsed * (sample.fillRate or 0)
			local lost = elapsed * (sample.drainRate or 0)
			local other = (sample.rivalProgress or 0)
				+ (if sample.rivalInside then gained else -lost)
			inner.Visible = sample.rivalUserId ~= nil and other > 0
			full.Visible = sample.mode == "Full"
			playerProgress(
				if full.Visible
					then 0
					else sample.progress + (if sample.mode == "Filling" then gained else -lost)
			)
			if inner.Visible then
				rivalProgress(other)
			end
			local diameter = if inner.Visible then CENTER_DIAMETER else INNER_DIAMETER
			face.Size = UDim2.fromScale(diameter, diameter)
		end,
		Destroy = function()
			outer:Destroy()
			inner:Destroy()
			face:Destroy()
			full:Destroy()
		end,
	}
end

function CaptureDisplay.Mount(timer: BillboardGui, template: TextLabel): View
	local originalSize = timer.Size
	local originalVisible = template.Visible
	template.Visible = false
	timer.Size = CLOCK_SIZE
	local dial = circle(timer, "CaptureDial", 1, FACE, 1)
	local bounds = Instance.new("UISizeConstraint")
	bounds.MinSize = Vector2.one * 26
	bounds.MaxSize = Vector2.one * 64
	bounds.Parent = dial
	local clock = Instance.new("TextLabel")
	clock.Name = "Countdown"
	clock.FontFace = template.FontFace
	clock.BackgroundTransparency = 1
	clock.TextScaled = true
	clock.AnchorPoint = Vector2.new(0.5, 0.5)
	clock.Position = UDim2.fromScale(0.5, 0.5)
	-- Reserve room for both rings even before a contest starts.
	clock.Size = UDim2.fromScale(0.6, 0.4)
	clock.ZIndex = 6
	clock.Parent = dial
	local rings: typeof(addRings(dial))? = nil

	local function update(sample: Types.ClaimUpdate?, now: number)
		if sample then
			local current = rings or addRings(dial)
			rings = current
			clock.Position = UDim2.fromScale(0.5, if sample.mode == "Full" then 0.43 else 0.5)
			current.Draw(sample, now)
		elseif rings then
			rings.Destroy()
			rings = nil
			clock.Position = UDim2.fromScale(0.5, 0.5)
		end
	end

	return {
		SetTime = function(value: string, overtime: boolean)
			clock.Text = value
			clock.TextColor3 = if overtime then Theme.accent.gold else template.TextColor3
		end,
		Update = update,
		Destroy = function()
			dial:Destroy()
			if timer.Size == CLOCK_SIZE then
				timer.Size = originalSize
			end
			if not template.Visible then
				template.Visible = originalVisible
			end
		end,
	}
end

return table.freeze(CaptureDisplay)
