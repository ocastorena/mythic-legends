--!strict
-- ServerScriptService/Services/ProductionService
-- Owns Shrine settlement, checkpoints, and collection.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RemoteUtil = require(ServerScriptService.Infrastructure.RemoteUtil)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local infrastructure = ServerScriptService:WaitForChild("Infrastructure")
local RateLimiter = require(infrastructure:WaitForChild("RateLimiter"))
local LogUtil = require(infrastructure:WaitForChild("LogUtil"))

local ShrineProduction = require(script.ShrineProduction)
local ShrineCollector = require(script.ShrineCollector)
local ProfileProduction = require(script.ProfileProduction)
local ProfileCheckpoints = require(script.ProfileCheckpoints)
local ProductionRequests = require(script.ProductionRequests)
local Production = require(ReplicatedStorage.Shared.Configurations.Production)
local RequestConfiguration = require(ReplicatedStorage.Shared.Configurations.ProductionRequests)
local Types = require(ReplicatedStorage.Shared.Types)
local ServerTypes = require(ServerScriptService.Shared.Types)
local ServiceLifecycle = require(ServerScriptService.Infrastructure.ServiceLifecycle)
local lifecycle = ServiceLifecycle.new("ProductionService")
local shrineProduction: ShrineProduction.ShrineProduction?
local shrineCollector: ShrineCollector.ShrineCollector?
local checkpoints: ProfileCheckpoints.ProfileCheckpoints?
local log = LogUtil.For("ProductionService")

local ProductionService = {}
local shrineRequests: ProductionRequests.Requests?
local shrineRequestLimiter: RateLimiter.RateLimiter?
local collectShrineRemote: RemoteFunction?

local function available(player: Player): boolean
	return lifecycle:IsRunning()
		and typeof(player) == "Instance"
		and player:IsA("Player")
		and player.Parent == Players
end

function ProductionService.Init(serviceContext: ServerTypes.Context)
	local BaseService = serviceContext.Services.BaseService
	assert(
		type(BaseService) == "table" and type(BaseService.CheckShrineAccess) == "function",
		"[ProductionService] BaseService.CheckShrineAccess required"
	)
	local burst, refill =
		RequestConfiguration.requestBurst, RequestConfiguration.requestRefillPerSecond
	assert(
		type(burst) == "number"
			and burst >= 1
			and burst < math.huge
			and burst % 1 == 0
			and type(refill) == "number"
			and refill > 0
			and refill < math.huge,
		"[ProductionService] Invalid Production request tuning"
	)
	local limiter = RateLimiter.new(burst, refill)
	shrineRequestLimiter = limiter
	shrineProduction = ShrineProduction.new(serviceContext.Services.DataService)
	shrineCollector = ShrineCollector.new(
		serviceContext.Services.DataService,
		nil,
		function(player, data, shrineInstanceId)
			return BaseService.CheckShrineAccess(player, data.base, shrineInstanceId)
		end
	)
	collectShrineRemote = serviceContext.Remotes.Production.CollectShrine
	shrineRequests = ProductionRequests.new({
		isAvailable = available,
		allowRequest = function(player: Player): boolean
			return limiter:Allow(player)
		end,
		collectShrine = function(player: Player, input: unknown): Types.TransactionResult
			-- The canonical command owns closed-envelope validation at this untrusted boundary.
			return ProductionService.CollectShrine(player, input :: Types.CollectShrineRequest)
		end,
	})
	serviceContext.Services.DataService.RegisterProfileSettlement(
		"Production",
		ProfileProduction.Settle
	)
	checkpoints = ProfileCheckpoints.new(
		serviceContext.Services.DataService,
		function()
			return Players:GetPlayers()
		end,
		Production.onlineCheckpointIntervalSeconds,
		function(player, code)
			log.error(`Profile checkpoint failed for userId {player.UserId}`, code)
		end
	)
end

function ProductionService.Start()
	if not lifecycle:Start() then
		return
	end
	local scheduler = checkpoints
	assert(scheduler, "[ProductionService] Init must precede Start")
	local handler =
		assert(shrineRequests, "[ProductionService] Shrine requests are not initialized")
	local limiter = assert(
		shrineRequestLimiter,
		"[ProductionService] Shrine request limiter is not initialized"
	)
	local shrineRemote =
		assert(collectShrineRemote, "[ProductionService] CollectShrine remote is not initialized")
	shrineRemote.OnServerInvoke = handler.CollectShrine
	lifecycle.trove:Connect(RunService.Heartbeat, scheduler.Step)
	lifecycle.trove:Connect(Players.PlayerRemoving, function(player: Player)
		limiter:Forget(player)
	end)
end

function ProductionService.Stop()
	if not lifecycle:Stop() then
		return
	end
	if collectShrineRemote then
		RemoteUtil.ClearServerHandler(collectShrineRemote)
	end
	if shrineRequestLimiter then
		shrineRequestLimiter:Clear()
	end
	shrineRequests = nil
	shrineRequestLimiter = nil
	shrineProduction = nil
	shrineCollector = nil
	checkpoints = nil
end

-- Server-only demand settlement, not a timer, save acknowledgement, or remote action.
-- A command that changes workers/inputs must settle on its OWN transaction draft instead of
-- calling this first: separate commits would break settlement-plus-mutation atomicity.
function ProductionService.SettleShrines(player: Player): Types.TransactionResult
	local production = shrineProduction
	if not production or not available(player) then
		return { ok = false, code = "DataUnavailable", revision = 0 }
	end
	return production.Settle(player)
end

function ProductionService.CollectShrine(
	player: Player,
	request: Types.CollectShrineRequest
): Types.TransactionResult
	local collector = shrineCollector
	if not collector or not available(player) then
		return { ok = false, code = "DataUnavailable", revision = 0 }
	end
	return collector.Collect(player, request)
end

return ProductionService
