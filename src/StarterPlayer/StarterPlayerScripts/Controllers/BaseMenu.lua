--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/BaseMenu
-- Each open owns its reads and purchase replies. Submit each confirmed quote at most once.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Shared = require(ReplicatedStorage.Shared.Types)
local Types = require(script.Parent.Parent.Types)

local BaseMenu = {}

type Transport = {
	getBase: () -> Shared.BaseViewResult,
	buildShrine: (Shared.BuildShrineRequest) -> Shared.TransactionResult,
	expandBase: (Shared.ExpandBaseRequest) -> Shared.TransactionResult,
	dismantleShrine: (Shared.DismantleShrineRequest) -> Shared.TransactionResult,
}
type Session = {
	receive: (Shared.BaseView?, string?) -> (),
	onResult: (Shared.TransactionResult?, Types.BaseAction, number) -> (),
	view: Shared.BaseView?,
	revision: number,
}

local function remote(name: string): RemoteFunction
	local network = ReplicatedStorage:FindFirstChild("Network")
	local base = network and network:FindFirstChild("Base")
	local endpoint = base and base:FindFirstChild(name)
	assert(endpoint and endpoint:IsA("RemoteFunction"), `[BaseMenu] Missing Base.{name}`)
	return endpoint
end

local networkRequests: Transport = {
	getBase = function()
		return remote("GetBase"):InvokeServer()
	end,
	buildShrine = function(request)
		return remote("BuildShrine"):InvokeServer(request)
	end,
	expandBase = function(request)
		return remote("ExpandBase"):InvokeServer(request)
	end,
	dismantleShrine = function(request)
		return remote("DismantleShrine"):InvokeServer(request)
	end,
}

function BaseMenu.new(peek: (string) -> any?, requests: Transport?): Types.BaseMenuSession
	local transport = requests or networkRequests
	local pending = Trove.new()
	local current: Session? = nil
	local destroyed = false

	-- Production checkpoints can advance the profile while the menu is open. Keep the
	-- displayed quote and selected target, using the newest confirmed transaction revision.
	local function revision(session: Session): number
		local latest = peek("transactionRevision")
		return if type(latest) == "number"
			then math.max(session.revision, latest)
			else session.revision
	end

	local function close()
		current = nil
		pending:Clean()
	end

	local function load(session: Session)
		pending:Add(task.defer(function()
			local ok, result = pcall(transport.getBase)
			if current ~= session then
				return
			end
			pending:Pop(coroutine.running())
			if not ok or type(result) ~= "table" then
				session.receive(nil, "DataUnavailable")
				return
			end
			local view = result.view
			if
				result.ok ~= true
				or type(result.revision) ~= "number"
				or type(view) ~= "table"
				or type(view.status) ~= "table"
				or type(view.shrines) ~= "table"
				or type(view.buildOffers) ~= "table"
			then
				session.receive(nil, result.code or "DataUnavailable")
				return
			end
			session.view = view
			session.revision = result.revision
			session.receive(view, nil)
		end))
	end

	local function submit(
		session: Session,
		send: () -> Shared.TransactionResult,
		action: Types.BaseAction,
		slot: number
	)
		-- Consume the quote before deferring so a second tap cannot queue another purchase.
		session.view = nil
		pending:Add(task.defer(function()
			local ok, reply = pcall(send)
			if current ~= session then
				return
			end
			pending:Pop(coroutine.running())
			local result = if ok
					and type(reply) == "table"
					and type(reply.ok) == "boolean"
				then reply
				else nil
			session.onResult(result, action, slot)
			if current == session then
				load(session)
			end
		end))
	end

	return {
		Open = function(receive, onResult)
			if destroyed then
				return
			end
			close()
			local session: Session =
				{ receive = receive, onResult = onResult, revision = 0, view = nil }
			current = session
			load(session)
		end,
		Build = function(shrineId, slot)
			local session = current
			if not session or not session.view then
				return false
			end
			local view = session.view
			if
				type(slot) ~= "number"
				or slot % 1 ~= 0
				or slot < 1
				or slot > view.status.unlockedShrineSlots
			then
				return false
			end
			for _, owned in view.shrines do
				if owned.buildSlotId == slot then
					return false
				end
			end
			for _, offer in view.buildOffers do
				if offer.shrineId == shrineId and offer.canBuild then
					local expected = revision(session)
					local request: Shared.BuildShrineRequest = {
						requestId = `{expected}:{HttpService:GenerateGUID(false)}`,
						expectedRevision = expected,
						expectedMaterialId = offer.materialId,
						expectedMaterialQuantity = offer.materialQuantity,
						shrineId = shrineId,
						buildSlotId = slot,
					}
					submit(session, function()
						return transport.buildShrine(request)
					end, "Build", slot)
					return true
				end
			end
			return false
		end,
		Expand = function()
			local session = current
			if not session or not session.view then
				return false
			end
			local offer = session.view.expansion
			if not offer or not offer.canPurchase then
				return false
			end
			local expected = revision(session)
			local request: Shared.ExpandBaseRequest = {
				requestId = `{expected}:{HttpService:GenerateGUID(false)}`,
				expectedRevision = expected,
				expectedUpgradeCount = offer.expectedUpgradeCount,
				expectedGoldCost = offer.goldCost,
			}
			submit(session, function()
				return transport.expandBase(request)
			end, "Unlock", offer.nextUnlockedSlots)
			return true
		end,
		Dismantle = function(slot)
			local session = current
			if not session or not session.view then
				return false
			end
			for _, owned in session.view.shrines do
				if owned.buildSlotId == slot and owned.stored == 0 then
					local expected = revision(session)
					local request: Shared.DismantleShrineRequest = {
						requestId = `{expected}:{HttpService:GenerateGUID(false)}`,
						expectedRevision = expected,
						shrineInstanceId = owned.id,
						expectedLevel = owned.level,
						expectedBuildSlotId = slot,
					}
					submit(session, function()
						return transport.dismantleShrine(request)
					end, "Dismantle", slot)
					return true
				end
			end
			return false
		end,
		Close = close,
		Destroy = function()
			if not destroyed then
				destroyed = true
				close()
				pending:Destroy()
			end
		end,
	}
end

return table.freeze(BaseMenu)
