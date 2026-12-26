--!strict
-- ServerScriptService/Services/BaseService/ShrinePlacement
-- Project committed slots onto the authored Base without touching ownership or production.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bases = require(ReplicatedStorage.Shared.Configurations.Bases)
local Types = require(ReplicatedStorage.Shared.Types)
local WorldAccessUtil = require(script.Parent.WorldAccessUtil)

local ShrinePlacement = {}

local function getTemplate(assets: Folder?, shrineId: string): Model?
	local name = Bases.shrineTemplates[shrineId]
	if not assets or not name then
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
		and getTemplate(assets, shrineId) ~= nil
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

local function updateSlot(slot: BasePart, shrine: Types.ShrineRecord?, assets: Folder?)
	local id = if shrine then shrine.id else nil
	local definition = if shrine then shrine.shrineId else nil
	local visual = slot:FindFirstChild("Shrine")
	-- Keep unaffected clones and their running effects alive across purchases and upgrades.
	if visual and (not shrine or slot:GetAttribute("ShrineInstanceId") ~= id) then
		visual:Destroy()
		visual = nil
	end
	slot:SetAttribute("ShrineInstanceId", id)
	slot:SetAttribute("ShrineDefinitionId", definition)
	slot:SetAttribute("ShrineLevel", if shrine then shrine.level else nil)
	if not shrine or visual then
		return
	end
	-- Older saves retain occupied slots even when the corresponding art isn't installed yet.
	local template = getTemplate(assets, shrine.shrineId)
	if template then
		local clone = template:Clone()
		clone.Name = "Shrine"
		clone:PivotTo(slot.CFrame * CFrame.new(0, Bases.foundationHeightStuds, 0))
		clone.Parent = slot
	end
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
	-- Unlocking is permanent. Locked markers stay invisible until their expansion is purchased.
	for slotId = 1, status.unlockedShrineSlots do
		local slot = WorldAccessUtil.ResolveShrineSlot(base, slotId)
		if slot then
			if not slot:FindFirstChild("Foundation") then
				addFoundation(slot)
			end
			updateSlot(slot, occupied[slotId], assets)
		end
	end
end

return table.freeze(ShrinePlacement)
