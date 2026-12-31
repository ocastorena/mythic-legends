--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Components/GuideMarker

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Fusion = require(game:GetService("ReplicatedStorage").Packages.Fusion)
local Controllers = script.Parent.Parent.Parent.Controllers
local ClaimController = require(Controllers.ClaimController)
local GuideNavigation = require(Controllers.GuideNavigation)
local GuideObjective = require(Controllers.GuideObjective)
local GuidePlacement = require(script.Parent.GuidePlacement)
local Motion = require(script.Parent.Parent.Motion)
local Theme = require(script.Parent.Parent.Theme)
local Primitives = require(script.Parent.Panel.Primitives)

local GuideMarker = {}
local gap = Vector2.new(8, 8)
local size = Vector2.new(146, 46)

local function createBadge(gui: ScreenGui)
	local badge = Primitives.NewFrame("Waypoint", gui)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Size = UDim2.fromOffset(size.X, size.Y)
	badge.Visible = false
	Theme.Paint(badge, Theme.surface.panel)
	Theme.Corner(badge, Theme.radius.card)

	local pointer = Primitives.NewFrame("Direction", badge)
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.Position = UDim2.new(0, 19, 0.5, 0)
	pointer.Size = UDim2.fromOffset(20, 20)
	local function stroke(
		parent: Frame,
		x: number,
		y: number,
		width: number,
		height: number,
		angle: number
	)
		local bar = Primitives.NewFrame("Gold", parent)
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromOffset(x, y)
		bar.Size = UDim2.fromOffset(width, height)
		bar.Rotation = angle
		bar.BackgroundTransparency = 0
		bar.BackgroundColor3 = Theme.accent.gold
		Theme.Corner(bar, 2)
		return bar
	end
	local diamond = stroke(pointer, 10, 10, 12, 12, 45)
	local arrow = Primitives.NewFrame("Arrow", pointer)
	arrow.Size = UDim2.fromScale(1, 1)
	stroke(arrow, 6.5, 7, 13, 4, -45)
	stroke(arrow, 13.5, 7, 13, 4, 45)
	stroke(arrow, 10, 11, 4, 16, 0)

	local name = Primitives.NewLabel("Destination", badge)
	name.Position = UDim2.fromOffset(36, 5)
	name.Size = UDim2.new(1, -44, 0, 18)
	name.TextScaled = true
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MaxTextSize = 14
	constraint.Parent = name
	local icon = Instance.new("ImageLabel")
	icon.Name = "Element"
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromOffset(36, 24)
	icon.Size = UDim2.fromOffset(16, 16)
	icon.Parent = badge
	local distance = Primitives.NewLabel("Distance", badge)
	distance.FontFace = Theme.font.bold
	distance.TextColor3 = Theme.textColors.muted
	distance.TextTransparency = Theme.textColors.mutedTransparency
	distance.TextSize = 12
	distance.Size = UDim2.fromOffset(82, 16)

	local function label(target: GuideNavigation.Marker)
		name.Text = target.name
		local visual = Theme.Element(target.element)
		icon.Visible = visual ~= nil
		icon.Image = if visual then visual.image else ""
		distance.Position = UDim2.fromOffset(if visual then 56 else 36, 24)
	end
	local function place(point: Vector2, rotation: number?, studs: number)
		distance.Text = if studs == 1 then "1 stud" else `{studs} studs`
		diamond.Visible = rotation == nil
		arrow.Visible = rotation ~= nil
		pointer.Rotation = rotation or 0
		badge.Position = UDim2.fromOffset(point.X, point.Y)
		badge.Visible = true
	end
	return badge, label, place
end

local function reserveControls(obstacles: { Rect }, gui: ScreenGui, card: Frame)
	table.clear(obstacles)
	local function reserve(control: Instance?)
		if control and control:IsA("GuiObject") and control.Visible then
			local low = control.AbsolutePosition - gui.AbsolutePosition
			table.insert(obstacles, Rect.new(low - gap, low + control.AbsoluteSize + gap))
		end
	end
	reserve(card)
	local parent = gui.Parent
	local hotbar = parent and parent:FindFirstChild("HotbarGui")
	if hotbar and hotbar:IsA("ScreenGui") and hotbar.Enabled then
		reserve(hotbar:FindFirstChild("Tray"))
	end
	if parent and UserInputService.TouchEnabled then
		local touch = parent:FindFirstChild("TouchGui")
		local controls = touch and touch:FindFirstChild("TouchControlFrame")
		reserve(controls and controls:FindFirstChild("JumpButton"))
		local combat = parent:FindFirstChild("CombatActionGui")
		local actions = combat and combat:FindFirstChild("CombatActions")
		if actions and actions:IsA("Frame") and actions.Visible then
			reserve(actions:FindFirstChild("SecondaryShieldButton"))
		end
		-- The dynamic thumbstick can spawn anywhere in the lower left.
		local canvas = gui.AbsoluteSize
		table.insert(
			obstacles,
			Rect.new(
				0,
				canvas.Y - math.min(180, canvas.Y * 0.42),
				math.min(200, canvas.X * 0.4),
				canvas.Y
			)
		)
	end
end

local function project(
	camera: Camera,
	target: GuideNavigation.Marker,
	origin: Vector2,
	reduced: boolean
): (Vector3, Rect?)
	local offset = Vector3.new(origin.X, origin.Y, 0)
	local point = camera:WorldToScreenPoint(target.position) - offset
	if point.Z <= 0 then
		return point, nil
	end
	local lift = size.Y / 2 + 12
	local subject: Rect? = nil
	local timer = target.timer
	local adornee = timer and timer.Adornee
	local dial = timer and timer:FindFirstChild("CaptureDial")
	if
		timer
		and timer.Enabled
		and adornee
		and adornee:IsA("BasePart")
		and dial
		and dial:IsA("Frame")
	then
		-- Keep the full space from the rendered clock down to the Mythling's feet clear.
		-- Billboard offsets use the part center and can differ from its animation pivot.
		local feet = Vector2.new(point.X, point.Y)
		local anchor = adornee.Position
			+ timer.StudsOffsetWorldSpace
			+ camera.CFrame:VectorToWorldSpace(timer.StudsOffset)
		point = camera:WorldToScreenPoint(anchor) - offset
		local center = Vector2.new(point.X, point.Y)
		local half = dial.AbsoluteSize / 2
		subject = Rect.new(center:Min(feet) - half, center:Max(feet) + half)
		lift += half.Y
	end
	local bob = if reduced then 0 else math.sin(os.clock() * 2.5) * 2
	return point - Vector3.yAxis * (lift + bob), subject
end

function GuideMarker.Mount(
	scope: Fusion.Scope<typeof(Fusion)>,
	gui: ScreenGui,
	card: Frame
): (GuideObjective.Destination?) -> ()
	local badge, label, place = createBadge(gui)
	local obstacles: { Rect } = {}
	local destination: GuideObjective.Destination? = nil
	local target: GuideNavigation.Marker? = nil
	local connection: RBXScriptConnection? = nil
	local nextCheck = 0
	local reduced = true
	local function render()
		local active = destination
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local camera = workspace.CurrentCamera
		if not camera or not active or not root or not root:IsA("BasePart") then
			badge.Visible = false
			nextCheck = 0
			return
		end
		-- Resolve streamed anchors and HUD layout at a lower rate than camera projection.
		if os.clock() >= nextCheck then
			nextCheck = os.clock() + 0.075
			target = GuideNavigation.Resolve(active, root.Position, ClaimController.GetFocused())
			if target then
				label(target)
				reserveControls(obstacles, gui, card)
				reduced = Motion.IsReduced()
			end
		end
		if not target then
			badge.Visible = false
			return
		end
		local view = camera.CFrame
		local mid = camera:WorldToScreenPoint(view.Position + view.LookVector * 100)
		local center = Vector2.new(mid.X, mid.Y) - gui.AbsolutePosition
		local projected, subject = project(camera, target, gui.AbsolutePosition, reduced)
		if subject then
			table.insert(obstacles, subject)
		end
		local point, rotation = GuidePlacement.Place(
			gui.AbsoluteSize,
			projected,
			center,
			size + 2 * gap,
			obstacles,
			if subject then (subject.Min + subject.Max) / 2 else nil
		)
		if subject then
			table.remove(obstacles)
		end
		if point then
			place(point, rotation, math.round((root.Position - target.position).Magnitude))
		else
			badge.Visible = false
		end
	end

	local function stop()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		target = nil
		badge.Visible = false
	end
	table.insert(scope, stop)
	return function(nextDestination)
		destination = nextDestination
		nextCheck = 0
		if not destination then
			stop()
		elseif not connection then
			connection = RunService.PreRender:Connect(render)
		end
	end
end

return table.freeze(GuideMarker)
