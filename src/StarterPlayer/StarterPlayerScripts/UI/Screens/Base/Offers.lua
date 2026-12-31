--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Screens/Base/Offers
-- Sort the server's released quotes without changing prices or purchase eligibility.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage.Shared.Configurations
local Shared = require(ReplicatedStorage.Shared.Types)
local Shrines = require(Config.Shrines)

local Offers = {}
local order: { [string]: number } = {}
for index, materialId in require(Config.UpgradeMaterials) do
	order[materialId] = index
end

function Offers.CanBuild(offer: Shared.ShrineBuildOffer): boolean
	return offer.canBuild and offer.ownedQuantity >= offer.materialQuantity
end

function Offers.List(view: Shared.BaseView): { Shared.ShrineBuildOffer }
	local options: { Shared.ShrineBuildOffer } = {}
	for _, offer in view.buildOffers do
		local shrine = Shrines[offer.shrineId]
		if shrine and shrine.launchEnabled == true then
			table.insert(options, offer)
		end
	end
	table.sort(options, function(left: Shared.ShrineBuildOffer, right: Shared.ShrineBuildOffer)
		local a, b = left.shrineId, right.shrineId
		local first = order[Shrines[a].materialId] or math.huge
		local second = order[Shrines[b].materialId] or math.huge
		return if first == second then a < b else first < second
	end)
	return options
end

function Offers.Selected(
	options: { Shared.ShrineBuildOffer },
	preferred: string?
): Shared.ShrineBuildOffer?
	for _, offer in options do
		if preferred == nil or offer.shrineId == preferred then
			return offer
		end
	end
	return nil
end

return table.freeze(Offers)
