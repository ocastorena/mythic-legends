--!strict
-- ServerScriptService/Services/BaseService/ShrinePlacement
-- Project committed slots onto the authored Base without touching ownership or production.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bases = require(ReplicatedStorage.Shared.Configurations.Bases)
local Types = require(ReplicatedStorage.Shared.Types)
local WorldAccessUtil = require(script.Parent.WorldAccessUtil)

local ShrinePlacement = {}

function ShrinePlacement.GetTemplate(assets: Folder?, name: string?): Model?
	if not assets or not name or name == "" then
		return nil
	end
	local model = WorldAccessUtil.FindUniqueChild(assets, name)
	if not model or not model:IsA("Model") or not model.Archivable then
		return nil
	end
	local hasGeometry = false
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			if not child.Anchored or not child.Archivable then
				return nil
			end
			-- Cloning skips the entire subtree of a non-archivable container.
			local parent = child.Parent
			while parent and parent ~= model do
				if not parent.Archivable then
					return nil
				end
				parent = parent.Parent
			end
			hasGeometry = true
		end
	end
	return if hasGeometry then model else nil
end

-- A missing binding must reject a fresh purchase before spending any Gold.
function ShrinePlacement.CanBuild(
	base: Model,
	assets: Folder?,
	shrineId: string,
	slotId: number
): boolean
	return WorldAccessUtil.ResolveShrineSlot(base, slotId) ~= nil
		and ShrinePlacement.GetTemplate(assets, Bases.shrineTemplates[shrineId]) ~= nil
end

local function addFoundation(slot: BasePart)
	local height = Bases.foundationHeightStuds
	local diameter = Bases.foundationDiameterStuds
	local stone = Instance.new("Part")
	stone.Name = "Foundation"
	stone.Anchored = true
	stone.CanCollide = false
	stone.CanTouch = false
	stone.CanQuery = false
	stone.CastShadow = false
	stone.Shape = Enum.PartType.Cylinder
	stone.Material = Enum.Material.Slate
	stone.Color = Color3.fromRGB(139, 144, 149)
	stone.Size = Vector3.new(height, diameter, diameter)
	stone.CFrame = slot.CFrame * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	stone.Parent = slot
end

local function placeModel(
	slot: BasePart,
	name: string,
	assets: Folder?,
	templateName: string?,
	pivot: CFrame
)
	if slot:FindFirstChild(name) then
		return
	end
	local template = ShrinePlacement.GetTemplate(assets, templateName)
	if template then
		local clone = template:Clone()
		clone.Name = name
		clone:PivotTo(pivot)
		clone.Parent = slot
	end
end

local function updateSlot(
	slot: BasePart,
	shrine: Types.ShrineRecord?,
	assets: Folder?,
	biomes: Folder?
)
	local id = if shrine then shrine.id else nil
	local definition = if shrine then shrine.shrineId else nil
	-- Keep unaffected clones and their running effects alive across purchases and upgrades.
	if
		not shrine
		or slot:GetAttribute("ShrineInstanceId") ~= id
		or slot:GetAttribute("ShrineDefinitionId") ~= definition
	then
		for _, name in { "Shrine", "Biome" } do
			local visual = slot:FindFirstChild(name)
			if visual then
				visual:Destroy()
			end
		end
	end
	slot:SetAttribute("ShrineInstanceId", id)
	slot:SetAttribute("ShrineDefinitionId", definition)
	slot:SetAttribute("ShrineLevel", if shrine then shrine.level else nil)
	if not shrine then
		return
	end
	-- Only the Shrine sits atop the foundation. Optional scenery hugs the island deck.
	placeModel(
		slot,
		"Shrine",
		assets,
		Bases.shrineTemplates[shrine.shrineId],
		slot.CFrame * CFrame.new(0, Bases.foundationHeightStuds, 0)
	)
	placeModel(slot, "Biome", biomes, shrine.shrineId, slot.CFrame)
end

function ShrinePlacement.Refresh(
	base: Model,
	record: Types.BaseRecord,
	status: Types.BaseStatus,
	assets: Folder?
)
	local occupied: { [number]: Types.ShrineRecord } = {}
	for _, shrine in record.shrines or {} do
		occupied[shrine.buildSlotId] = shrine
	end
	local folder = assets and WorldAccessUtil.FindUniqueChild(assets, "Biomes")
	local biomes = if folder and folder:IsA("Folder") then folder else nil
	-- Locked islands have a decorative seal in the template. Unlocks are permanent.
	for slotId = 1, status.unlockedShrineSlots do
		local slot = WorldAccessUtil.ResolveShrineSlot(base, slotId)
		if slot then
			local seal = slot:FindFirstChild("Locked")
			if seal then
				seal:Destroy()
			end
			if not slot:FindFirstChild("Foundation") then
				addFoundation(slot)
			end
			updateSlot(slot, occupied[slotId], assets, biomes)
		end
	end
end

return table.freeze(ShrinePlacement)
