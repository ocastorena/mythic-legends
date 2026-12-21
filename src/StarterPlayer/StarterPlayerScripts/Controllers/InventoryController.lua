--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/InventoryController

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage.Shared.Types)
local Types = require(script.Parent.Parent.Types)
local Trove = require(ReplicatedStorage.Packages.Trove)

local InventoryController = {}

-- Quotes come from the selected copy and the revision shown at confirmation time.
function InventoryController.SubmitMythlingAction(action: Types.MythlingAction): (boolean, string)
	local remote = ReplicatedStorage.Network.Inventory:FindFirstChild(action.name)
	if not remote or not remote:IsA("RemoteFunction") then
		return false, "DataUnavailable"
	end
	local ok, result = pcall(remote.InvokeServer, remote, action.request)
	if not ok or type(result) ~= "table" then
		return false, "DataUnavailable"
	end
	return result.ok == true, tostring(result.code)
end

local lifetime = Trove.new()
local hasStopped = false
local generation = 0
local isInitialized = false
local deleteMythling: RemoteFunction

function InventoryController.SubmitMaterialAction(
	action: Types.MaterialAction
): Shared.TransactionResult?
	local ticket = generation
	local remote = ReplicatedStorage.Network.Inventory:FindFirstChild(action.name)
	if hasStopped or not remote or not remote:IsA("RemoteFunction") then
		return nil
	end
	local ok, result = pcall(remote.InvokeServer, remote, action.request)
	if not ok or hasStopped or ticket ~= generation or type(result) ~= "table" then
		return nil
	end
	return result
end

function InventoryController.Init(_context: Types.ClientContext)
	if isInitialized then
		return
	end
	isInitialized = true
	deleteMythling = ReplicatedStorage:WaitForChild("Network")
		:WaitForChild("Inventory")
		:WaitForChild("DeleteMythling") :: RemoteFunction
end

function InventoryController.Start()
	assert(isInitialized and not hasStopped, "[InventoryController] A live controller is required")
end

function InventoryController.DeleteMythling(mythlingId: string): boolean
	assert(isInitialized, "[InventoryController] Init must run before DeleteMythling")
	if mythlingId == "" then
		return false
	end
	local requestGeneration = generation
	local success, response = pcall(deleteMythling.InvokeServer, deleteMythling, mythlingId)
	if hasStopped or requestGeneration ~= generation then
		return false
	end
	if not success then
		warn("[InventoryController] Delete Mythling request failed")
		return false
	end
	return type(response) == "table" and response.ok == true
end

-- Equipment and combatLoadout already replicate together through LocalData. Only mutations
-- need a round trip. A reply belongs to the exact selection that issued it.
function InventoryController.BindEquipmentView(
	onPending: (boolean) -> (),
	onResult: (boolean, string) -> ()
): Types.InventoryEquipmentSession
	assert(isInitialized and not hasStopped, "[InventoryController] A live controller is required")
	local view = lifetime:Extend()
	local selected: string? = nil
	local pending = false
	local destroyed = false
	local serial = 0
	local function selectItem(id: string?)
		if destroyed or selected == id then
			return
		end
		selected = id
		serial += 1
		view:Clean()
		if pending then
			pending = false
			onPending(false)
		end
	end
	local function submit(action: Types.EquipmentAction)
		local id = if action.name == "UnequipEquipment"
			then action.request.expectedInstanceId
			else action.request.instanceId
		if destroyed or hasStopped or pending or not selected or selected ~= id then
			return
		end
		local folder: Instance = if action.name == "SellEquipment"
			then ReplicatedStorage.Network.Inventory
			else ReplicatedStorage.Network.Combat
		local remote = folder:FindFirstChild(action.name)
		if not remote or not remote:IsA("RemoteFunction") then
			onResult(false, "DataUnavailable")
			return
		end
		local ticket = serial
		pending = true
		onPending(true)
		view:Add(task.defer(function()
			local ok, result = pcall(remote.InvokeServer, remote, action.request)
			if destroyed or hasStopped or ticket ~= serial then
				return
			end
			view:Pop(coroutine.running())
			pending = false
			onPending(false)
			if not ok or type(result) ~= "table" then
				onResult(false, "DataUnavailable")
			else
				onResult(result.ok == true, tostring(result.code))
			end
		end))
	end
	return {
		Select = selectItem,
		Submit = submit,
		Destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			if not hasStopped then
				lifetime:Remove(view)
			end
		end,
	}
end

function InventoryController.Stop()
	if hasStopped then
		return
	end
	hasStopped = true
	generation += 1
	lifetime:Destroy()
end

return InventoryController
