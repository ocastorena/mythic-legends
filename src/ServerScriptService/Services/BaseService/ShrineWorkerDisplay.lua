--!strict
-- ServerScriptService/Services/BaseService/ShrineWorkerDisplay
-- Project committed assignments into the cloned Shrine. No world model owns production state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Config = ReplicatedStorage.Shared.Configurations
local Bases = require(Config.Bases)
local Forms = require(Config.MythlingForms)
local Mythlings = require(Config.Mythlings)
local Shrines = require(Config.Shrines)
local Layouts = require(Config.ShrineWorkerPads)
local Types = require(ReplicatedStorage.Shared.Types)
local MythlingAnimation = require(ServerScriptService.Shared.MythlingAnimation)
local WorldAccessUtil = require(script.Parent.WorldAccessUtil)

local ShrineWorkerDisplay = {}

-- Later forms without their own art keep the last bound rig in their evolution chain.
local rigs: { [string]: Types.MythlingDef } = {}
for id, definition in Mythlings do
	local current = id
	while not rigs[current] do
		rigs[current] = definition
		local form = Forms[current]
		local nextForm = form and form.evolution and form.evolution.targetFormId
		if not nextForm or Mythlings[nextForm] then
			break
		end
		current = nextForm
	end
end

local function nonblocking(part: BasePart)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
end

-- Each Shrine mesh includes the first pad. Higher levels add the remaining pads.
local function addPad(
	shrine: Model,
	name: string,
	pose: CFrame,
	supportHeight: number,
	scale: number,
	layout: Layouts.Layout
)
	local pad = Instance.new("Model")
	pad.Name = name
	local function disc(
		label: string,
		diameter: number,
		height: number,
		depth: number,
		color: Color3
	)
		local part = Instance.new("Part")
		part.Name = label
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(height, diameter, diameter)
		part.CFrame = pose
			* CFrame.new(0, -depth - height / 2, 0)
			* CFrame.Angles(0, 0, math.pi / 2)
		part.Anchored = true
		nonblocking(part)
		part.Material = Enum.Material.SmoothPlastic
		part.Color = color
		part.Parent = pad
	end
	disc("Stone", 2.4, supportHeight - 0.45, 0.45, layout.stone)
	disc("Shoulder", 2.84, 0.19, 0.45, layout.stone)
	disc("Rim", 3.28, 0.26, 0.19, layout.trim)
	disc("Surface", 2.82, 0.19, 0, layout.top)
	pad.WorldPivot = pose
	pad:ScaleTo(scale)
	pad.Parent = shrine
end

local function displayWorker(
	shrine: Model,
	name: string,
	pose: CFrame,
	entry: Types.MythlingEntry?,
	assets: Folder?
)
	local rig = if entry then rigs[entry.typeId] else nil
	local variant = if rig and entry then rig.variants[entry.variantId] else nil
	local existing = shrine:FindFirstChild(name)
	if existing then
		if
			variant
			and entry
			and existing:GetAttribute("Rig") == variant.model
			and existing:GetAttribute("Variant") == entry.variantId
		then
			return
		end
		existing:Destroy()
	end
	if not entry or not assets or not variant then
		return
	end
	local template = assets:FindFirstChild(variant.model)
	if
		not template
		or not template:IsA("Model")
		or not template.Archivable
		or not template.PrimaryPart
	then
		return
	end
	local model = template:Clone()
	local root = model.PrimaryPart
	if not root then
		model:Destroy()
		return
	end
	model.Name = name
	model:SetAttribute("Rig", variant.model)
	model:SetAttribute("Variant", entry.variantId)
	root.Anchored = true
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			nonblocking(part)
		end
	end
	local variants = model:FindFirstChild("Variants")
	local skin = variants and variants:FindFirstChild(entry.variantId)
	local mesh = model:FindFirstChildWhichIsA("MeshPart")
	if skin and skin:IsA("SurfaceAppearance") and mesh then
		skin.Parent = mesh
	end
	model:PivotTo(pose)
	model.Parent = shrine
	-- Animation loading needs the model in Workspace. Destroying the clone ends its track.
	MythlingAnimation.Play(model, "Idle", Enum.AnimationPriority.Idle)
end

function ShrineWorkerDisplay.Refresh(base: Model, data: Types.PlayerDoc, assets: Folder?)
	for _, record in data.base.shrines or {} do
		local layout = Layouts[record.shrineId]
		local definition = Shrines[record.shrineId]
		local level = definition and definition.levels[record.level]
		local slot = WorldAccessUtil.ResolveShrineSlot(base, record.buildSlotId)
		if
			not layout
			or not level
			or not slot
			or slot:GetAttribute("ShrineInstanceId") ~= record.id
			or slot:GetAttribute("ShrineDefinitionId") ~= record.shrineId
		then
			continue
		end
		local shrine = slot:FindFirstChild("Shrine")
		if not shrine or not shrine:IsA("Model") then
			continue
		end
		local pivot = shrine:GetPivot()
		local scale = shrine:GetScale() / Bases.shrinePadReferenceScale
		for index, pad in layout.pads do
			if index > level.workerSlots then
				break
			end
			-- Scale each ground position without resizing the assigned Mythling.
			local pose = pivot * (pad.pose.Rotation + pad.pose.Position * scale)
			local padName = `WorkerPad{index}`
			if pad.supportBaseY and not shrine:FindFirstChild(padName) then
				addPad(shrine, padName, pose, pad.pose.Y - pad.supportBaseY, scale, layout)
			end
			local id = record.workerIdsBySlot and record.workerIdsBySlot[tostring(index)]
			local worker = if id then data.mythlings[id] else nil
			displayWorker(shrine, `Worker{index}`, pose, worker, assets)
		end
	end
end

return table.freeze(ShrineWorkerDisplay)
