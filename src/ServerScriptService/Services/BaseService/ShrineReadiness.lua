--!strict
-- ServerScriptService/Services/BaseService/ShrineReadiness
-- Release controls new builds only. Existing Shrines keep their slots and accounting.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Config = ReplicatedStorage.Shared.Configurations
local Bases = require(Config.Bases)
local Layouts = require(Config.ShrineWorkerPads)
local Shrines = require(Config.Shrines)
local ShrinePlacement = require(script.Parent.ShrinePlacement)
local ShrineUpgrades = require(script.Parent.ShrineUpgrades)
local WorldAccessUtil = require(script.Parent.WorldAccessUtil)

local ShrineReadiness = {}

local function shrineFolder(root: Instance?): Folder?
	local folder = root and WorldAccessUtil.FindUniqueChild(root, "Shrines")
	return if folder and folder:IsA("Folder") then folder else nil
end

function ShrineReadiness.IsReady(id: string, world: Folder?, previews: Folder?): boolean
	local definition = Shrines[id]
	local layout = Layouts[id]
	if
		not definition
		or definition.launchEnabled ~= true
		or not layout
		or not ShrineUpgrades.HasValidUpgradePath(definition)
	then
		return false
	end
	-- All levels share the same mesh. Every unlocked worker needs a ground position.
	for index = 1, definition.levels[definition.maxLevel].workerSlots do
		local pad = layout.pads[index]
		if not pad or typeof(pad.pose) ~= "CFrame" then
			return false
		end
	end
	local template = Bases.shrineTemplates[id]
	return ShrinePlacement.GetTemplate(world, template) ~= nil
		and ShrinePlacement.GetTemplate(previews, template) ~= nil
end

function ShrineReadiness.IsAvailable(id: string): boolean
	return ShrineReadiness.IsReady(
		id,
		shrineFolder(ServerStorage:FindFirstChild("ServerAssets")),
		shrineFolder(ReplicatedStorage:FindFirstChild("Assets"))
	)
end

return table.freeze(ShrineReadiness)
