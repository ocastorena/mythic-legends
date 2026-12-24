--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Components/ShieldRing
-- Each solid segment represents one usable block. A thinner arc fills the next segment.

local Theme = require(script.Parent.Parent.Theme)
local ShieldRing = {}

local WIDTH = 6
ShieldRing.Width = WIDTH
local TRACK = Theme.surface.cell.color
local MASK = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.495, 0),
	NumberSequenceKeypoint.new(0.505, 1),
	NumberSequenceKeypoint.new(1, 1),
})

local function layer(parent: Instance, name: string, order: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.ZIndex = order
	frame.Parent = parent
	return frame
end

-- Clip two strokes into semicircles. The masks turn clockwise from twelve
-- o'clock without obscuring the touch sheet's translucent center.
local function half(parent: Frame, left: boolean, thickness: number)
	local clip = layer(parent, if left then "Left" else "Right", 1)
	clip.Position = UDim2.fromScale(if left then 0 else 0.5, 0)
	clip.Size = UDim2.fromScale(0.5, 1)
	clip.ClipsDescendants = true
	local arc = layer(clip, "Arc", 1)
	local inset = WIDTH + thickness
	arc.AnchorPoint = Vector2.new(0.5, 0.5)
	arc.Position = UDim2.fromScale(if left then 1 else 0, 0.5)
	arc.Size = UDim2.new(2, -inset, 1, -inset)
	Theme.Pill(arc)
	local stroke = Theme.Ring(arc, Theme.accent.cyan, thickness)
	local mask = Instance.new("UIGradient")
	mask.Transparency = MASK
	mask.Parent = stroke
	local start = if left then 180 else 0
	return function(angle: number, color: Color3)
		clip.Visible = angle > start
		mask.Enabled = angle < start + 180
		mask.Rotation = math.clamp(angle, start, start + 180)
		stroke.Color = color
	end
end

local function sweep(parent: Frame, name: string, order: number, thickness: number)
	local holder = layer(parent, name, order)
	local right, left = half(holder, false, thickness), half(holder, true, thickness)
	return function(angle: number, color: Color3)
		right(angle, color)
		left(angle, color)
	end
end

local function divide(holder: Frame, capacity: number)
	holder:ClearAllChildren()
	for i = 0, capacity - 1 do
		local angle = i * 2 * math.pi / capacity
		local x, y = math.sin(angle) / 2, -math.cos(angle) / 2
		local seam = Instance.new("Frame")
		seam.Name = "Divider"
		seam.BackgroundColor3 = TRACK
		seam.BorderSizePixel = 0
		seam.AnchorPoint = Vector2.new(0.5, 0.5)
		seam.Size = UDim2.fromOffset(3, WIDTH)
		seam.Position = UDim2.new(0.5 + x, -x * WIDTH, 0.5 + y, -y * WIDTH)
		seam.Rotation = math.deg(angle)
		seam.Parent = holder
	end
end

function ShieldRing.Mount(button: ImageButton)
	local ring = layer(button, "StrengthRing", 3)
	local track = layer(ring, "Track", 1)
	track.Position = UDim2.fromOffset(WIDTH, WIDTH)
	track.Size = UDim2.new(1, -2 * WIDTH, 1, -2 * WIDTH)
	Theme.Pill(track)
	Theme.Ring(track, TRACK, WIDTH)
	local recovery = sweep(ring, "Recovery", 2, 2)
	local ready = sweep(ring, "Ready", 3, 4)
	local seams = layer(ring, "Dividers", 4)
	local previousCapacity, previousStrength = 0, 0
	ring.Visible = false
	return function(strength: number, capacity: number, tint: Color3?)
		if capacity == previousCapacity and strength == previousStrength then
			return
		end
		ring.Visible = capacity > 0
		if capacity ~= previousCapacity then
			divide(seams, capacity)
		end
		if capacity > 0 then
			local charges = math.floor(strength)
			recovery(360 * strength / capacity, Color3.new(1, 1, 1))
			if charges ~= math.floor(previousStrength) or capacity ~= previousCapacity then
				ready(360 * charges / capacity, tint or Theme.accent.cyan)
			end
		end
		previousCapacity, previousStrength = capacity, strength
	end
end

return table.freeze(ShieldRing)
