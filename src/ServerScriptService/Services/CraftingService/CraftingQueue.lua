--!strict
-- ServerScriptService/Services/CraftingService/CraftingQueue
-- Scheduled intervals keep waiting jobs in FIFO order even if an entire queue finishes offline.

local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local Crafting = require(Shared.Configurations.Crafting)

type JobMap = { [string]: Types.CraftingJob }
type Scheduled = { id: string, receipt: Types.CraftingReceipt }

local CraftingQueue = {}

local function ordered(jobs: JobMap): { Scheduled }
	local list: { Scheduled } = {}
	for id, job in jobs do
		if job.status == "Active" and job.receipt then
			table.insert(list, { id = id, receipt = job.receipt })
		end
	end
	table.sort(list, function(left: Scheduled, right: Scheduled)
		return left.receipt.startedAt < right.receipt.startedAt
	end)
	return list
end

-- Receipt shapes have already been validated. Two old simultaneous promises must not
-- silently turn into a valid queue. Only newly admitted jobs can wait behind another job.
function CraftingQueue.Valid(jobs: JobMap): boolean
	local previous: Types.CraftingReceipt? = nil
	for _, entry in ordered(jobs) do
		local receipt = entry.receipt
		if
			previous
			and (
				not receipt.enqueuedAt
				or receipt.startedAt ~= previous.completesAt
				or receipt.stationId ~= previous.stationId
				or receipt.craftingStationId ~= previous.craftingStationId
				or receipt.enqueuedAt < (previous.enqueuedAt or previous.startedAt)
			)
		then
			return false
		end
		previous = receipt
	end
	return true
end

-- A paid job must have room for its eventual Inbox entry. Completed/Cancelled records
-- are bounded history and consume neither a queue slot nor an Inbox entry.
function CraftingQueue.Next(
	jobs: JobMap,
	now: number,
	station: Types.CraftingStationRecord
): (number, string?)
	local startAt = now
	local active = 0
	local ready = 0
	local legacy = false
	for _, job in jobs do
		local receipt = job.receipt
		if
			(job.status == "Active" or job.status == "Ready")
			and receipt
			and (
				receipt.stationId ~= station.id
				or receipt.craftingStationId ~= station.craftingStationId
			)
		then
			return now, "InvalidCraftingState"
		end
		if job.status == "Active" then
			if not receipt then
				legacy = true
				continue
			end
			if now < (receipt.enqueuedAt or receipt.startedAt) then
				return now, "InvalidTimestamp"
			end
			startAt = math.max(startAt, receipt.completesAt)
			active += 1
		elseif job.status == "Ready" then
			ready += 1
		end
	end
	if legacy then
		return now, "UnsupportedLegacyJob"
	elseif active >= Crafting.maxQueue then
		return now, "QueueFull"
	elseif active + ready >= Crafting.maxInbox then
		return now, "InboxFull"
	end
	return startAt, nil
end

-- Called before releasing the cancelled job. Only its successors move up. Retain each
-- paid duration, including any fractional part of the running job's remaining time.
function CraftingQueue.Remove(jobs: JobMap, jobId: string, now: number): boolean
	local list = ordered(jobs)
	local last = list[#list].receipt
	if now < (last.enqueuedAt or last.startedAt) then
		-- A clock regression must not move a successor before it was paid for.
		return false
	end
	local startAt: number? = nil
	for _, entry in list do
		local receipt = entry.receipt
		if entry.id == jobId then
			startAt = math.max(now, receipt.startedAt)
		elseif startAt then
			local duration = receipt.completesAt - receipt.startedAt
			receipt.startedAt = startAt
			receipt.completesAt = startAt + duration
			startAt = receipt.completesAt
		end
	end
	return true
end

return table.freeze(CraftingQueue)
