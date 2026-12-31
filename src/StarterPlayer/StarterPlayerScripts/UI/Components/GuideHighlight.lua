--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Components/GuideHighlight
-- One non-interactive layer follows the actual button as its menu animates, resizes or scrolls.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Fusion = require(game:GetService("ReplicatedStorage").Packages.Fusion)
local GuideObjective = require(script.Parent.Parent.Parent.Controllers.GuideObjective)
local GuideHints = require(script.Parent.Parent.State.GuideHints)
local MenuState = require(script.Parent.Parent.State.MenuState)
local ModalState = require(script.Parent.Parent.State.ModalState)
local Motion = require(script.Parent.Parent.Motion)
local Theme = require(script.Parent.Parent.Theme)
local Primitives = require(script.Parent.Panel.Primitives)

local GuideHighlight = {}

local function visible(target: GuiObject): GuiObject?
	if
		(target:IsA("GuiButton") and not target.Active)
		or (target:IsA("TextBox") and not target.TextEditable)
	then
		return nil
	end
	local size = target.AbsoluteSize
	if size.X < 1 or size.Y < 1 then
		return nil
	end
	local center = target.AbsolutePosition + size / 2
	local node: Instance? = target
	while node do
		if node:IsA("ScreenGui") then
			return if node.Enabled and node.Parent then target else nil
		elseif node:IsA("GuiObject") then
			if
				not node.Visible
				or not node.Interactable
				or (node:IsA("CanvasGroup") and node.GroupTransparency > 0.05)
			then
				return nil
			end
			if node.ClipsDescendants then
				local at = center - node.AbsolutePosition
				if
					at.X < 0
					or at.Y < 0
					or at.X > node.AbsoluteSize.X
					or at.Y > node.AbsoluteSize.Y
				then
					if not node:IsA("ScrollingFrame") or not node.ScrollingEnabled then
						return nil
					end
					-- Let the player scroll to a card without moving their focus or selection.
					target = node
					center = node.AbsolutePosition + node.AbsoluteSize / 2
				end
			end
		end
		node = node.Parent
	end
	return nil
end

local function makePointer(root: Frame): Frame
	local pointer = Primitives.NewFrame("Pointer", root)
	pointer.Size = UDim2.fromOffset(20, 14)
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	for _, side in { -1, 1 } do
		local arm = Primitives.NewFrame("Arm", pointer)
		arm.AnchorPoint = Vector2.new(0.5, 0.5)
		arm.Position = UDim2.fromOffset(10 + side * 4, 7)
		arm.Rotation = -side * 45
		arm.Size = UDim2.fromOffset(15, 5)
		arm.BackgroundTransparency = 0
		arm.BackgroundColor3 = Theme.accent.gold
		Theme.Pill(arm)
	end
	return pointer
end

function GuideHighlight.Mount(
	scope: Fusion.Scope<typeof(Fusion)>,
	card: Frame
): (GuideObjective.Hint?) -> ()
	local gui = scope:New("ScreenGui")({
		Name = "GuideHintGui",
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		ResetOnSpawn = false,
		DisplayOrder = Theme.layer.guideHint,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ClipToDeviceSafeArea = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}) :: ScreenGui
	local root = Primitives.NewFrame("Highlight", gui)
	root.Size = UDim2.fromScale(1, 1)
	root.Interactable = false
	root.Visible = false
	local ring = Primitives.NewFrame("Outline", root)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	local corner = Theme.Corner(ring, Theme.radius.button)
	Theme.Ring(ring, Theme.accent.gold, 2)
	local pointer = makePointer(root)
	local tip = Primitives.NewLabel("Hint", root)
	tip.AnchorPoint = Vector2.new(0.5, 0.5)
	tip.Size = UDim2.fromOffset(0, 30)
	tip.AutomaticSize = Enum.AutomaticSize.X
	tip.TextSize = 14
	tip.TextXAlignment = Enum.TextXAlignment.Center
	Theme.Paint(tip, Theme.surface.panel)
	Theme.Padding(tip, 0, 10, 0, 10)
	Theme.Corner(tip, Theme.radius.card)

	local current: GuideObjective.Hint? = nil
	local target: GuiObject? = nil
	local connection: RBXScriptConnection? = nil
	local reduced = false
	local function render()
		local hint = current
		if not hint then
			return
		end
		-- One action button can change meaning on selection, even between two frames.
		local menu = MenuState.GetActiveName()
		local suggested, caption = GuideHints.Resolve(menu, hint)
		local control = if suggested then visible(suggested) else nil
		if not control then
			root.Visible = false
			return
		end
		if control ~= suggested then
			caption = "Scroll for the highlighted item"
		end
		if control ~= target then
			target = control
			reduced = Motion.IsReduced()
			local shape = control:FindFirstChildOfClass("UICorner")
			corner.CornerRadius = if shape
				then shape.CornerRadius
				else UDim.new(0, Theme.radius.button)
		end
		tip.Text = caption or ""
		local at = control.AbsolutePosition - root.AbsolutePosition
		local size = control.AbsoluteSize
		local center = at + size / 2
		local canvas = root.AbsoluteSize
		-- Treat the game top bar as reserved space except for its own two shortcuts.
		local top = math.max(0, -root.AbsolutePosition.Y)
		local above = at.Y - top
		local below = canvas.Y - at.Y - size.Y
		local side = if above >= (if caption then 57 else 23) or above > below then -1 else 1
		-- The Max preset sits just under the plus button. Point up from the free
		-- space beside the price instead of hiding another quantity control.
		if menu == "Shop" and caption and control:IsA("TextButton") then
			side = 1
		end
		local edge = center.Y + side * size.Y / 2
		local bob = if reduced then 0 else math.sin(os.clock() * 3) * 2
		ring.Position = UDim2.fromOffset(center.X, center.Y)
		ring.Size = UDim2.fromOffset(size.X + 4, size.Y + 4)
		pointer.Rotation = if side == -1 then 0 else 180
		pointer.Position = UDim2.fromOffset(center.X, edge + side * (14 + bob))
		tip.Visible = caption ~= nil
		if caption then
			local half = math.min(canvas.X / 2, tip.AbsoluteSize.X / 2 + 8)
			local x = math.clamp(center.X, half, canvas.X - half)
			if not menu then
				x = math.max(x, card.AbsolutePosition.X + card.AbsoluteSize.X + half)
				tip.Visible = x + half <= canvas.X and x - half <= center.X
			end
			if menu == "Inventory" and control == suggested then
				-- Use the open space to the left of More, clear of the worker's stats.
				pointer.Rotation = -90
				pointer.Position = UDim2.fromOffset(at.X - 14 - bob, center.Y)
				tip.Position = UDim2.fromOffset(at.X - 20 - half, center.Y)
			else
				tip.Position = UDim2.fromOffset(x, edge + side * 41)
			end
		end
		pointer.Visible = menu ~= nil
			or center.X > card.AbsolutePosition.X + card.AbsoluteSize.X + 10
		root.Visible = true
	end
	local function stop()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		target = nil
		root.Visible = false
	end
	local function refresh()
		stop()
		local hint = current
		local menu = MenuState.GetActiveName()
		if hint and GuideHints.Applies(menu, hint) and (menu or not ModalState.AnyOpen()) then
			connection = RunService.PreRender:Connect(render)
		end
	end
	table.insert(scope, stop)
	table.insert(scope, MenuState.Subscribe(refresh))
	return function(hint)
		current = hint
		refresh()
	end
end

return table.freeze(GuideHighlight)
