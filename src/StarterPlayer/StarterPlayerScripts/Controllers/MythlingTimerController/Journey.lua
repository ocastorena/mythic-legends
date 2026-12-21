--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/MythlingTimerController/Journey
-- Follow replicated escorts independently of their retired clocks and capture rings.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Timing = require(ReplicatedStorage.Shared.Configurations.MythlingJourney)
local Motion = require(script.Parent.Parent.Parent.UI.Motion)
local Portal = require(script.Parent.Portal)

local Journey = {}
local GOLD = Color3.fromHex("ffd358")
local CLOSE_AT = Timing.openSeconds + Timing.crossSeconds
local FINISH = CLOSE_AT + Timing.closeSeconds

local function crown(root: BasePart)
	local gui = Instance.new("BillboardGui")
	gui.Name = "EscortCrown"
	gui.Size = UDim2.fromOffset(24, 18)
	gui.MaxDistance = 95
	gui.StudsOffsetWorldSpace = Vector3.yAxis * (root.Size.Y / 2 + 1.2)
	gui.LightInfluence = 0
	gui.Adornee = root
	local function tile(x: number, y: number, w: number, h: number, rotation: number, color: Color3)
		local part = Instance.new("Frame")
		part.BackgroundColor3 = color
		part.BorderSizePixel = 0
		part.Size = UDim2.fromOffset(w, h)
		part.Position = UDim2.fromOffset(x, y)
		part.Rotation = rotation
		part.Parent = gui
	end
	for i = 1, 2 do
		local edge = 2 - i
		local color = if i == 1 then Color3.fromHex("714015") else GOLD
		tile(4 - edge, 6 - edge, 4 + 2 * edge, 8 + 2 * edge, -18, color)
		tile(16 - edge, 6 - edge, 4 + 2 * edge, 8 + 2 * edge, 18, color)
		tile(8 - edge, 5 - edge, 8 + 2 * edge, 8 + 2 * edge, 45, color)
		tile(5 - edge, 10 - edge, 14 + 2 * edge, 5 + 2 * edge, 0, color)
	end
	tile(10, 8, 4, 4, 45, Color3.fromHex("fffbe3"))
	gui.Parent = root
	return gui
end

local function trail(scope: Trove.Trove, root: BasePart)
	local origin = scope:Add(Instance.new("Attachment"))
	origin.Name = "EscortTrail"
	origin.Position = Vector3.new(0, -root.Size.Y * 0.22, root.Size.Z * 0.4)
	origin.Parent = root
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	dust.Color = ColorSequence.new(Color3.fromHex("fff4bc"), GOLD)
	dust.Rate = 8
	dust.Speed = NumberRange.new(0.5, 1.3)
	dust.Lifetime = NumberRange.new(0.35, 0.7)
	dust.Size = NumberSequence.new(0.55, 0)
	dust.LightInfluence = 0
	dust.LightEmission = 0.5
	dust.SpreadAngle = Vector2.new(35, 35)
	dust.Parent = origin
	return dust
end

local function follow(
	scope: Trove.Trove,
	model: Model,
	root: BasePart,
	portal: CFrame,
	opensAt: number,
	mine: boolean,
	sound: AudioPlayer
)
	local reduced = Motion.IsReduced()
	local marker = if mine then scope:Add(crown(root)) else nil
	local dust = if reduced then nil else trail(scope, root)
	local highlight = scope:Add(Instance.new("Highlight"))
	highlight.Name = "EscortOutline"
	highlight.Adornee = model
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.FillColor = GOLD
	highlight.FillTransparency = 1
	highlight.OutlineColor = GOLD
	highlight.OutlineTransparency = 0.34
	highlight.Parent = model

	local original = root.LocalTransparencyModifier
	scope:Add(function()
		if root.Parent then
			root.LocalTransparencyModifier = original
		end
	end)
	-- Only animate the short crossing. A streamed-in model joins at the current phase.
	local function begin()
		if marker then
			marker.Enabled = false
		end
		if dust then
			dust.Enabled = false
		end
		local draw: ((number) -> ())? = nil
		local function advance()
			local elapsed = workspace:GetServerTimeNow() - opensAt
			local crossing = math.clamp((elapsed - Timing.openSeconds) / Timing.crossSeconds, 0, 1)
			local fade = crossing * crossing * (3 - 2 * crossing)
			root.LocalTransparencyModifier = original + (1 - original) * fade
			if not reduced then
				highlight.FillTransparency = 1 - 2 * fade * (1 - fade)
			end
			highlight.OutlineTransparency = 0.34 + 0.66 * fade
			local camera = workspace.CurrentCamera
			if
				not draw
				and elapsed < FINISH
				and camera
				and (camera.CFrame.Position - portal.Position).Magnitude < 160
			then
				draw = Portal.Open(scope, portal, reduced, sound, elapsed)
			end
			if draw then
				draw(elapsed)
			end
			return elapsed >= FINISH
		end
		if not advance() then
			local connection: RBXScriptConnection
			connection = RunService.PreRender:Connect(function()
				if advance() then
					connection:Disconnect()
				end
			end)
			scope:Add(connection)
		end
	end
	local delaySeconds = opensAt - workspace:GetServerTimeNow()
	if delaySeconds > 0 then
		scope:Add(task.delay(delaySeconds, begin))
	else
		begin()
	end
end

function Journey.Bind(lifetime: Trove.Trove, folder: Instance)
	local sound = lifetime:Add(Instance.new("AudioPlayer"))
	sound.Name = "PortalWhoosh"
	sound.Asset = Timing.whoosh
	sound.AutoLoad = true
	sound.Volume = 0.32
	sound.Parent = SoundService
	local watched: { [Instance]: Trove.Trove } = {}
	local function watch(model: Instance)
		if not model:IsA("Model") or watched[model] then
			return
		end
		local owner = lifetime:Extend()
		watched[model] = owner
		local active: Trove.Trove? = nil
		local attached: BasePart? = nil
		local function refresh()
			local root = model.PrimaryPart
			-- A single replication batch can deliver all three attribute signals.
			-- The route is fixed once per escort, so mount it only once per streamed root.
			if root == attached then
				return
			end
			if active then
				owner:Remove(active)
				active = nil
				attached = nil
			end
			local opensAt = model:GetAttribute("PortalOpensAt")
			local frame = model:GetAttribute("PortalFrame")
			local id = model:GetAttribute("EscortOwnerId")
			if
				root
				and typeof(frame) == "CFrame"
				and typeof(opensAt) == "number"
				and typeof(id) == "number"
			then
				local scope = owner:Extend()
				active = scope
				attached = root
				follow(scope, model, root, frame, opensAt, id == Players.LocalPlayer.UserId, sound)
			end
		end
		owner:Connect(model:GetPropertyChangedSignal("PrimaryPart"), refresh)
		for _, name in { "EscortOwnerId", "PortalFrame", "PortalOpensAt" } do
			owner:Connect(model:GetAttributeChangedSignal(name), refresh)
		end
		refresh()
	end
	lifetime:Connect(folder.ChildAdded, watch)
	lifetime:Connect(folder.ChildRemoved, function(model: Instance)
		local owner = watched[model]
		if owner then
			watched[model] = nil
			lifetime:Remove(owner)
		end
	end)
	for _, model in folder:GetChildren() do
		watch(model)
	end
end

return table.freeze(Journey)
