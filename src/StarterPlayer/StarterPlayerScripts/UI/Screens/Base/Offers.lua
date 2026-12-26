--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base/Offers
-- Keep the server's quote intact even when a Shrine has no placeable model yet.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage.Shared.Configurations
local Shared = require(ReplicatedStorage.Shared.Types)
local Bases = require(Config.Bases)
local Shrines = require(Config.Shrines)

export type Option = { offer: Shared.ShrineBuildOffer, available: boolean }

local Offers = {}
local order: { [string]: number } = {}
for index, materialId in require(Config.UpgradeMaterials) do
	order[materialId] = index
end

function Offers.List(view: Shared.BaseView, templates: { [string]: string }?): { Option }
	local models = templates or Bases.shrineTemplates
	local options: { Option } = {}
	for _, offer in view.buildOffers do
		if Shrines[offer.shrineId] then
			local model = models[offer.shrineId]
			table.insert(options, { offer = offer, available = model ~= nil and model ~= "" })
		end
	end
	table.sort(options, function(left: Option, right: Option)
		local a, b = left.offer.shrineId, right.offer.shrineId
		local first = order[Shrines[a].materialId] or math.huge
		local second = order[Shrines[b].materialId] or math.huge
		return if first == second then a < b else first < second
	end)
	return options
end

function Offers.Selected(options: { Option }, preferred: string?): Shared.ShrineBuildOffer?
	for _, option in options do
		if option.available and (preferred == nil or option.offer.shrineId == preferred) then
			return option.offer
		end
	end
	return nil
end

return table.freeze(Offers)
