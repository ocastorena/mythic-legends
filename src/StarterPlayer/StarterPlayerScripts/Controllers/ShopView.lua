--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/ShopView
-- Each open owns one read and the next server-defined refresh deadline.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Shared = require(ReplicatedStorage.Shared.Types)

local ShopView = {}

local function getShop(): Shared.ShopViewResult
	local network = ReplicatedStorage:FindFirstChild("Network")
	local shop = network and network:FindFirstChild("Shop")
	local remote = shop and shop:FindFirstChild("GetShop")
	if not remote or not remote:IsA("RemoteFunction") then
		return { ok = false, code = "DataUnavailable", revision = 0 }
	end
	return remote:InvokeServer()
end

local function serverTime(): number
	return workspace:GetServerTimeNow()
end

function ShopView.new(request: (() -> Shared.ShopViewResult)?, clock: (() -> number)?)
	local read = request or getShop
	local now = clock or serverTime
	local pending = Trove.new()
	local generation = 0
	local destroyed = false

	local function close()
		generation += 1
		pending:Clean()
	end

	local function open(receive: (Shared.ShopView?) -> ())
		if destroyed then
			return
		end
		close()
		local ticket = generation
		local lastDeadline = 0
		local function load()
			local ok, result = pcall(read)
			if ticket ~= generation then
				return
			end
			pending:Pop(coroutine.running())
			local view = if ok
					and type(result) == "table"
					and result.ok == true
				then result.view
				else nil
			if
				type(view) ~= "table"
				or type(view.offers) ~= "table"
				or type(view.upgrades) ~= "table"
				or type(view.refreshAt) ~= "number"
				or not (view.refreshAt > lastDeadline and view.refreshAt < math.huge)
			then
				receive(nil)
				return
			end

			-- A response may cross the deadline in transit. Request the new period
			-- without displaying expired stock. A repeated deadline ends the session's reads.
			lastDeadline = view.refreshAt
			local remaining = lastDeadline - now()
			pending:Add(task.delay(math.max(0, remaining), load))
			if remaining > 0 then
				receive(view)
			end
		end
		pending:Add(task.defer(load))
	end

	return {
		Open = open,
		Close = close,
		Destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			close()
			pending:Destroy()
		end,
	}
end

return table.freeze(ShopView)
