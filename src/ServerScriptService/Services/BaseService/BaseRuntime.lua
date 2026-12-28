--!strict
-- ServerScriptService/Services/BaseService/BaseRuntime
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BaseState = require(ServerScriptService.Shared.BaseState)
local Bases = require(ReplicatedStorage.Shared.Configurations.Bases)
local CraftingStations = require(ReplicatedStorage.Shared.Configurations.CraftingStations)
local Types = require(ReplicatedStorage.Shared.Types)
local ShrinePlacement = require(script.Parent.ShrinePlacement)
local WorldAccessUtil = require(script.Parent.WorldAccessUtil)

local BaseRuntime = {}
export type Slots = WorldAccessUtil.Slots

local function applyBase(
	model: Model,
	baseRecord: Types.BaseRecord,
	status: Types.BaseStatus,
	shrineAssets: Folder?
)
	model:SetAttribute("UsedShrineSlots", status.usedShrineSlots)
	model:SetAttribute("UnlockedShrineSlots", status.unlockedShrineSlots)
	model:SetAttribute("MaxShrineSlots", status.maxShrineSlots)
	ShrinePlacement.Refresh(model, baseRecord, status, shrineAssets)
end

-- Presentation only: purchases always validate the saved Base, never these attributes.
function BaseRuntime.RefreshCapacity(
	model: Model,
	baseRecord: Types.BaseRecord,
	shrineAssets: Folder?
): boolean
	local status = BaseState.GetStatus(baseRecord)
	if not status then
		return false
	end
	applyBase(model, baseRecord, status, shrineAssets)
	return true
end

local function getFreeSlot(slots: Slots, maxSlots: number): number?
	for i = 1, maxSlots do
		if not slots[i] then
			return i
		end
	end
	return nil
end

local function getPartBottomY(part: BasePart): number
	local cf = part.CFrame
	local size = part.Size
	local halfHeight = math.abs(cf.XVector.Y) * size.X * 0.5
		+ math.abs(cf.YVector.Y) * size.Y * 0.5
		+ math.abs(cf.ZVector.Y) * size.Z * 0.5
	return cf.Position.Y - halfHeight
end

-- Utility markers can extend below the visible base and make the platform appear to float.
-- Use the largest visible footprint as the structural placement surface instead.
local function getPivotAboveStructuralBottom(model: Model): number
	local authoredOffset = model:GetAttribute("PlacementBottomOffset")
	if type(authoredOffset) == "number" then
		return authoredOffset
	end

	local structuralPart: BasePart? = nil
	local largestFootprint = 0

	for _, descendant in model:GetDescendants() do
		if
			descendant:IsA("BasePart")
			and descendant.Transparency < 1
			and descendant.Name ~= "Front"
			and descendant.Name ~= "Spawn"
		then
			local footprint = descendant.Size.X * descendant.Size.Z
			if footprint > largestFootprint then
				structuralPart = descendant
				largestFootprint = footprint
			end
		end
	end

	if structuralPart then
		return model:GetPivot().Position.Y - getPartBottomY(structuralPart)
	end

	local boundsCF, boundsSize = model:GetBoundingBox()
	local modelBottomY = boundsCF.Position.Y - boundsSize.Y * 0.5
	return model:GetPivot().Position.Y - modelBottomY
end

-- The main platform's Grass cap stays centered even when Shrine rows change the bounds.
local function getIslandSurface(island: Model): (Vector3, number)
	local collision = island:FindFirstChild("Collision")
	local grass = collision and collision:FindFirstChild("Grass")
	if grass and grass:IsA("BasePart") then
		return grass.Position, grass.Position.Y + grass.Size.Y * 0.5
	end

	-- fall back to overall bounds if the cap is ever renamed
	local cf, size = island:GetBoundingBox()
	return cf.Position, cf.Position.Y + size.Y * 0.5
end

-- Bases sit on the authored BaseIsland models -- one island per slot -- facing the arena.
-- Reading placement off the islands means moving one in Studio moves its base with it.
local function getSlotPlacement(
	slotIndex: number,
	model: Model,
	baseIslands: Folder,
	arena: BasePart
): (CFrame?, Model?, string?)
	local islandName = "BaseIsland" .. (slotIndex - 1)
	local island = baseIslands:FindFirstChild(islandName)
	if not (island and island:IsA("Model")) then
		return nil, nil, `Missing island {islandName} for slot {slotIndex}`
	end

	local surfaceCenter, surfaceTopY = getIslandSurface(island)
	local y = surfaceTopY + getPivotAboveStructuralBottom(model)

	local pos = Vector3.new(surfaceCenter.X, y, surfaceCenter.Z)
	local facing = Vector3.new(arena.Position.X, y, arena.Position.Z)
	return CFrame.lookAt(pos, facing), island, nil
end

-- Only the first pair lives in the world. Extend the bridge for larger saved layouts
-- before parenting the runtime Base. The end rail and two island guards move together.
local function prepareLayout(
	model: Model,
	island: Model,
	assets: Instance?,
	capacity: number
): (boolean, (() -> ())?)
	local largest = Bases.shrineSlotsByStage[#Bases.shrineSlotsByStage]
	for id = capacity + 1, largest do
		local marker = WorldAccessUtil.ResolveShrineSlot(model, id)
		if marker then
			marker:Destroy()
		end
	end
	local bridgeEnd = island:FindFirstChild("BridgeEnd")
	if capacity == Bases.shrineSlotsByStage[1] or not bridgeEnd then
		return true, nil
	end
	local extensions = assets and assets:FindFirstChild("ShrineExtensions")
	if not extensions or not bridgeEnd:IsA("Model") then
		return false, nil
	end
	local original = bridgeEnd:GetPivot()
	local last = original
	for i, limit in Bases.shrineSlotsByStage do
		if i == 1 or limit > capacity then
			continue
		end
		local pair = extensions:FindFirstChild(`Pair{i}`)
		if not pair or not pair:IsA("Model") then
			return false, nil
		end
		local extension = pair:Clone()
		extension:PivotTo(model:GetPivot())
		extension.Parent = model
		local landing = extension:FindFirstChild("Landing")
		if not landing or not landing:IsA("Model") then
			return false, nil
		end
		last = landing:GetPivot()
	end
	bridgeEnd:PivotTo(last)
	return true, function()
		bridgeEnd:PivotTo(original)
	end
end

function BaseRuntime.SpawnBaseFor(
	player: Player,
	slots: Slots,
	maxSlots: number,
	baseModel: Model?,
	baseRecord: Types.BaseRecord,
	arena: BasePart,
	baseIslands: Folder,
	basesFolder: Folder,
	shrineAssets: Folder?
): (boolean, string?)
	-- check if player already has a base
	local userId = player.UserId
	for _, slot in pairs(slots) do
		if slot.userId == userId then
			return false, "Player already has a base"
		end
	end
	-- check if there is a free slot
	local slotIndex = getFreeSlot(slots, maxSlots)
	if not slotIndex then
		return false, "No free base slots"
	end

	local status = BaseState.GetStatus(baseRecord)
	if not status then
		return false, "Base state is invalid or not initialized"
	end
	local stationDefinition = CraftingStations[status.craftingStation.craftingStationId]
	if not stationDefinition then
		return false,
			`Unknown Crafting Station definition: {status.craftingStation.craftingStationId}`
	end
	-- spawn base
	local model = baseModel and baseModel:Clone()
	if not model then
		return false, "Base model not found"
	end
	-- base position
	local position, island, placementError = getSlotPlacement(slotIndex, model, baseIslands, arena)
	if not position or not island then
		model:Destroy()
		return false, placementError or "Could not get position"
	end

	model.Name = tostring(userId)
	local sign = model:FindFirstChild("NameSign")
	local surface = sign and sign:FindFirstChild("SurfaceGui")
	local label = surface and surface:FindFirstChild("Name")
	local station = model:FindFirstChild(stationDefinition.modelName)
	if not label or not label:IsA("TextLabel") then
		model:Destroy()
		return false, "Base template is missing its name label"
	end
	if not station or not station:IsA("Model") then
		model:Destroy()
		return false,
			`Base template is missing Crafting Station model {stationDefinition.modelName}`
	end
	label.Text = player.DisplayName
	station:SetAttribute("StationInstanceId", status.craftingStation.id)
	station:SetAttribute("StationDefinitionId", status.craftingStation.craftingStationId)
	station:SetAttribute("OwnerId", userId)
	-- Older templates have only a forge light. Install the dedicated attachment on
	-- the runtime copy, keeping the exact same binding for prompts and server access.
	local path = stationDefinition.interactionAnchorPath
	local mesh = WorldAccessUtil.ResolveAnchor(station, { table.unpack(path, 1, #path - 1) })
	if mesh and mesh:IsA("BasePart") and not mesh:FindFirstChild(path[#path]) then
		local anchor = Instance.new("Attachment")
		anchor.Name = path[#path]
		anchor.Position = stationDefinition.promptPosition
		anchor.Parent = mesh
	end

	model:PivotTo(position)
	local ready, restoreBridge =
		prepareLayout(model, island, baseModel and baseModel.Parent, status.maxShrineSlots)
	if not ready then
		model:Destroy()
		return false, "Missing Shrine Bridge extension"
	end
	applyBase(model, baseRecord, status, shrineAssets)
	model.Parent = basesFolder
	-- update slots
	slots[slotIndex] = { userId = userId, base = model, restoreBridge = restoreBridge }
	return true, nil
end

function BaseRuntime.TeleportToBaseSpawn(
	_player: Player,
	char: Model,
	base: Model
): (boolean, string?)
	if not base then
		return false, "Base not found"
	end

	local spawnPart = base:FindFirstChild("Spawn")
	if not spawnPart or not spawnPart:IsA("BasePart") then
		return false, "Base does not have a spawn part"
	end

	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return false, "HRP not found"
	end

	local pos = spawnPart.Position + Vector3.new(0, 3, 0)
	local look = spawnPart.CFrame.LookVector
	hrp.CFrame = CFrame.lookAt(pos, pos + look)
	return true, nil
end

function BaseRuntime.ClearSlot(slots: Slots, index: number)
	local slot = slots[index]
	if slot.restoreBridge then
		slot.restoreBridge()
	end
	slot.base:Destroy()
	slots[index] = nil
end

function BaseRuntime.RemoveBaseFor(player: Player, slots: Slots): (boolean, string?)
	local userId = player.UserId
	for i, slot in pairs(slots) do
		if slot.userId == userId then
			BaseRuntime.ClearSlot(slots, i)
			return true, nil
		end
	end
	return false, "Base not found"
end

return BaseRuntime
