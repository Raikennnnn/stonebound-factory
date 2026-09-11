local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local ProgressionService = {}
local PlayerDataService

function ProgressionService.Init(dataService)
	PlayerDataService = dataService
end

function ProgressionService.GetUpgradeCost(player)
	local profile = PlayerDataService.Get(player)
	if not profile then
		return Config.FactoryUpgrade.BaseCost
	end
	return Config.FactoryUpgrade.BaseCost * profile.FactoryLevel
end

function ProgressionService.UpgradeFactory(player)
	local profile = PlayerDataService.Get(player)
	if not profile then
		return { Ok = false, Message = "Player data is not ready." }
	end
	local cost = ProgressionService.GetUpgradeCost(player)
	if not PlayerDataService.TrySpendCredits(player, cost) then
		return { Ok = false, Message = string.format("Need %d Credits for the next upgrade.", cost) }
	end
	profile.FactoryLevel += 1
	return { Ok = true, Message = string.format("Factory upgraded to Level %d.", profile.FactoryLevel) }
end

return ProgressionService
