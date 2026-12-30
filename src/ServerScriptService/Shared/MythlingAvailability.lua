--!strict
-- ServerScriptService/Shared/MythlingAvailability
-- A catalogue entry can retain earned work long before its playable form is released.

local ServerStorage = game:GetService("ServerStorage")
local Configurations = game:GetService("ReplicatedStorage").Shared.Configurations
local Forms = require(Configurations.MythlingForms)
local Mythlings = require(Configurations.Mythlings)

local MythlingAvailability = {}

local function nonempty(value: string?): boolean
	return type(value) == "string" and string.find(value, "%S") ~= nil
end

local function asset(id: string?): boolean
	return type(id) == "string" and string.match(id, "^rbxassetid://[1-9]%d*$") ~= nil
end

local function clip(folder: Instance, name: string, id: string?): boolean
	local animation = folder:FindFirstChild(name)
	return asset(id)
		and animation ~= nil
		and animation:IsA("Animation")
		and animation.Archivable
		and animation.AnimationId == id
end

function MythlingAvailability.GetTemplate(
	formId: string,
	assets: Instance?,
	variantId: string?
): Model?
	local form = Forms[formId]
	local binding = Mythlings[formId]
	if
		not assets
		or not form
		or not binding
		or binding.launchEnabled ~= true
		or variantId ~= "regular"
		or binding.rarity ~= form.rarity
		or not nonempty(binding.displayName)
		or not nonempty(binding.description)
		or not binding.variants
	then
		return nil
	end
	local regular = binding.variants.regular
	local ids = regular and regular.assetIds
	if
		not regular
		or not nonempty(regular.model)
		or not asset(regular.thumbnail)
		or not ids
		or not asset(ids.model)
		or not asset(ids.mesh)
		or not asset(ids.colorMap)
		or not asset(ids.roughnessMap)
	then
		return nil
	end
	local model = assets:FindFirstChild(regular.model)
	if not model or not model:IsA("Model") or not model.Archivable then
		return nil
	end
	-- Both the Arena and Shrine clone this rig and mount the regular surface on its mesh.
	-- Texture properties require Studio plugin permissions. Verify their IDs before release.
	local mesh = model.PrimaryPart
	local rootBone = mesh and mesh:FindFirstChildOfClass("Bone")
	local controller = model:FindFirstChildOfClass("AnimationController")
	local variants = model:FindFirstChild("Variants")
	local surface = variants and variants:FindFirstChild("regular")
	local animations = model:FindFirstChild("Animations")
	if
		not mesh
		or not mesh:IsA("MeshPart")
		or mesh ~= model:FindFirstChildOfClass("MeshPart")
		or not mesh.Archivable
		or mesh.MeshId ~= ids.mesh
		or not rootBone
		or not rootBone.Archivable
		or not controller
		or not controller.Archivable
		or not variants
		or not variants.Archivable
		or not surface
		or not surface:IsA("SurfaceAppearance")
		or not surface.Archivable
		or not animations
		or not animations.Archivable
		or not clip(animations, "Idle", ids.idleAnimation)
		or not clip(animations, "Walking", ids.walkingAnimation)
		or not clip(animations, "Happy", ids.happyAnimation)
	then
		return nil
	end
	return model
end

function MythlingAvailability.IsAvailable(formId: string, variantId: string?): boolean
	local assets = ServerStorage:FindFirstChild("ServerAssets")
	return MythlingAvailability.GetTemplate(
		formId,
		assets and assets:FindFirstChild("Mythlings"),
		variantId
	) ~= nil
end

return table.freeze(MythlingAvailability)
