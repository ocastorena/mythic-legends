--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/ShopView
-- Each open owns one read and the next server-defined refresh deadline.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Shared = require(ReplicatedStorage.Shared.Types)

local ShopView = {}

local function endpoint(name: string): RemoteFunction?
	local network = ReplicatedStorage:FindFirstChild("Network")
	local shop = network and network:FindFirstChild("Shop")
	local remote = shop and shop:FindFirstChild(name)
	return if remote and remote:IsA("RemoteFunction") then remote else nil
end

local function getShop(): Shared.ShopViewResult
	local remote = endpoint("GetShop")
	if not remote then
		return { ok = false, code = "DataUnavailable", revision = 0 }
	end
	return remote:InvokeServer()
end

local function buyOffer(payload: Shared.BuyShopOfferRequest): Shared.BuyShopOfferResult
	local remote = assert(endpoint("BuyOffer"), "Shop unavailable")
	return remote:InvokeServer(payload)
end

local function serverTime(): number
	return workspace:GetServerTimeNow()
end

function ShopView.new(
	request: (() -> Shared.ShopViewResult)?,
	clock: (() -> number)?,
	purchase: ((Shared.BuyShopOfferRequest) -> Shared.BuyShopOfferResult)?,
	peek: ((string) -> unknown)?
)
	local read = request or getShop
	local send = purchase or buyOffer
	local now = clock or serverTime
	local pending = Trove.new()
	local generation = 0
	local destroyed = false
	local current: Shared.ShopViewResult? = nil
	local display: ((Shared.ShopView?) -> ())? = nil

	local function close()
		generation += 1
		current = nil
		display = nil
		pending:Clean()
	end

	local function open(receive: (Shared.ShopView?) -> (), initial: Shared.ShopViewResult?)
		if destroyed then
			return
		end
		close()
		display = receive
		local ticket = generation
		local lastDeadline = 0
		local function load()
			current = nil
			local ok, result = true, initial
			initial = nil
			if not result then
				ok, result = pcall(read)
			end
			if ticket ~= generation then
				return
			end
			pending:Pop(coroutine.running())
			local view = if ok
					and type(result) == "table"
					and result.ok == true
					and type(result.revision) == "number"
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
				current = result
				receive(view)
			end
		end
		pending:Add(task.defer(load))
	end

	local function buy(
		offer: Shared.ShopOfferView,
		quantity: number,
		onResult: (Shared.TransactionResult?) -> ()
	): boolean
		local quote, receive = current, display
		local view = quote and quote.view
		if
			not quote
			or not receive
			or not view
			or now() >= view.refreshAt
			or not table.find(view.offers, offer)
			or offer.kind ~= "Material"
			or not offer.materialId
			or offer.purchaseCode
			or quantity % 1 ~= 0
			or quantity < 1
			or quantity > offer.maxPurchasable
			or quantity > offer.remainingStock
		then
			return false
		end
		-- Checkpoints can advance the profile while the player reviews the same offer.
		local latest = if peek then peek("transactionRevision") else nil
		local revision = if type(latest) == "number"
			then math.max(quote.revision, latest)
			else quote.revision
		local payload: Shared.BuyShopOfferRequest = {
			requestId = `{revision}:{HttpService:GenerateGUID(false)}`,
			expectedRevision = revision,
			periodId = view.periodId,
			offerId = offer.offerId,
			offerRevision = offer.offerRevision,
			quantity = quantity,
		}
		-- One submission consumes this exact quote. A refresh can never retry the purchase.
		close()
		local ticket = generation
		pending:Add(task.defer(function()
			local ok, reply = pcall(send, payload)
			if ticket ~= generation then
				return
			end
			pending:Pop(coroutine.running())
			local result = if ok and type(reply) == "table" then reply.transaction else nil
			onResult(
				if type(result) == "table" and type(result.ok) == "boolean" then result else nil
			)
			if ticket == generation then
				open(receive, if ok and type(reply) == "table" then reply.shop else nil)
			end
		end))
		return true
	end

	return {
		Open = function(receive: (Shared.ShopView?) -> ())
			open(receive, nil)
		end,
		Buy = buy,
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
