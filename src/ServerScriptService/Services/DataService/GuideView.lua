--!strict
-- ServerScriptService/Services/DataService/GuideView
-- Additional public facts needed while the first collection guide is active.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Shrines = require(ReplicatedStorage.Shared.Configurations.Shrines)
local ServerTypes = require(ServerScriptService.Shared.Types)
local ShrineAccounting = require(ServerScriptService.Shared.ShrineAccounting)
local ShrineAccrual = require(ServerScriptService.Shared.ShrineAccrual)

local GuideView = {}

function GuideView.Build(
	data: Types.PlayerDoc,
	services: ServerTypes.Services,
	now: number
): Types.GuideView?
	local stock, refreshAt = services.ShopService.ReadMaterialStock(data, now)
	if not stock or not refreshAt then
		return nil
	end
	local view: Types.GuideView = {
		buildable = {},
		stock = stock,
		refreshAt = refreshAt,
		production = {},
	}
	for id in Shrines do
		if services.BaseService.IsShrineAvailable(id) then
			view.buildable[id] = true
		end
	end
	if not data.base.shrines or not next(data.base.shrines) then
		return view
	end
	local snapshot = ShrineAccounting.ReadSnapshot(data)
	if not snapshot then
		return nil
	end
	local state = snapshot.state
	for id, shrine in state.shrines do
		local output = ShrineAccrual.ReadProduction(state, id, snapshot.metadata)
		if not output then
			return nil
		end
		-- Anchor to confirmed work. Reopening a menu cannot postpone the estimate.
		local seconds = output.estimatedSecondsToNextMaterial
		view.production[id] = {
			stored = shrine.stored,
			working = output.isProducing,
			readyAt = if seconds then state.lastAccruedAt + seconds else nil,
		}
	end
	return view
end

return table.freeze(GuideView)
