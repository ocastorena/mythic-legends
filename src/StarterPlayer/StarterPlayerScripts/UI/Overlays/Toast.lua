--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Overlays/Toast

local Fusion = require(game:GetService("ReplicatedStorage").Packages.Fusion)

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ElementIcon = require(script.Parent.Parent.Components.ElementIcon)
local Motion = require(script.Parent.Parent.Motion)
local MythlingThumbnailUtil = require(script.Parent.Parent.MythlingThumbnailUtil)
local Theme = require(script.Parent.Parent:WaitForChild("Theme"))
local ToastBus = require(script.Parent.Parent:WaitForChild("State"):WaitForChild("ToastBus"))

local POP_TWEEN = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FADE_TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local HOLD_SECONDS = 4
local WIN_SECONDS = 3
local RIVAL_SECONDS = 2

local function Toast(scope: Fusion.Scope<typeof(Fusion)>): (ScreenGui, CanvasGroup)
	local frame: CanvasGroup
	local label: TextLabel
	local portrait: ImageLabel
	local rim: UIStroke
	local stats: TextLabel
	local element = scope:New("TextLabel")({
		Name = "CaptureElement",
		BackgroundTransparency = 1,
		FontFace = Theme.font.extraBold,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 14,
		Size = UDim2.fromOffset(70, 19),
		Visible = false,
	}) :: TextLabel
	local setElement = ElementIcon.Bind(element)
	local scale: UIScale
	local showingWin = false
	local generation = 0
	local holdTask: thread? = nil
	local activeTweens: { Tween } = {}

	local function cancelTweens()
		if holdTask and holdTask ~= coroutine.running() then
			task.cancel(holdTask)
			holdTask = nil
		end
		for _, tween in activeTweens do
			tween:Cancel()
			tween:Destroy()
		end
		table.clear(activeTweens)
	end

	local function playTween(
		instance: Instance,
		tweenInfo: TweenInfo,
		goals: { [string]: number }
	): Tween
		local tween = TweenService:Create(instance, tweenInfo, goals)
		table.insert(activeTweens, tween)
		tween:Play()
		return tween
	end

	local function show(message: ToastBus.Notice)
		local notice = if type(message) == "table" then message else nil
		-- A second contest can resolve while the player still has decaying progress there.
		if showingWin and notice and notice.kind ~= "Winner" then
			return
		end
		generation += 1
		local currentGeneration = generation
		cancelTweens()
		showingWin = false
		local duration = HOLD_SECONDS
		-- Inventory capacity messages must leave the tabs and the badge readable.
		frame.Position = if notice and notice.kind == "Capacity"
			then UDim2.new(0.5, 0, 1, -48)
			else UDim2.new(0.5, 0, 0, if notice then 2 else 12)
		element.Visible = false
		if notice and notice.kind == "Winner" then
			showingWin = true
			duration = WIN_SECONDS
			local extra = if notice.element then 74 else 0
			frame.Size = UDim2.fromOffset(254 + extra, 58)
			setElement(notice.element, notice.element or "")
			element.Visible = notice.element ~= nil
			frame.BackgroundTransparency = 0.07
			rim.Color = Theme.RarityColor(notice.rarity)
			portrait.Visible = MythlingThumbnailUtil.Render(portrait, notice.thumbnail)
			local inset = if portrait.Visible then 60 else 20
			label.Position = UDim2.fromOffset(inset, 6)
			label.Size = UDim2.new(1, -inset - 16, 0, 24)
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.TextColor3 = Theme.accent.gold
			element.Position = UDim2.fromOffset(inset, 30)
			stats.Position = UDim2.fromOffset(inset + extra, 30)
			stats.Size = UDim2.new(1, -inset - extra - 16, 0, 19)
			stats.Text = notice.stats
		else
			if notice then
				duration = RIVAL_SECONDS
			end
			frame.Size = if notice then UDim2.fromOffset(280, 38) else UDim2.new(0.4, 0, 0, 44)
			frame.BackgroundTransparency = 0.2
			portrait.Visible = false
			label.Position = UDim2.fromOffset(14, 0)
			label.Size = UDim2.new(1, -28, 1, 0)
			label.TextXAlignment = Enum.TextXAlignment.Center
			label.TextColor3 = Theme.textColors.body
		end
		stats.Visible = showingWin
		label.Text = if type(message) == "string" then message else message.message
		frame.GroupTransparency = 1
		frame.Visible = true
		scale.Scale = if Motion.IsReduced() then 1 elseif notice then 0.95 else 0.7
		if scale.Scale < 1 then
			playTween(scale, POP_TWEEN, { Scale = 1 })
		end
		playTween(frame, POP_TWEEN, { GroupTransparency = 0 })

		holdTask = task.delay(duration, function()
			if generation ~= currentGeneration then
				return
			end
			cancelTweens()
			local fade = playTween(frame, FADE_TWEEN, { GroupTransparency = 1 })
			fade.Completed:Wait()
			if generation == currentGeneration then
				frame.Visible = false
				showingWin = false
				cancelTweens()
				holdTask = nil
			end
		end)
	end

	scale = scope:New("UIScale")({ Scale = 0.7 }) :: UIScale
	rim = scope:New("UIStroke")({ Thickness = 1.5, Transparency = 0.22 }) :: UIStroke
	portrait = scope:New("ImageLabel")({
		Name = "CapturePortrait",
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.fromOffset(42, 42),
		BackgroundColor3 = Theme.surface.cell.color,
		BorderSizePixel = 0,
		Visible = false,
		Image = "",
		[scope.Children] = {
			rim,
			scope:New("UICorner")({ CornerRadius = UDim.new(1, 0) }),
		},
	}) :: ImageLabel
	stats = scope:New("TextLabel")({
		Name = "CaptureStats",
		BackgroundTransparency = 1,
		FontFace = Theme.font.bold,
		TextColor3 = Theme.textColors.body,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextScaled = true,
		Text = "",
		Visible = false,
		[scope.Children] = { scope:New("UITextSizeConstraint")({ MaxTextSize = 14 }) },
	}) :: TextLabel
	label = scope:New("TextLabel")({
		Name = "MessageLabel",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Theme.font.extraBold,
		Text = "",
		TextColor3 = Theme.textColors.body,
		TextScaled = true,
		TextWrapped = true,
		ZIndex = 2,
		[scope.Children] = {
			scope:New("UITextSizeConstraint")({
				MinTextSize = 12,
				MaxTextSize = 20,
			}),
			scope:New("UIStroke")({
				Color = Color3.new(0, 0, 0),
				Thickness = 2,
				Transparency = 0.15,
			}),
		},
	}) :: TextLabel
	frame = scope:New("CanvasGroup")({
		Name = "ToastFrame",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.new(0.4, 0, 0, 44),
		BackgroundColor3 = Theme.surface.modal.color,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 1,
		[scope.Children] = {
			scale :: Instance,
			portrait,
			element,
			stats,
			label,
			scope:New("UICorner")({ CornerRadius = UDim.new(1, 0) }),
			scope:New("UISizeConstraint")({
				MinSize = Vector2.new(240, 38),
				MaxSize = Vector2.new(640, 58),
			}),
		},
	}) :: CanvasGroup

	local unsubscribe = ToastBus.Subscribe(show)
	table.insert(scope, function()
		generation += 1
		unsubscribe()
		cancelTweens()
	end)

	return scope:New("ScreenGui")({
		Name = "ToastGui",
		Enabled = true,
		DisplayOrder = Theme.layer.toast,
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ClipToDeviceSafeArea = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		[scope.Children] = { frame },
	}) :: ScreenGui,
		frame
end

return Toast
