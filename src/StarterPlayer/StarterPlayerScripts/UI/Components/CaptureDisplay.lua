--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Components/CaptureDisplay
-- Each world timer owns a clock face. Only the focused clock needs arc geometry.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Types = require(ReplicatedStorage.Shared.Types)
local Motion = require(script.Parent.Parent.Motion)
local Theme = require(script.Parent.Parent.Theme)
local CaptureDisplay = {}

export type View = {
	SetTime: (string, boolean) -> (),
	Update: (Types.ClaimUpdate?, number) -> (),
	FadeOut: (Instance?) -> (),
	Destroy: () -> (),
}

local CLOCK_SIZE = UDim2.new(3.6, 10, 3.6, 10)
local FADE = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local RING_WIDTH = 0.08 -- fraction of the clock diameter
local INNER_DIAMETER = 1 - 2 * RING_WIDTH
local CENTER_DIAMETER = INNER_DIAMETER - 2 * RING_WIDTH
local FACE = Color3.fromHex("232832")
local TRACK = Color3.fromHex("424959")
local FILL_TIP = Color3.fromHex("c6ffdd")
local DRAIN_GREEN = Color3.fromHex("159c61")
local DRAIN_PULSE_SECONDS = 0.45
local GLOW_PERIOD_SECONDS = 1.25
local NEAR_CAPTURE_PERCENT = 90
local TIP_PERCENT = 3.5
local MASK = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.493, 0),
	NumberSequenceKeypoint.new(0.507, 1),
	NumberSequenceKeypoint.new(1, 1),
})

-- A clipped diamond gives a downward point without a font or uploaded icon.
function CaptureDisplay.CreateRivalMarker(playerGui: PlayerGui, head: BasePart): BillboardGui
	local marker = Instance.new("BillboardGui")
	marker.Name = "CaptureRivalMarker"
	marker.ResetOnSpawn = false
	marker.Adornee = head
	marker.LightInfluence = 0
	marker.Size = UDim2.fromOffset(22, 12)
	marker.StudsOffsetWorldSpace = Vector3.new(0, 2.1, 0)

	local function triangle(size: number, inset: number, color: Color3)
		local clip = Instance.new("Frame")
		clip.BackgroundTransparency = 1
		clip.Size = UDim2.new(1, 0, 1, -inset)
		clip.Position = UDim2.fromOffset(0, inset)
		clip.ClipsDescendants = true
		clip.Parent = marker
		local diamond = Instance.new("Frame")
		diamond.AnchorPoint = Vector2.new(0.5, 0.5)
		diamond.Position = UDim2.fromScale(0.5, 0)
		diamond.Size = UDim2.fromOffset(size, size)
		diamond.Rotation = 45
		diamond.BorderSizePixel = 0
		diamond.BackgroundColor3 = color
		diamond.Parent = clip
	end
	triangle(15, 0, Theme.ink.onRed)
	triangle(11, 1, Theme.accent.red)
	marker.Parent = playerGui
	return marker
end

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
local function half(track: Frame, left: boolean)
	local clip = Instance.new("Frame")
	clip.Name = if left then "Left" else "Right"
	clip.BackgroundTransparency = 1
	clip.Position = UDim2.fromScale(if left then 0 else 0.5, 0)
	clip.Size = UDim2.fromScale(0.5, 1)
	clip.ClipsDescendants = true
	clip.Parent = track
	local arc = circle(clip, "Arc", 1, TRACK, 1)
	arc.Size = UDim2.fromScale(2, 1)
	arc.Position = UDim2.fromScale(if left then 1 else 0, 0.5)
	local mask = Instance.new("UIGradient")
	mask.Transparency = MASK
	mask.Parent = arc
	local startAngle = if left then 180 else 0
	return function(angle: number, color: Color3)
		-- Hide empty halves completely so the soft edge cannot bleed across the seam.
		clip.Visible = angle > startAngle
		arc.BackgroundColor3 = color
		mask.Enabled = angle < startAngle + 180
		mask.Rotation = math.clamp(angle, startAngle, startAngle + 180)
	end
end

local function arcLayer(track: Frame)
	local right = half(track, false)
	local left = half(track, true)
	return function(progress: number, color: Color3)
		-- Never complete a ring speculatively. The server closes a won contest.
		local angle = math.clamp(progress, 0, 99) * 3.6
		right(angle, color)
		left(angle, color)
	end
end

local function playerRing(outer: Frame)
	local draw = arcLayer(outer)
	-- Paint green over the earned arc, leaving a short mint tip inside its end.
	local body = Instance.new("Frame")
	body.Name = "FillBody"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundTransparency = 1
	body.ZIndex = 2
	body.Parent = outer
	local drawBody = arcLayer(body)
	local previousMode: Types.ClaimMode? = nil
	local drainStarted = -math.huge
	local glowStarted: number? = nil
	local lastSample: number? = nil
	local reduced = false

	return function(sample: Types.ClaimUpdate, progress: number, now: number)
		if sample.sampledAt ~= lastSample then
			reduced = Motion.IsReduced()
			lastSample = sample.sampledAt
		end
		-- Start once on exit, independent of subsequent server corrections.
		if sample.mode == "Draining" and previousMode == "Filling" then
			drainStarted = now
		end
		previousMode = sample.mode
		body.Visible = sample.mode == "Filling"
		if sample.mode == "Filling" then
			local green = Theme.accent.green
			if progress >= NEAR_CAPTURE_PERCENT then
				local start = glowStarted or now
				glowStarted = start
				local phase = (now - start) / GLOW_PERIOD_SECONDS
				local glow = if reduced then 0.3 else 0.25 * (1 - math.cos(2 * math.pi * phase))
				green = green:Lerp(FILL_TIP, glow)
			else
				glowStarted = nil
			end
			draw(progress, FILL_TIP)
			drawBody(progress - math.min(TIP_PERCENT, progress * 0.35), green)
		else
			glowStarted = nil
			local age = (now - drainStarted) / DRAIN_PULSE_SECONDS
			local pulse = if reduced or age >= 1 then 0 else 0.7 * math.sin(math.pi * age)
			draw(progress, DRAIN_GREEN:Lerp(FILL_TIP, pulse))
		end
	end
end

local function addRings(dial: Frame)
	local outer = circle(dial, "PlayerRing", 1, TRACK, 2)
	local playerProgress = playerRing(outer)
	local inner = circle(dial, "RivalRing", INNER_DIAMETER, TRACK, 3)
	local rivalProgress = arcLayer(inner)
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
			local progress = sample.progress + (if sample.mode == "Filling" then gained else -lost)
			playerProgress(sample, if full.Visible then 0 else math.clamp(progress, 0, 99), now)
			if inner.Visible then
				rivalProgress(other, Theme.accent.red)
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
	local fades: { Tween } = {}

	local function fade(target: Instance, goals: { [string]: number })
		local tween = TweenService:Create(target, FADE, goals)
		table.insert(fades, tween)
		tween:Play()
	end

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
		FadeOut = function(zone: Instance?)
			fade(clock, { TextTransparency = 1 })
			fade(dial, { BackgroundTransparency = 1 })
			local surface = zone and zone:FindFirstChild("RingSurface")
			local ring = surface and surface:FindFirstChild("Ring")
			local stroke = ring and ring:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = Theme.accent.gold
				fade(stroke, { Transparency = 1 })
			end
		end,
		Destroy = function()
			for _, tween in fades do
				tween:Destroy()
			end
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
