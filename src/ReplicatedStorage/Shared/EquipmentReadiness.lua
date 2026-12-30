--!strict
-- ReplicatedStorage/Shared/EquipmentReadiness
-- Check the same authored parts before committing a loadout and when mounting the copy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Catalog = require(script.Parent.EquipmentCatalog)
local Types = require(script.Parent.Types)

type Mount = { primaryPart: BasePart, hitbox: BasePart }
local EquipmentReadiness = {}
local SET_SLOTS: { Types.EquipmentSlot } = { "PrimaryWeapon", "Shield" }

-- Clone omits a non-archivable descendant and its entire subtree.
local function survivesClone(part: Instance, model: Model): boolean
	local current: Instance? = part
	while current and current ~= model do
		if not current.Archivable then
			return false
		end
		current = current.Parent
	end
	return current == model
end

function EquipmentReadiness.Inspect(model: Model): (Mount?, string?)
	local primary = model.PrimaryPart
	if not model.Archivable or not primary or not survivesClone(primary, model) then
		return nil, "needs a cloneable PrimaryPart"
	end
	for _, name in { "HandGripAttachment", "SheathAttachment" } do
		local attachment = model:FindFirstChild(name, true)
		if
			not attachment
			or not attachment:IsA("Attachment")
			or not survivesClone(attachment, model)
		then
			return nil, `needs {name}`
		end
	end
	local hitbox = model:FindFirstChild("Hitbox", true)
	if not hitbox or not hitbox:IsA("BasePart") or not survivesClone(hitbox, model) then
		return nil, "needs a Hitbox BasePart"
	end
	return { primaryPart = primary, hitbox = hitbox }, nil
end

function EquipmentReadiness.IsReady(item: Types.ResolvedEquipment, assets: Instance?): boolean
	local profile = item.profile
	local finish = item.finishId and profile.finishes and profile.finishes[item.finishId]
	local enabled = if item.finishId then finish and finish.launchEnabled else profile.launchEnabled
	if enabled ~= true or not assets then
		return false
	end
	-- The set itself has no model. Both hands must resolve for this exact finish.
	for _, slot in SET_SLOTS do
		local component = Catalog.Component(item, slot)
		if not component or component.profile.modelName == "" then
			return false
		end
		local model = assets:FindFirstChild(component.profile.modelName)
		if not model or not model:IsA("Model") or not EquipmentReadiness.Inspect(model) then
			return false
		end
	end
	return true
end

function EquipmentReadiness.IsAvailable(definitionId: string, finishId: string?): boolean
	local item = Catalog.Resolve(definitionId, finishId)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	return item ~= nil
		and EquipmentReadiness.IsReady(item, assets and assets:FindFirstChild("Equipment"))
end

return table.freeze(EquipmentReadiness)
