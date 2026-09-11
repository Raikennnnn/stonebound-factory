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

function ProgressionService.GetPlatformStates(player)
	local states = {}
	for _, platform in ipairs(Config.Platforms) do
		table.insert(states, {
			Id = platform.Id,
			Name = platform.Name,
			Description = platform.Description,
			UnlockCost = platform.UnlockCost,
			RequiredLevel = platform.RequiredLevel,
			Unlocked = PlayerDataService.IsPlatformUnlocked(player, platform.Id),
		})
	end
	return states
end

function ProgressionService.UnlockPlatform(player, platformId)
	local profile = PlayerDataService.Get(player)
	if not profile or type(platformId) ~= "string" then
		return { Ok = false, Message = "Invalid platform request." }
	end
	local platform
	for _, candidate in ipairs(Config.Platforms) do
		if candidate.Id == platformId then
			platform = candidate
			break
		end
	end
	if not platform then
		return { Ok = false, Message = "That platform does not exist." }
	end
	if PlayerDataService.IsPlatformUnlocked(player, platform.Id) then
		return { Ok = false, Message = "That platform is already unlocked." }
	end
	if profile.FactoryLevel < platform.RequiredLevel then
		return { Ok = false, Message = string.format("Reach Factory Level %d first.", platform.RequiredLevel) }
	end
	if not PlayerDataService.TrySpendCredits(player, platform.UnlockCost) then
		return { Ok = false, Message = string.format("Need %d Credits to unlock %s.", platform.UnlockCost, platform.Name) }
	end
	PlayerDataService.UnlockPlatform(player, platform.Id)
	return { Ok = true, Message = string.format("%s unlocked. Its roll platform is ready for a future content pass.", platform.Name) }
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
