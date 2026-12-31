--!strict
-- ServerScriptService/Services/ProductionService/ProfileCheckpoints
-- Publish due Shrine output between regular online checkpoints. Never load or request a save.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Types = require(ReplicatedStorage.Shared.Types)
local Production = require(ReplicatedStorage.Shared.Configurations.Production)
local ShrineAccounting = require(ServerScriptService.Shared.ShrineAccounting)
local ShrineAccrual = require(ServerScriptService.Shared.ShrineAccrual)

local ProfileCheckpoints = {}

export type DataSource = {
	GetLoadedData: (Player) -> Types.PlayerDoc?,
	Checkpoint: (Player) -> Types.TransactionResult,
}
export type ProfileCheckpoints = { Step: (number) -> () }
type Deadline = { revision: number, readyAt: number? }

local function nextMaterial(data: Types.PlayerDoc): number?
	local shrines = data.base.shrines
	if not shrines or not next(shrines) then
		return nil
	end
	local snapshot = ShrineAccounting.ReadSnapshot(data)
	if not snapshot then
		return nil
	end
	local earliest: number? = nil
	for id in snapshot.state.shrines do
		local output = ShrineAccrual.ReadProduction(snapshot.state, id, snapshot.metadata)
		local readyAt = if output then output.readyAt else nil
		if readyAt and (not earliest or readyAt < earliest) then
			earliest = readyAt
		end
	end
	return earliest
end

local function revision(data: Types.PlayerDoc): number
	local transactions = data.transactions
	return if transactions then transactions.revision else 0
end

function ProfileCheckpoints.new(
	DataService: DataSource,
	players: () -> { Player },
	intervalSeconds: number,
	onFailure: ((Player, string) -> ())?,
	clock: (() -> number)?
): ProfileCheckpoints
	assert(
		intervalSeconds == intervalSeconds and intervalSeconds > 0 and intervalSeconds < math.huge,
		"[ProductionService.ProfileCheckpoints] A positive finite interval is required"
	)
	local checkInterval = Production.deadlineCheckIntervalSeconds
	assert(checkInterval > 0 and checkInterval < math.huge, "Invalid production check interval")
	local now = clock or function(): number
		return workspace:GetServerTimeNow()
	end
	-- A profile keeps its identity across commits. A replacement session must
	-- never inherit the departing profile's deadline, even at the same revision.
	local deadlines: { [Types.PlayerDoc]: Deadline } = setmetatable({}, { __mode = "k" })
	local function due(data: Types.PlayerDoc, timestamp: number): boolean
		local cached = deadlines[data]
		local current = revision(data)
		if not cached or cached.revision ~= current then
			cached = { revision = current, readyAt = nextMaterial(data) }
			deadlines[data] = cached
		end
		local readyAt = cached.readyAt
		return readyAt ~= nil and readyAt <= timestamp
	end

	local elapsed, sinceCheck = 0, 0
	local api = {}
	function api.Step(deltaSeconds: number)
		if deltaSeconds ~= deltaSeconds or deltaSeconds <= 0 or deltaSeconds == math.huge then
			return
		end
		elapsed += deltaSeconds
		sinceCheck += deltaSeconds
		local regular = elapsed >= intervalSeconds
		if not regular and sinceCheck < checkInterval then
			return
		end
		sinceCheck %= checkInterval
		elapsed %= intervalSeconds
		local timestamp = now()
		for _, player in players() do
			local data = DataService.GetLoadedData(player)
			if data and (regular or due(data, timestamp)) then
				-- One authoritative transaction covers all due Shrines, missed ticks
				-- and a coincident regular checkpoint. No award comes from a timer.
				local result = DataService.Checkpoint(player)
				-- On failure, wait for the next revision or regular checkpoint to retry.
				deadlines[data] = if result.ok
					then nil
					else { revision = revision(data), readyAt = nil }
				local report = onFailure
				if not result.ok and result.code ~= "DataUnavailable" and report then
					report(player, result.code or "CheckpointFailed")
				end
			end
		end
	end
	return api
end

return table.freeze(ProfileCheckpoints)
