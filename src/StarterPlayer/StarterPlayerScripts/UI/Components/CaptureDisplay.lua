--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Components/CaptureDisplay
-- The timer's unclipped billboard provides the world anchor and distance scaling.
-- Its label, size and offsets stay under the original timer's control.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(script.Parent.Parent.Theme)

local CaptureDisplay = {}
export type View = {
	Update: (Types.ClaimUpdate, number, boolean) -> (),
	Destroy: () -> (),
}

local function rounded(parent: Frame)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = parent
end

local function text(parent: Frame, name: string, content: string): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = content
	label.TextScaled = true
	label.TextColor3 = Theme.textColors.strong
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Thickness = 1.6
	stroke.Parent = label
	label.Parent = parent
	return label
end

local function meter(parent: Frame, name: string, color: Color3, thickness: number)
	local row = Instance.new("Frame")
	row.Name = name
	row.Size = UDim2.fromScale(1, 0.44)
	row.BackgroundTransparency = 1
	row.Parent = parent

	local title = text(row, "Title", name)
	title.Size = UDim2.fromScale(0.18, 1)
	title.TextXAlignment = Enum.TextXAlignment.Right
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.AnchorPoint = Vector2.new(0.5, 0.5)
	track.Position = UDim2.fromScale(0.5, 0.5)
	track.Size = UDim2.fromScale(0.58, thickness)
	track.BackgroundColor3 = Color3.fromHex("34343c")
	track.BorderSizePixel = 0
	track.Parent = row
	rounded(track)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Thickness = 1.8
	stroke.Parent = track
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = track
	rounded(fill)
	local value = text(row, "Percent", "")
	value.TextXAlignment = Enum.TextXAlignment.Left
	value.Position = UDim2.fromScale(0.82, 0)
	value.Size = UDim2.fromScale(0.18, 1)

	local function update(progress: number)
		-- Interpolation cannot declare a winner ahead of the server.
		local percent = math.clamp(progress, 0, 99)
		fill.Size = UDim2.fromScale(percent / 100, 1)
		value.Text = `{math.round(percent)}%`
	end
	return row, update
end

function CaptureDisplay.Mount(timer: BillboardGui): View
	local bars = Instance.new("Frame")
	bars.Name = "CaptureProgress"
	bars.BackgroundTransparency = 1
	bars.AnchorPoint = Vector2.new(0.5, 1)
	bars.Position = UDim2.new(0.5, 0, 0, -5)
	bars.Size = UDim2.fromScale(2.5, 1.35)
	local bounds = Instance.new("UISizeConstraint")
	bounds.MinSize = Vector2.new(154, 32)
	bounds.MaxSize = Vector2.new(248, 48)
	bounds.Parent = bars
	bars.Parent = timer

	local you, showYou = meter(bars, "You", Theme.accent.green, 0.68)
	local rival, showRival = meter(bars, "Rival", Color3.fromHex("ffa348"), 0.46)
	rival.Position = UDim2.fromScale(0, 0.56)
	local full = text(bars, "Full", "Inventory full")
	full.TextColor3 = Theme.accent.gold
	full.Size = you.Size
	local hint = text(bars, "OvertimeHint", "Ends on capture or an empty ring")
	hint.Size = UDim2.fromScale(1, 0.38)
	hint.Position = UDim2.fromScale(0, -0.48)

	local function update(sample: Types.ClaimUpdate, now: number, overtime: boolean)
		local elapsed = math.max(0, now - sample.sampledAt)
		local gained = elapsed * (sample.fillRate or 0)
		local lost = elapsed * (sample.drainRate or 0)
		local other = (sample.rivalProgress or 0) + (if sample.rivalInside then gained else -lost)
		local contested = sample.rivalUserId ~= nil and other > 0
		local first = if contested then UDim2.fromScale(0, 0) else rival.Position
		you.Position = first
		full.Position = first
		full.Visible = sample.mode == "Full"
		you.Visible = not full.Visible
		hint.Visible = overtime
		rival.Visible = contested
		if you.Visible then
			showYou(sample.progress + (if sample.mode == "Filling" then gained else -lost))
		end
		if contested then
			showRival(other)
		end
	end
	return {
		Update = update,
		Destroy = function()
			bars:Destroy()
		end,
	}
end

return table.freeze(CaptureDisplay)
