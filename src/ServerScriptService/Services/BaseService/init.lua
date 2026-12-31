--!strict
-- ServerScriptService/Services/BaseService
local BaseService = {}

-- Roblox services
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local RemoteUtil = require(ServerScriptService.Infrastructure.RemoteUtil)

local infrastructure = ServerScriptService:WaitForChild("Infrastructure")
local PlayerUtil = require(infrastructure:WaitForChild("PlayerUtil"))
local LogUtil = require(infrastructure:WaitForChild("LogUtil"))
local RateLimiter = require(infrastructure:WaitForChild("RateLimiter"))

local log = LogUtil.For("BaseService")

-- Module dependencies
local BaseRuntime = require(script.BaseRuntime)
local BaseAccess = require(script.BaseAccess)
local BaseRequests = require(script.BaseRequests)
local CraftingAccess = require(script.CraftingAccess)
local BaseView = require(script.BaseView)
local ShrineView = require(script.ShrineView)
local ShrineAccess = require(script.ShrineAccess)
local ShrinePlacement = require(script.ShrinePlacement)
local ShrineReadiness = require(script.ShrineReadiness)
local ShrineWorkerDisplay = require(script.ShrineWorkerDisplay)
local WorldAccessUtil = require(script.WorldAccessUtil)
local ShrineConstruction = require(script.ShrineConstruction)
local BaseExpansionPurchase = require(script.BaseExpansionPurchase)
local ShrineWorkers = require(script.ShrineWorkers)
local ShrineUpgradePurchase = require(script.ShrineUpgradePurchase)
local ShrineRemoval = require(script.ShrineRemoval)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local BaseRequestsConfiguration =
	require(game:GetService("ReplicatedStorage").Shared.Configurations.BaseRequests)
local ServerTypes = require(ServerScriptService.Shared.Types)
local Trove = require(game:GetService("ReplicatedStorage").Packages.Trove)
local ServiceLifecycle = require(ServerScriptService.Infrastructure.ServiceLifecycle)
local lifecycle = ServiceLifecycle.new("BaseService")

BaseService.IsShrineAvailable = ShrineReadiness.IsAvailable

-- ===== Module state =====
local serviceContext: ServerTypes.Context
local MAX_SLOTS = 8
local CHARACTER_ROOT_TIMEOUT_SECONDS = 10

-- slotIndex -> { userId, baseModel }
local slots: BaseRuntime.Slots = {}

-- Cached assets
local arena: BasePart
local baseIslands: Folder
local basesFolder: Folder
local baseModel: Model?
local DataService: ServerTypes.DataApi
local shrineConstruction: ShrineConstruction.ShrineConstruction?
local baseView: BaseView.BaseView?
local shrineView: ShrineView.ShrineView?
local baseExpansion: BaseExpansionPurchase.BaseExpansionPurchase?
local shrineWorkers: ShrineWorkers.ShrineWorkers?
local shrineUpgradePurchase: ShrineUpgradePurchase.ShrineUpgradePurchase?
local shrineRemoval: ShrineRemoval.ShrineRemoval?
local requestLimiter: RateLimiter.RateLimiter?
local requests: BaseRequests.Requests?
local getBaseRemote: RemoteFunction?
local buildShrineRemote: RemoteFunction?
local expandBaseRemote: RemoteFunction?
local getShrineRemote: RemoteFunction?
local assignShrineRemote: RemoteFunction?
local removeShrineRemote: RemoteFunction?
local upgradeShrineRemote: RemoteFunction?
local dismantleShrineRemote: RemoteFunction?

local playerTroves: { [Player]: Trove.Trove } = {}

-- ===== Utilities =====

local function resolveAssets()
	arena = serviceContext.Instances.Arena
	baseIslands = serviceContext.Instances.BaseIslands
	basesFolder = serviceContext.Instances.Bases
	getBaseRemote = serviceContext.Remotes.Base.GetBase
	buildShrineRemote = serviceContext.Remotes.Base.BuildShrine
	expandBaseRemote = serviceContext.Remotes.Base.ExpandBase
	getShrineRemote = serviceContext.Remotes.Base.GetShrine
	assignShrineRemote = serviceContext.Remotes.Base.AssignShrineWorker
	removeShrineRemote = serviceContext.Remotes.Base.RemoveShrineWorker
	upgradeShrineRemote = serviceContext.Remotes.Base.UpgradeShrine
	dismantleShrineRemote = serviceContext.Remotes.Base.DismantleShrine
	DataService = serviceContext.Services.DataService

	local root = serviceContext.Instances.BaseAssets
	local template = root:FindFirstChild("BaseLevel1")
	baseModel = if template and template:IsA("Model") then template else nil
	if not (baseModel and baseModel:IsA("Model")) then
		log.warn("Missing base model: BaseLevel1")
	end
end

local function getPlayerBase(player: Player): Model?
	for _, slot in pairs(slots) do
		if slot.userId == player.UserId then
			return slot.base
		end
	end
	return nil
end

function BaseService.GetSpawnPoint(player: Player): BasePart?
	local base = getPlayerBase(player)
	if not base or base.Parent ~= basesFolder then
		return nil
	end
	local spawnPart = base:FindFirstChild("Spawn")
	return if spawnPart and spawnPart:IsA("BasePart") then spawnPart else nil
end

local function available(player: Player): boolean
	return lifecycle:IsRunning()
		and typeof(player) == "Instance"
		and player:IsA("Player")
		and player.Parent == Players
end

local function checkAccess(player: Player, data: Types.PlayerDoc): string?
	if not available(player) then
		return "DataUnavailable"
	end
	return BaseAccess.Check(player.UserId, player.Character, data.base, slots, basesFolder)
end

local function getShrineAssets(): Folder?
	local root = serviceContext.Instances.BaseAssets.Parent
	local assets = root and WorldAccessUtil.FindUniqueChild(root, "Shrines")
	return if assets and assets:IsA("Folder") then assets else nil
end

local function checkExpansionSlot(player: Player, slotId: number): string?
	local base = WorldAccessUtil.GetOwnedBase(player.UserId, slots, basesFolder)
	if not base or not WorldAccessUtil.ResolveShrineSlot(base, slotId) then
		return "ShrineUnavailable"
	end
	return nil
end

local function checkPlacement(player: Player, shrineId: string, slotId: number): string?
	local base = WorldAccessUtil.GetOwnedBase(player.UserId, slots, basesFolder)
	if not base or not ShrinePlacement.CanBuild(base, getShrineAssets(), shrineId, slotId) then
		return "ShrineUnavailable"
	end
	return nil
end

function BaseService.GetBase(player: Player): Types.BaseViewResult
	local reader = baseView
	if not reader or not available(player) then
		return { ok = false, code = "DataUnavailable", revision = 0 }
	end
	return reader.Get(player)
end

function BaseService.GetShrine(
	player: Player,
	request: Types.GetShrineRequest
): Types.ShrineViewResult
	local reader = shrineView
	if not reader or not available(player) then
		return { ok = false, code = "DataUnavailable", revision = 0 }
	end
	return reader.Get(player, request)
end

function BaseService.CheckShrineAccess(
	player: Player,
	baseRecord: Types.BaseRecord,
	shrineInstanceId: string
): string?
	if not available(player) then
		return "DataUnavailable"
	end
	return ShrineAccess.Check(
		player.UserId,
		player.Character,
		baseRecord,
		slots,
		basesFolder,
		shrineInstanceId
	)
end

local function checkShrineAccess(
	player: Player,
	data: Types.PlayerDoc,
	shrineInstanceId: string
): string?
	return BaseService.CheckShrineAccess(player, data.base, shrineInstanceId)
end

function BaseService.CheckCraftingAccess(
	player: Player,
	baseRecord: Types.BaseRecord,
	stationInstanceId: string?
): string?
	if
		not lifecycle:IsRunning()
		or typeof(player) ~= "Instance"
		or not player:IsA("Player")
		or player.Parent ~= Players
	then
		return "DataUnavailable"
	end
	return CraftingAccess.Check(
		player.UserId,
		player.Character,
		baseRecord,
		slots,
		basesFolder,
		stationInstanceId
	)
end

local function refreshDisplay(player: Player, layoutChanged: boolean)
	local base = getPlayerBase(player)
	if not base or base.Parent ~= basesFolder then
		return
	end
	local data = DataService.GetLoadedData(player)
	if not data then
		return
	end
	if layoutChanged and not BaseRuntime.RefreshCapacity(base, data.base, getShrineAssets()) then
		return
	end
	ShrineWorkerDisplay.Refresh(base, data, serviceContext.Instances.MythlingAssets)
end

-- Inventory can evolve an assigned Mythling without changing its slot.
function BaseService.RefreshShrineWorkers(player: Player)
	if available(player) then
		refreshDisplay(player, false)
	end
end

-- Replayed receipts must never redraw a past purchase or assignment.
local function refreshBase(
	player: Player,
	result: Types.TransactionResult,
	change: "Layout" | "Workers"
): Types.TransactionResult
	if result.ok and not result.replayed then
		refreshDisplay(player, change == "Layout")
	end
	return result
end

function BaseService.BuildShrine(
	player: Player,
	request: Types.BuildShrineRequest
): Types.TransactionResult
	local construction = shrineConstruction
	if not construction or not available(player) then
		return { ok = false, code = "DataUnavailable", revision = 0 }
	end
	return refreshBase(player, construction.Build(player, request), "Layout")
end

function BaseService.ExpandBase(
	player: Player,
	request: Types.ExpandBaseRequest
): Types.TransactionResult
	local expansion = baseExpansion
	if
		not lifecycle:IsRunning()
		or not expansion
		or typeof(player) ~= "Instance"
		or not player:IsA("Player")
		or player.Parent ~= Players
	then
		return { ok = false, code = "DataUnavailable", revision = 0 }
	end
	return refreshBase(player, expansion.Expand(player, request), "Layout")
end

local function getShrineWorkers(player: Player): ShrineWorkers.ShrineWorkers?
	if
		not lifecycle:IsRunning()
		or typeof(player) ~= "Instance"
		or not player:IsA("Player")
		or player.Parent ~= Players
	then
		return nil
	end
	return shrineWorkers
end

-- Canonical commands own transactions; fresh access checks run inside their callbacks.
function BaseService.AssignShrineWorker(
	player: Player,
	request: Types.AssignShrineWorkerRequest
): Types.TransactionResult
	local workers = getShrineWorkers(player)
	if not workers then
		return { ok = false, code = "DataUnavailable", revision = 0 }
	end
	return refreshBase(player, workers.Assign(player, request), "Workers")
end

function BaseService.RemoveShrineWorker(
	player: Player,
	request: Types.RemoveShrineWorkerRequest
): Types.TransactionResult
	local workers = getShrineWorkers(player)
	if not workers then
		return { ok = false, code = "DataUnavailable", revision = 0 }
	end
	return refreshBase(player, workers.Remove(player, request), "Workers")
end

function BaseService.UpgradeShrine(
	player: Player,
	request: Types.UpgradeShrineRequest
): Types.TransactionResult
	local purchase = shrineUpgradePurchase
	if
		not lifecycle:IsRunning()
		or not purchase
		or typeof(player) ~= "Instance"
		or not player:IsA("Player")
		or player.Parent ~= Players
	then
		return { ok = false, code = "DataUnavailable", revision = 0 }
	end
	return refreshBase(player, purchase.Upgrade(player, request), "Layout")
end

function BaseService.DismantleShrine(
	player: Player,
	request: Types.DismantleShrineRequest
): Types.TransactionResult
	local removal = shrineRemoval
	if
		not lifecycle:IsRunning()
		or not removal
		or typeof(player) ~= "Instance"
		or not player:IsA("Player")
		or player.Parent ~= Players
	then
		return { ok = false, code = "DataUnavailable", revision = 0 }
	end
	return refreshBase(player, removal.Dismantle(player, request), "Layout")
end

local function bindCharacterSpawn(
	player: Player,
	base: Model,
	owner: Trove.Trove,
	isCurrent: () -> boolean
)
	local characterOwner = owner:Extend()
	local activeCharacter: Model? = nil

	local function onCharacter(character: Model)
		if activeCharacter == character then
			return
		end
		activeCharacter = character
		characterOwner:Clean()

		local function teleportWhenReady()
			local root = character:WaitForChild("HumanoidRootPart", CHARACTER_ROOT_TIMEOUT_SECONDS)
			if not isCurrent() or player.Character ~= character or base.Parent ~= basesFolder then
				return
			end
			if not (root and root:IsA("BasePart")) then
				log.warn(`Character root unavailable for userId={player.UserId}`)
				return
			end
			local teleported, message = BaseRuntime.TeleportToBaseSpawn(player, character, base)
			if not teleported then
				log.warn(`Base spawn failed for userId={player.UserId}: {message or "unknown"}`)
			end
		end

		characterOwner:Add(task.defer(function()
			teleportWhenReady()
			characterOwner:Pop(coroutine.running())
		end))
	end

	owner:Connect(player.CharacterAdded, onCharacter)
	owner:Connect(player.CharacterRemoving, function(character: Model)
		if activeCharacter == character then
			activeCharacter = nil
			characterOwner:Clean()
		end
	end)
	if player.Character then
		onCharacter(player.Character)
	end
end

local function handlePlayerAdded(player: Player, isCurrent: () -> boolean)
	if not DataService.Load(player) or not isCurrent() then
		return
	end
	local data = DataService.GetLoadedData(player)
	if not data then
		return
	end
	local playerTrove = lifecycle.trove:Extend()
	playerTroves[player] = playerTrove
	local result, message = BaseRuntime.SpawnBaseFor(
		player,
		slots,
		MAX_SLOTS,
		baseModel,
		data.base,
		arena,
		baseIslands,
		basesFolder,
		getShrineAssets()
	)
	if not result then
		log.warn(message)
	end

	local base = getPlayerBase(player)
	if not base then
		return
	end

	bindCharacterSpawn(player, base, playerTrove, isCurrent)
	if result and base.Parent == basesFolder then
		-- Animator playback requires the restored Base to be in Workspace.
		ShrineWorkerDisplay.Refresh(base, data, serviceContext.Instances.MythlingAssets)
	end
end

local function handlePlayerRemoving(player: Player)
	local owner = playerTroves[player]
	if owner then
		playerTroves[player] = nil
		lifecycle.trove:Remove(owner)
	end
	BaseRuntime.RemoveBaseFor(player, slots)
	if requestLimiter then
		requestLimiter:Forget(player)
	end
end

-- ===== Service lifecycle =====
function BaseService.Init(context: ServerTypes.Context)
	serviceContext = context
	resolveAssets()
	local burst = BaseRequestsConfiguration.requestBurst
	local refill = BaseRequestsConfiguration.requestRefillPerSecond
	assert(
		type(burst) == "number"
			and burst >= 1
			and burst < math.huge
			and burst % 1 == 0
			and type(refill) == "number"
			and refill > 0
			and refill < math.huge,
		"[BaseService] Invalid Base request tuning"
	)
	local limiter = RateLimiter.new(burst, refill)
	requestLimiter = limiter
	shrineConstruction = ShrineConstruction.new(DataService, nil, checkAccess, checkPlacement)
	baseView = BaseView.new(DataService, checkAccess)
	shrineView = ShrineView.new(DataService, checkShrineAccess)
	baseExpansion = BaseExpansionPurchase.new(DataService, checkAccess, checkExpansionSlot)
	requests = BaseRequests.new({
		isAvailable = available,
		allowRequest = function(player: Player): boolean
			return limiter:Allow(player)
		end,
		getBase = function(player: Player): Types.BaseViewResult
			return BaseService.GetBase(player)
		end,
		buildShrine = function(player: Player, input: unknown): Types.TransactionResult
			-- The command validates the whole request at the untrusted-to-typed API boundary.
			return BaseService.BuildShrine(player, input :: Types.BuildShrineRequest)
		end,
		expandBase = function(player: Player, input: unknown): Types.TransactionResult
			return BaseService.ExpandBase(player, input :: Types.ExpandBaseRequest)
		end,
		getShrine = function(player: Player, input: unknown): Types.ShrineViewResult
			return BaseService.GetShrine(player, input :: Types.GetShrineRequest)
		end,
		assignShrineWorker = function(player: Player, input: unknown): Types.TransactionResult
			return BaseService.AssignShrineWorker(player, input :: Types.AssignShrineWorkerRequest)
		end,
		removeShrineWorker = function(player: Player, input: unknown): Types.TransactionResult
			return BaseService.RemoveShrineWorker(player, input :: Types.RemoveShrineWorkerRequest)
		end,
		upgradeShrine = function(player: Player, input: unknown): Types.TransactionResult
			return BaseService.UpgradeShrine(player, input :: Types.UpgradeShrineRequest)
		end,
		dismantleShrine = function(player: Player, input: unknown): Types.TransactionResult
			return BaseService.DismantleShrine(player, input :: Types.DismantleShrineRequest)
		end,
	})
	shrineWorkers = ShrineWorkers.new(DataService, nil, checkShrineAccess)
	shrineUpgradePurchase = ShrineUpgradePurchase.new(DataService, nil, checkShrineAccess)
	shrineRemoval = ShrineRemoval.new(DataService, nil, checkShrineAccess, checkAccess)
end

function BaseService.Start()
	if not lifecycle:Start() then
		return
	end
	local handler = assert(requests, "[BaseService] Init must precede Start")
	local getRemote = assert(getBaseRemote, "[BaseService] GetBase remote is not initialized")
	local buildRemote =
		assert(buildShrineRemote, "[BaseService] BuildShrine remote is not initialized")
	local expandRemote =
		assert(expandBaseRemote, "[BaseService] ExpandBase remote is not initialized")
	getRemote.OnServerInvoke = handler.GetBase
	buildRemote.OnServerInvoke = handler.BuildShrine
	expandRemote.OnServerInvoke = handler.ExpandBase
	local shrineGet = assert(getShrineRemote, "[BaseService] GetShrine remote is not initialized")
	local shrineAssign =
		assert(assignShrineRemote, "[BaseService] AssignShrineWorker remote is not initialized")
	local shrineRemove =
		assert(removeShrineRemote, "[BaseService] RemoveShrineWorker remote is not initialized")
	local shrineUpgrade =
		assert(upgradeShrineRemote, "[BaseService] UpgradeShrine remote is not initialized")
	local shrineDismantle =
		assert(dismantleShrineRemote, "[BaseService] DismantleShrine remote is not initialized")
	shrineGet.OnServerInvoke = handler.GetShrine
	shrineAssign.OnServerInvoke = handler.AssignShrineWorker
	shrineRemove.OnServerInvoke = handler.RemoveShrineWorker
	shrineUpgrade.OnServerInvoke = handler.UpgradeShrine
	shrineDismantle.OnServerInvoke = handler.DismantleShrine
	PlayerUtil.OnPlayer(handlePlayerAdded, lifecycle.trove)
	lifecycle.trove:Connect(Players.PlayerRemoving, handlePlayerRemoving)
end

function BaseService.Stop()
	if not lifecycle:Stop() then
		return
	end
	if getBaseRemote then
		RemoteUtil.ClearServerHandler(getBaseRemote)
	end
	if buildShrineRemote then
		RemoteUtil.ClearServerHandler(buildShrineRemote)
	end
	if expandBaseRemote then
		RemoteUtil.ClearServerHandler(expandBaseRemote)
	end
	if getShrineRemote then
		RemoteUtil.ClearServerHandler(getShrineRemote)
	end
	if assignShrineRemote then
		RemoteUtil.ClearServerHandler(assignShrineRemote)
	end
	if removeShrineRemote then
		RemoteUtil.ClearServerHandler(removeShrineRemote)
	end
	if upgradeShrineRemote then
		RemoteUtil.ClearServerHandler(upgradeShrineRemote)
	end
	if dismantleShrineRemote then
		RemoteUtil.ClearServerHandler(dismantleShrineRemote)
	end
	for player in playerTroves do
		handlePlayerRemoving(player)
	end
	for index in slots do
		BaseRuntime.ClearSlot(slots, index)
	end
	if requestLimiter then
		requestLimiter:Clear()
	end
	requestLimiter = nil
	requests = nil
	shrineConstruction = nil
	baseView = nil
	shrineView = nil
	baseExpansion = nil
	shrineWorkers = nil
	shrineUpgradePurchase = nil
	shrineRemoval = nil
end

return BaseService
