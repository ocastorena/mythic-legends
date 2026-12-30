--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/ShrineMenu
-- One selected Shrine per open. Checkpoints and commands refresh the same confirmed view.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Shared = require(ReplicatedStorage.Shared.Types)
local Types = require(script.Parent.Parent.Types)

local ShrineMenu = {}

type Transport = {
	getShrine: (Shared.GetShrineRequest) -> Shared.ShrineViewResult,
	assign: (Shared.AssignShrineWorkerRequest) -> Shared.TransactionResult,
	remove: (Shared.RemoveShrineWorkerRequest) -> Shared.TransactionResult,
	collect: (Shared.CollectShrineRequest) -> Shared.TransactionResult,
	upgrade: (Shared.UpgradeShrineRequest) -> Shared.TransactionResult,
}
type Session = {
	id: string,
	receive: (Shared.ShrineView?, string?) -> (),
	onResult: (string, Shared.TransactionResult?) -> (),
	view: Shared.ShrineView?,
	revision: number,
	reading: boolean,
	writing: boolean,
}

local function remote(group: string, name: string): RemoteFunction
	local network = ReplicatedStorage:FindFirstChild("Network")
	local folder = network and network:FindFirstChild(group)
	local endpoint = folder and folder:FindFirstChild(name)
	assert(endpoint and endpoint:IsA("RemoteFunction"), `[ShrineMenu] Missing {group}.{name}`)
	return endpoint
end

local networkRequests: Transport = {
	getShrine = function(request)
		return remote("Base", "GetShrine"):InvokeServer(request)
	end,
	assign = function(request)
		return remote("Base", "AssignShrineWorker"):InvokeServer(request)
	end,
	remove = function(request)
		return remote("Base", "RemoveShrineWorker"):InvokeServer(request)
	end,
	collect = function(request)
		return remote("Production", "CollectShrine"):InvokeServer(request)
	end,
	upgrade = function(request)
		return remote("Base", "UpgradeShrine"):InvokeServer(request)
	end,
}

local function available(view: Shared.ShrineView, workerId: string): boolean
	for _, worker in view.availableWorkers do
		if worker.workerId == workerId then
			return true
		end
	end
	return false
end

function ShrineMenu.new(data: Types.LocalDataApi, requests: Transport?): Types.ShrineMenuSession
	local transport = requests or networkRequests
	local pending = Trove.new()
	local current: Session? = nil
	local destroyed = false

	local function close()
		current = nil
		pending:Clean()
	end

	local function revision(): number
		local latest = data.Peek("transactionRevision")
		return if type(latest) == "number" then latest else 0
	end

	local function load(session: Session)
		if session.reading or session.writing then
			return
		end
		session.reading = true
		local previous = session.view
		pending:Add(task.defer(function()
			-- A click can consume the view before a deferred refresh even starts.
			if session.writing then
				pending:Pop(coroutine.running())
				session.reading = false
				return
			end
			local requested = session.revision
			local ok, result = pcall(transport.getShrine, { shrineInstanceId = session.id })
			if current ~= session then
				return
			end
			pending:Pop(coroutine.running())
			session.reading = false
			if session.writing then
				return
			end
			-- A command consumed this view while the read was yielding. Only its post-command
			-- read can re-enable actions, even if the command's reply was lost.
			if previous ~= session.view then
				load(session)
				return
			end
			if not ok or type(result) ~= "table" or result.ok ~= true then
				local code = if ok and type(result) == "table" then result.code else nil
				if code and code ~= "DataUnavailable" and code ~= "RateLimited" then
					session.view = nil
				end
				session.receive(session.view, code or "DataUnavailable")
				return
			end
			local view = result.view
			if
				type(view) ~= "table"
				or view.shrineInstanceId ~= session.id
				or type(view.slots) ~= "table"
				or type(view.availableWorkers) ~= "table"
				or type(result.revision) ~= "number"
			then
				session.receive(previous, "DataUnavailable")
				return
			end
			session.revision = math.max(session.revision, revision())
			if result.revision < session.revision then
				-- Coalesce all newer checkpoint notifications into one follow-up read.
				if requested < session.revision then
					load(session)
				else
					session.receive(previous, "StaleRevision")
				end
				return
			end
			session.view = view
			session.revision = result.revision
			session.receive(view, nil)
		end))
	end

	local function submit(
		session: Session,
		action: string,
		send: (string, number) -> Shared.TransactionResult,
		matches: (Shared.TransactionValues) -> boolean
	): boolean
		-- Invalidate before yielding. Repeated taps cannot enqueue another write.
		session.view = nil
		session.writing = true
		pending:Add(task.defer(function()
			local expected = math.max(session.revision, revision())
			local ok, reply = pcall(send, `{expected}:{HttpService:GenerateGUID(false)}`, expected)
			if current ~= session then
				return
			end
			pending:Pop(coroutine.running())
			local confirmed: Shared.TransactionResult? = nil
			if
				ok
				and type(reply) == "table"
				and type(reply.ok) == "boolean"
				and type(reply.revision) == "number"
			then
				local values = reply.values
				if
					not reply.ok
					or (
						type(values) == "table"
						and values.shrineInstanceId == session.id
						and matches(values)
					)
				then
					confirmed = reply
					session.revision = math.max(session.revision, reply.revision)
				end
			end
			session.writing = false
			session.onResult(action, confirmed)
			if current == session then
				load(session)
			end
		end))
		return true
	end

	local function changeWorker(
		action: "Assign" | "Remove",
		slotId: number,
		workerId: string
	): boolean
		local session = current
		if not session or not session.view then
			return false
		end
		local view = session.view
		local slot = view.slots[slotId]
		if not slot or slot.slotId ~= slotId then
			return false
		end
		local occupant = if slot.worker then slot.worker.workerId else slot.unavailableWorkerId
		if action == "Assign" then
			if occupant or not available(view, workerId) then
				return false
			end
		elseif occupant ~= workerId then
			return false
		end
		return submit(session, action, function(id, expected)
			if action == "Assign" then
				return transport.assign({
					requestId = id,
					expectedRevision = expected,
					shrineInstanceId = session.id,
					slotId = slotId,
					workerId = workerId,
				})
			end
			return transport.remove({
				requestId = id,
				expectedRevision = expected,
				shrineInstanceId = session.id,
				slotId = slotId,
				expectedWorkerId = workerId,
			})
		end, function(values)
			return values.slotId == slotId and values.workerId == workerId
		end)
	end

	return {
		Open = function(shrineInstanceId, receive, onResult)
			if destroyed then
				return
			end
			close()
			local session: Session = {
				id = shrineInstanceId,
				receive = receive,
				onResult = onResult,
				revision = revision(),
				reading = false,
				writing = false,
				view = nil,
			}
			current = session
			pending:Connect(data.OnStateChanged, function(key, value)
				if
					current == session
					and key == "transactionRevision"
					and type(value) == "number"
					and value > session.revision
				then
					session.revision = value
					load(session)
				end
			end)
			load(session)
		end,
		Assign = function(slotId, workerId)
			return changeWorker("Assign", slotId, workerId)
		end,
		Remove = function(slotId, expectedWorkerId)
			return changeWorker("Remove", slotId, expectedWorkerId)
		end,
		Collect = function(quantity)
			local session = current
			if not session or not session.view then
				return false
			end
			local view = session.view
			if
				not view.canCollect
				or type(quantity) ~= "number"
				or quantity % 1 ~= 0
				or quantity < 1
				or quantity > view.collectable
			then
				return false
			end
			return submit(session, "Collect", function(id, expected)
				return transport.collect({
					requestId = id,
					expectedRevision = expected,
					shrineInstanceId = session.id,
					expectedMaterialId = view.materialId,
					quantity = quantity,
				})
			end, function(values)
				return values.materialId == view.materialId
					and values.collected == quantity
					and type(values.remaining) == "number"
			end)
		end,
		Upgrade = function(offer)
			local session = current
			if not session or not session.view then
				return false
			end
			-- Only the active view's quote can confirm. Another Shrine may have identical prices.
			local quote = session.view.upgrade
			if not quote or quote ~= offer or not quote.canUpgrade then
				return false
			end
			return submit(session, "Upgrade", function(id, expected)
				return transport.upgrade({
					requestId = id,
					expectedRevision = expected,
					shrineInstanceId = session.id,
					expectedLevel = quote.expectedLevel,
					expectedMaterialId = quote.materialId,
					expectedGoldCost = quote.goldCost,
					expectedMaterialQuantity = quote.materialQuantity,
				})
			end, function(values)
				return values.previousLevel == quote.expectedLevel
					and values.level == quote.level
					and values.materialId == quote.materialId
					and values.goldSpent == quote.goldCost
					and values.materialsSpent == quote.materialQuantity
			end)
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

return table.freeze(ShrineMenu)
