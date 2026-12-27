--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/CraftingMenu
-- One station session. Writes consume a confirmed quote and close over its revision.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Shared = require(ReplicatedStorage.Shared.Types)
local Types = require(script.Parent.Parent.Types)

local CraftingMenu = {}
type View = Shared.CraftingStationView
type Reply = Shared.TransactionResult
type Session = {
	id: string,
	view: View?,
	revision: number,
	reading: boolean,
	writing: boolean,
	receive: (View?, string?) -> (),
	result: (string, Reply?) -> (),
}
type Transport = {
	read: (Shared.GetCraftingStationRequest) -> Shared.CraftingStationViewResult,
	start: (Shared.StartCraftingRequest) -> Reply,
	cancel: (Shared.CancelCraftingRequest) -> Reply,
	collect: (Shared.CollectCraftingRequest) -> Reply,
}

local function remote(name: string): RemoteFunction
	local network = ReplicatedStorage:FindFirstChild("Network")
	local folder = network and network:FindFirstChild("Crafting")
	local endpoint = folder and folder:FindFirstChild(name)
	assert(endpoint and endpoint:IsA("RemoteFunction"), `[CraftingMenu] Missing {name}`)
	return endpoint
end
local network: Transport = {
	read = function(request)
		return remote("GetStation"):InvokeServer(request)
	end,
	start = function(request)
		return remote("StartJob"):InvokeServer(request)
	end,
	cancel = function(request)
		return remote("CancelJob"):InvokeServer(request)
	end,
	collect = function(request)
		return remote("CollectItems"):InvokeServer(request)
	end,
}

function CraftingMenu.new(data: Types.LocalDataApi, requests: Transport?): Types.CraftingSession
	local transport = requests or network
	local pending = Trove.new()
	local current: Session? = nil
	local destroyed = false

	local function close()
		current = nil
		pending:Clean()
	end
	local function revision(): number
		local value = data.Peek("transactionRevision")
		return if type(value) == "number" then value else 0
	end
	local function load(s: Session)
		if s.reading or s.writing or current ~= s then
			return
		end
		s.reading = true
		local previous = s.view
		pending:Add(task.defer(function()
			local requested = s.revision
			local ok, reply = pcall(transport.read, { stationInstanceId = s.id })
			if current ~= s then
				return
			end
			pending:Pop(coroutine.running())
			s.reading = false
			if s.writing then
				return
			end
			if previous ~= s.view then
				load(s)
				return
			end
			if not ok or type(reply) ~= "table" or reply.ok ~= true then
				local code = if ok and type(reply) == "table" then reply.code else nil
				s.view = nil
				s.receive(nil, code or "DataUnavailable")
				return
			end
			local view = reply.view
			if
				type(view) ~= "table"
				or view.stationInstanceId ~= s.id
				or type(view.recipes) ~= "table"
				or type(view.queue) ~= "table"
				or type(view.inbox) ~= "table"
				or type(reply.revision) ~= "number"
			then
				s.view = nil
				s.receive(nil, "DataUnavailable")
				return
			end
			s.revision = math.max(s.revision, revision())
			if reply.revision < s.revision then
				if requested < s.revision then
					load(s)
				else
					s.view = nil
					s.receive(nil, "StaleRevision")
				end
				return
			end
			s.revision, s.view = reply.revision, view
			s.receive(view, nil)
		end))
	end

	local function submit(
		s: Session,
		action: string,
		send: (string, number) -> Reply,
		matches: (Shared.TransactionValues) -> boolean
	): boolean
		if s.writing or not s.view then
			return false
		end
		s.writing = true
		s.view = nil
		local expected = s.revision
		pending:Add(task.defer(function()
			local ok, reply = pcall(send, `{expected}:{HttpService:GenerateGUID(false)}`, expected)
			if current ~= s then
				return
			end
			pending:Pop(coroutine.running())
			local confirmed: Reply? = nil
			if
				ok
				and type(reply) == "table"
				and type(reply.ok) == "boolean"
				and type(reply.revision) == "number"
			then
				local values = reply.values
				if not reply.ok or (type(values) == "table" and matches(values)) then
					confirmed = reply
					s.revision = math.max(s.revision, reply.revision)
				end
			end
			s.writing = false
			s.result(action, confirmed)
			load(s)
		end))
		return true
	end

	return {
		Open = function(id, receive, onResult)
			if destroyed then
				return
			end
			close()
			local s: Session = {
				id = id,
				view = nil,
				revision = revision(),
				reading = false,
				writing = false,
				receive = receive,
				result = onResult,
			}
			current = s
			pending:Connect(data.OnStateChanged, function(key, value)
				if
					key == "transactionRevision"
					and type(value) == "number"
					and value > s.revision
					and current == s
				then
					s.revision = value
					load(s)
				end
			end)
			load(s)
		end,
		Start = function(row)
			local s = current
			if not s or not s.view or not table.find(s.view.recipes, row) or not row.canStart then
				return false
			end
			return submit(s, "Start", function(id, expected)
				return transport.start({
					requestId = id,
					expectedRevision = expected,
					stationInstanceId = s.id,
					recipeId = row.recipeId,
					expectedGoldCost = row.goldCost,
					expectedMaterialId = row.materialId,
					expectedMaterialQuantity = row.materialQuantity,
					expectedDefinitionId = row.resultDefinitionId,
					expectedFinishId = row.resultFinishId,
					expectedQuantity = row.quantity,
					expectedDurationSeconds = row.durationSeconds,
				})
			end, function(values)
				return values.stationInstanceId == s.id
					and type(values.jobId) == "string"
					and values.resultDefinitionId == row.resultDefinitionId
					and values.resultFinishId == row.resultFinishId
			end)
		end,
		Cancel = function(jobId)
			local s = current
			if not s or not s.view then
				return false
			end
			for _, job in s.view.queue do
				if job.jobId == jobId and job.canCancel then
					return submit(s, "Cancel", function(id, expected)
						return transport.cancel({
							requestId = id,
							expectedRevision = expected,
							jobId = jobId,
						})
					end, function(values)
						return values.jobId == jobId
					end)
				end
			end
			return false
		end,
		Collect = function(jobIds)
			local s = current
			if not s or not s.view or #jobIds == 0 then
				return false
			end
			local available: { [string]: boolean } = {}
			for _, item in s.view.inbox do
				available[item.jobId] = true
			end
			local ids = table.clone(jobIds)
			for _, jobId in ids do
				if not available[jobId] then
					return false
				end
				available[jobId] = nil
			end
			return submit(s, "Collect", function(id, expected)
				return transport.collect({
					requestId = id,
					expectedRevision = expected,
					stationInstanceId = s.id,
					jobIds = ids,
				})
			end, function(values)
				return values.stationInstanceId == s.id and values.collected == #ids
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

return table.freeze(CraftingMenu)
