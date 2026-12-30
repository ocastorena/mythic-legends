--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/InventoryRequest

local HttpService = game:GetService("HttpService")
local Types = require(script.Parent.Parent.Parent.Parent.Types)

-- Bind the request once at submission. A checkpoint can advance the profile while a
-- dialog is open without changing the item or price the player reviewed.
return function(data: Types.LocalDataApi): { requestId: string, expectedRevision: number }?
	local revision = data.Peek("transactionRevision")
	if type(revision) ~= "number" then
		return nil
	end
	return {
		requestId = `{revision}:{HttpService:GenerateGUID(false)}`,
		expectedRevision = revision,
	}
end
